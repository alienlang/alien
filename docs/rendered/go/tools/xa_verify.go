// [Alien pure view (go) | 874 fns, 0 structs | 34 effectful]
// effects: pmap=2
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
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Hygienic Result short-circuiting binder: (cons t val) continues, (cons nil err) returns early.
// macro
func xanLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xan-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Discovered pure macro (via alien-fmt --discover-macros)
// Construct a (cons nil msg) error Result by concatenating two string fragments.
// macro
func xanErrCat(a any, b any) any {
	return alQuasiquote(alList(alSym("cons"), nil, alList(alSym("cat"), alUnquote(a), alUnquote(b))))
}

// Type aliases for common native verifier container, result, and predicate shapes.
type XanStrList = []string

type XanSymList = []AlSym

type XanIntList = []int64

type XanStrMap = map[string]string

type XanStrSet = map[string]bool

type XanSymSet = map[AlSym]bool

type XanIntSet = map[int64]bool

type XanIntUSet = map[int64]bool

type XanIntAnyUMap = map[int64]any

type XanIntCntUMap = map[int64]int64

type XanAnyUMap = map[any]any

type XanStrPair = struct{ Head string; Tail string }

type XanResPair = struct{ Head bool; Tail any }

type XanRes[A any] = struct{ Head bool; Tail A }

type XanPred[A any] = func(A) bool

// Write text to stdout without duplicating a trailing newline.
// !caps: !io
func xanWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Write text to stderr, falling back to stdout if /dev/stderr is absent.
// !caps: (!io !fs-ro)
func xanWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(sysStat("/dev/stderr") == nil)) {
		if (alAt(s, -1) == 10) {
			return printErr(alSub(s, 0, alWrap((n - 1))))
		} else {
			return printErr(s)
		}
	} else {
		return xanWriteStdout(s)
	}
}

// Print a formatted alien-verify CLI error to stderr and return exit code 1.
// !caps: (!io !fs-ro)
func xanErr(msg string) int64 {
	xanWriteStderr(alCat("alien-verify: error: ", msg, "\n"))
	return 1
}

// Tail-recursively prepend reversed list elements onto a tail without stack growth.
func xanRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xanRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Concatenate two lists in O(n) via tail-recursive reverse-append.
func xanAppendFast[A any](xs []A, ys []A) []A {
	return xanRevAppend(reverse(xs), ys)
}

// Tail-recursively verify that every element of a list satisfies a predicate function.
func xanListAllP[A any](pred XanPred[A], xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xanListAllP(pred, alTail(xs))
	} else {
		return nil
	}
}

// Tail-recursively check whether some element of a list satisfies a predicate function.
func xanListAnyP[A any](pred XanPred[A], xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(pred(alHead(xs))) {
		return true
	} else {
		return xanListAnyP(pred, alTail(xs))
	}
}

// Tail-recursively transform each list element through a pure function into a reversed accumulator.
func xanListMapRev[A any, B any](f func(A) B, xs []A, acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xanListMapRev(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Map a pure function over a list in linear time preserving element order.
func xanListMap[A any, B any](f func(A) B, xs []A) []B {
	return xanListMapRev(f, xs, nil)
}

// Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
func xanProperListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xanProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Return the length of a proper list, or -1 if improper/dotted.
func xanProperListLen(xs any) int64 {
	return xanProperListLenLoop(xs, 0)
}

// Return true if a value is a proper nil-terminated list.
func xanProperListP(xs any) bool {
	return (xanProperListLen(xs) >= 0)
}

// Verify that every element of a proper list is a symbol.
func xanAllSymbolsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && symbolp(alHead(xs))) {
		return xanAllSymbolsP(alTail(xs))
	} else {
		return nil
	}
}

// Validate the 5-element shape, non-boolean symbol name, and variable list of a law/verify-theorem form.
func xanLawFormValidP(f any) any {
	return alAnd(
		(xanProperListLen(f) == 5),
		func() any {
			return alAnd(
				symbolp(alHead(alTail(f))),
				func() any {
					return alAnd(
						(!(alHead(alTail(f)) == nil)),
						func() any {
							return alAnd((!(alEq(alHead(alTail(f)), true))), func() any { return xanAllSymbolsP(nth(2, f)) })
						},
					)
				},
			)
		},
	)
}

// Compute exact BigInt absolute value for GCD and linear-combination weights.
func xanAbs(n any) any {
	if (n < 0) {
		return (0 - n)
	} else {
		return n
	}
}

// Euclidean GCD loop over non-negative exact BigInts for Chvatal-Gomory cuts.
func xanGcdLoop(a any, b any) any {
	if (b == 0) {
		return a
	} else {
		return xanGcdLoop(b, alMod(a, b))
	}
}

// Compute the non-negative exact BigInt greatest common divisor of two integers.
func xanGcd(a any, b any) any {
	aa := xanAbs(a)
	bb := xanAbs(b)
	if (aa == 0) {
		return bb
	} else if (bb == 0) {
		return aa
	} else {
		return xanGcdLoop(aa, bb)
	}
}

// Exact ceiling division for d > 0 using Alien's exact floor division / and mod
func xanCeilDiv(a any, d any) any {
	q := alDiv(a, d)
	r := alMod(a, d)
	if (r == 0) {
		return q
	} else {
		return (q + 1)
	}
}

// Return true if a filesystem path exists and is not a directory according to sys-stat.
// !caps: !fs-ro
func xanRegularFileP(path string) bool {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))))
}

// Format a nanosecond duration as milliseconds with one decimal place.
func xanFormatMs(dtNs any) string {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Recognize a literal byte prefix without an interpreted per-byte loop.
func xanStrStartsWithP(s string, pfx string) bool {
	return stringEqAt(s, 0, pfx)
}

// Return true if a literal byte substring is present.
func xanStrContainsP(hay string, needle string) bool {
	return (stringFind(hay, needle, 0) >= 0)
}

// Join fragments without allocating a second list for separators.
func xanJoin(items XanStrList, sep string) string {
	return stringJoin(items, sep)
}

// Escape quotes, backslashes, and control characters for --json diagnostic output.
func xanJsonEscLoop(s string, i int64, n int64, acc XanStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		return xanJsonEscLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(func() any {
				if (c == 34) {
					return "\\\""
				} else if (c == 92) {
					return "\\\\"
				} else if (c == 10) {
					return "\\n"
				} else if (c == 13) {
					return "\\r"
				} else if (c == 9) {
					return "\\t"
				} else if (c < 32) {
					return " "
				} else {
					return stringRef(s, i)
				}
			}(), acc),
		)
	}
}

// Format a string as a JSON-escaped double-quoted string literal.
func xanJsonStr(s string) string {
	return alCat("\"", xanJsonEscLoop(s, 0, alLen(s), nil), "\"")
}

// Convert vector elements from high to low index into a list.
func xanVecToListLoop[A any](v []A, i int64, acc []A) []A {
	if (i < 0) {
		return acc
	} else {
		return xanVecToListLoop(v, alWrap((i - 1)), alCons(alAt(v, i), acc))
	}
}

// Convert a vector literal into a list for AST scanning.
func xanVecToList[A any](v []A) []A {
	return xanVecToListLoop(v, alWrap((alLen(v) - 1)), nil)
}

// Runtime exact domain bounds (matching compiled Alien runtime & xa_lean)
func xanFxMin() any {
	return (0 - 1152921504606846976)
}

// Return Alien's maximum signed 61-bit tagged fixnum (2^60 - 1).
func xanFxMax() any {
	return 1152921504606846975
}

// Return the minimum signed 64-bit integer (-2^63) for raw struct fields and packed i64 lanes.
func xanI64RawMin() any {
	return (0 - alBigInt("9223372036854775808"))
}

// Return the maximum signed 64-bit integer (2^63 - 1) for raw struct fields and packed i64 lanes.
func xanI64RawMax() any {
	return 9223372036854775807
}

// Return the maximum sound runtime container length bound (2^47).
func xanVlenMax() any {
	return 140737488355328
}

// Return the minimum signed 32-bit element value (-2^31) for i32-vec bounds.
func xanI32Min() any {
	return (0 - 2147483648)
}

// Return the maximum signed 32-bit element value (2^31 - 1) for i32-vec bounds.
func xanI32Max() any {
	return 2147483647
}

// Return the runtime maximum element count cap for i64-vec and f64-vec allocations.
func xanI64vecCap() any {
	return 33554432
}

// Return the runtime maximum element count cap for i32-vec allocations.
func xanI32vecCap() any {
	return 134217724
}

// Return the runtime maximum element count cap for f32-vec allocations.
func xanF32vecCap() any {
	return 134217724
}

// Return the runtime maximum element count cap for u8-vec allocations.
func xanU8vecCap() any {
	return 268435456
}

// Return the largest length accepted in a length-indexed vector type such as (i64-vec N) or (vec T N).
func xanTylenMax() any {
	return 1048576
}

// Source reader.  The verifier MUST read a program exactly as the compiler does, so it uses pure `try-parse-lisp` (the
// compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, bare-`.` dotted tails, f64 literals,
// ASCII case folding of symbols) instead of a private re-implementation.  The earlier private tokenizer did not know `|...|`
// (so `|a b|`, `|;|` or `|"|` desynchronised it from the compiler, and a program could be verified against a different
// AST than the one compiled) and read `1.5` as a symbol.  f64 values have no faithful model in the integer/Lean encoding, so a
// float literal anywhere in the source (code or quoted data) is rejected rather than modelled (`|1.5|` is a symbol, not a
// float literal, and is accepted).
func xanHasF64P(stk []any) bool {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if f64p(x) {
			return true
		} else if pairp(x) {
			return xanHasF64P(alCons(alHead(x), alCons(alTail(x), rest)))
		} else if vecp(x) {
			return xanHasF64P(xanRevAppend(reverse(xanVecToList(x)), rest))
		} else {
			return xanHasF64P(rest)
		}
	}
}

// Parses Alien source with pure `try-parse-lisp` without `!try`, reporting syntax and f64-literal errors as `(nil . msg)`.
func xanParseLisp(src string) XanResPair {
	r := tryParseLisp(src)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCons(nil, alCat("parse error: ", alStr(alAt(r, 1))))
	} else if alTruthy(xanHasF64P([]any{alAt(r, 1)})) {
		return alCons(nil, "float literal is not modelled by the native verifier (f64 values are unmodelled; verification fails closed)")
	} else {
		return alCons(true, alAt(r, 1))
	}
}

// Recognize mutable/linear container base types that permit a leading '!' uniqueness sigil.
func xanBangBaseP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "map") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Recognize a packed vector base name that may carry a length index, as in (i64-vec N).
func xanPackedVecBaseP(s any) any {
	return (alEqual(s, "i64-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "f64-vec"))
}

// Validate the N of a length-indexed vector type: an exact non-negative integer no larger than the type-length cap.
func xanTylenLitP(x any) any {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= xanTylenMax()))
}

// Map a length-indexed vector base name to the length builtin whose invariant is assumed, or nil to stay fail-closed
// (f32-vec and f64-vec carry no modelled length fact, matching the verifier's refusal to model float lanes).
func xanTylenLenOp(s any) any {
	if alEqual(s, "i64-vec") {
		return alSym("i64-vec-len")
	} else if alEqual(s, "i32-vec") {
		return alSym("i32-vec-len")
	} else if alEqual(s, "u8-vec") {
		return alSym("u8-vec-len")
	} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
		return alSym("vec-len")
	} else {
		return nil
	}
}

// Strip a valid leading '!' uniqueness prefix from a container type name and lowercase it.
func xanUnbangTypeStr(sym any) any {
	s := stringDowncase(func() any { if symbolp(sym) { return alStr(sym) }; return sym }())
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		base := alSub(s, 1, alLen(s))
		if alTruthy(xanBangBaseP(base)) {
			return base
		} else {
			return s
		}
	} else {
		return s
	}
}

// Recognize reserved built-in type and keyword names forbidden as type parameter or alias names.
func xanBuiltinTypeNameP(s any) any {
	return (alEqual(s, "any") ||
		alEqual(s, "val") ||
		alEqual(s, "t") ||
		alEqual(s, "nil") ||
		alEqual(s, "_") ||
		alEqual(s, "i64") ||
		alEqual(s, "int") ||
		alEqual(s, "fixnum") ||
		alEqual(s, "f64") ||
		alEqual(s, "float") ||
		alEqual(s, "bool") ||
		alEqual(s, "boolean") ||
		alEqual(s, "str") ||
		alEqual(s, "string") ||
		alEqual(s, "sym") ||
		alEqual(s, "symbol") ||
		alEqual(s, "slice") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec") ||
		alEqual(s, "vec") ||
		alEqual(s, "vector") ||
		alEqual(s, "pvec") ||
		alEqual(s, "map") ||
		alEqual(s, "pid") ||
		alEqual(s, "pair") ||
		alEqual(s, "list") ||
		alEqual(s, "fn") ||
		alEqual(s, "function") ||
		alEqual(s, "?") ||
		alEqual(s, "or") ||
		alEqual(s, "&rest") ||
		alEqual(s, "tuple") ||
		alEqual(s, "future") ||
		alEqual(s, "values") ||
		alEqual(s, "struct") ||
		alEqual(s, "defstruct") ||
		alEqual(s, "data") ||
		alEqual(s, "type") ||
		alEqual(s, "module") ||
		alEqual(s, "import") ||
		alEqual(s, "export") ||
		alEqual(s, "__xan_nom"))
}

// Check whether a symbol names a built-in Alien primitive or container type.
func xanKnownPrimTypeP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := xanUnbangTypeStr(sym)
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "slice") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			alEqual(s, "pid") ||
			alEqual(s, "any") ||
			alEqual(s, "val") ||
			alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "future"))
	}
}

// Return true if a token is the '->' return-type separator symbol.
func xanArrowSymP(x any) any {
	return (symbolp(x) && alEqual(alStr(x), "->"))
}

// Return true if a symbol begins with '!' (capability annotation or uniqueness sigil).
func xanSymBangP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 0) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Validate a lowercased capability name against Alien's static capability set.
func xanCapNameValidP(low any) any {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn") ||
		alEqual(low, "ffi"))
}

// Recognize an effect variable (!e): '!' followed by a non-builtin-cap, non-pure, non-unique-base name.
func xanEffVarP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return alAnd(
				(!(x == nil)),
				func() any {
					return alAnd(
						(!(alEq(x, true))),
						func() any {
							return func() any {
								raw := alStr(x)
								return alAnd(
									(alLen(raw) > 1),
									func() any {
										return alAnd(
											(alAt(raw, 0) == 33),
											func() any {
												return alAnd(
													(!alTruthy(xanHasSlashP(raw))),
													func() any {
														return func() any {
															low := stringDowncase(alSub(raw, 1, alLen(raw)))
															return ((!(alEqual(low, "pure"))) &&
																(!alTruthy(xanCapNameValidP(low))) &&
																(!alTruthy(xanBangBaseP(low))))
														}()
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
		},
	)
}

// Detect whether a header token is a capability annotation (!cap or (!cap ...)).
func xanCapFormP(c0 any) any {
	return alOr(
		xanSymBangP(c0),
		func() any {
			return alAnd(pairp(c0), func() any { return xanSymBangP(alHead(c0)) })
		},
	)
}

// Parse a single capability symbol or in-scope effect variable, rejecting removed !pure and undeclared effects.
func xanParseOneCap(sym any, epSet any) any {
	if (!symbolp(sym)) {
		return xanErrCat("Unknown capability annotation: ", alStr(sym))
	} else {
		raw := alStr(sym)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return xanErrCat("Unknown capability annotation: ", raw)
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			if alEqual(low, "pure") {
				return alCons(nil, "Capability error: functions are pure by default; !pure is removed")
			} else if alTruthy(xanCapNameValidP(low)) {
				return alCons(true, low)
			} else if (alTruthy(xanEffVarP(sym)) && (!(epSet == nil)) && alHas(epSet, sym)) {
				return alCons(true, stringDowncase(raw))
			} else {
				return xanErrCat("Unknown capability annotation: ", raw)
			}
		}
	}
}

// Validate and format a parenthesized list of capability annotations and in-scope effect variables.
func xanParseCapListLoop(xs any, hasother any, acc any, epSet any) any {
	if (xs == nil) {
		if (hasother == nil) {
			return alCons(nil, "Unknown capability annotation: empty capability list")
		} else {
			return alCons(true, []any{alSym("effect"), nil, bytesConcat(reverse(alCons(")", acc)))})
		}
	} else if (!pairp(xs)) {
		return alCons(nil, "Unknown capability annotation: invalid capability list")
	} else {
		return xanLetOk(
			(pr(xanParseOneCap(alHead(xs), epSet)))(),
			func() any {
				sep := func() any { if (alTail(acc) == nil) { return "" }; return " " }()
				nacc := alCons(alStr(alHead(xs)), alCons(sep, acc))
				return xanParseCapListLoop(alTail(xs), true, nacc, epSet)
			}(),
		)
	}
}

// Parse a function header capability clause into (vec cap-mode cap-err cap-spec).
func xanParseFnCapSpec(c0 any, epSet any) any {
	if symbolp(c0) {
		pr := xanParseOneCap(c0, epSet)
		if (alHead(pr) == nil) {
			return []any{alSym("effect"), alTail(pr), alStr(c0)}
		} else {
			return []any{alSym("effect"), nil, alStr(c0)}
		}
	} else if (pairp(c0) && alTruthy(xanProperListP(c0))) {
		res := xanParseCapListLoop(c0, nil, []any{"("}, epSet)
		if (alHead(res) == nil) {
			return []any{alSym("effect"), alTail(res), ""}
		} else {
			return alTail(res)
		}
	} else {
		return []any{alSym("effect"), "Unknown capability annotation: invalid capability spec", ""}
	}
}

// Validate every item in a non-empty (fn (...) R (!c1 !e ...)) effect list (rejecting !pure and undeclared !e).
func xanValidFnEffListP(xs any, epSet any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		c := alHead(xs)
		if (!symbolp(c)) {
			return nil
		} else {
			raw := alStr(c)
			if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
				return nil
			} else {
				low := stringDowncase(alSub(raw, 1, alLen(raw)))
				if (alTruthy(xanCapNameValidP(low)) ||
					(alTruthy(xanEffVarP(c)) && (!(epSet == nil)) && alHas(epSet, c))) {
					return xanValidFnEffListP(alTail(xs), epSet)
				} else {
					return nil
				}
			}
		}
	}
}

// Validate the 3rd effect argument of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e ...).
func xanValidFnEffP(eff any, epSet any) any {
	if (eff == nil) {
		return true
	} else if symbolp(eff) {
		raw := alStr(eff)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return nil
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			return alOr(
				alEqual(low, "pure"),
				func() any {
					return alOr(
						xanCapNameValidP(low),
						func() any {
							return alAnd(xanEffVarP(eff), func() any { return ((!(epSet == nil)) && alHas(epSet, eff)) })
						},
					)
				},
			)
		}
	} else if (pairp(eff) && alTruthy(xanProperListP(eff))) {
		return xanValidFnEffListP(eff, epSet)
	} else {
		return nil
	}
}

// Compare two strings lexicographically by byte value for deterministic effect-set canonicalization.
func xanStrLtLoop(a any, b any, i any, na any, nb any) any {
	if ((i >= na) && (i >= nb)) {
		return nil
	} else if (i >= na) {
		return true
	} else if (i >= nb) {
		return nil
	} else if (alAt(a, i) < alAt(b, i)) {
		return true
	} else if (alAt(a, i) > alAt(b, i)) {
		return nil
	} else {
		return xanStrLtLoop(a, b, alWrap((i + 1)), na, nb)
	}
}

// Insert a lowercased effect name into a strictly sorted deduplicated list.
func xanInsertStrSorted(s any, xs any) any {
	if (xs == nil) {
		return []any{s}
	} else if alEqual(s, alHead(xs)) {
		return xs
	} else if alTruthy(xanStrLtLoop(s, alHead(xs), 0, alLen(s), alLen(alHead(xs)))) {
		return alCons(s, xs)
	} else {
		return alCons(alHead(xs), xanInsertStrSorted(s, alTail(xs)))
	}
}

// Fold a list of validated effect tokens into a sorted deduplicated list of lowercased effect names.
func xanNormFnEffList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xanNormFnEffList(alTail(xs), xanInsertStrSorted(stringDowncase(alStr(alHead(xs))), acc))
	}
}

// Normalize a validated (fn ...) effect annotation to nil (pure) or a canonical sorted effect-name list.
func xanNormFnEff(eff any) any {
	if (eff == nil) {
		return nil
	} else if symbolp(eff) {
		s := stringDowncase(alStr(eff))
		if alEqual(s, "!pure") {
			return nil
		} else {
			return []any{s}
		}
	} else if pairp(eff) {
		return xanNormFnEffList(eff, nil)
	} else {
		return nil
	}
}

// Recognize the ':when' guard keyword inside match clauses.
func xanWhenKwP(x any) any {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), ":when"))
}

// Decompose a match clause into validity flag, pattern, optional :when guard, and body expressions.
func xanSplitMatchClause(cl any) any {
	if ((!pairp(cl)) || (!alTruthy(xanProperListP(cl)))) {
		return []any{nil, nil, nil, nil, nil}
	} else {
		pat := alHead(cl)
		rest := alTail(cl)
		if (pairp(rest) && alTruthy(xanWhenKwP(alHead(rest)))) {
			if (pairp(alTail(rest)) && pairp(alTail(alTail(rest)))) {
				return []any{true, pat, true, nth(1, rest), alTail(alTail(rest))}
			} else {
				return []any{nil, nil, nil, nil, nil}
			}
		} else if (rest == nil) {
			return []any{nil, nil, nil, nil, nil}
		} else {
			return []any{true, pat, nil, true, rest}
		}
	}
}

// Recognize all Alien special forms and top-level keywords that cannot be redefined or used as bare values.
func xanSpecialHeadP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("quote"):
		return true
	case alSym("__xa_vec_lit"):
		return true
	case alSym("__xan_float"):
		return true
	case alSym("if"):
		return true
	case alSym("let"):
		return true
	case alSym("par-let"):
		return true
	case alSym("let*"):
		return true
	case alSym("mv-let"):
		return true
	case alSym("bind"):
		return true
	case alSym("values"):
		return true
	case alSym("progn"):
		return true
	case alSym("with-arena"):
		return true
	case alSym("and"):
		return true
	case alSym("or"):
		return true
	case alSym("cond"):
		return true
	case alSym("case"):
		return true
	case alSym("match"):
		return true
	case alSym("lambda"):
		return true
	case alSym("->>"):
		return true
	case alSym("def"):
		return true
	case alSym("defun"):
		return true
	case alSym("def-"):
		return true
	case alSym("defun-local"):
		return true
	case alSym("struct"):
		return true
	case alSym("defstruct"):
		return true
	case alSym("data"):
		return true
	case alSym("law"):
		return true
	case alSym("bidi-law"):
		return true
	case alSym("verify-theorem"):
		return true
	case alSym("module"):
		return true
	case alSym("import"):
		return true
	case alSym("export"):
		return true
	case alSym("extern-c"):
		return true
	case alSym("export-c"):
		return true
	case alSym("requires"):
		return true
	case alSym("ensures"):
		return true
	case alSym("decreases"):
		return true
	default:
		return nil
	}
}

// Recognize all top-level and module-level function definition heads.
func xanDefHeadP(hd any) any {
	return (alEq(hd, alSym("def")) ||
		alEq(hd, alSym("defun")) ||
		alEq(hd, alSym("def-")) ||
		alEq(hd, alSym("defun-local")))
}

// Recognize pure special forms permitted inside verified pure expressions.
func xanPureSpecialP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("quote"):
		return true
	case alSym("__xa_vec_lit"):
		return true
	case alSym("__xan_float"):
		return true
	case alSym("if"):
		return true
	case alSym("let"):
		return true
	case alSym("par-let"):
		return true
	case alSym("let*"):
		return true
	case alSym("mv-let"):
		return true
	case alSym("bind"):
		return true
	case alSym("values"):
		return true
	case alSym("progn"):
		return true
	case alSym("with-arena"):
		return true
	case alSym("and"):
		return true
	case alSym("or"):
		return true
	case alSym("cond"):
		return true
	case alSym("case"):
		return true
	case alSym("match"):
		return true
	case alSym("lambda"):
		return true
	default:
		return nil
	}
}

// Identify effectful, mutating, concurrency, dynamic-dispatch, and unmodeled float-reduction ops forbidden in pure code.
func xanImpureOpP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		raw := stringDowncase(alStr(sym))
		s := func() any { if ((alLen(raw) > 7) && alEqual(alSub(raw, 0, 7), "__xa_b_")) { return alSub(raw, 7, alLen(raw)) }; return raw }()
		return (alEqual(s, "defvar") ||
			alEqual(s, "setq") ||
			alEqual(s, "while") ||
			alEqual(s, "print") ||
			alEqual(s, "print-err") ||
			alEqual(s, "write-stdout") ||
			alEqual(s, "read-file") ||
			alEqual(s, "write-file") ||
			alEqual(s, "append-file") ||
			alEqual(s, "bytes-write-file") ||
			alEqual(s, "bytes-patch-u32") ||
			alEqual(s, "read-line") ||
			alEqual(s, "mmap-file") ||
			alEqual(s, "cli-args") ||
			alEqual(s, "spawn") ||
			alEqual(s, "pmap") ||
			alEqual(s, "pmap-vec") ||
			alEqual(s, "pfold") ||
			alEqual(s, "par-run") ||
			alEqual(s, "future") ||
			alEqual(s, "force") ||
			alEqual(s, "futurep") ||
			alEqual(s, "spawn-future") ||
			alEqual(s, "await") ||
			alEqual(s, "self") ||
			alEqual(s, "send") ||
			alEqual(s, "recv") ||
			alEqual(s, "recv-timeout") ||
			alEqual(s, "recv-match") ||
			alEqual(s, "monitor") ||
			alEqual(s, "demonitor") ||
			alEqual(s, "make-pid") ||
			alEqual(s, "spawn-link") ||
			alEqual(s, "spawn-monitor") ||
			alEqual(s, "trap-exit") ||
			alEqual(s, "__xa_recv_stash_take") ||
			alEqual(s, "__xa_recv_stash_put") ||
			alEqual(s, "__xa_recv_deadline") ||
			alEqual(s, "__xa_recv_mbox_raw") ||
			alEqual(s, "xa-write-elf-raw") ||
			alEqual(s, "xa-try") ||
			alEqual(s, "error") ||
			alEqual(s, "return-val") ||
			alEqual(s, "catch-return") ||
			alEqual(s, "apply") ||
			alEqual(s, "funcall") ||
			alEqual(s, "sys-argv") ||
			alEqual(s, "sys-stat") ||
			alEqual(s, "sys-lstat") ||
			alEqual(s, "sys-readlink") ||
			alEqual(s, "sys-getcwd") ||
			alEqual(s, "sys-mkdir") ||
			alEqual(s, "sys-rename") ||
			alEqual(s, "sys-unlink") ||
			alEqual(s, "sys-time-ns") ||
			alEqual(s, "sys-readdir") ||
			alEqual(s, "sys-exec") ||
			alEqual(s, "proc-spawn") ||
			alEqual(s, "proc-write") ||
			alEqual(s, "proc-read-line") ||
			alEqual(s, "proc-wait") ||
			alEqual(s, "unix-listen") ||
			alEqual(s, "unix-accept") ||
			alEqual(s, "unix-connect") ||
			alEqual(s, "unix-read-line") ||
			alEqual(s, "unix-read-line-bounded") ||
			alEqual(s, "unix-write") ||
			alEqual(s, "unix-write-bounded") ||
			alEqual(s, "unix-close") ||
			alEqual(s, "node-listen") ||
			alEqual(s, "node-connect") ||
			alEqual(s, "xa-jit-call") ||
			alEqual(s, "xa-jit-sandbox") ||
			alEqual(s, "xa-jit-sandbox-stats") ||
			alEqual(s, "xa-jit-sandbox-isolated") ||
			alEqual(s, "f64-vec-make") ||
			alEqual(s, "f64-vec-from-list") ||
			alEqual(s, "f64-vec-len") ||
			alEqual(s, "f64-vec-ref") ||
			alEqual(s, "f64-vec-set") ||
			alEqual(s, "f64-vec-add") ||
			alEqual(s, "f64-vec-mul") ||
			alEqual(s, "f64-vec-scale") ||
			alEqual(s, "f64-vec-axpy") ||
			alEqual(s, "f64-vec-dot") ||
			alEqual(s, "f64-vec-sum") ||
			alEqual(s, "f32-vec-dot") ||
			alEqual(s, "f32-vec-sum") ||
			alEqual(s, "ffi-ptr-add") ||
			alEqual(s, "ffi-read-bytes") ||
			alEqual(s, "ffi-write-bytes") ||
			alEqual(s, "ffi-read-str") ||
			alEqual(s, "ffi-read-cstr") ||
			alEqual(s, "ffi-read-i64") ||
			alEqual(s, "ffi-write-i64") ||
			alEqual(s, "ffi-read-f64") ||
			alEqual(s, "ffi-write-f64") ||
			alEqual(s, "ffi-read-u8") ||
			alEqual(s, "ffi-write-u8") ||
			alEqual(s, "ffi-memcpy") ||
			alEqual(s, "ffi-memset") ||
			alEqual(s, "ffi-read-f64-vec") ||
			alEqual(s, "ffi-read-f64-vec-into!") ||
			alEqual(s, "ffi-write-f64-vec") ||
			alEqual(s, "ffi-read-i64-vec") ||
			alEqual(s, "ffi-write-i64-vec"))
	}
}

// Allowlist of pure built-in functions permitted during the static purity audit.
func xanPureBuiltinP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return true
	case alSym("-"):
		return true
	case alSym("*"):
		return true
	case alSym("/"):
		return true
	case alSym("mod"):
		return true
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	case alSym("<"):
		return true
	case alSym(">"):
		return true
	case alSym("<="):
		return true
	case alSym(">="):
		return true
	case alSym("="):
		return true
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	case alSym("eq"):
		return true
	case alSym("equal"):
		return true
	case alSym("cons"):
		return true
	case alSym("car"):
		return true
	case alSym("cdr"):
		return true
	case alSym("cadr"):
		return true
	case alSym("cddr"):
		return true
	case alSym("caar"):
		return true
	case alSym("cdar"):
		return true
	case alSym("list"):
		return true
	case alSym("append"):
		return true
	case alSym("reverse"):
		return true
	case alSym("length"):
		return true
	case alSym("nth"):
		return true
	case alSym("assoc"):
		return true
	case alSym("member"):
		return true
	case alSym("null"):
		return true
	case alSym("not"):
		return true
	case alSym("pairp"):
		return true
	case alSym("numberp"):
		return true
	case alSym("symbolp"):
		return true
	case alSym("stringp"):
		return true
	case alSym("vecp"):
		return true
	case alSym("pvecp"):
		return true
	case alSym("mapp"):
		return true
	case alSym("pidp"):
		return true
	case alSym("f64p"):
		return true
	case alSym("slicep"):
		return true
	case alSym("functionp"):
		return true
	case alSym("i64-vecp"):
		return true
	case alSym("f64-vecp"):
		return true
	case alSym("f32-vecp"):
		return true
	case alSym("i32-vecp"):
		return true
	case alSym("u8-vecp"):
		return true
	case alSym("vec"):
		return true
	case alSym("vec-ref"):
		return true
	case alSym("vec-set"):
		return true
	case alSym("vec-len"):
		return true
	case alSym("vec-get-or"):
		return true
	case alSym("pvec-empty"):
		return true
	case alSym("pvec-len"):
		return true
	case alSym("pvec-ref"):
		return true
	case alSym("pvec-set"):
		return true
	case alSym("pvec-push"):
		return true
	case alSym("pvec-get-or"):
		return true
	case alSym("list-head-or"):
		return true
	case alSym("try-parse-lisp"):
		return true
	case alSym("i64-vec-make"):
		return true
	case alSym("i64-vec-from-list"):
		return true
	case alSym("i64-vec-len"):
		return true
	case alSym("i64-vec-ref"):
		return true
	case alSym("i64-vec-set"):
		return true
	case alSym("i64-vec-sum"):
		return true
	case alSym("f32-vec-make"):
		return true
	case alSym("f32-vec-from-list"):
		return true
	case alSym("f32-vec-len"):
		return true
	case alSym("f32-vec-ref"):
		return true
	case alSym("f32-vec-set"):
		return true
	case alSym("f32-vec-add"):
		return true
	case alSym("f32-vec-scale"):
		return true
	case alSym("i32-vec-make"):
		return true
	case alSym("i32-vec-from-list"):
		return true
	case alSym("i32-vec-len"):
		return true
	case alSym("i32-vec-ref"):
		return true
	case alSym("i32-vec-set"):
		return true
	case alSym("i32-vec-add"):
		return true
	case alSym("i32-vec-dot"):
		return true
	case alSym("i32-vec-sum"):
		return true
	case alSym("u8-vec-make"):
		return true
	case alSym("u8-vec-from-list"):
		return true
	case alSym("u8-vec-len"):
		return true
	case alSym("u8-vec-ref"):
		return true
	case alSym("u8-vec-set"):
		return true
	case alSym("u8-vec-find"):
		return true
	case alSym("u8-vec-sum"):
		return true
	case alSym("make-map"):
		return true
	case alSym("map"):
		return true
	case alSym("map-get"):
		return true
	case alSym("map-get-or"):
		return true
	case alSym("map-put"):
		return true
	case alSym("map-has"):
		return true
	case alSym("map-del"):
		return true
	case alSym("map-len"):
		return true
	case alSym("get"):
		return true
	case alSym("get-or"):
		return true
	case alSym("put"):
		return true
	case alSym("has"):
		return true
	case alSym("del"):
		return true
	case alSym("string-length"):
		return true
	case alSym("string-append"):
		return true
	case alSym("cat"):
		return true
	case alSym("substring"):
		return true
	case alSym("sub"):
		return true
	case alSym("char-code-at"):
		return true
	case alSym("byte"):
		return true
	case alSym("symbol-to-string"):
		return true
	case alSym("string-to-symbol"):
		return true
	case alSym("sym"):
		return true
	case alSym("number-to-string"):
		return true
	case alSym("str"):
		return true
	case alSym("string-to-number"):
		return true
	case alSym("int"):
		return true
	case alSym("f64"):
		return true
	case alSym("len"):
		return true
	case alSym("at"):
		return true
	default:
		return nil
	}
}

// Return true if a symbol is any reserved special form, pure builtin, or impure builtin.
func xanReservedOpP(sym any) any {
	return alOr(
		xanSpecialHeadP(sym),
		func() any {
			return alOr(xanPureBuiltinP(sym), func() any { return xanImpureOpP(sym) })
		},
	)
}

// Module name validation & flattening
// Validate the leading ASCII letter or underscore of a module-name path segment.
func xanModSegStartP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Validate subsequent characters (letter, digit, underscore, hyphen) in a module-name segment.
func xanModSegCharP(c any) any {
	return alOr(xanModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Validate dot-separated module name segments (up to 8 segments, no empty segments).
func xanModValidNameLoop(s any, i any, n any, segLen any, segCnt any) any {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xanModValidNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xanModSegStartP(c)) {
				return xanModValidNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				return nil
			}
		} else if alTruthy(xanModSegCharP(c)) {
			return xanModValidNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Validate module name syntax (1..64 chars, valid dot-separated segments, no path traversal).
func xanModValidNameP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd((alLen(s) <= 64), func() any { return xanModValidNameLoop(s, 0, alLen(s), 0, 1) })
				},
			)
		},
	)
}

// Find the index of the final '/' byte in a symbol/module string, or -1 if none.
func xanLastSlashLoop(s any, i any, last any) any {
	if (i >= alLen(s)) {
		return last
	} else {
		return xanLastSlashLoop(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Return true if a string contains a '/' qualified-reference separator.
func xanHasSlashP(s any) any {
	return (xanLastSlashLoop(s, 0, -1) >= 0)
}

// Construct the flattened module-qualified symbol <module>__<name>.
func xanModQualSym(mname any, name any) any {
	return alSym(alCat(mname, "__", name))
}

// Fast-path check for whether a program contains any top-level module or import forms.
func xanModHasFormsP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(alEq(alHead(f), alSym("module")) || alEq(alHead(f), alSym("import")))) {
			return true
		} else {
			return xanModHasFormsP(alTail(forms))
		}
	}
}

// Parse a plain or parameterized struct/data/type header into (name . type-params).
func xanParseTypeHeader(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil)) && (!(alEq(hdr, true)))) {
		return alCons(hdr, nil)
	} else if (pairp(hdr) &&
		alTruthy(xanProperListP(hdr)) &&
		(xanProperListLen(hdr) >= 2) &&
		symbolp(alHead(hdr)) &&
		(!(alHead(hdr) == nil)) &&
		(!(alEq(alHead(hdr), true))) &&
		alTruthy(xanAllSymbolsP(alTail(hdr)))) {
		return hdr
	} else {
		return nil
	}
}

// Parse a plain or polymorphic def/defun/def- header into (name . type-params).
func xanParseDefHeader(hdr any) any {
	return xanParseTypeHeader(hdr)
}

// Tail-recursively validate generic/function type parameters against builtins, sigils, slashes, and duplicates,
// admitting Wave-T9B effect binders (!e) alongside value type parameters.
func xanValidateTparamsLoop(tps any, seen any, ctx any) any {
	if (tps == nil) {
		return alCons(true, nil)
	} else {
		tp := alHead(tps)
		if ((!symbolp(tp)) || (tp == nil) || alEq(tp, true)) {
			return alCons(nil, alCat("Invalid type parameter in ", ctx, ": ", alStr(tp)))
		} else {
			raw := alStr(tp)
			low := stringDowncase(raw)
			if ((alLen(raw) > 0) && (alAt(raw, 0) == 33)) {
				if (!alTruthy(xanEffVarP(tp))) {
					return alCons(nil, alCat("Invalid effect parameter '", raw, "' in ", ctx))
				} else if alHas(seen, low) {
					return alCons(nil, alCat("Duplicate effect parameter '", low, "' in ", ctx))
				} else {
					return xanValidateTparamsLoop(alTail(tps), alPut(seen, low, true), ctx)
				}
			} else if ((alLen(raw) == 0) || alTruthy(xanHasSlashP(raw)) || alTruthy(xanBuiltinTypeNameP(low))) {
				return alCons(nil, alCat("Invalid type parameter '", raw, "' in ", ctx))
			} else if alHas(seen, low) {
				return alCons(nil, alCat("Duplicate type parameter '", low, "' in ", ctx))
			} else {
				return xanValidateTparamsLoop(alTail(tps), alPut(seen, low, true), ctx)
			}
		}
	}
}

// Validate a list of type parameter symbols for struct, data, or type alias declarations.
func xanValidateTparams(tps any, ctx any) any {
	return xanValidateTparamsLoop(tps, map[any]any{}, ctx)
}

// Build the positional effect-binder flag list of a struct/data/type header, or nil when it binds no effects.
func xanTparamEpflagsLoop(tps any, any_2 any, acc any) any {
	if (tps == nil) {
		if alTruthy(any_2) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		e := xanSymBangP(alHead(tps))
		return xanTparamEpflagsLoop(alTail(tps), alOr(any_2, func() any { return e }), alCons(e, acc))
	}
}

// Return the positional effect-binder flags of a type header so use sites can check each argument's position.
func xanTparamEpflags(tps any) any {
	return xanTparamEpflagsLoop(tps, nil, nil)
}

// Encode a declared type's arity, folding in positional effect flags only when the header binds effect parameters.
func xanTmapEntry(tps any) any {
	fl := xanTparamEpflags(tps)
	if (fl == nil) {
		return xanProperListLen(tps)
	} else {
		return alCons(xanProperListLen(tps), fl)
	}
}

// Read the declared arity of a type name whose tmap entry may be a bare count or a (count . effect-flags) pair.
func xanTmapArity(tmap any, tn any) any {
	v := alGet(tmap, tn)
	if pairp(v) {
		return alHead(v)
	} else {
		return v
	}
}

// Read the positional effect-binder flags of a declared type name, or nil when it binds only value parameters.
func xanTmapEpflags(tmap any, tn any) any {
	v := alGet(tmap, tn)
	if pairp(v) {
		return alTail(v)
	} else {
		return nil
	}
}

// Tail-recursively split and validate polymorphic function header params into value type params and !e effect params.
func xanSplitDefParamsLoop(ps any, seenTp any, seenEp any, tps any, eps any, ctx any) any {
	if (ps == nil) {
		return alCons(true, alCons(reverse(tps), reverse(eps)))
	} else {
		p := alHead(ps)
		if ((!symbolp(p)) || (p == nil) || alEq(p, true)) {
			return alCons(nil, alCat("Invalid parameter in ", ctx, ": ", alStr(p)))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if ((alLen(raw) > 0) && (alAt(raw, 0) == 33)) {
				if (!alTruthy(xanEffVarP(p))) {
					return alCons(nil, alCat("Invalid effect parameter '", raw, "' in ", ctx))
				} else if alHas(seenEp, low) {
					return alCons(nil, alCat("Duplicate effect parameter '", low, "' in ", ctx))
				} else {
					return xanSplitDefParamsLoop(alTail(ps), seenTp, alPut(seenEp, low, true), tps, alCons(p, eps), ctx)
				}
			} else if ((alLen(raw) == 0) || alTruthy(xanHasSlashP(raw)) || alTruthy(xanBuiltinTypeNameP(low))) {
				return alCons(nil, alCat("Invalid type parameter '", raw, "' in ", ctx))
			} else if alHas(seenTp, low) {
				return alCons(nil, alCat("Duplicate type parameter '", low, "' in ", ctx))
			} else {
				return xanSplitDefParamsLoop(alTail(ps), alPut(seenTp, low, true), seenEp, alCons(p, tps), eps, ctx)
			}
		}
	}
}

// Split and validate def/def-/defun/defun-local header parameters into (tparams . eparams).
func xanSplitDefParams(ps any, ctx any) any {
	return xanSplitDefParamsLoop(ps, map[any]any{}, map[any]any{}, nil, nil, ctx)
}

// Return true if a token is the '&rest' variadic parameter keyword.
func xanRestKwP(x any) any {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), "&rest"))
}

// Validate that an alias-expanded &rest parameter type is bare list or parameterized (list T).
func xanRestTypeValidP(ty any) any {
	if symbolp(ty) {
		return alEqual(stringDowncase(alStr(ty)), "list")
	} else if (pairp(ty) &&
		alTruthy(xanProperListP(ty)) &&
		(xanProperListLen(ty) == 2) &&
		symbolp(alHead(ty))) {
		return alEqual(stringDowncase(alStr(alHead(ty))), "list")
	} else {
		return nil
	}
}

// Parse mixed bare symbol and typed (sym T) binder items for bind/mv-let, rejecting duplicates and malformed entries.
func xanParseBindSpecsLoop(specs any, seen any, names any, hasT any, acc any, ctx any) any {
	if (specs == nil) {
		return alCons(true, []any{reverse(names), reverse(acc), hasT})
	} else {
		s := alHead(specs)
		if (symbolp(s) && (!(s == nil)) && (!(alEq(s, true))) && (!alTruthy(xanRestKwP(s)))) {
			if alHas(seen, s) {
				return alCons(nil, alCat("Duplicate binder '", alStr(s), "' in ", ctx))
			} else {
				return xanParseBindSpecsLoop(
					alTail(specs),
					alPut(seen, s, true),
					alCons(s, names),
					hasT,
					alCons([]any{s, nil, nil}, acc),
					ctx,
				)
			}
		} else if (pairp(s) &&
			alTruthy(xanProperListP(s)) &&
			(xanProperListLen(s) == 2) &&
			symbolp(alHead(s)) &&
			(!(alHead(s) == nil)) &&
			(!(alEq(alHead(s), true))) &&
			(!alTruthy(xanRestKwP(alHead(s))))) {
			nm := alHead(s)
			ty := alHead(alTail(s))
			if alHas(seen, nm) {
				return alCons(nil, alCat("Duplicate binder '", alStr(nm), "' in ", ctx))
			} else {
				return xanParseBindSpecsLoop(
					alTail(specs),
					alPut(seen, nm, true),
					alCons(nm, names),
					true,
					alCons([]any{nm, true, ty}, acc),
					ctx,
				)
			}
		} else {
			return alCons(nil, alCat("Malformed binder in ", ctx, ": ", alStr(s)))
		}
	}
}

// Parse a non-empty bind/mv-let binder list into (vec names parsed-specs has-typed).
func xanParseBindSpecs(specs any, ctx any) any {
	if ((!alTruthy(xanProperListP(specs))) || (specs == nil)) {
		return alCons(nil, alCat("Malformed binder list in ", ctx))
	} else {
		return xanParseBindSpecsLoop(specs, map[any]any{}, nil, nil, nil, ctx)
	}
}

// Parse one trailing &rest lambda parameter (bare xs or typed (xs T)), rejecting duplicates and extra items.
func xanParseLambdaRest(tail any, seen any, names any, hasT any, acc any, ctx any) any {
	if ((tail == nil) || (!pairp(tail)) || (!(alTail(tail) == nil))) {
		return alCons(nil, alCat("Malformed &rest parameter in ", ctx, ": expected exactly one trailing parameter"))
	} else {
		p := alHead(tail)
		if (symbolp(p) && (!(p == nil)) && (!(alEq(p, true))) && (!alTruthy(xanRestKwP(p)))) {
			if alHas(seen, p) {
				return alCons(nil, alCat("Duplicate lambda parameter '", alStr(p), "' in ", ctx))
			} else {
				return alCons(true, []any{reverse(alCons(p, names)), reverse(acc), hasT, true, []any{p, nil, nil}})
			}
		} else if (pairp(p) &&
			alTruthy(xanProperListP(p)) &&
			(xanProperListLen(p) == 2) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			(!(alEq(alHead(p), true))) &&
			(!alTruthy(xanRestKwP(alHead(p))))) {
			nm := alHead(p)
			ty := alHead(alTail(p))
			if alHas(seen, nm) {
				return alCons(nil, alCat("Duplicate lambda parameter '", alStr(nm), "' in ", ctx))
			} else {
				return alCons(true, []any{reverse(alCons(nm, names)), reverse(acc), true, true, []any{nm, true, ty}})
			}
		} else {
			return alCons(nil, alCat("Malformed &rest lambda parameter in ", ctx, ": ", alStr(p)))
		}
	}
}

// Parse mixed bare symbol, typed (sym T), and trailing &rest lambda params into (vec pnames pspecs has-typed has-rest rest-spec).
func xanParseLambdaParamsLoop(ps any, seen any, names any, hasT any, acc any, ctx any) any {
	if (ps == nil) {
		return alCons(true, []any{reverse(names), reverse(acc), hasT, nil, nil})
	} else {
		p := alHead(ps)
		if alTruthy(xanRestKwP(p)) {
			return xanParseLambdaRest(alTail(ps), seen, names, hasT, acc, ctx)
		} else if (symbolp(p) && (!(p == nil)) && (!(alEq(p, true)))) {
			if alHas(seen, p) {
				return alCons(nil, alCat("Duplicate lambda parameter '", alStr(p), "' in ", ctx))
			} else {
				return xanParseLambdaParamsLoop(
					alTail(ps),
					alPut(seen, p, true),
					alCons(p, names),
					hasT,
					alCons([]any{p, nil, nil}, acc),
					ctx,
				)
			}
		} else if (pairp(p) &&
			alTruthy(xanProperListP(p)) &&
			(xanProperListLen(p) == 2) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			(!(alEq(alHead(p), true))) &&
			(!alTruthy(xanRestKwP(alHead(p))))) {
			nm := alHead(p)
			ty := alHead(alTail(p))
			if alHas(seen, nm) {
				return alCons(nil, alCat("Duplicate lambda parameter '", alStr(nm), "' in ", ctx))
			} else {
				return xanParseLambdaParamsLoop(
					alTail(ps),
					alPut(seen, nm, true),
					alCons(nm, names),
					true,
					alCons([]any{nm, true, ty}, acc),
					ctx,
				)
			}
		} else {
			return alCons(nil, alCat("Malformed lambda parameter in ", ctx, ": ", alStr(p)))
		}
	}
}

// Parse (lambda params [-> RetType] body...) into (vec pnames pspecs has-typed has-ret ret-ty body has-rest rest-spec).
func xanSplitLambda(expr any, ctx any) any {
	if ((!pairp(expr)) ||
		(!alTruthy(xanProperListP(expr))) ||
		(xanProperListLen(expr) < 3) ||
		(!alTruthy(xanProperListP(alHead(alTail(expr)))))) {
		return alCons(nil, alCat("Malformed lambda in ", ctx))
	} else {
		return xanLetOk(
			(pv(xanParseLambdaParamsLoop(alHead(alTail(expr)), map[any]any{}, nil, nil, nil, ctx)))(),
			func() any {
				rest := alTail(alTail(expr))
				if (pairp(rest) && alTruthy(xanArrowSymP(alHead(rest)))) {
					if ((!pairp(alTail(rest))) || (!pairp(alTail(alTail(rest))))) {
						return alCons(nil, alCat("Malformed lambda return annotation or empty body in ", ctx))
					} else {
						return alCons(true, []any{
							alAt(pv, 0),
							alAt(pv, 1),
							alAt(pv, 2),
							true,
							alHead(alTail(rest)),
							alTail(alTail(rest)),
							alAt(pv, 3),
							alAt(pv, 4),
						})
					}
				} else if (rest == nil) {
					return alCons(nil, alCat("Empty lambda body in ", ctx))
				} else {
					return alCons(true, []any{alAt(pv, 0), alAt(pv, 1), alAt(pv, 2), nil, nil, rest, alAt(pv, 3), alAt(pv, 4)})
				}
			}(),
		)
	}
}

// Non-failing extractor collecting bound symbol names from mixed bare, typed (sym T), and &rest binder lists.
func xanExtractBinderNames(specs any, acc any) any {
	if (!pairp(specs)) {
		return reverse(acc)
	} else if alTruthy(xanRestKwP(alHead(specs))) {
		return xanExtractBinderNames(alTail(specs), acc)
	} else if symbolp(alHead(specs)) {
		return xanExtractBinderNames(alTail(specs), alCons(alHead(specs), acc))
	} else if (pairp(alHead(specs)) && symbolp(alHead(alHead(specs)))) {
		return xanExtractBinderNames(alTail(specs), alCons(alHead(alHead(specs)), acc))
	} else {
		return xanExtractBinderNames(alTail(specs), acc)
	}
}

// Register module-local struct field accessors and updaters while forbidding builtin shadowing.
func xanModAddStructNames(nstr any, fields any, defmap any) any {
	if (fields == nil) {
		return alCons(true, defmap)
	} else {
		f0 := alHead(fields)
		fsym := func() any { if pairp(f0) { return alHead(f0) }; return f0 }()
		if ((!symbolp(fsym)) || (fsym == nil) || alEq(fsym, true) || alTruthy(xanHasSlashP(alStr(fsym)))) {
			return xanErrCat("Module error: invalid struct field in ", nstr)
		} else {
			fnm := stringDowncase(alStr(fsym))
			getNm := alCat(nstr, "-", fnm)
			withNm := alCat(nstr, "-with-", fnm)
			if (alTruthy(xanReservedOpP(alSym(getNm))) || alTruthy(xanReservedOpP(alSym(withNm)))) {
				return xanErrCat("Module error: struct accessor/updater shadows builtin in ", nstr)
			} else {
				d1 := alPut(defmap, getNm, true)
				d2 := alPut(d1, withNm, true)
				return xanModAddStructNames(nstr, alTail(fields), d2)
			}
		}
	}
}

// Register module-local ADT variant field accessors while forbidding builtin shadowing.
func xanModAddDataVarFields(vn any, fspecs any, defmap any) any {
	if (fspecs == nil) {
		return alCons(true, defmap)
	} else {
		f0 := alHead(fspecs)
		fsym := func() any { if pairp(f0) { return alHead(f0) }; return f0 }()
		if ((!symbolp(fsym)) || (fsym == nil) || alEq(fsym, true) || alTruthy(xanHasSlashP(alStr(fsym)))) {
			return xanErrCat("Module error: invalid field in variant ", vn)
		} else {
			accNm := alCat(vn, "-", stringDowncase(alStr(fsym)))
			if alTruthy(xanReservedOpP(alSym(accNm))) {
				return alCons(nil, alCat("Module error: variant accessor '", accNm, "' shadows builtin"))
			} else {
				return xanModAddDataVarFields(vn, alTail(fspecs), alPut(defmap, accNm, true))
			}
		}
	}
}

// Register module-local ADT variant constructors, predicates, and nullary/ctor tags.
func xanModAddDataVars(tname any, vars any, defmap any, adtset any) any {
	if (vars == nil) {
		return alCons(true, alCons(defmap, adtset))
	} else {
		v := alHead(vars)
		vsym := func() any {
			if symbolp(v) {
				return v
			} else if pairp(v) {
				return alHead(v)
			} else {
				return nil
			}
		}()
		if ((!symbolp(vsym)) || (vsym == nil) || alEq(vsym, true) || alTruthy(xanHasSlashP(alStr(vsym)))) {
			return xanErrCat("Module error: invalid variant in ", tname)
		} else {
			vn := stringDowncase(alStr(vsym))
			fspecs := func() any {
				if symbolp(v) {
					return nil
				} else if alTruthy(xanProperListP(alTail(v))) {
					return alTail(v)
				} else {
					return nil
				}
			}()
			if (alTruthy(xanReservedOpP(vsym)) || alTruthy(xanReservedOpP(alSym(alCat(vn, "-p"))))) {
				return alCons(nil, alCat("Module error: variant '", vn, "' shadows builtin/special op"))
			} else {
				d1 := alPut(alPut(defmap, alCat(vn, "-p"), true), vn, true)
				return xanLetOk(
					(fr(xanModAddDataVarFields(vn, fspecs, d1)))(),
					func() any {
						a1 := alPut(adtset, vn, func() any { if (fspecs == nil) { return alSym("nullary") }; return alSym("ctor") }())
						return xanModAddDataVars(tname, alTail(vars), fr, a1)
					}(),
				)
			}
		}
	}
}

// Collect and validate symbol names from an (export ...) declaration, rejecting duplicates.
func xanModCollectExps(syms any, mname any, exps any, seen any) any {
	if (syms == nil) {
		return alCons(true, alCons(exps, seen))
	} else {
		s := alHead(syms)
		if ((!symbolp(s)) || (s == nil) || alEq(s, true) || alTruthy(xanHasSlashP(alStr(s)))) {
			return xanErrCat("Module error: invalid export in module ", mname)
		} else {
			nm := stringDowncase(alStr(s))
			if alHas(seen, nm) {
				return alCons(nil, alCat("Module error: duplicate export '", nm, "' in module ", mname))
			} else {
				return xanModCollectExps(alTail(syms), mname, alCons(nm, exps), alPut(seen, nm, true))
			}
		}
	}
}

// Scan module body -> (cons t (vec exps defmap typmap adtset imps))
func xanModScanBody(body any, mname any, exps any, expseen any, defmap any, typmap any, adtset any, imps any) any {
	if (body == nil) {
		return alCons(true, []any{reverse(exps), defmap, typmap, adtset, reverse(imps)})
	} else {
		f := alHead(body)
		if ((!pairp(f)) || (!alTruthy(xanProperListP(f))) || (!symbolp(alHead(f)))) {
			return xanErrCat("Module error: malformed form inside module ", mname)
		} else {
			hd := alHead(f)
			if alEq(hd, alSym("module")) {
				return alCons(nil, "Module error: nested modules are not allowed")
			} else if alEq(hd, alSym("import")) {
				if ((alTail(f) == nil) ||
					(!symbolp(alHead(alTail(f)))) ||
					(!alTruthy(xanModValidNameP(stringDowncase(alStr(alHead(alTail(f)))))))) {
					return xanErrCat("Module error: invalid import inside module ", mname)
				} else {
					return xanModScanBody(alTail(body), mname, exps, expseen, defmap, typmap, adtset, alCons(f, imps))
				}
			} else if alEq(hd, alSym("export")) {
				return xanLetOk(
					(er(xanModCollectExps(alTail(f), mname, exps, expseen)))(),
					xanModScanBody(alTail(body), mname, alHead(er), alTail(er), defmap, typmap, adtset, imps),
				)
			} else if alTruthy(xanDefHeadP(hd)) {
				hdr := func() any { if pairp(alTail(f)) { return xanParseDefHeader(alHead(alTail(f))) }; return nil }()
				if ((xanProperListLen(f) < 4) ||
					(hdr == nil) ||
					alTruthy(xanHasSlashP(alStr(alHead(hdr)))) ||
					(!(alTruthy(xanProperListP(nth(2, f)))))) {
					return xanErrCat("Module error: invalid def in module ", mname)
				} else if alTruthy(xanReservedOpP(alHead(hdr))) {
					return alCons(nil, alCat("Module error: cannot redefine builtin/special op '", alStr(alHead(hdr)), "' in module ", mname))
				} else {
					return xanLetOk(
						(_tchk(xanSplitDefParams(alTail(hdr), alCat("def ", alStr(alHead(hdr)), " in module ", mname))))(),
						xanModScanBody(
							alTail(body),
							mname,
							exps,
							expseen,
							alPut(defmap, stringDowncase(alStr(alHead(hdr))), true),
							typmap,
							adtset,
							imps,
						),
					)
				}
			} else if alEq(hd, alSym("type")) {
				hdr := func() any { if (xanProperListLen(f) == 3) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if ((hdr == nil) ||
					alTruthy(xanHasSlashP(alStr(alHead(hdr)))) ||
					alTruthy(xanSymBangP(alHead(hdr)))) {
					return xanErrCat("Module error: invalid type alias in module ", mname)
				} else {
					tn := stringDowncase(alStr(alHead(hdr)))
					if (alTruthy(xanReservedOpP(alHead(hdr))) || alTruthy(xanBuiltinTypeNameP(tn))) {
						return alCons(nil, alCat("Module error: type alias '", tn, "' shadows reserved/builtin name in module ", mname))
					} else {
						return xanLetOk(
							(_tchk(xanValidateTparams(alTail(hdr), alCat("type ", tn, " in module ", mname))))(),
							xanModScanBody(
								alTail(body),
								mname,
								exps,
								expseen,
								defmap,
								alPut(typmap, tn, true),
								adtset,
								imps,
							),
						)
					}
				}
			} else if (alEq(hd, alSym("struct")) || alEq(hd, alSym("defstruct"))) {
				hdr := func() any { if pairp(alTail(f)) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if ((hdr == nil) || alTruthy(xanHasSlashP(alStr(alHead(hdr))))) {
					return xanErrCat("Module error: invalid struct in module ", mname)
				} else {
					tn := stringDowncase(alStr(alHead(hdr)))
					if (alTruthy(xanReservedOpP(alHead(hdr))) ||
						alTruthy(xanReservedOpP(alSym(alCat("make-", tn)))) ||
						alTruthy(xanReservedOpP(alSym(alCat(tn, "-p"))))) {
						return alCons(nil, alCat("Module error: struct '", tn, "' shadows builtin/special op in module ", mname))
					} else {
						return xanLetOk(
							(_tchk(xanValidateTparams(alTail(hdr), alCat("struct ", tn, " in module ", mname))))(),
							func() any {
								d0 := alPut(alPut(alPut(defmap, alCat("make-", tn), true), alCat(tn, "-p"), true), tn, true)
								return xanLetOk(
									(sr(xanModAddStructNames(tn, alTail(alTail(f)), d0)))(),
									xanModScanBody(alTail(body), mname, exps, expseen, sr, alPut(typmap, tn, true), adtset, imps),
								)
							}(),
						)
					}
				}
			} else if alEq(hd, alSym("data")) {
				hdr := func() any { if pairp(alTail(f)) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if ((hdr == nil) || alTruthy(xanHasSlashP(alStr(alHead(hdr))))) {
					return xanErrCat("Module error: invalid data in module ", mname)
				} else {
					tn := stringDowncase(alStr(alHead(hdr)))
					if (alTruthy(xanReservedOpP(alHead(hdr))) || alTruthy(xanReservedOpP(alSym(alCat(tn, "-p"))))) {
						return alCons(nil, alCat("Module error: data '", tn, "' shadows builtin/special op in module ", mname))
					} else {
						return xanLetOk(
							(_tchk(xanValidateTparams(alTail(hdr), alCat("data ", tn, " in module ", mname))))(vr(xanModAddDataVars(tn, alTail(alTail(f)), alPut(defmap, alCat(tn, "-p"), true), adtset))),
							xanModScanBody(
								alTail(body),
								mname,
								exps,
								expseen,
								alHead(vr),
								alPut(typmap, tn, true),
								alTail(vr),
								imps,
							),
						)
					}
				}
			} else if (alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")) || alEq(hd, alSym("verify-theorem"))) {
				return xanModScanBody(alTail(body), mname, exps, expseen, defmap, typmap, adtset, imps)
			} else {
				return alCons(nil, alCat("Module error: unsupported form (", alStr(hd), ") inside module ", mname))
			}
		}
	}
}

// Verify that every symbol listed in a module's export set is actually defined in that module.
func xanModVerifyExports(exps any, defmap any, typmap any, mname any) any {
	if (exps == nil) {
		return alCons(true, nil)
	} else {
		nm := alHead(exps)
		if (alHas(defmap, nm) || alHas(typmap, nm)) {
			return xanModVerifyExports(alTail(exps), defmap, typmap, mname)
		} else {
			return alCons(nil, alCat("Module error: exported name '", nm, "' not defined in module ", mname))
		}
	}
}

// Parse :as alias and :only symbol-list options on an (import ...) form.
func xanModParseImportOpts(opts any, alias any, onlys any, hasOnly any) any {
	if (opts == nil) {
		return alCons(true, []any{alias, onlys, hasOnly})
	} else {
		kw := alHead(opts)
		if (symbolp(kw) &&
			alEqual(stringDowncase(alStr(kw)), ":as") &&
			pairp(alTail(opts)) &&
			symbolp(alHead(alTail(opts))) &&
			(!alTruthy(xanHasSlashP(alStr(alHead(alTail(opts))))))) {
			return xanModParseImportOpts(
				alTail(alTail(opts)),
				stringDowncase(alStr(alHead(alTail(opts)))),
				onlys,
				hasOnly,
			)
		} else if (symbolp(kw) &&
			alEqual(stringDowncase(alStr(kw)), ":only") &&
			pairp(alTail(opts)) &&
			alTruthy(xanProperListP(alHead(alTail(opts)))) &&
			alTruthy(xanAllSymbolsP(alHead(alTail(opts))))) {
			return xanModParseImportOpts(alTail(alTail(opts)), alias, alHead(alTail(opts)), true)
		} else {
			return alCons(nil, "Module error: invalid import option")
		}
	}
}

// Convert a list of symbols or strings into a lowercased string membership map.
func xanModListToStrSet[A any](syms []A, m XanStrSet) XanStrSet {
	if (syms == nil) {
		return m
	} else {
		return xanModListToStrSet(alTail(syms), alPut(m, stringDowncase(alStr(alHead(syms))), true))
	}
}

// Verify that every symbol requested in an import's :only list is exported by the target module.
func xanModCheckOnlyExported(onlys XanSymList, expSet XanStrSet, target string) XanResPair {
	if (onlys == nil) {
		return alCons(true, nil)
	} else {
		nm := stringDowncase(alStr(alHead(onlys)))
		if alHas(expSet, nm) {
			return xanModCheckOnlyExported(alTail(onlys), expSet, target)
		} else {
			return alCons(nil, alCat("Module error: '", nm, "' is not exported by module ", target))
		}
	}
}

// Check whether an imported symbol's (module . name) origin is a nullary ADT constructor.
func xanModIsNullaryOrigP(orig any, mods any) any {
	return (pairp(orig) &&
		alHas(mods, alHead(orig)) &&
		alEq(alGet(alAt(alGet(mods, alHead(orig)), 3), alTail(orig)), alSym("nullary")))
}

// Merge a module's unqualified exports into an import environment, tracking ambiguities and nullary ADT origins.
func xanModAddUnqualExps(exps any, target any, onlySet any, hasOnly any, mods any, umap any, amb any, uorig any) any {
	if (exps == nil) {
		return []any{umap, amb, uorig}
	} else {
		nm := alHead(exps)
		if (alTruthy(hasOnly) && (!(alHas(onlySet, nm)))) {
			return xanModAddUnqualExps(alTail(exps), target, onlySet, hasOnly, mods, umap, amb, uorig)
		} else {
			q := xanModQualSym(target, nm)
			if (alHas(umap, nm) && (!(alEq(alGet(umap, nm), q)))) {
				oldO := alMapGetOr(uorig, nm, nil)
				anyNull := alOr(
					alEq(oldO, alSym("amb-null")),
					func() any {
						return alOr(
							xanModIsNullaryOrigP(oldO, mods),
							func() any {
								return xanModIsNullaryOrigP(alCons(target, nm), mods)
							},
						)
					},
				)
				uorig1 := func() any { if alTruthy(anyNull) { return alPut(uorig, nm, alSym("amb-null")) }; return alDel(uorig, nm) }()
				return xanModAddUnqualExps(
					alTail(exps),
					target,
					onlySet,
					hasOnly,
					mods,
					umap,
					alPut(amb, nm, true),
					uorig1,
				)
			} else {
				return xanModAddUnqualExps(
					alTail(exps),
					target,
					onlySet,
					hasOnly,
					mods,
					alPut(umap, nm, q),
					amb,
					alPut(uorig, nm, alCons(target, nm)),
				)
			}
		}
	}
}

// Build import resolution tables: (vec unqual-map ambig-map alias-map imported-set unqual-origin)
func xanModBuildImpenv(imps any, curMod any, mods any, umap any, amb any, amap any, iset any, uorig any) any {
	if (imps == nil) {
		return alCons(true, []any{umap, amb, amap, iset, uorig})
	} else {
		f := alHead(imps)
		target := stringDowncase(alStr(alHead(alTail(f))))
		if ((!(curMod == nil)) && alEqual(target, curMod)) {
			return alCons(nil, alCat("Module error: circular import ", curMod, " -> ", curMod))
		} else if (!(alHas(mods, target))) {
			return alCons(nil, alCat("Module error: unknown imported module '", target, "'"))
		} else {
			return xanLetOk(
				(ov(xanModParseImportOpts(alTail(alTail(f)), nil, nil, nil)))(),
				func() any {
					alias := alAt(ov, 0)
					onlys := alAt(ov, 1)
					hasOnly := alAt(ov, 2)
					minfo := alGet(mods, target)
					exps := alAt(minfo, 0)
					expset := alAt(minfo, 5)
					return xanLetOk(
						(cr(func() any { if alTruthy(hasOnly) { return xanModCheckOnlyExported(onlys, expset, target) }; return alCons(true, nil) }()))(),
						func() any {
							onlySet := func() any { if alTruthy(hasOnly) { return xanModListToStrSet(onlys, map[any]any{}) }; return map[any]any{} }()
							amap1 := func() any { if (!(alias == nil)) { return alPut(amap, alias, target) }; return amap }()
							iset1 := alPut(iset, target, true)
							if (!(alias == nil)) {
								return xanModBuildImpenv(alTail(imps), curMod, mods, umap, amb, amap1, iset1, uorig)
							} else {
								ur := xanModAddUnqualExps(exps, target, onlySet, hasOnly, mods, umap, amb, uorig)
								return xanModBuildImpenv(
									alTail(imps),
									curMod,
									mods,
									alAt(ur, 0),
									alAt(ur, 1),
									amap1,
									iset1,
									alAt(ur, 2),
								)
							}
						}(),
					)
				}(),
			)
		}
	}
}

// DFS cycle detection across modules
func xanModCycleDfs(mname any, mods any, visiting any, visited any) any {
	if alHas(visiting, mname) {
		return xanErrCat("Module error: circular import involving ", mname)
	} else if alHas(visited, mname) {
		return alCons(true, visited)
	} else {
		minfo := alGet(mods, mname)
		imps := alAt(minfo, 4)
		vis1 := alPut(visiting, mname, true)
		return xanModCycleImps(imps, mods, vis1, visited, mname)
	}
}

// Traverse a module's import edges during DFS import-cycle detection.
func xanModCycleImps(imps any, mods any, visiting any, visited any, cur any) any {
	if (imps == nil) {
		return alCons(true, alPut(visited, cur, true))
	} else {
		target := stringDowncase(alStr(alHead(alTail(alHead(imps)))))
		if (!(alHas(mods, target))) {
			return xanErrCat("Module error: unknown module ", target)
		} else {
			return xanLetOk(
				(r(xanModCycleDfs(target, mods, visiting, visited)))(),
				xanModCycleImps(alTail(imps), mods, visiting, r, cur),
			)
		}
	}
}

// Rewrite identifier in module/top-level scope
func xanModRewriteSym(sym any, curMod any, localDefs any, localTyps any, impenv any, mods any, bnd any) any {
	if ((!symbolp(sym)) || (sym == nil) || alEq(sym, true) || alHas(bnd, sym)) {
		return alCons(true, sym)
	} else {
		s := stringDowncase(alStr(sym))
		sl := xanLastSlashLoop(s, 0, -1)
		if (sl >= 0) {
			pfx := alSub(s, 0, sl)
			nm := alSub(s, alWrap((sl + 1)), alLen(s))
			amap := alAt(impenv, 2)
			iset := alAt(impenv, 3)
			target := func() any {
				if alHas(amap, pfx) {
					return alGet(amap, pfx)
				} else if alHas(iset, pfx) {
					return pfx
				} else {
					return nil
				}
			}()
			if (target == nil) {
				return alCons(nil, alCat("Module error: unimported qualified reference '", s, "'"))
			} else {
				minfo := alGet(mods, target)
				expset := alAt(minfo, 5)
				if alHas(expset, nm) {
					return alCons(true, xanModQualSym(target, nm))
				} else {
					return alCons(nil, alCat("Module error: '", nm, "' is not exported by module ", target))
				}
			}
		} else if ((!(curMod == nil)) && (alHas(localDefs, s) || alHas(localTyps, s))) {
			return alCons(true, xanModQualSym(curMod, s))
		} else if ((curMod == nil) && (alHas(localDefs, s) || alHas(localTyps, s))) {
			return alCons(true, sym)
		} else if alHas(alAt(impenv, 1), s) {
			return alCons(nil, alCat("Module error: ambiguous unqualified import '", s, "'"))
		} else if alHas(alAt(impenv, 0), s) {
			return alCons(true, alGet(alAt(impenv, 0), s))
		} else {
			return alCons(true, sym)
		}
	}
}

// Qualify user-defined type references inside a type expression during module flattening.
func xanModRwType(ty any, curMod any, localTyps any, impenv any, mods any, tparams any) any {
	if symbolp(ty) {
		if (alHas(tparams, ty) ||
			alTruthy(xanKnownPrimTypeP(ty)) ||
			alTruthy(func() any {
				s := stringDowncase(alStr(ty))
				return (alEqual(s, "fn") ||
					alEqual(s, "function") ||
					alEqual(s, "values") ||
					alEqual(s, "struct") ||
					alEqual(s, "?") ||
					alEqual(s, "or") ||
					alEqual(s, "nil") ||
					alEqual(s, "tuple") ||
					alEqual(s, "future"))
			}())) {
			return alCons(true, ty)
		} else {
			return xanModRewriteSym(ty, curMod, map[any]any{}, localTyps, impenv, mods, tparams)
		}
	} else if (pairp(ty) && alTruthy(xanProperListP(ty))) {
		if (symbolp(alHead(ty)) &&
			alEqual(stringDowncase(alStr(alHead(ty))), "fn") &&
			((xanProperListLen(ty) == 3) || (xanProperListLen(ty) == 4)) &&
			alTruthy(xanProperListP(alHead(alTail(ty))))) {
			return xanLetOk(
				(pr(xanModRwTypeList(alHead(alTail(ty)), curMod, localTyps, impenv, mods, tparams, nil)))(rr(xanModRwType(nth(2, ty), curMod, localTyps, impenv, mods, tparams))),
				func() any { if (xanProperListLen(ty) == 4) { return alCons(true, []any{alHead(ty), pr, rr, nth(3, ty)}) }; return alCons(true, []any{alHead(ty), pr, rr}) }(),
			)
		} else {
			return xanModRwTypeList(ty, curMod, localTyps, impenv, mods, tparams, nil)
		}
	} else {
		return alCons(true, ty)
	}
}

// Qualify a list of type argument expressions during module flattening.
func xanModRwTypeList(xs any, curMod any, localTyps any, impenv any, mods any, tparams any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanModRwType(alHead(xs), curMod, localTyps, impenv, mods, tparams)))(),
			xanModRwTypeList(alTail(xs), curMod, localTyps, impenv, mods, tparams, alCons(r, acc)),
		)
	}
}

// Rewrite symbol references across a list of expressions in module scope.
func xanModRwExprList(xs any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanModRwExpr(alHead(xs), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(),
			xanModRwExprList(alTail(xs), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, alCons(r, acc)),
		)
	}
}

// Parse a let/let*/par-let binding LHS as either a bare symbol or a typed `(sym type)` pair, rejecting `&rest`.
func xanLetLhsParts(lhs any) any {
	if (symbolp(lhs) && (!(lhs == nil)) && (!(alEq(lhs, true))) && (!alTruthy(xanRestKwP(lhs)))) {
		return alCons(lhs, nil)
	} else if (pairp(lhs) &&
		(xanProperListLen(lhs) == 2) &&
		(!(alHead(alTail(lhs)) == nil)) &&
		symbolp(alHead(lhs)) &&
		(!(alHead(lhs) == nil)) &&
		(!(alEq(alHead(lhs), true))) &&
		(!alTruthy(xanRestKwP(alHead(lhs))))) {
		return alCons(alHead(lhs), alHead(alTail(lhs)))
	} else {
		return nil
	}
}

// Rewrite let/let*/par-let binding RHSes and optional type annotations, extending the local binder mask.
func xanModRwLetBinds(binds any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, evalBnd any, bodyBnd any, seqP any, acc any) any {
	if (binds == nil) {
		return alCons(true, alCons(reverse(acc), bodyBnd))
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xanProperListLen(b) == 2)) { return xanLetLhsParts(alHead(b)) }; return nil }()
		if (lp == nil) {
			return alCons(nil, "Module error: malformed let binding")
		} else {
			return xanLetOk(
				(nlhs(
					func() any {
						if (alTail(lp) == nil) {
							return alCons(true, alHead(lp))
						} else {
							return xanLetOk(
								(nty(xanModRwType(alTail(lp), curMod, ltyps, impenv, mods, tparams)))(),
								alCons(true, []any{alHead(lp), nty}),
							)
						}
					}(),
				))(vr(xanModRwExpr(alHead(alTail(b)), curMod, ldefs, ltyps, impenv, mods, tparams, evalBnd))),
				func() any {
					nbnd := alPut(bodyBnd, alHead(lp), true)
					neval := func() any { if alTruthy(seqP) { return nbnd }; return evalBnd }()
					return xanModRwLetBinds(
						alTail(binds),
						curMod,
						ldefs,
						ltyps,
						impenv,
						mods,
						tparams,
						neval,
						nbnd,
						seqP,
						alCons([]any{nlhs, vr}, acc),
					)
				}(),
			)
		}
	}
}

// Rewrite mixed bare/typed binder lists (for bind/mv-let and lambda) in module scope.
func xanModRwTypedSpecs(pspecs any, curMod any, ltyps any, impenv any, mods any, tparams any, acc any) any {
	if (pspecs == nil) {
		return alCons(true, reverse(acc))
	} else {
		sp := alHead(pspecs)
		if alTruthy(alAt(sp, 1)) {
			return xanLetOk(
				(tr(xanModRwType(alAt(sp, 2), curMod, ltyps, impenv, mods, tparams)))(),
				xanModRwTypedSpecs(
					alTail(pspecs),
					curMod,
					ltyps,
					impenv,
					mods,
					tparams,
					alCons([]any{alAt(sp, 0), tr}, acc),
				),
			)
		} else {
			return xanModRwTypedSpecs(
				alTail(pspecs),
				curMod,
				ltyps,
				impenv,
				mods,
				tparams,
				alCons(alAt(sp, 0), acc),
			)
		}
	}
}

// Rewrite match patterns in module scope, distinguishing nullary ADT constructors from pattern variables (patterns are
// pre-normalized by `xan-mnorm-eval`, so an `else` left here is an ordinary binder).
func xanModRwPat(pat any, curMod any, ldefs any, ltyps any, impenv any, mods any, bnd any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return alCons(true, alCons(pat, bnd))
	} else if symbolp(pat) {
		if alEq(pat, alSym("_")) {
			return alCons(true, alCons(pat, bnd))
		} else {
			s := stringDowncase(alStr(pat))
			isLocNull := alAnd(
				(!(curMod == nil)),
				func() any {
					return alAnd(
						alHas(ldefs, s),
						func() any {
							return func() any {
								minfo := alGet(mods, curMod)
								return alEq(alGet(alAt(minfo, 3), s), alSym("nullary"))
							}()
						},
					)
				},
			)
			impOrig := alMapGetOr(alAt(impenv, 4), s, nil)
			if ((!alTruthy(isLocNull)) &&
				(!((!(curMod == nil)) && alHas(ldefs, s))) &&
				alEq(impOrig, alSym("amb-null"))) {
				return alCons(nil, alCat("Module error: ambiguous imported nullary ADT constructor '", s, "' in match pattern"))
			} else if (alTruthy(isLocNull) ||
				alTruthy(xanModIsNullaryOrigP(impOrig, mods)) ||
				alTruthy(xanHasSlashP(s))) {
				return xanLetOk(
					(rr(xanModRewriteSym(pat, curMod, ldefs, ltyps, impenv, mods, map[any]any{})))(),
					alCons(true, alCons(rr, bnd)),
				)
			} else {
				return alCons(true, alCons(pat, alPut(bnd, pat, true)))
			}
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alCons(true, alCons(pat, bnd))
		} else if (alEq(hd, alSym("cons")) || alEq(hd, alSym("or"))) {
			return xanLetOk(
				(ar(xanModRwPatList(alTail(pat), curMod, ldefs, ltyps, impenv, mods, bnd, nil)))(),
				alCons(true, alCons(alCons(hd, alHead(ar)), alTail(ar))),
			)
		} else {
			return xanLetOk(
				(hr(xanModRewriteSym(hd, curMod, ldefs, ltyps, impenv, mods, map[any]any{})))(ar(xanModRwPatList(alTail(pat), curMod, ldefs, ltyps, impenv, mods, bnd, nil))),
				alCons(true, alCons(alCons(hr, alHead(ar)), alTail(ar))),
			)
		}
	} else {
		return alCons(true, alCons(pat, bnd))
	}
}

// Locate the final '__' separator index in a flattened symbol name so names containing '__' split cleanly.
func xanFindLastDunderLoop(s any, i any, n any, last any) any {
	if (alWrap((i + 1)) >= n) {
		return last
	} else if ((alAt(s, i) == 95) && (alAt(s, alWrap((i + 1))) == 95)) {
		return xanFindLastDunderLoop(s, alWrap((i + 2)), n, i)
	} else {
		return xanFindLastDunderLoop(s, alWrap((i + 1)), n, last)
	}
}

// Check whether a flattened mod__variant string names a nullary ADT constructor.
func xanModIsNullaryQualP(qstr any, mods any) any {
	du := xanFindLastDunderLoop(qstr, 0, alLen(qstr), -1)
	if (du < 0) {
		return nil
	} else {
		mn := alSub(qstr, 0, du)
		vn := alSub(qstr, alWrap((du + 2)), alLen(qstr))
		if alHas(mods, mn) {
			return alEq(alGet(alAt(alGet(mods, mn), 3), vn), alSym("nullary"))
		} else {
			return nil
		}
	}
}

// Rewrite a list of nested match sub-patterns while threading newly bound pattern variables.
func xanModRwPatList(ps any, curMod any, ldefs any, ltyps any, impenv any, mods any, bnd any, acc any) any {
	if (ps == nil) {
		return alCons(true, alCons(reverse(acc), bnd))
	} else {
		return xanLetOk(
			(r(xanModRwPat(alHead(ps), curMod, ldefs, ltyps, impenv, mods, bnd)))(),
			xanModRwPatList(
				alTail(ps),
				curMod,
				ldefs,
				ltyps,
				impenv,
				mods,
				alTail(r),
				alCons(alHead(r), acc),
			),
		)
	}
}

// Rewrite match clause patterns, :when guards, and bodies in module scope.
func xanModRwMatchClauses(cls any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, "Module error: malformed match clause")
		} else {
			return xanLetOk(
				(pr(xanModRwPat(alAt(sr, 1), curMod, ldefs, ltyps, impenv, mods, bnd)))(
					g1(func() any { if alTruthy(alAt(sr, 2)) { return xanModRwExpr(alAt(sr, 3), curMod, ldefs, ltyps, impenv, mods, tparams, alTail(pr)) }; return alCons(true, nil) }()),
					b1(xanModRwExprList(alAt(sr, 4), curMod, ldefs, ltyps, impenv, mods, tparams, alTail(pr), nil)),
				),
				func() any {
					cl1 := func() any { if alTruthy(alAt(sr, 2)) { return alCons(alHead(pr), alCons(alSym(":when"), alCons(g1, b1))) }; return alCons(alHead(pr), b1) }()
					return xanModRwMatchClauses(
						alTail(cls),
						curMod,
						ldefs,
						ltyps,
						impenv,
						mods,
						tparams,
						bnd,
						alCons(cl1, acc),
					)
				}(),
			)
		}
	}
}

// Rewrite all test and body expressions in cond clauses within module scope.
func xanModRwCondClauses(cls any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xanProperListP(cl)))) {
			return alCons(nil, "Module error: malformed cond clause")
		} else {
			return xanLetOk(
				(e1(xanModRwExprList(cl, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil)))(),
				xanModRwCondClauses(
					alTail(cls),
					curMod,
					ldefs,
					ltyps,
					impenv,
					mods,
					tparams,
					bnd,
					alCons(e1, acc),
				),
			)
		}
	}
}

// Rewrite case branch bodies while keeping literal dispatch keys untouched.
func xanModRwCaseClauses(cls any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xanProperListP(cl)) && pairp(alTail(cl)))) {
			return alCons(nil, "Module error: malformed case clause")
		} else {
			return xanLetOk(
				(e1(xanModRwExprList(alTail(cl), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil)))(),
				xanModRwCaseClauses(
					alTail(cls),
					curMod,
					ldefs,
					ltyps,
					impenv,
					mods,
					tparams,
					bnd,
					alCons(alCons(alHead(cl), e1), acc),
				),
			)
		}
	}
}

// Rewrite an expression in module or top-level scope, resolving qualified/imported names and rejecting builtin shadowing.
func xanModRwExpr(expr any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any) any {
	if symbolp(expr) {
		return xanModRewriteSym(
			expr,
			curMod,
			ldefs,
			func() any { if (curMod == nil) { return map[any]any{} }; return ltyps }(),
			impenv,
			mods,
			bnd,
		)
	} else if (!pairp(expr)) {
		return alCons(true, expr)
	} else if (!alTruthy(xanProperListP(expr))) {
		return alCons(true, expr)
	} else {
		hd := alHead(expr)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alCons(true, expr)
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			if ((xanProperListLen(expr) < 3) || (!alTruthy(xanProperListP(alHead(alTail(expr)))))) {
				return xanErrCat("Module error: malformed ", alStr(hd))
			} else {
				return xanLetOk(
					(br(
						xanModRwLetBinds(
							alHead(alTail(expr)),
							curMod,
							ldefs,
							ltyps,
							impenv,
							mods,
							tparams,
							bnd,
							bnd,
							alEq(hd, alSym("let*")),
							nil,
						),
					))(
						bd(
							xanModRwExprList(
								alTail(alTail(expr)),
								curMod,
								ldefs,
								ltyps,
								impenv,
								mods,
								tparams,
								alTail(br),
								nil,
							),
						),
					),
					alCons(true, alCons(hd, alCons(alHead(br), bd))),
				)
			}
		} else if ((alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) && (!(alHas(bnd, hd)))) {
			if (xanProperListLen(expr) < 4) {
				return xanErrCat("Module error: malformed ", alStr(hd))
			} else {
				return xanLetOk(
					(bv(xanParseBindSpecs(alHead(alTail(expr)), alCat("module ", alStr(hd)))))(
						bs1(xanModRwTypedSpecs(alAt(bv, 1), curMod, ltyps, impenv, mods, tparams, nil)),
						p1(xanModRwExpr(nth(2, expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)),
						bd(
							xanModRwExprList(
								alTail(alTail(alTail(expr))),
								curMod,
								ldefs,
								ltyps,
								impenv,
								mods,
								tparams,
								xanModBindSyms(alAt(bv, 0), bnd),
								nil,
							),
						),
					),
					alCons(true, alCons(hd, alCons(bs1, alCons(p1, bd)))),
				)
			}
		} else if (alEq(hd, alSym("lambda")) && (!(alHas(bnd, hd)))) {
			return xanLetOk(
				(lv(xanSplitLambda(expr, "module lambda")))(
					ps1(xanModRwTypedSpecs(alAt(lv, 1), curMod, ltyps, impenv, mods, tparams, nil)),
					rps(
						func() any {
							if alTruthy(alAt(lv, 6)) {
								rsp := alAt(lv, 7)
								if alTruthy(alAt(rsp, 1)) {
									return xanLetOk(
										(rtr(xanModRwType(alAt(rsp, 2), curMod, ltyps, impenv, mods, tparams)))(),
										alCons(true, append(ps1, []any{alSym("&rest"), []any{alAt(rsp, 0), rtr}})),
									)
								} else {
									return alCons(true, append(ps1, []any{alSym("&rest"), alAt(rsp, 0)}))
								}
							} else {
								return alCons(true, ps1)
							}
						}(),
					),
					rr(func() any { if alTruthy(alAt(lv, 3)) { return xanModRwType(alAt(lv, 4), curMod, ltyps, impenv, mods, tparams) }; return alCons(true, nil) }()),
					bd(
						xanModRwExprList(
							alAt(lv, 5),
							curMod,
							ldefs,
							ltyps,
							impenv,
							mods,
							tparams,
							xanModBindSyms(alAt(lv, 0), bnd),
							nil,
						),
					),
				),
				func() any {
					tail := func() any { if alTruthy(alAt(lv, 3)) { return alCons(alSym("->"), alCons(rr, bd)) }; return bd }()
					return alCons(true, alCons(alSym("lambda"), alCons(rps, tail)))
				}(),
			)
		} else if alEq(hd, alSym("cond")) {
			return xanLetOk(
				(c1(xanModRwCondClauses(alTail(expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil)))(),
				alCons(true, alCons(alSym("cond"), c1)),
			)
		} else if alEq(hd, alSym("case")) {
			if (xanProperListLen(expr) < 2) {
				return alCons(nil, "Module error: malformed case")
			} else {
				return xanLetOk(
					(s1(xanModRwExpr(alHead(alTail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xanModRwCaseClauses(alTail(alTail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil))),
					alCons(true, alCons(alSym("case"), alCons(s1, c1))),
				)
			}
		} else if alEq(hd, alSym("match")) {
			if (xanProperListLen(expr) < 2) {
				return alCons(nil, "Module error: malformed match")
			} else {
				return xanLetOk(
					(s1(xanModRwExpr(alHead(alTail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(
						c1(
							xanModRwMatchClauses(
								alTail(alTail(expr)),
								curMod,
								ldefs,
								ltyps,
								impenv,
								mods,
								tparams,
								bnd,
								nil,
							),
						),
					),
					alCons(true, alCons(alSym("match"), alCons(s1, c1))),
				)
			}
		} else {
			hs := stringDowncase(alStr(hd))
			shadowRes := alAnd(
				xanReservedOpP(hd),
				func() any {
					return (((!(curMod == nil)) && alHas(ldefs, hs)) || alHas(alAt(impenv, 0), hs))
				},
			)
			if alTruthy(shadowRes) {
				return alCons(nil, alCat("Module error: cannot shadow builtin/special op '", hs, "'"))
			} else {
				return xanLetOk(
					(h1(
						func() any {
							if alTruthy(xanReservedOpP(hd)) {
								return alCons(true, hd)
							} else {
								return xanModRewriteSym(
									hd,
									curMod,
									ldefs,
									func() any { if (curMod == nil) { return map[any]any{} }; return ltyps }(),
									impenv,
									mods,
									bnd,
								)
							}
						}(),
					))(a1(xanModRwExprList(alTail(expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil))),
					alCons(true, alCons(h1, a1)),
				)
			}
		}
	}
}

// Insert a list of bound local variable symbols into a lexical binder set.
func xanModBindSyms(syms any, bnd any) any {
	if (syms == nil) {
		return bnd
	} else {
		return xanModBindSyms(alTail(syms), alPut(bnd, alHead(syms), true))
	}
}

// Rewrite function parameter types and inline refinement predicates in module scope, preserving trailing &rest syntax.
func xanModRwParams(ps any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (ps == nil) {
		return alCons(true, alCons(reverse(acc), bnd))
	} else if (!pairp(ps)) {
		return alCons(nil, "Module error: malformed parameter list")
	} else {
		p := alHead(ps)
		if alTruthy(xanRestKwP(p)) {
			if ((alTail(ps) == nil) || (!pairp(alTail(ps))) || (!(alTail(alTail(ps)) == nil))) {
				return alCons(nil, "Module error: malformed &rest parameter")
			} else {
				rp := alHead(alTail(ps))
				if (symbolp(rp) && (!(rp == nil)) && (!(alEq(rp, true))) && (!alTruthy(xanRestKwP(rp)))) {
					return alCons(true, alCons(reverse(alCons(rp, alCons(p, acc))), alPut(bnd, rp, true)))
				} else if (pairp(rp) &&
					(xanProperListLen(rp) == 2) &&
					symbolp(alHead(rp)) &&
					(!(alHead(rp) == nil)) &&
					(!(alEq(alHead(rp), true))) &&
					(!alTruthy(xanRestKwP(alHead(rp))))) {
					return xanLetOk(
						(tr(xanModRwType(alHead(alTail(rp)), curMod, ltyps, impenv, mods, tparams)))(),
						alCons(true, alCons(reverse(alCons([]any{alHead(rp), tr}, alCons(p, acc))), alPut(bnd, alHead(rp), true))),
					)
				} else if (pairp(rp) &&
					(xanProperListLen(rp) == 3) &&
					symbolp(alHead(rp)) &&
					(!(alHead(rp) == nil)) &&
					(!(alEq(alHead(rp), true))) &&
					(!alTruthy(xanRestKwP(alHead(rp))))) {
					return xanLetOk(
						(tr(xanModRwType(alHead(alTail(rp)), curMod, ltyps, impenv, mods, tparams)))(),
						func() any {
							nbnd := alPut(bnd, alHead(rp), true)
							return xanLetOk(
								(pr(xanModRwExpr(nth(2, rp), curMod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(),
								alCons(true, alCons(reverse(alCons([]any{alHead(rp), tr, pr}, alCons(p, acc))), nbnd)),
							)
						}(),
					)
				} else {
					return alCons(nil, "Module error: malformed &rest parameter")
				}
			}
		} else if symbolp(p) {
			return xanModRwParams(
				alTail(ps),
				curMod,
				ldefs,
				ltyps,
				impenv,
				mods,
				tparams,
				alPut(bnd, p, true),
				alCons(p, acc),
			)
		} else if (pairp(p) && (xanProperListLen(p) == 2) && symbolp(alHead(p))) {
			return xanLetOk(
				(tr(xanModRwType(alHead(alTail(p)), curMod, ltyps, impenv, mods, tparams)))(),
				xanModRwParams(
					alTail(ps),
					curMod,
					ldefs,
					ltyps,
					impenv,
					mods,
					tparams,
					alPut(bnd, alHead(p), true),
					alCons([]any{alHead(p), tr}, acc),
				),
			)
		} else if (pairp(p) && (xanProperListLen(p) == 3) && symbolp(alHead(p))) {
			return xanLetOk(
				(tr(xanModRwType(alHead(alTail(p)), curMod, ltyps, impenv, mods, tparams)))(),
				func() any {
					nbnd := alPut(bnd, alHead(p), true)
					return xanLetOk(
						(pr(xanModRwExpr(nth(2, p), curMod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(),
						xanModRwParams(
							alTail(ps),
							curMod,
							ldefs,
							ltyps,
							impenv,
							mods,
							tparams,
							nbnd,
							alCons([]any{alHead(p), tr, pr}, acc),
						),
					)
				}(),
			)
		} else {
			return alCons(nil, "Module error: malformed parameter")
		}
	}
}

// Rewrite field type expressions in a struct declaration during module flattening.
func xanModRwStructFields(fs any, curMod any, ltyps any, impenv any, mods any, tparams any, acc any) any {
	if (fs == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(fs)
		if (pairp(f) && (xanProperListLen(f) == 2) && symbolp(alHead(f))) {
			return xanLetOk(
				(tr(xanModRwType(alHead(alTail(f)), curMod, ltyps, impenv, mods, tparams)))(),
				xanModRwStructFields(
					alTail(fs),
					curMod,
					ltyps,
					impenv,
					mods,
					tparams,
					alCons([]any{alHead(f), tr}, acc),
				),
			)
		} else {
			return xanModRwStructFields(alTail(fs), curMod, ltyps, impenv, mods, tparams, alCons(f, acc))
		}
	}
}

// Qualify ADT variant names and rewrite variant field types during module flattening.
func xanModRwDataVars(vs any, curMod any, ltyps any, impenv any, mods any, tparams any, acc any) any {
	if (vs == nil) {
		return alCons(true, reverse(acc))
	} else {
		v := alHead(vs)
		if symbolp(v) {
			nv := func() any { if (curMod == nil) { return v }; return xanModQualSym(curMod, stringDowncase(alStr(v))) }()
			return xanModRwDataVars(alTail(vs), curMod, ltyps, impenv, mods, tparams, alCons(nv, acc))
		} else if (pairp(v) && alTruthy(xanProperListP(v)) && symbolp(alHead(v))) {
			nv := func() any { if (curMod == nil) { return alHead(v) }; return xanModQualSym(curMod, stringDowncase(alStr(alHead(v)))) }()
			return xanLetOk(
				(fr(xanModRwStructFields(alTail(v), curMod, ltyps, impenv, mods, tparams, nil)))(),
				xanModRwDataVars(alTail(vs), curMod, ltyps, impenv, mods, tparams, alCons(alCons(nv, fr), acc)),
			)
		} else {
			return alCons(nil, "Module error: malformed data variant")
		}
	}
}

// Check whether a symbol is a type name or type constructor to disambiguate return refinements from parameterized types.
func xanModIsTypeHeadP(sym any, curMod any, ltyps any, impenv any, mods any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := stringDowncase(alStr(sym))
		return alOr(
			xanKnownPrimTypeP(sym),
			func() any {
				return alOr(
					alEqual(s, "fn"),
					func() any {
						return alOr(
							alEqual(s, "function"),
							func() any {
								return alOr(
									alEqual(s, "values"),
									func() any {
										return alOr(
											alEqual(s, "struct"),
											func() any {
												return alOr(
													alEqual(s, "?"),
													func() any {
														return alOr(
															alEqual(s, "tuple"),
															func() any {
																return alOr(
																	alEqual(s, "future"),
																	func() any {
																		return alOr(
																			alHas(ltyps, s),
																			func() any {
																				return alOr(
																					alAnd(
																						alHas(alAt(impenv, 4), s),
																						func() any {
																							return func() any {
																								orig := alGet(alAt(impenv, 4), s)
																								return (pairp(orig) && alHas(alAt(alGet(mods, alHead(orig)), 2), alTail(orig)))
																							}()
																						},
																					),
																					func() any {
																						return func() any {
																							sl := xanLastSlashLoop(s, 0, -1)
																							if (sl >= 0) {
																								pfx := alSub(s, 0, sl)
																								nm := alSub(s, alWrap((sl + 1)), alLen(s))
																								amap := alAt(impenv, 2)
																								iset := alAt(impenv, 3)
																								tgt := func() any {
																									if alHas(amap, pfx) {
																										return alGet(amap, pfx)
																									} else if alHas(iset, pfx) {
																										return pfx
																									} else {
																										return nil
																									}
																								}()
																								return ((!(tgt == nil)) && alHas(alAt(alGet(mods, tgt), 2), nm))
																							} else {
																								return nil
																							}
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
}

// Check whether a flattened mod__type string names a declared module type.
func xanModIsTypeQualP(qstr any, mods any) any {
	du := xanFindLastDunderLoop(qstr, 0, alLen(qstr), -1)
	if (du < 0) {
		return nil
	} else {
		mn := alSub(qstr, 0, du)
		tn := alSub(qstr, alWrap((du + 2)), alLen(qstr))
		return (alHas(mods, mn) && alHas(alAt(alGet(mods, mn), 2), tn))
	}
}

// Explicit-stack walk checking whether an expression contains an unquoted value reference to 'result',
// skipping declared type heads like (Result i64 str) so ADT/type names named Result are not confused with 'result'.
func xanRetMentionsResultLoop(stk any, curMod any, ltyps any, impenv any, mods any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alEqual(stringDowncase(alStr(e)), "result") {
				return true
			} else {
				return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods)
			}
		} else if pairp(e) {
			hd := alHead(e)
			if (symbolp(hd) &&
				(alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float")))) {
				return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods)
			} else if (symbolp(hd) && alTruthy(xanModIsTypeHeadP(hd, curMod, ltyps, impenv, mods))) {
				return xanRetMentionsResultLoop(alCons(alTail(e), rem), curMod, ltyps, impenv, mods)
			} else {
				return xanRetMentionsResultLoop(alCons(hd, alCons(alTail(e), rem)), curMod, ltyps, impenv, mods)
			}
		} else {
			return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods)
		}
	}
}

// Detect whether a return-annotation subform mentions 'result' as a value, distinguishing refinements from type args.
func xanRetMentionsResultP(expr any, curMod any, ltyps any, impenv any, mods any) any {
	return xanRetMentionsResultLoop([]any{expr}, curMod, ltyps, impenv, mods)
}

// Check whether every member of an (or ...) subform looks like a type expression rather than a boolean predicate in module scope.
func xanModOrMembersTypeP(xs any, curMod any, ltyps any, impenv any, mods any, tparams any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		m := alHead(xs)
		return alAnd(
			func() any {
				if (m == nil) {
					return true
				} else if symbolp(m) {
					return alOr(alHas(tparams, m), func() any { return xanModIsTypeHeadP(m, curMod, ltyps, impenv, mods) })
				} else if (pairp(m) && alTruthy(xanProperListP(m)) && symbolp(alHead(m))) {
					if alEqual(stringDowncase(alStr(alHead(m))), "or") {
						return xanModOrTypeP(m, curMod, ltyps, impenv, mods, tparams)
					} else {
						return xanModIsTypeHeadP(alHead(m), curMod, ltyps, impenv, mods)
					}
				} else {
					return nil
				}
			}(),
			func() any {
				return xanModOrMembersTypeP(alTail(xs), curMod, ltyps, impenv, mods, tparams)
			},
		)
	} else {
		return nil
	}
}

// Return true if expr is a type-shaped (or T1 T2 ...) union rather than a boolean predicate expression.
func xanModOrTypeP(expr any, curMod any, ltyps any, impenv any, mods any, tparams any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				xanProperListP(expr),
				func() any {
					return alAnd(
						(xanProperListLen(expr) >= 3),
						func() any {
							return alAnd(
								symbolp(alHead(expr)),
								func() any {
									return alAnd(
										alEqual(stringDowncase(alStr(alHead(expr))), "or"),
										func() any {
											return xanModOrMembersTypeP(alTail(expr), curMod, ltyps, impenv, mods, tparams)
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

// Rewrite a return type or inline refined return spec (with 'result bound) during module flattening.
func xanModRwRetSpec(spec any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any) any {
	if (pairp(spec) &&
		(xanProperListLen(spec) == 2) &&
		pairp(alHead(alTail(spec))) &&
		(!(symbolp(alHead(spec)) &&
			alTruthy(func() any {
				s0 := stringDowncase(alStr(alHead(spec)))
				return (alEqual(s0, "?") ||
					alEqual(s0, "or") ||
					alEqual(s0, "tuple") ||
					alEqual(s0, "values") ||
					alEqual(s0, "fn") ||
					alEqual(s0, "struct"))
			}()))) &&
		(!(symbolp(alHead(spec)) &&
			alTruthy(func() any {
				s0 := stringDowncase(alStr(alHead(spec)))
				return alOr(
					alEqual(s0, "list"),
					func() any {
						return alOr(
							alEqual(s0, "vec"),
							func() any {
								return alOr(
									alEqual(s0, "pvec"),
									func() any {
										return alOr(
											alEqual(s0, "!vec"),
											func() any {
												return alOr(
													alEqual(s0, "future"),
													func() any {
														return alOr(
															alEqual(s0, "pid"),
															func() any {
																return alAnd(
																	(!alTruthy(xanKnownPrimTypeP(alHead(spec)))),
																	func() any {
																		return xanModIsTypeHeadP(alHead(spec), curMod, ltyps, impenv, mods)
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
			}()) &&
			alTruthy(xanModOrTypeP(alHead(alTail(spec)), curMod, ltyps, impenv, mods, tparams)) &&
			(!(alTruthy(xanRetMentionsResultP(alHead(alTail(spec)), curMod, ltyps, impenv, mods)))))) &&
		(alTruthy(xanRetMentionsResultP(alHead(alTail(spec)), curMod, ltyps, impenv, mods)) ||
			(!(alTruthy(xanModIsTypeHeadP(alHead(alHead(alTail(spec))), curMod, ltyps, impenv, mods)))))) {
		return xanLetOk(
			(tr(xanModRwType(alHead(spec), curMod, ltyps, impenv, mods, tparams)))(
				er(
					xanModRwExpr(
						alHead(alTail(spec)),
						curMod,
						ldefs,
						ltyps,
						impenv,
						mods,
						tparams,
						alPut(bnd, alSym("result"), true),
					),
				),
			),
			alCons(true, []any{tr, er}),
		)
	} else {
		return xanModRwType(spec, curMod, ltyps, impenv, mods, tparams)
	}
}

// Rewrite leading requires/ensures/decreases contract clauses and body expressions in module scope.
func xanModRwClausesAndBody(rest any, curMod any, ldefs any, ltyps any, impenv any, mods any, tparams any, bnd any, acc any) any {
	if (rest == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(rest)
		if (pairp(f) &&
			alTruthy(xanProperListP(f)) &&
			symbolp(alHead(f)) &&
			(alEq(alHead(f), alSym("requires")) ||
				alEq(alHead(f), alSym("ensures")) ||
				alEq(alHead(f), alSym("decreases")))) {
			ebnd := func() any { if alEq(alHead(f), alSym("ensures")) { return alPut(bnd, alSym("result"), true) }; return bnd }()
			return xanLetOk(
				(er(xanModRwExprList(alTail(f), curMod, ldefs, ltyps, impenv, mods, tparams, ebnd, nil)))(),
				xanModRwClausesAndBody(
					alTail(rest),
					curMod,
					ldefs,
					ltyps,
					impenv,
					mods,
					tparams,
					bnd,
					alCons(alCons(alHead(f), er), acc),
				),
			)
		} else {
			return xanLetOk(
				(br(xanModRwExprList(rest, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, nil)))(),
				alCons(true, xanRevAppend(acc, br)),
			)
		}
	}
}

// Flatten one top-level or module-body declaration (def, struct, data, law) into qualified top-level form.
func xanModRwForm(f any, curMod any, ldefs any, ltyps any, impenv any, mods any) any {
	if ((!pairp(f)) || (!alTruthy(xanProperListP(f))) || (!symbolp(alHead(f)))) {
		return alCons(true, []any{f})
	} else {
		hd := alHead(f)
		if (alEq(hd, alSym("import")) || alEq(hd, alSym("export"))) {
			return alCons(true, nil)
		} else if alTruthy(xanDefHeadP(hd)) {
			hdr := func() any { if pairp(alTail(f)) { return xanParseDefHeader(alHead(alTail(f))) }; return nil }()
			if ((xanProperListLen(f) < 4) || (hdr == nil) || (!(alTruthy(xanProperListP(nth(2, f)))))) {
				return alCons(nil, "Module error: malformed def/defun form")
			} else {
				nm := alHead(hdr)
				rawPs := alTail(hdr)
				nnm := func() any { if (curMod == nil) { return nm }; return xanModQualSym(curMod, stringDowncase(alStr(nm))) }()
				nhdr := func() any { if (rawPs == nil) { return nnm }; return alCons(nnm, rawPs) }()
				ps := nth(2, f)
				return xanLetOk(
					(sp(xanSplitDefParams(rawPs, alCat("def ", alStr(nm)))))(),
					func() any {
						tpSet := xanModBindSyms(alHead(sp), map[any]any{})
						return xanLetOk(
							(pr(xanModRwParams(ps, curMod, ldefs, ltyps, impenv, mods, tpSet, map[any]any{}, nil)))(),
							func() any {
								ps1 := alHead(pr)
								bnd := alTail(pr)
								rest0 := alTail(alTail(alTail(f)))
								hasRet := alAnd(
									pairp(rest0),
									func() any {
										return alAnd(xanArrowSymP(alHead(rest0)), func() any { return pairp(alTail(rest0)) })
									},
								)
								return xanLetOk(
									(rr(func() any { if alTruthy(hasRet) { return xanModRwRetSpec(alHead(alTail(rest0)), curMod, ldefs, ltyps, impenv, mods, tpSet, bnd) }; return alCons(true, nil) }()))(),
									func() any {
										rest1 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest0)) }; return rest0 }()
										hasCap := alAnd(
											pairp(rest1),
											func() any {
												return alAnd(xanCapFormP(alHead(rest1)), func() any { return pairp(alTail(rest1)) })
											},
										)
										capTok := func() any { if alTruthy(hasCap) { return alHead(rest1) }; return nil }()
										rest2 := func() any { if alTruthy(hasCap) { return alTail(rest1) }; return rest1 }()
										return xanLetOk(
											(br(xanModRwClausesAndBody(rest2, curMod, ldefs, ltyps, impenv, mods, tpSet, bnd, nil)))(),
											func() any {
												tail1 := func() any { if alTruthy(hasCap) { return alCons(capTok, br) }; return br }()
												tail2 := func() any { if alTruthy(hasRet) { return alCons(alSym("->"), alCons(rr, tail1)) }; return tail1 }()
												return alCons(true, []any{alCons(hd, alCons(nhdr, alCons(ps1, tail2)))})
											}(),
										)
									}(),
								)
							}(),
						)
					}(),
				)
			}
		} else if alEq(hd, alSym("type")) {
			hdr := func() any { if (xanProperListLen(f) == 3) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
			if (hdr == nil) {
				return alCons(nil, "Module error: malformed type alias")
			} else {
				tn := alHead(hdr)
				ntn := func() any { if (curMod == nil) { return tn }; return xanModQualSym(curMod, stringDowncase(alStr(tn))) }()
				tps := alTail(hdr)
				nhdr := func() any { if (tps == nil) { return ntn }; return alCons(ntn, tps) }()
				tpSet := xanModBindSyms(tps, map[any]any{})
				return xanLetOk(
					(_tchk(xanValidateTparams(tps, alCat("type ", alStr(tn)))))(tr(xanModRwType(nth(2, f), curMod, ltyps, impenv, mods, tpSet))),
					alCons(true, []any{[]any{alSym("type"), nhdr, tr}}),
				)
			}
		} else if (alEq(hd, alSym("struct")) || alEq(hd, alSym("defstruct"))) {
			hdr := func() any { if pairp(alTail(f)) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
			if (hdr == nil) {
				return alCons(nil, "Module error: malformed struct")
			} else {
				tn := alHead(hdr)
				ntn := func() any { if (curMod == nil) { return tn }; return xanModQualSym(curMod, stringDowncase(alStr(tn))) }()
				tps := alTail(hdr)
				nhdr := func() any { if (tps == nil) { return ntn }; return alCons(ntn, tps) }()
				tpSet := xanModBindSyms(tps, map[any]any{})
				return xanLetOk(
					(_tchk(xanValidateTparams(tps, alCat("struct ", alStr(tn)))))(fr(xanModRwStructFields(alTail(alTail(f)), curMod, ltyps, impenv, mods, tpSet, nil))),
					alCons(true, []any{alCons(hd, alCons(nhdr, fr))}),
				)
			}
		} else if alEq(hd, alSym("data")) {
			hdr := func() any { if pairp(alTail(f)) { return xanParseTypeHeader(alHead(alTail(f))) }; return nil }()
			if (hdr == nil) {
				return alCons(nil, "Module error: malformed data")
			} else {
				tn := alHead(hdr)
				ntn := func() any { if (curMod == nil) { return tn }; return xanModQualSym(curMod, stringDowncase(alStr(tn))) }()
				tps := alTail(hdr)
				nhdr := func() any { if (tps == nil) { return ntn }; return alCons(ntn, tps) }()
				tpSet := xanModBindSyms(tps, map[any]any{})
				return xanLetOk(
					(_tchk(xanValidateTparams(tps, alCat("data ", alStr(tn)))))(vr(xanModRwDataVars(alTail(alTail(f)), curMod, ltyps, impenv, mods, tpSet, nil))),
					alCons(true, []any{alCons(alSym("data"), alCons(nhdr, vr))}),
				)
			}
		} else if (alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")) || alEq(hd, alSym("verify-theorem"))) {
			if (!alTruthy(xanLawFormValidP(f))) {
				return alCons(nil, "Module error: malformed law form")
			} else {
				lnm := alHead(alTail(f))
				nlnm := func() any { if (curMod == nil) { return lnm }; return xanModQualSym(curMod, stringDowncase(alStr(lnm))) }()
				lvars := nth(2, f)
				return xanLetOk(
					(_vchk(xanCheckUniqueSyms(lvars, map[any]any{}, alCat("law ", alStr(nlnm)))))(),
					func() any {
						lbnd := xanModBindSyms(lvars, map[any]any{})
						return xanLetOk(
							(lr(xanModRwExpr(nth(3, f), curMod, ldefs, ltyps, impenv, mods, map[any]any{}, lbnd)))(rr(xanModRwExpr(nth(4, f), curMod, ldefs, ltyps, impenv, mods, map[any]any{}, lbnd))),
							alCons(true, []any{[]any{hd, nlnm, lvars, lr, rr}}),
						)
					}(),
				)
			}
		} else {
			return xanLetOk(
				(er(xanModRwExpr(f, curMod, ldefs, ltyps, impenv, mods, map[any]any{}, map[any]any{})))(),
				alCons(true, []any{er}),
			)
		}
	}
}

// Flatten a list of module or top-level forms into a single flat form stream.
func xanModRwFormList(fs any, curMod any, ldefs any, ltyps any, impenv any, mods any, acc any) any {
	if (fs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanModRwForm(alHead(fs), curMod, ldefs, ltyps, impenv, mods)))(),
			xanModRwFormList(alTail(fs), curMod, ldefs, ltyps, impenv, mods, xanRevAppend(r, acc)),
		)
	}
}

// Collect and scan all module declarations, top-level imports, and top-level forms before flattening.
func xanModCollectAll(forms any, mods any, modOrder any, topImps any, topForms any) any {
	if (forms == nil) {
		return alCons(true, []any{mods, reverse(modOrder), reverse(topImps), reverse(topForms)})
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xanProperListP(f)) && alEq(alHead(f), alSym("module"))) {
			if ((xanProperListLen(f) < 2) || (!symbolp(alHead(alTail(f))))) {
				return alCons(nil, "Module error: malformed module declaration")
			} else {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				if (!alTruthy(xanModValidNameP(mname))) {
					return alCons(nil, alCat("Module error: invalid module name '", mname, "'"))
				} else if alHas(mods, mname) {
					return alCons(nil, alCat("Module error: duplicate module '", mname, "'"))
				} else {
					return xanLetOk(
						mv(
							xanModScanBody(
								alTail(alTail(f)),
								mname,
								nil,
								map[any]any{},
								map[any]any{},
								map[any]any{},
								map[any]any{},
								nil,
							),
						)(vr(xanModVerifyExports(alAt(mv, 0), alAt(mv, 1), alAt(mv, 2), mname))),
						func() any {
							expset := xanModListToStrSet(alAt(mv, 0), map[any]any{})
							rec := []any{
								alAt(mv, 0),
								alAt(mv, 1),
								alAt(mv, 2),
								alAt(mv, 3),
								alAt(mv, 4),
								expset,
								alTail(alTail(f)),
							}
							return xanModCollectAll(
								alTail(forms),
								alPut(mods, mname, rec),
								alCons(mname, modOrder),
								topImps,
								topForms,
							)
						}(),
					)
				}
			}
		} else if (pairp(f) && alTruthy(xanProperListP(f)) && alEq(alHead(f), alSym("import"))) {
			if ((alTail(f) == nil) ||
				(!symbolp(alHead(alTail(f)))) ||
				(!alTruthy(xanModValidNameP(stringDowncase(alStr(alHead(alTail(f)))))))) {
				return alCons(nil, "Module error: invalid top-level import")
			} else {
				return xanModCollectAll(alTail(forms), mods, modOrder, alCons(f, topImps), topForms)
			}
		} else {
			return xanModCollectAll(alTail(forms), mods, modOrder, topImps, alCons(f, topForms))
		}
	}
}

// Run DFS cycle detection across all declared modules to reject circular imports.
func xanModCheckCycles(morder any, mods any, visited any) any {
	if (morder == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanModCycleDfs(alHead(morder), mods, map[any]any{}, visited)))(),
			xanModCheckCycles(alTail(morder), mods, r),
		)
	}
}

// Flatten every module's body in declaration order using its resolved import environment.
func xanModFlattenMods(morder any, mods any, acc any) any {
	if (morder == nil) {
		return alCons(true, reverse(acc))
	} else {
		mn := alHead(morder)
		minfo := alGet(mods, mn)
		return xanLetOk(
			(ier(
				xanModBuildImpenv(
					alAt(minfo, 4),
					mn,
					mods,
					map[any]any{},
					map[any]any{},
					map[any]any{},
					map[any]any{},
					map[any]any{},
				),
			))(fr(xanModRwFormList(alAt(minfo, 6), mn, alAt(minfo, 1), alAt(minfo, 2), ier, mods, nil))),
			xanModFlattenMods(alTail(morder), mods, xanRevAppend(fr, acc)),
		)
	}
}

// Collect top-level struct, data, and type alias names so top-level return specs recognize local type heads.
func xanModCollectTopTyps(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alTruthy(xanProperListP(f)) &&
			pairp(alTail(f)) &&
			symbolp(alHead(f)) &&
			(alEq(alHead(f), alSym("struct")) ||
				alEq(alHead(f), alSym("defstruct")) ||
				alEq(alHead(f), alSym("data")) ||
				alEq(alHead(f), alSym("type")))) {
			hdr := xanParseTypeHeader(alHead(alTail(f)))
			if (hdr == nil) {
				return xanModCollectTopTyps(alTail(forms), acc)
			} else {
				return xanModCollectTopTyps(alTail(forms), alPut(acc, stringDowncase(alStr(alHead(hdr))), true))
			}
		} else {
			return xanModCollectTopTyps(alTail(forms), acc)
		}
	}
}

// Collect top-level def/defun/def-/defun-local names so top-level value definitions are not hijacked by unqualified imports.
func xanModCollectTopDefs(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alTruthy(xanProperListP(f)) &&
			pairp(alTail(f)) &&
			symbolp(alHead(f)) &&
			alTruthy(xanDefHeadP(alHead(f)))) {
			hdr := xanParseDefHeader(alHead(alTail(f)))
			if (hdr == nil) {
				return xanModCollectTopDefs(alTail(forms), acc)
			} else {
				return xanModCollectTopDefs(alTail(forms), alPut(acc, stringDowncase(alStr(alHead(hdr))), true))
			}
		} else {
			return xanModCollectTopDefs(alTail(forms), acc)
		}
	}
}

// Validate exports, imports, and acyclic module dependencies and flatten all modules into top-level forms.
func xanFlattenModules(forms any) any {
	if (!alTruthy(xanModHasFormsP(forms))) {
		return alCons(true, forms)
	} else {
		return xanLetOk(
			(cv(xanModCollectAll(forms, map[any]any{}, nil, nil, nil)))(),
			func() any {
				mods := alAt(cv, 0)
				morder := alAt(cv, 1)
				topImps := alAt(cv, 2)
				topForms := alAt(cv, 3)
				topDefs := xanModCollectTopDefs(topForms, map[any]any{})
				topTyps := xanModCollectTopTyps(topForms, map[any]any{})
				return xanLetOk(
					(cycr(xanModCheckCycles(morder, mods, map[any]any{})))(),
					xanLetOk(
						(mr(xanModFlattenMods(morder, mods, nil)))(
							tier(
								xanModBuildImpenv(
									topImps,
									nil,
									mods,
									map[any]any{},
									map[any]any{},
									map[any]any{},
									map[any]any{},
									map[any]any{},
								),
							),
							tfr(xanModRwFormList(topForms, nil, topDefs, topTyps, tier, mods, nil)),
						),
						alCons(true, xanAppendFast(mr, tfr)),
					),
				)
			}(),
		)
	}
}

// Built-in ->> (thread-last) macro expansion (hygienic, runs after module flattening)
// Reject special forms, keywords, and booleans as step heads inside ->> pipelines.
func xanThreadBadHeadP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "__xan_float") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "requires") ||
		alEqual(hn, "ensures") ||
		alEqual(hn, "decreases") ||
		alEqual(hn, "law") ||
		alEqual(hn, "bidi-law") ||
		alEqual(hn, "verify-theorem") ||
		alEqual(hn, "nil") ||
		alEqual(hn, "t"))
}

// Fast-path scan checking whether any form in the AST mentions the ->> thread-last macro.
func xanHasThreadLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, alSym("->>")) {
			return true
		} else if pairp(e) {
			return xanHasThreadLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		} else if vecp(e) {
			return xanHasThreadLoop(alCons(xanVecToList(e), rem))
		} else {
			return xanHasThreadLoop(rem)
		}
	}
}

// Collect all existing lowercase symbol names in the program so ->> generates collision-free __th_N binders.
func xanThreadUsedLoop(stk any, used any) any {
	if (stk == nil) {
		return used
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xanThreadUsedLoop(rem, alPut(used, stringDowncase(alStr(e)), true))
		} else if pairp(e) {
			return xanThreadUsedLoop(alCons(alHead(e), alCons(alTail(e), rem)), used)
		} else if vecp(e) {
			return xanThreadUsedLoop(alCons(xanVecToList(e), rem), used)
		} else {
			return xanThreadUsedLoop(rem, used)
		}
	}
}

// Allocate the next fresh hygienic __th_N temporary symbol not present in the source AST.
func xanThreadFresh(n any, used any) (any, any, any) {
	nm := alCat("__th_", alStr(n))
	if alHas(used, nm) {
		return xanThreadFresh(alWrap((n + 1)), used)
	} else {
		return alSym(nm), alWrap((n + 1)), alPut(used, nm, true)
	}
}

// Thread a temporary variable into the final argument position of one ->> pipeline step.
func xanThreadApplyStep(st any, tsym any) any {
	if symbolp(st) {
		if ((st == nil) || alEq(st, true) || alTruthy(xanThreadBadHeadP(stringDowncase(alStr(st))))) {
			return xanErrCat("Invalid ->> step: ", formatSexp(st))
		} else {
			return alCons(true, []any{st, tsym})
		}
	} else if (pairp(st) && alTruthy(xanProperListP(st))) {
		shd := alHead(st)
		if (symbolp(shd) &&
			(!(shd == nil)) &&
			(!(alEq(shd, true))) &&
			(!alTruthy(xanThreadBadHeadP(stringDowncase(alStr(shd)))))) {
			return alCons(true, xanAppendFast(st, []any{tsym}))
		} else {
			return xanErrCat("Invalid ->> step: ", formatSexp(st))
		}
	} else {
		return xanErrCat("Invalid ->> step: ", formatSexp(st))
	}
}

// Lower a multi-step ->> pipeline into a sequential let* binding chain.
func xanThreadBuildLetstar(steps any, prevSym any, n any, used any, acc any) any {
	ar := xanThreadApplyStep(alHead(steps), prevSym)
	if (alHead(ar) == nil) {
		return alValues(nil, alTail(ar), n, used)
	} else if (alTail(steps) == nil) {
		return alValues(true, []any{alSym("let*"), reverse(acc), alTail(ar)}, n, used)
	} else {
		nsym, n1, u1 := xanThreadFresh(n, used)
		return xanThreadBuildLetstar(alTail(steps), nsym, n1, u1, alCons([]any{nsym, alTail(ar)}, acc))
	}
}

// Extend the lexical binder map across a list of match sub-patterns during ->> expansion.
func xanThreadPatBindList(ps any, bnd any) any {
	if (ps == nil) {
		return bnd
	} else {
		return xanThreadPatBindList(alTail(ps), xanThreadPatBind(alHead(ps), bnd))
	}
}

// Record variables bound by a match pattern so shadowed ->> calls are rejected as hygiene errors.
func xanThreadPatBind(pat any, bnd any) any {
	if symbolp(pat) {
		if ((pat == nil) || alEq(pat, true) || alEq(pat, alSym("_"))) {
			return bnd
		} else {
			return alPut(bnd, pat, true)
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat))) {
		hd := alHead(pat)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return bnd
		} else {
			return xanThreadPatBindList(alTail(pat), bnd)
		}
	} else {
		return bnd
	}
}

// Hygienically expand ->> pipelines across a list of expressions.
func xanThreadExpandList(xs any, n any, used any, bnd any, acc any) (any, any, any, any) {
	if (xs == nil) {
		return true, reverse(acc), n, used
	} else {
		ok, v, n1, u1 := xanThreadExpandExpr(alHead(xs), n, used, bnd)
		if (ok == nil) {
			return nil, v, n1, u1
		} else {
			return xanThreadExpandList(alTail(xs), n1, u1, bnd, alCons(v, acc))
		}
	}
}

// Expand ->> in let/let*/par-let binding RHSes while tracking shadowed local binders.
func xanThreadExpandBnds(bnds any, n any, used any, evalBnd any, bodyBnd any, seqP any, acc any) (any, any, any, any, any) {
	if (bnds == nil) {
		return true, reverse(acc), n, used, bodyBnd
	} else {
		b := alHead(bnds)
		lp := func() any { if (pairp(b) && alTruthy(xanProperListP(b)) && (xanProperListLen(b) == 2)) { return xanLetLhsParts(alHead(b)) }; return nil }()
		if (!(lp == nil)) {
			ok, rv, n1, u1 := xanThreadExpandExpr(alHead(alTail(b)), n, used, evalBnd)
			if (ok == nil) {
				return nil, rv, n1, u1, bodyBnd
			} else {
				nbnd := alPut(bodyBnd, alHead(lp), true)
				neval := func() any { if alTruthy(seqP) { return nbnd }; return evalBnd }()
				return xanThreadExpandBnds(alTail(bnds), n1, u1, neval, nbnd, seqP, alCons([]any{alHead(b), rv}, acc))
			}
		} else {
			return xanThreadExpandBnds(alTail(bnds), n, used, evalBnd, bodyBnd, seqP, alCons(b, acc))
		}
	}
}

// Expand ->> pipelines inside cond clause tests and bodies.
func xanThreadExpandCond(cls any, n any, used any, bnd any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl))) {
			ok, cl2, n1, u1 := xanThreadExpandList(cl, n, used, bnd, nil)
			if (ok == nil) {
				return nil, cl2, n1, u1
			} else {
				return xanThreadExpandCond(alTail(cls), n1, u1, bnd, alCons(cl2, acc))
			}
		} else {
			return xanThreadExpandCond(alTail(cls), n, used, bnd, alCons(cl, acc))
		}
	}
}

// Expand ->> pipelines inside case branch bodies while keeping literal keys intact.
func xanThreadExpandCase(cls any, n any, used any, bnd any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl))) {
			ok, b2, n1, u1 := xanThreadExpandList(alTail(cl), n, used, bnd, nil)
			if (ok == nil) {
				return nil, b2, n1, u1
			} else {
				return xanThreadExpandCase(alTail(cls), n1, u1, bnd, alCons(alCons(alHead(cl), b2), acc))
			}
		} else {
			return xanThreadExpandCase(alTail(cls), n, used, bnd, alCons(cl, acc))
		}
	}
}

// Expand ->> pipelines inside match :when guards and bodies with pattern variables shadowed.
func xanThreadExpandMatch(cls any, n any, used any, bnd any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl)) && pairp(alTail(cl))) {
			pat := alHead(cl)
			rest := alTail(cl)
			abnd := xanThreadPatBind(pat, bnd)
			if (alTruthy(xanWhenKwP(alHead(rest))) && pairp(alTail(rest)) && pairp(alTail(alTail(rest)))) {
				ok, g2, n1, u1 := xanThreadExpandExpr(alHead(alTail(rest)), n, used, abnd)
				if (ok == nil) {
					return nil, g2, n1, u1
				} else {
					ok2, b2, n2, u2 := xanThreadExpandList(alTail(alTail(rest)), n1, u1, abnd, nil)
					if (ok2 == nil) {
						return nil, b2, n2, u2
					} else {
						return xanThreadExpandMatch(
							alTail(cls),
							n2,
							u2,
							bnd,
							alCons(alCons(pat, alCons(alHead(rest), alCons(g2, b2))), acc),
						)
					}
				}
			} else {
				ok, b2, n1, u1 := xanThreadExpandList(rest, n, used, abnd, nil)
				if (ok == nil) {
					return nil, b2, n1, u1
				} else {
					return xanThreadExpandMatch(alTail(cls), n1, u1, bnd, alCons(alCons(pat, b2), acc))
				}
			}
		} else {
			return xanThreadExpandMatch(alTail(cls), n, used, bnd, alCons(cl, acc))
		}
	}
}

// Hygienically expand ->> pipelines within an expression, enforcing syntax and shadowing rules.
func xanThreadExpandExpr(expr any, n any, used any, bnd any) any {
	if (!pairp(expr)) {
		return alValues(true, expr, n, used)
	} else if (!alTruthy(xanProperListP(expr))) {
		if (symbolp(alHead(expr)) && alEq(alHead(expr), alSym("->>"))) {
			return alValues(nil, "Malformed ->>: improper argument list", n, used)
		} else {
			return alValues(true, expr, n, used)
		}
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xanThreadExpandList(expr, n, used, bnd, nil)
		} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alValues(true, expr, n, used)
		} else if alEq(hd, alSym("->>")) {
			if alHas(bnd, alSym("->>")) {
				return alValues(nil, "Hygiene violation: cannot call local variable '->>' in call-head position", n, used)
			} else if (args == nil) {
				return alValues(nil, "Syntax error: ->> requires at least 1 argument", n, used)
			} else if (alTail(args) == nil) {
				return xanThreadExpandExpr(alHead(args), n, used, bnd)
			} else {
				tsym, n1, u1 := xanThreadFresh(n, used)
				ok, built, n2, u2 := xanThreadBuildLetstar(alTail(args), tsym, n1, u1, []any{[]any{tsym, alHead(args)}})
				if (ok == nil) {
					return alValues(nil, built, n2, u2)
				} else {
					return xanThreadExpandExpr(built, n2, u2, bnd)
				}
			}
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*")) || alEq(hd, alSym("par-let"))) &&
			pairp(args) &&
			alTruthy(xanProperListP(alHead(args)))) {
			ok, b2, n1, u1, nbnd := xanThreadExpandBnds(alHead(args), n, used, bnd, bnd, alEq(hd, alSym("let*")), nil)
			if (ok == nil) {
				return alValues(nil, b2, n1, u1)
			} else {
				ok2, bd2, n2, u2 := xanThreadExpandList(alTail(args), n1, u1, nbnd, nil)
				if (ok2 == nil) {
					return alValues(nil, bd2, n2, u2)
				} else {
					return alValues(true, alCons(hd, alCons(b2, bd2)), n2, u2)
				}
			}
		} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
			(!(alHas(bnd, hd))) &&
			pairp(args) &&
			pairp(alTail(args))) {
			ok, p2, n1, u1 := xanThreadExpandExpr(alHead(alTail(args)), n, used, bnd)
			if (ok == nil) {
				return alValues(nil, p2, n1, u1)
			} else {
				nbnd := func() any { if alTruthy(xanProperListP(alHead(args))) { return xanModBindSyms(xanExtractBinderNames(alHead(args), nil), bnd) }; return bnd }()
				ok2, bd2, n2, u2 := xanThreadExpandList(alTail(alTail(args)), n1, u1, nbnd, nil)
				if (ok2 == nil) {
					return alValues(nil, bd2, n2, u2)
				} else {
					return alValues(true, alCons(hd, alCons(alHead(args), alCons(p2, bd2))), n2, u2)
				}
			}
		} else if (alEq(hd, alSym("lambda")) && (!(alHas(bnd, hd))) && pairp(args)) {
			nbnd := func() any { if alTruthy(xanProperListP(alHead(args))) { return xanModBindSyms(xanExtractBinderNames(alHead(args), nil), bnd) }; return bnd }()
			lrest := alTail(args)
			if (pairp(lrest) &&
				alTruthy(xanArrowSymP(alHead(lrest))) &&
				pairp(alTail(lrest)) &&
				pairp(alTail(alTail(lrest)))) {
				ok, bd2, n1, u1 := xanThreadExpandList(alTail(alTail(lrest)), n, used, nbnd, nil)
				if (ok == nil) {
					return alValues(nil, bd2, n1, u1)
				} else {
					return alValues(true, alCons(hd, alCons(alHead(args), alCons(alHead(lrest), alCons(alHead(alTail(lrest)), bd2)))), n1, u1)
				}
			} else {
				ok, bd2, n1, u1 := xanThreadExpandList(lrest, n, used, nbnd, nil)
				if (ok == nil) {
					return alValues(nil, bd2, n1, u1)
				} else {
					return alValues(true, alCons(hd, alCons(alHead(args), bd2)), n1, u1)
				}
			}
		} else if alEq(hd, alSym("cond")) {
			ok, c2, n1, u1 := xanThreadExpandCond(args, n, used, bnd, nil)
			if (ok == nil) {
				return alValues(nil, c2, n1, u1)
			} else {
				return alValues(true, alCons(hd, c2), n1, u1)
			}
		} else if (alEq(hd, alSym("case")) && pairp(args)) {
			ok, k2, n1, u1 := xanThreadExpandExpr(alHead(args), n, used, bnd)
			if (ok == nil) {
				return alValues(nil, k2, n1, u1)
			} else {
				ok2, c2, n2, u2 := xanThreadExpandCase(alTail(args), n1, u1, bnd, nil)
				if (ok2 == nil) {
					return alValues(nil, c2, n2, u2)
				} else {
					return alValues(true, alCons(hd, alCons(k2, c2)), n2, u2)
				}
			}
		} else if (alEq(hd, alSym("match")) && pairp(args)) {
			ok, s2, n1, u1 := xanThreadExpandExpr(alHead(args), n, used, bnd)
			if (ok == nil) {
				return alValues(nil, s2, n1, u1)
			} else {
				ok2, c2, n2, u2 := xanThreadExpandMatch(alTail(args), n1, u1, bnd, nil)
				if (ok2 == nil) {
					return alValues(nil, c2, n2, u2)
				} else {
					return alValues(true, alCons(hd, alCons(s2, c2)), n2, u2)
				}
			}
		} else {
			ok, a2, n1, u1 := xanThreadExpandList(args, n, used, bnd, nil)
			if (ok == nil) {
				return alValues(nil, a2, n1, u1)
			} else {
				return alValues(true, alCons(hd, a2), n1, u1)
			}
		}
	}
}

// Expand ->> pipelines inside inline parameter refinement predicates while binding parameter names.
func xanThreadExpandParams(ps any, n any, used any, bnd any, acc any) (any, any, any, any, any) {
	if (ps == nil) {
		return true, reverse(acc), n, used, bnd
	} else {
		p := alHead(ps)
		if alTruthy(xanRestKwP(p)) {
			return xanThreadExpandParams(alTail(ps), n, used, bnd, alCons(p, acc))
		} else if symbolp(p) {
			return xanThreadExpandParams(alTail(ps), n, used, alPut(bnd, p, true), alCons(p, acc))
		} else if (pairp(p) && alTruthy(xanProperListP(p)) && (xanProperListLen(p) == 2) && symbolp(alHead(p))) {
			return xanThreadExpandParams(alTail(ps), n, used, alPut(bnd, alHead(p), true), alCons(p, acc))
		} else if (pairp(p) && alTruthy(xanProperListP(p)) && (xanProperListLen(p) == 3) && symbolp(alHead(p))) {
			nbnd := alPut(bnd, alHead(p), true)
			ok, pr2, n1, u1 := xanThreadExpandExpr(nth(2, p), n, used, nbnd)
			if (ok == nil) {
				return nil, pr2, n1, u1, nbnd
			} else {
				return xanThreadExpandParams(
					alTail(ps),
					n1,
					u1,
					nbnd,
					alCons([]any{alHead(p), alHead(alTail(p)), pr2}, acc),
				)
			}
		} else {
			return xanThreadExpandParams(alTail(ps), n, used, bnd, alCons(p, acc))
		}
	}
}

// Expand ->> pipelines in return refinements, contract clauses, and function body expressions.
func xanThreadExpandRest(rest any, n any, used any, bnd any) any {
	if (pairp(rest) &&
		alTruthy(xanArrowSymP(alHead(rest))) &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest)))) {
		rt := alHead(alTail(rest))
		after := alTail(alTail(rest))
		ok, rt2, n1, u1 := func() any {
	if (pairp(rt) &&
		alTruthy(xanProperListP(rt)) &&
		(xanProperListLen(rt) == 2) &&
		pairp(alHead(alTail(rt))) &&
		(!(symbolp(alHead(rt)) &&
			alTruthy(func() any {
				s0 := stringDowncase(alStr(alHead(rt)))
				return (alEqual(s0, "?") ||
					alEqual(s0, "or") ||
					alEqual(s0, "tuple") ||
					alEqual(s0, "values") ||
					alEqual(s0, "fn") ||
					alEqual(s0, "struct"))
			}())))) {
		okp, pr2, np, up := xanThreadExpandExpr(alHead(alTail(rt)), n, used, alPut(bnd, alSym("result"), true))
		if (okp == nil) {
			return alValues(nil, pr2, np, up)
		} else {
			return alValues(true, []any{alHead(rt), pr2}, np, up)
		}
	} else {
		return alValues(true, rt, n, used)
	}
}()
		if (ok == nil) {
			return alValues(nil, rt2, n1, u1)
		} else if (pairp(after) && alTruthy(xanCapFormP(alHead(after))) && pairp(alTail(after))) {
			ok2, b2, n2, u2 := xanThreadExpandList(alTail(after), n1, u1, bnd, nil)
			if (ok2 == nil) {
				return alValues(nil, b2, n2, u2)
			} else {
				return alValues(true, alCons(alHead(rest), alCons(rt2, alCons(alHead(after), b2))), n2, u2)
			}
		} else {
			ok2, b2, n2, u2 := xanThreadExpandList(after, n1, u1, bnd, nil)
			if (ok2 == nil) {
				return alValues(nil, b2, n2, u2)
			} else {
				return alValues(true, alCons(alHead(rest), alCons(rt2, b2)), n2, u2)
			}
		}
	} else if (pairp(rest) && alTruthy(xanCapFormP(alHead(rest))) && pairp(alTail(rest))) {
		ok, b2, n1, u1 := xanThreadExpandList(alTail(rest), n, used, bnd, nil)
		if (ok == nil) {
			return alValues(nil, b2, n1, u1)
		} else {
			return alValues(true, alCons(alHead(rest), b2), n1, u1)
		}
	} else {
		return xanThreadExpandList(rest, n, used, bnd, nil)
	}
}

// Expand ->> pipelines across all top-level definitions, laws, and expressions.
func xanThreadExpandTopLoop(forms any, n any, used any, acc any) any {
	if (forms == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xanProperListP(f)) && symbolp(alHead(f))) {
			hd := alHead(f)
			if (alEq(hd, alSym("struct")) ||
				alEq(hd, alSym("defstruct")) ||
				alEq(hd, alSym("data")) ||
				alEq(hd, alSym("type")) ||
				alEq(hd, alSym("export")) ||
				alEq(hd, alSym("extern-c")) ||
				alEq(hd, alSym("export-c"))) {
				return xanThreadExpandTopLoop(alTail(forms), n, used, alCons(f, acc))
			} else if (alTruthy(xanDefHeadP(hd)) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				alTruthy(xanProperListP(nth(2, f)))) {
				ok, ps2, n1, u1, bnd := xanThreadExpandParams(nth(2, f), n, used, map[any]any{}, nil)
				if (ok == nil) {
					return alCons(nil, ps2)
				} else {
					ok2, r2, n2, u2 := xanThreadExpandRest(alTail(alTail(alTail(f))), n1, u1, bnd)
					if (ok2 == nil) {
						return alCons(nil, r2)
					} else {
						return xanThreadExpandTopLoop(
							alTail(forms),
							n2,
							u2,
							alCons(alCons(hd, alCons(alHead(alTail(f)), alCons(ps2, r2))), acc),
						)
					}
				}
			} else if ((alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")) || alEq(hd, alSym("verify-theorem"))) &&
				(xanProperListLen(f) >= 5) &&
				symbolp(alHead(alTail(f))) &&
				alTruthy(xanProperListP(nth(2, f)))) {
				lbnd := func() any { if alTruthy(xanAllSymbolsP(nth(2, f))) { return xanModBindSyms(nth(2, f), map[any]any{}) }; return map[any]any{} }()
				ok1, l2, n1, u1 := xanThreadExpandExpr(nth(3, f), n, used, lbnd)
				if (ok1 == nil) {
					return alCons(nil, l2)
				} else {
					ok2, r2, n2, u2 := xanThreadExpandExpr(nth(4, f), n1, u1, lbnd)
					if (ok2 == nil) {
						return alCons(nil, r2)
					} else {
						return xanThreadExpandTopLoop(
							alTail(forms),
							n2,
							u2,
							alCons(alCons(hd, alCons(alHead(alTail(f)), alCons(nth(2, f), alCons(l2, alCons(r2, alTail(alTail(alTail(alTail(alTail(f)))))))))), acc),
						)
					}
				}
			} else {
				ok, f2, n1, u1 := xanThreadExpandExpr(f, n, used, map[any]any{})
				if (ok == nil) {
					return alCons(nil, f2)
				} else {
					return xanThreadExpandTopLoop(alTail(forms), n1, u1, alCons(f2, acc))
				}
			}
		} else if (pairp(f) && symbolp(alHead(f)) && alEq(alHead(f), alSym("->>"))) {
			return alCons(nil, "Malformed ->>: improper argument list")
		} else {
			return xanThreadExpandTopLoop(alTail(forms), n, used, alCons(f, acc))
		}
	}
}

// Hygienically desugar all ->> thread-last forms across a flattened program.
func xanExpandThreadForms(forms any) any {
	if (!alTruthy(xanHasThreadLoop([]any{forms}))) {
		return alCons(true, forms)
	} else {
		used := xanThreadUsedLoop([]any{forms}, map[any]any{})
		return xanThreadExpandTopLoop(forms, 1, used, nil)
	}
}

// Reject invalid uniqueness prefixes like !i64 (only vec/map/typed-vecs allowed)
func xanValidBangTypeP(sym any) any {
	s := stringDowncase(alStr(sym))
	if ((alLen(s) > 0) && (alAt(s, 0) == 33)) {
		return alAnd((alLen(s) > 1), func() any { return xanBangBaseP(alSub(s, 1, alLen(s))) })
	} else {
		return true
	}
}

// Return true if a resolved type expression carries a top-level '!' uniqueness sigil.
func xanTypeIsUniqueP(ty any) any {
	return alOr(
		alAnd(symbolp(ty), func() any { return xanSymBangP(ty) }),
		func() any {
			return alAnd(
				pairp(ty),
				func() any {
					return alAnd(symbolp(alHead(ty)), func() any { return xanSymBangP(alHead(ty)) })
				},
			)
		},
	)
}

// Construct (? inner) while collapsing nested (? (? T)) into (? T).
func xanCollapseOptType(inner any) any {
	if (pairp(inner) &&
		alTruthy(xanProperListP(inner)) &&
		(xanProperListLen(inner) == 2) &&
		symbolp(alHead(inner)) &&
		alEqual(stringDowncase(alStr(alHead(inner))), "?")) {
		return inner
	} else {
		return []any{alSym("?"), inner}
	}
}

// Canonicalize built-in primitive type synonym symbols (int/fixnum -> i64, string -> str, etc.) for structural deduplication.
func xanCanonPrimSym(s any) any {
	low := stringDowncase(alStr(s))
	if (alEqual(low, "int") || alEqual(low, "fixnum")) {
		return alSym("i64")
	} else if alEqual(low, "float") {
		return alSym("f64")
	} else if alEqual(low, "boolean") {
		return alSym("bool")
	} else if alEqual(low, "string") {
		return alSym("str")
	} else if alEqual(low, "symbol") {
		return alSym("sym")
	} else if alEqual(low, "vector") {
		return alSym("vec")
	} else if alEqual(low, "function") {
		return alSym("fn")
	} else if alEqual(low, "val") {
		return alSym("any")
	} else {
		return s
	}
}

// Recursively canonicalize primitive type synonyms across a list of type expressions.
func xanCanonPrimTypeList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xanCanonPrimTypeList(alTail(xs), alCons(xanCanonPrimTypeExpr(alHead(xs)), acc))
	}
}

// Recursively canonicalize built-in primitive type synonyms inside a type expression for union member deduplication.
func xanCanonPrimTypeExpr(ty any) any {
	if ((ty == nil) || alEq(ty, true)) {
		return ty
	} else if symbolp(ty) {
		return xanCanonPrimSym(ty)
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		hs := stringDowncase(alStr(hd))
		n := xanProperListLen(ty)
		if (alEq(hd, alSym("__xan_nom")) || alEqual(hs, "struct")) {
			return ty
		} else if (alEqual(hs, "fn") && ((n == 3) || (n == 4)) && alTruthy(xanProperListP(alHead(alTail(ty))))) {
			ps := xanCanonPrimTypeList(alHead(alTail(ty)), nil)
			rt := xanCanonPrimTypeExpr(nth(2, ty))
			if (n == 4) {
				return []any{alSym("fn"), ps, rt, nth(3, ty)}
			} else {
				return []any{alSym("fn"), ps, rt}
			}
		} else {
			return alCons(xanCanonPrimSym(hd), xanCanonPrimTypeList(alTail(ty), nil))
		}
	} else {
		return ty
	}
}

// Return true if a type expression equals an element already present in a list.
func xanTypeMemberP(ty any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(ty, alHead(xs)) {
		return true
	} else {
		return xanTypeMemberP(ty, alTail(xs))
	}
}

// Flatten nested (or ...), extract nil and (? T) nullability, reject !unique members, and deduplicate union members.
func xanFlattenOrTypes(xs any, hasNil any, acc any) any {
	if (xs == nil) {
		return alCons(true, alCons(hasNil, reverse(acc)))
	} else {
		m := alHead(xs)
		if (m == nil) {
			return xanFlattenOrTypes(alTail(xs), true, acc)
		} else if alTruthy(xanTypeIsUniqueP(m)) {
			return alCons(nil, alCat("Unique '!' type is not allowed inside (or ...) union: ", alStr(m)))
		} else if (pairp(m) &&
			alTruthy(xanProperListP(m)) &&
			symbolp(alHead(m)) &&
			alEqual(stringDowncase(alStr(alHead(m))), "or")) {
			return xanFlattenOrTypes(append(alTail(m), alTail(xs)), hasNil, acc)
		} else if (pairp(m) &&
			alTruthy(xanProperListP(m)) &&
			(xanProperListLen(m) == 2) &&
			symbolp(alHead(m)) &&
			alEqual(stringDowncase(alStr(alHead(m))), "?")) {
			return xanFlattenOrTypes(alCons(alHead(alTail(m)), alTail(xs)), true, acc)
		} else {
			cm := xanCanonPrimTypeExpr(m)
			if alTruthy(xanTypeMemberP(cm, acc)) {
				return xanFlattenOrTypes(alTail(xs), hasNil, acc)
			} else {
				return xanFlattenOrTypes(alTail(xs), hasNil, alCons(cm, acc))
			}
		}
	}
}

// Normalize a union's member type list: flatten nested (or ...), dedupe members, collapse (or T nil) -> (? T) and (or T T) -> T.
func xanNormalizeOrType(args any) any {
	return xanLetOk(
		(fr(xanFlattenOrTypes(args, nil, nil)))(),
		func() any {
			hasNil := alHead(fr)
			ms := alTail(fr)
			if (ms == nil) {
				return alCons(nil, "Union type (or ...) must contain at least one non-nil type")
			} else if (alTail(ms) == nil) {
				if alTruthy(hasNil) {
					return alCons(true, xanCollapseOptType(alHead(ms)))
				} else {
					return alCons(true, alHead(ms))
				}
			} else {
				u := alCons(alSym("or"), ms)
				if alTruthy(hasNil) {
					return alCons(true, xanCollapseOptType(u))
				} else {
					return alCons(true, u)
				}
			}
		}(),
	)
}

// Validate (or ...) syntactic arguments: each is either nil or a non-unique type expression, with at least one non-nil member.
func xanOrTypeArgsP(xs any, tmap any, tparams any, epSet any, allowNom any, seenNonnull any) any {
	if (xs == nil) {
		return seenNonnull
	} else if pairp(xs) {
		a := alHead(xs)
		if (a == nil) {
			return xanOrTypeArgsP(alTail(xs), tmap, tparams, epSet, allowNom, seenNonnull)
		} else if alTruthy(xanTypeExprPIn(a, tmap, tparams, epSet, true, allowNom, nil)) {
			return xanOrTypeArgsP(alTail(xs), tmap, tparams, epSet, allowNom, true)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return true if any element in a list of type expressions mentions future or (future T) directly or via struct/data fields.
func xanTypeListMentionsFutureP(xs any, smap any, dmap any, visited any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xanTypeMentionsFutureP(alHead(xs), smap, dmap, visited)) {
		return true
	} else {
		return xanTypeListMentionsFutureP(alTail(xs), smap, dmap, visited)
	}
}

// Return true if any (field-name . field-type) spec mentions future or (future T) directly or transitively.
func xanFieldsMentionFutureP(fspecs any, smap any, dmap any, visited any) any {
	if (fspecs == nil) {
		return nil
	} else if alTruthy(xanTypeMentionsFutureP(alTail(alHead(fspecs)), smap, dmap, visited)) {
		return true
	} else {
		return xanFieldsMentionFutureP(alTail(fspecs), smap, dmap, visited)
	}
}

// Return true if any ADT variant field spec mentions future or (future T) directly or transitively.
func xanVariantsMentionFutureP(vs any, smap any, dmap any, visited any) any {
	if (vs == nil) {
		return nil
	} else if alTruthy(xanFieldsMentionFutureP(alTail(alHead(vs)), smap, dmap, visited)) {
		return true
	} else {
		return xanVariantsMentionFutureP(alTail(vs), smap, dmap, visited)
	}
}

// Return true if a resolved type expression mentions future or (future T) directly or through referenced struct/data fields.
func xanTypeMentionsFutureP(ty any, smap any, dmap any, visited any) any {
	if symbolp(ty) {
		if alEqual(stringDowncase(alStr(ty)), "future") {
			return true
		} else if ((!(smap == nil)) && alHas(smap, ty) && (!(alHas(visited, ty)))) {
			return xanFieldsMentionFutureP(alAt(alGet(smap, ty), 1), smap, dmap, alPut(visited, ty, true))
		} else if ((!(dmap == nil)) && alHas(dmap, ty) && (!(alHas(visited, ty)))) {
			return xanVariantsMentionFutureP(alAt(alGet(dmap, ty), 1), smap, dmap, alPut(visited, ty, true))
		} else {
			return nil
		}
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		s := stringDowncase(alStr(hd))
		if alEqual(s, "future") {
			return true
		} else if ((alEq(hd, alSym("__xan_nom")) || alEqual(s, "struct")) &&
			(xanProperListLen(ty) == 2) &&
			symbolp(alHead(alTail(ty)))) {
			return xanTypeMentionsFutureP(alHead(alTail(ty)), smap, dmap, visited)
		} else if (alEqual(s, "fn") &&
			((xanProperListLen(ty) == 3) || (xanProperListLen(ty) == 4)) &&
			alTruthy(xanProperListP(alHead(alTail(ty))))) {
			return alOr(
				xanTypeListMentionsFutureP(alHead(alTail(ty)), smap, dmap, visited),
				func() any {
					return xanTypeMentionsFutureP(nth(2, ty), smap, dmap, visited)
				},
			)
		} else if ((!(smap == nil)) && alHas(smap, hd)) {
			return alOr(
				xanTypeListMentionsFutureP(alTail(ty), smap, dmap, visited),
				func() any {
					return alAnd(
						(!(alHas(visited, hd))),
						func() any {
							return xanFieldsMentionFutureP(alAt(alGet(smap, hd), 1), smap, dmap, alPut(visited, hd, true))
						},
					)
				},
			)
		} else if ((!(dmap == nil)) && alHas(dmap, hd)) {
			return alOr(
				xanTypeListMentionsFutureP(alTail(ty), smap, dmap, visited),
				func() any {
					return alAnd(
						(!(alHas(visited, hd))),
						func() any {
							return xanVariantsMentionFutureP(alAt(alGet(dmap, hd), 1), smap, dmap, alPut(visited, hd, true))
						},
					)
				},
			)
		} else {
			return xanTypeListMentionsFutureP(alTail(ty), smap, dmap, visited)
		}
	} else {
		return nil
	}
}

// Validate that every type argument in a parameterized type list is a well-formed type expression.
func xanTypeExprListP(xs any, tmap any, tparams any, epSet any, intarg any, allowNom any, allowVal any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return alAnd(
			xanTypeExprPIn(alHead(xs), tmap, tparams, epSet, intarg, allowNom, allowVal),
			func() any {
				return xanTypeExprListP(alTail(xs), tmap, tparams, epSet, intarg, allowNom, allowVal)
			},
		)
	} else {
		return nil
	}
}

// Check syntactic well-formedness and arity of a type expression, enforcing top-level-only '!', effect scope, and return-only (values ...).
func xanTypeExprPIn(expr any, tmap any, tparams any, epSet any, intarg any, allowNom any, allowVal any) any {
	if symbolp(expr) {
		if ((expr == nil) || alEq(expr, true)) {
			return nil
		} else if alTruthy(xanSymBangP(expr)) {
			return alAnd((intarg == nil), func() any { return xanValidBangTypeP(expr) })
		} else {
			return alOr(
				((!(tparams == nil)) && alHas(tparams, expr)),
				func() any {
					return alOr(
						xanKnownPrimTypeP(expr),
						func() any {
							return ((!(tmap == nil)) && alHas(tmap, expr) && (xanTmapArity(tmap, expr) == 0))
						},
					)
				},
			)
		}
	} else if (pairp(expr) &&
		alTruthy(xanProperListP(expr)) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alEq(alHead(expr), true)))) {
		hd := alHead(expr)
		args := alTail(expr)
		s := stringDowncase(alStr(hd))
		bs := xanUnbangTypeStr(hd)
		n := xanProperListLen(args)
		if (alTruthy(allowNom) && alEq(hd, alSym("__xan_nom"))) {
			return ((n == 1) &&
				symbolp(alHead(args)) &&
				(!(alHead(args) == nil)) &&
				(!(alEq(alHead(args), true))) &&
				(!(tmap == nil)) &&
				alHas(tmap, alHead(args)) &&
				(xanTmapArity(tmap, alHead(args)) == 0))
		} else if alTruthy(xanSymBangP(hd)) {
			if (!(intarg == nil)) {
				return nil
			} else if alEqual(s, "!vec") {
				return alAnd(
					alOr(
						(n == 1),
						func() any {
							return alAnd((n == 2), func() any { return xanTylenLitP(alHead(alTail(args))) })
						},
					),
					func() any {
						return xanTypeExprPIn(alHead(args), tmap, tparams, epSet, true, allowNom, nil)
					},
				)
			} else if alEqual(s, "!map") {
				return alAnd(
					(n == 2),
					func() any {
						return xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, nil)
					},
				)
			} else if alTruthy(xanPackedVecBaseP(bs)) {
				return alAnd((n == 1), func() any { return xanTylenLitP(alHead(args)) })
			} else {
				return nil
			}
		} else if alTruthy(xanPackedVecBaseP(s)) {
			return alAnd((n == 1), func() any { return xanTylenLitP(alHead(args)) })
		} else if alEqual(s, "vec") {
			return alAnd(
				alOr(
					(n == 1),
					func() any {
						return alAnd((n == 2), func() any { return xanTylenLitP(alHead(alTail(args))) })
					},
				),
				func() any {
					return xanTypeExprPIn(alHead(args), tmap, tparams, epSet, true, allowNom, nil)
				},
			)
		} else if (alEqual(s, "list") ||
			alEqual(s, "pvec") ||
			alEqual(s, "?") ||
			alEqual(s, "future") ||
			alEqual(s, "pid")) {
			return alAnd(
				(n == 1),
				func() any {
					return xanTypeExprPIn(alHead(args), tmap, tparams, epSet, true, allowNom, nil)
				},
			)
		} else if alEqual(s, "or") {
			return alAnd((n >= 2), func() any { return xanOrTypeArgsP(args, tmap, tparams, epSet, allowNom, nil) })
		} else if (alEqual(s, "map") || alEqual(s, "pair")) {
			return alAnd(
				(n == 2),
				func() any {
					return xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, nil)
				},
			)
		} else if alEqual(s, "tuple") {
			return alAnd(
				(n >= 1),
				func() any {
					return xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, nil)
				},
			)
		} else if alEqual(s, "values") {
			return alAnd(
				allowVal,
				func() any {
					return alAnd(
						(n >= 1),
						func() any {
							return xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, nil)
						},
					)
				},
			)
		} else if alEqual(s, "struct") {
			return ((n == 1) &&
				symbolp(alHead(args)) &&
				(!(alHead(args) == nil)) &&
				(!(alEq(alHead(args), true))) &&
				(!alTruthy(xanSymBangP(alHead(args)))) &&
				(!(tmap == nil)) &&
				alHas(tmap, alHead(args)) &&
				(xanTmapArity(tmap, alHead(args)) == 0))
		} else if alEqual(s, "fn") {
			return alAnd(
				((n == 2) || (n == 3)),
				func() any {
					return alAnd(
						xanProperListP(alHead(args)),
						func() any {
							return alAnd(
								xanTypeExprListP(alHead(args), tmap, tparams, epSet, true, allowNom, nil),
								func() any {
									return alAnd(
										xanTypeExprPIn(alHead(alTail(args)), tmap, tparams, epSet, true, allowNom, true),
										func() any {
											return alOr((n == 2), func() any { return xanValidFnEffP(nth(2, args), epSet) })
										},
									)
								},
							)
						},
					)
				},
			)
		} else if ((!(tmap == nil)) && alHas(tmap, hd) && (xanTmapArity(tmap, hd) > 0)) {
			return alAnd(
				(n == xanTmapArity(tmap, hd)),
				func() any {
					return xanTypeArgsP(args, xanTmapEpflags(tmap, hd), tmap, tparams, epSet, allowNom)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Validate the arguments of a declared parameterized type, checking effect binder positions as effects
// (an in-scope !e, a concrete capability, a capability list, or nil for pure) and all others as types.
func xanTypeArgsP(args any, flags any, tmap any, tparams any, epSet any, allowNom any) any {
	if (args == nil) {
		return true
	} else if (!pairp(args)) {
		return nil
	} else if (pairp(flags) && alTruthy(alHead(flags))) {
		return alAnd(
			xanValidFnEffP(alHead(args), epSet),
			func() any {
				return xanTypeArgsP(alTail(args), alTail(flags), tmap, tparams, epSet, allowNom)
			},
		)
	} else {
		return alAnd(
			xanTypeExprPIn(alHead(args), tmap, tparams, epSet, true, allowNom, nil),
			func() any {
				return xanTypeArgsP(
					alTail(args),
					func() any { if pairp(flags) { return alTail(flags) }; return nil }(),
					tmap,
					tparams,
					epSet,
					allowNom,
				)
			},
		)
	}
}

// Check whether a raw top-level syntactic type expression is well-formed (forbidding internal __xan_nom wrappers).
func xanTypeExprP(expr any, tmap any, tparams any, epSet any, allowVal any) any {
	return xanTypeExprPIn(expr, tmap, tparams, epSet, nil, nil, allowVal)
}

// Check whether an alias-expanded type expression is well-formed, permitting internal __xan_nom nominal wrappers.
func xanTypeExprExpandedP(expr any, tmap any, tparams any, epSet any, allowVal any) any {
	return xanTypeExprPIn(expr, tmap, tparams, epSet, nil, true, allowVal)
}

// Canonicalize type expression into internal kind representation:
// 'int | 'float | 'bool | 'null | 'str | 'sym | 'slice | 'pid | (cons 'pid msg-k) | 'i64vec | 'i32vec | 'u8vec | 'f32vec | 'f64vec
// | 'vec | (cons 'vec ek) | 'pvec | (cons 'pvec ek) | 'map | (cons 'map (cons kk vk))
// | 'pair | (cons 'pair (cons ak bk)) | 'fn | (cons 'fn (cons aks rk))
// | (cons 'fn-eff (cons eff-list (cons aks rk))) | (cons 'opt inner) | (cons 'union member-ks)
// | (cons 'tuple elem-ks) | (cons 'values slot-ks)
// | 'list | (cons 'list elem-k) | (cons 'struct (cons sname args))
// | (cons 'data (cons dname args)) | (cons 'tparam sym) | 'any
// Canonicalize a list of type argument expressions into internal semantic kinds with intarg context.
func xanTypeKindListIn(xs any, smap any, dmap any, tpBind any, intarg any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		k := xanTypeKindIn(alHead(xs), smap, dmap, tpBind, intarg)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xanTypeKindListIn(alTail(xs), smap, dmap, tpBind, intarg, alCons(k, acc))
		}
	}
}

// Flatten and deduplicate union member kinds, pulling nullability into has-nil so (? T) and (or T nil) share one canonical form.
func xanFlattenUnionKinds(ks any, hasNil any, acc any) any {
	if (ks == nil) {
		return alCons(hasNil, reverse(acc))
	} else {
		k := alHead(ks)
		if alEq(k, alSym("null")) {
			return xanFlattenUnionKinds(alTail(ks), true, acc)
		} else if (pairp(k) && alEq(alHead(k), alSym("opt"))) {
			return xanFlattenUnionKinds(alCons(alTail(k), alTail(ks)), true, acc)
		} else if (pairp(k) && alEq(alHead(k), alSym("union"))) {
			return xanFlattenUnionKinds(append(alTail(k), alTail(ks)), hasNil, acc)
		} else if alTruthy(xanTypeMemberP(k, acc)) {
			return xanFlattenUnionKinds(alTail(ks), hasNil, acc)
		} else {
			return xanFlattenUnionKinds(alTail(ks), hasNil, alCons(k, acc))
		}
	}
}

// Build a canonical union, optional, or collapsed singleton semantic kind from a non-empty list of member kinds.
func xanMakeUnionKind(ks any) any {
	fr := xanFlattenUnionKinds(ks, nil, nil)
	hasNil := alHead(fr)
	ms := alTail(fr)
	if (ms == nil) {
		if alTruthy(hasNil) {
			return alSym("null")
		} else {
			return nil
		}
	} else if (alTail(ms) == nil) {
		if alTruthy(hasNil) {
			return alCons(alSym("opt"), alHead(ms))
		} else {
			return alHead(ms)
		}
	} else {
		u := alCons(alSym("union"), ms)
		if alTruthy(hasNil) {
			return alCons(alSym("opt"), u)
		} else {
			return u
		}
	}
}

// Canonicalize raw (or ...) member expressions (permitting nil members) into internal kinds for union formation.
func xanOrMemberKindsIn(xs any, smap any, dmap any, tpBind any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		x := alHead(xs)
		if (x == nil) {
			return xanOrMemberKindsIn(alTail(xs), smap, dmap, tpBind, alCons(alSym("null"), acc))
		} else {
			k := xanTypeKindIn(x, smap, dmap, tpBind, true)
			if (k == nil) {
				return alCons(nil, nil)
			} else {
				return xanOrMemberKindsIn(alTail(xs), smap, dmap, tpBind, alCons(k, acc))
			}
		}
	}
}

// Canonicalize a validated type expression into internal kind representation while enforcing top-level-only '!'.
func xanTypeKindIn(expr any, smap any, dmap any, tpBind any, intarg any) any {
	if (expr == nil) {
		return nil
	} else if symbolp(expr) {
		if ((!(tpBind == nil)) && alHas(tpBind, expr)) {
			return alGet(tpBind, expr)
		} else if alTruthy(xanSymBangP(expr)) {
			if (alTruthy(intarg) || (!alTruthy(xanValidBangTypeP(expr)))) {
				return nil
			} else {
				s := xanUnbangTypeStr(expr)
				if alEqual(s, "i64-vec") {
					return alSym("i64vec")
				} else if alEqual(s, "i32-vec") {
					return alSym("i32vec")
				} else if alEqual(s, "u8-vec") {
					return alSym("u8vec")
				} else if alEqual(s, "f32-vec") {
					return alSym("f32vec")
				} else if alEqual(s, "f64-vec") {
					return alSym("f64vec")
				} else if alEqual(s, "vec") {
					return alSym("vec")
				} else if alEqual(s, "map") {
					return alSym("map")
				} else {
					return nil
				}
			}
		} else {
			s := stringDowncase(alStr(expr))
			if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
				return alSym("int")
			} else if (alEqual(s, "f64") || alEqual(s, "float")) {
				return alSym("float")
			} else if (alEqual(s, "bool") || alEqual(s, "boolean")) {
				return alSym("bool")
			} else if (alEqual(s, "str") || alEqual(s, "string")) {
				return alSym("str")
			} else if (alEqual(s, "sym") || alEqual(s, "symbol")) {
				return alSym("sym")
			} else if alEqual(s, "slice") {
				return alSym("slice")
			} else if alEqual(s, "pid") {
				return alSym("pid")
			} else if alEqual(s, "i64-vec") {
				return alSym("i64vec")
			} else if alEqual(s, "i32-vec") {
				return alSym("i32vec")
			} else if alEqual(s, "u8-vec") {
				return alSym("u8vec")
			} else if alEqual(s, "f32-vec") {
				return alSym("f32vec")
			} else if alEqual(s, "f64-vec") {
				return alSym("f64vec")
			} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
				return alSym("vec")
			} else if alEqual(s, "pvec") {
				return alSym("pvec")
			} else if alEqual(s, "map") {
				return alSym("map")
			} else if alEqual(s, "list") {
				return alSym("list")
			} else if alEqual(s, "pair") {
				return alSym("pair")
			} else if (alEqual(s, "fn") || alEqual(s, "function")) {
				return alSym("fn")
			} else if (alEqual(s, "any") || alEqual(s, "val")) {
				return alSym("any")
			} else if alEqual(s, "future") {
				return nil
			} else if ((!(smap == nil)) && alHas(smap, expr) && (xanProperListLen(alAt(alGet(smap, expr), 0)) == 0)) {
				return alCons(alSym("struct"), alCons(expr, nil))
			} else if ((!(dmap == nil)) && alHas(dmap, expr) && (xanProperListLen(alAt(alGet(dmap, expr), 0)) == 0)) {
				return alCons(alSym("data"), alCons(expr, nil))
			} else {
				return nil
			}
		}
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		s := stringDowncase(alStr(hd))
		n := xanProperListLen(args)
		if (alEq(hd, alSym("__xan_nom")) && (n == 1) && symbolp(alHead(args))) {
			nm := alHead(args)
			if ((!(smap == nil)) && alHas(smap, nm) && (xanProperListLen(alAt(alGet(smap, nm), 0)) == 0)) {
				return alCons(alSym("struct"), alCons(nm, nil))
			} else if ((!(dmap == nil)) && alHas(dmap, nm) && (xanProperListLen(alAt(alGet(dmap, nm), 0)) == 0)) {
				return alCons(alSym("data"), alCons(nm, nil))
			} else {
				return nil
			}
		} else if alTruthy(xanSymBangP(hd)) {
			if (!(intarg == nil)) {
				return nil
			} else if (alEqual(s, "!vec") && ((n == 1) || ((n == 2) && alTruthy(xanTylenLitP(alHead(alTail(args))))))) {
				ek := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
				if (ek == nil) {
					return nil
				} else {
					return alCons(alSym("vec"), ek)
				}
			} else if (alEqual(s, "!map") && (n == 2)) {
				kk := xanTypeKindIn(nth(0, args), smap, dmap, tpBind, true)
				vk := xanTypeKindIn(nth(1, args), smap, dmap, tpBind, true)
				if ((kk == nil) || (vk == nil)) {
					return nil
				} else {
					return alCons(alSym("map"), alCons(kk, vk))
				}
			} else if (alTruthy(xanPackedVecBaseP(xanUnbangTypeStr(hd))) &&
				(n == 1) &&
				alTruthy(xanTylenLitP(alHead(args)))) {
				return xanPackedVecKind(xanUnbangTypeStr(hd))
			} else {
				return nil
			}
		} else if (alTruthy(xanPackedVecBaseP(s)) && (n == 1) && alTruthy(xanTylenLitP(alHead(args)))) {
			return xanPackedVecKind(s)
		} else if (alEqual(s, "?") && (n == 1)) {
			ik := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
			if (ik == nil) {
				return nil
			} else if (pairp(ik) && alEq(alHead(ik), alSym("opt"))) {
				return ik
			} else {
				return alCons(alSym("opt"), ik)
			}
		} else if (alEqual(s, "or") && (n >= 2)) {
			kr := xanOrMemberKindsIn(args, smap, dmap, tpBind, nil)
			if (alHead(kr) == nil) {
				return nil
			} else {
				uk := xanMakeUnionKind(alTail(kr))
				if alEq(uk, alSym("null")) {
					return nil
				} else {
					return uk
				}
			}
		} else if (alEqual(s, "pid") && (n == 1)) {
			mk := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
			if (mk == nil) {
				return nil
			} else {
				return alCons(alSym("pid"), mk)
			}
		} else if (alEqual(s, "tuple") && (n >= 1)) {
			kr := xanTypeKindListIn(args, smap, dmap, tpBind, true, nil)
			if (alHead(kr) == nil) {
				return nil
			} else {
				return alCons(alSym("tuple"), alTail(kr))
			}
		} else if (alEqual(s, "values") && (n >= 1)) {
			kr := xanTypeKindListIn(args, smap, dmap, tpBind, true, nil)
			if (alHead(kr) == nil) {
				return nil
			} else {
				return alCons(alSym("values"), alTail(kr))
			}
		} else if alEqual(s, "future") {
			return nil
		} else if (alEqual(s, "list") && (n == 1)) {
			ek := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
			if (ek == nil) {
				return nil
			} else {
				return alCons(alSym("list"), ek)
			}
		} else if (alEqual(s, "vec") && ((n == 1) || ((n == 2) && alTruthy(xanTylenLitP(alHead(alTail(args))))))) {
			ek := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
			if (ek == nil) {
				return nil
			} else {
				return alCons(alSym("vec"), ek)
			}
		} else if (alEqual(s, "pvec") && (n == 1)) {
			ek := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
			if (ek == nil) {
				return nil
			} else {
				return alCons(alSym("pvec"), ek)
			}
		} else if (alEqual(s, "map") && (n == 2)) {
			kk := xanTypeKindIn(nth(0, args), smap, dmap, tpBind, true)
			vk := xanTypeKindIn(nth(1, args), smap, dmap, tpBind, true)
			if ((kk == nil) || (vk == nil)) {
				return nil
			} else {
				return alCons(alSym("map"), alCons(kk, vk))
			}
		} else if (alEqual(s, "pair") && (n == 2)) {
			ak := xanTypeKindIn(nth(0, args), smap, dmap, tpBind, true)
			bk := xanTypeKindIn(nth(1, args), smap, dmap, tpBind, true)
			if ((ak == nil) || (bk == nil)) {
				return nil
			} else {
				return alCons(alSym("pair"), alCons(ak, bk))
			}
		} else if (alEqual(s, "fn") && ((n == 2) || (n == 3)) && alTruthy(xanProperListP(alHead(args)))) {
			akr := xanTypeKindListIn(alHead(args), smap, dmap, tpBind, true, nil)
			rk := xanTypeKindIn(alHead(alTail(args)), smap, dmap, tpBind, true)
			er := func() any { if (n == 3) { return xanNormFnEffBound(nth(2, args), tpBind) }; return alCons(true, nil) }()
			if ((alHead(akr) == nil) || (rk == nil) || (alHead(er) == nil)) {
				return nil
			} else {
				enorm := alTail(er)
				if (enorm == nil) {
					return alCons(alSym("fn"), alCons(alTail(akr), rk))
				} else {
					return alCons(alSym("fn-eff"), alCons(enorm, alCons(alTail(akr), rk)))
				}
			}
		} else if (alEqual(s, "struct") &&
			(n == 1) &&
			symbolp(alHead(args)) &&
			(!(smap == nil)) &&
			alHas(smap, alHead(args)) &&
			(xanProperListLen(alAt(alGet(smap, alHead(args)), 0)) == 0)) {
			return alCons(alSym("struct"), alCons(alHead(args), nil))
		} else if ((!(smap == nil)) &&
			alHas(smap, hd) &&
			(n > 0) &&
			(n == xanProperListLen(alAt(alGet(smap, hd), 0)))) {
			kr := xanTypeKindArgsIn(args, xanTparamEpflags(alAt(alGet(smap, hd), 0)), smap, dmap, tpBind, nil)
			if (alHead(kr) == nil) {
				return nil
			} else {
				return alCons(alSym("struct"), alCons(hd, alTail(kr)))
			}
		} else if ((!(dmap == nil)) &&
			alHas(dmap, hd) &&
			(n > 0) &&
			(n == xanProperListLen(alAt(alGet(dmap, hd), 0)))) {
			kr := xanTypeKindArgsIn(args, xanTparamEpflags(alAt(alGet(dmap, hd), 0)), smap, dmap, tpBind, nil)
			if (alHead(kr) == nil) {
				return nil
			} else {
				return alCons(alSym("data"), alCons(hd, alTail(kr)))
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Canonicalize a declared type's arguments, turning effect binder positions into opaque (eff . names) kinds so an
// impure instantiation never collapses onto the pure one, and leaving value positions as ordinary kinds.
func xanTypeKindArgsIn(args any, flags any, smap any, dmap any, tpBind any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else if (pairp(flags) && alTruthy(alHead(flags))) {
		er := xanNormFnEffBound(alHead(args), tpBind)
		if (alHead(er) == nil) {
			return alCons(nil, nil)
		} else {
			return xanTypeKindArgsIn(
				alTail(args),
				alTail(flags),
				smap,
				dmap,
				tpBind,
				alCons(alCons(alSym("eff"), alTail(er)), acc),
			)
		}
	} else {
		k := xanTypeKindIn(alHead(args), smap, dmap, tpBind, true)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xanTypeKindArgsIn(
				alTail(args),
				func() any { if pairp(flags) { return alTail(flags) }; return nil }(),
				smap,
				dmap,
				tpBind,
				alCons(k, acc),
			)
		}
	}
}

// Map a packed vector base name to its internal semantic kind.
func xanPackedVecKind(s any) any {
	if alEqual(s, "i64-vec") {
		return alSym("i64vec")
	} else if alEqual(s, "i32-vec") {
		return alSym("i32vec")
	} else if alEqual(s, "u8-vec") {
		return alSym("u8vec")
	} else if alEqual(s, "f32-vec") {
		return alSym("f32vec")
	} else if alEqual(s, "f64-vec") {
		return alSym("f64vec")
	} else {
		return nil
	}
}

// Normalize one effect token under the active type-parameter bindings: a bound effect parameter contributes the
// effects it was instantiated with, an unbound one keeps its own name, and a non-effect binding fails closed.
func xanNormFnEffTok(c any, tpBind any, acc any) any {
	if ((!(tpBind == nil)) && alHas(tpBind, c)) {
		k := alGet(tpBind, c)
		if (pairp(k) && alEq(alHead(k), alSym("eff"))) {
			return alCons(true, xanNormFnEffList(alTail(k), acc))
		} else {
			return alCons(nil, nil)
		}
	} else {
		return alCons(true, xanInsertStrSorted(stringDowncase(alStr(c)), acc))
	}
}

// Fold a validated effect-token list into a canonical effect-name list, resolving bound effect parameters.
func xanNormFnEffBoundList(xs any, tpBind any, acc any) any {
	if (xs == nil) {
		return alCons(true, acc)
	} else {
		r := xanNormFnEffTok(alHead(xs), tpBind, acc)
		if (alHead(r) == nil) {
			return alCons(nil, nil)
		} else {
			return xanNormFnEffBoundList(alTail(xs), tpBind, alTail(r))
		}
	}
}

// Canonicalize a (fn ...) effect annotation while substituting instantiated effect parameters, returning
// (ok . effect-names) so an effect parameter bound to a non-effect kind leaves the whole type unmodelled.
func xanNormFnEffBound(eff any, tpBind any) any {
	if (eff == nil) {
		return alCons(true, nil)
	} else if symbolp(eff) {
		if alEqual(stringDowncase(alStr(eff)), "!pure") {
			return alCons(true, nil)
		} else {
			return xanNormFnEffTok(eff, tpBind, nil)
		}
	} else if pairp(eff) {
		return xanNormFnEffBoundList(eff, tpBind, nil)
	} else {
		return alCons(true, nil)
	}
}

// Canonicalize a validated top-level syntactic type expression into the verifier's internal kind representation.
func xanTypeKind(expr any, smap any, dmap any, tpBind any) any {
	return xanTypeKindIn(expr, smap, dmap, tpBind, nil)
}

// Return true if a semantic kind represents any tagged vector type ('vec or (vec . elem)), excluding pvec.
func xanVecKindP(k any) any {
	return (alEq(k, alSym("vec")) || (pairp(k) && alEq(alHead(k), alSym("vec"))))
}

// Return true if a semantic kind represents any list type ('list, 'empty-list, or (list . elem)).
func xanListKindP(k any) any {
	return (alEq(k, alSym("list")) ||
		alEq(k, alSym("empty-list")) ||
		(pairp(k) && alEq(alHead(k), alSym("list"))))
}

// Return true if a semantic kind represents a nullable (? T) type.
func xanOptKindP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("opt")))
}

// Return true if a semantic kind represents a bare or parameterized pid type ('pid or (pid . M)).
func xanPidKindP(k any) any {
	return (alEq(k, alSym("pid")) || (pairp(k) && alEq(alHead(k), alSym("pid"))))
}

// Return true if a semantic kind represents a normalized union (union k1 k2 ...) type.
func xanUnionKindP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("union")))
}

// Return true if any member kind in a list is 'bool or recursively contains a top-level 'bool alternative.
func xanKindListHasBoolP(ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xanBoolOrOptBoolP(alHead(ks))) {
		return true
	} else {
		return xanKindListHasBoolP(alTail(ks))
	}
}

// Return true if any member kind in a list is 'int or contains 'int as a union/nullable alternative.
func xanKindListHasIntP(ks any) any {
	if (ks == nil) {
		return nil
	} else if (alEq(alHead(ks), alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(alHead(ks)))) {
		return true
	} else {
		return xanKindListHasIntP(alTail(ks))
	}
}

// Return true if a nullable (? ...) or union (union ...) kind admits 'int values requiring fix61 bounds at boundaries.
func xanKindOptOrUnionHasIntP(k any) any {
	if alTruthy(xanOptKindP(k)) {
		return alOr(alEq(alTail(k), alSym("int")), func() any { return xanKindOptOrUnionHasIntP(alTail(k)) })
	} else if alTruthy(xanUnionKindP(k)) {
		return xanKindListHasIntP(alTail(k))
	} else {
		return nil
	}
}

// Return true if a semantic kind represents a fixed-arity (tuple T1 ... TN) type.
func xanTupleKindP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("tuple")))
}

// Return true if a semantic kind represents a multi-value (values T1 ... TN) return type.
func xanValuesKindP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("values")))
}

// Return true if any semantic kind in a list is 'any or nests 'any inside a compound type.
func xanKindHasAnyListP(ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xanKindHasAnyP(alHead(ks))) {
		return true
	} else {
		return xanKindHasAnyListP(alTail(ks))
	}
}

// Return true if a semantic kind is 'any or nests 'any inside a container, pair, fn, opt, union, pid, tuple, values, struct, or data kind.
func xanKindHasAnyP(k any) any {
	if alEq(k, alSym("any")) {
		return true
	} else if (!pairp(k)) {
		return nil
	} else {
		tag := alHead(k)
		if (alEq(tag, alSym("list")) ||
			alEq(tag, alSym("vec")) ||
			alEq(tag, alSym("pvec")) ||
			alEq(tag, alSym("opt")) ||
			alEq(tag, alSym("pid"))) {
			return xanKindHasAnyP(alTail(k))
		} else if (alEq(tag, alSym("tuple")) || alEq(tag, alSym("values")) || alEq(tag, alSym("union"))) {
			return xanKindHasAnyListP(alTail(k))
		} else if (alEq(tag, alSym("map")) || alEq(tag, alSym("pair"))) {
			return alOr(xanKindHasAnyP(alHead(alTail(k))), func() any { return xanKindHasAnyP(alTail(alTail(k))) })
		} else if alEq(tag, alSym("fn")) {
			return alOr(
				xanKindHasAnyListP(alHead(alTail(k))),
				func() any {
					return xanKindHasAnyP(alTail(alTail(k)))
				},
			)
		} else if alEq(tag, alSym("fn-eff")) {
			return alOr(
				xanKindHasAnyListP(alHead(alTail(alTail(k)))),
				func() any {
					return xanKindHasAnyP(alTail(alTail(alTail(k))))
				},
			)
		} else if (alEq(tag, alSym("struct")) || alEq(tag, alSym("data"))) {
			return xanKindHasAnyListP(alTail(alTail(k)))
		} else {
			return nil
		}
	}
}

// Pointwise strict semantic kind compatibility over two equal-length lists of kinds.
func xanKindListCompatP(as any, es any) any {
	if ((as == nil) && (es == nil)) {
		return true
	} else if ((as == nil) || (es == nil)) {
		return nil
	} else if alTruthy(xanKindCompatP(alHead(as), alHead(es))) {
		return xanKindListCompatP(alTail(as), alTail(es))
	} else {
		return nil
	}
}

// Return true if every member kind in actual-members is compatible with expected.
func xanKindAllCompatP(actualMembers any, expected any) any {
	if (actualMembers == nil) {
		return true
	} else if alTruthy(xanKindCompatP(alHead(actualMembers), expected)) {
		return xanKindAllCompatP(alTail(actualMembers), expected)
	} else {
		return nil
	}
}

// Return true if actual is compatible with at least one member kind in expected-members.
func xanKindAnyCompatP(actual any, expectedMembers any) any {
	if (expectedMembers == nil) {
		return nil
	} else if alTruthy(xanKindCompatP(actual, alHead(expectedMembers))) {
		return true
	} else {
		return xanKindAnyCompatP(actual, alTail(expectedMembers))
	}
}

// Check strict semantic kind compatibility (rejecting any/nested-any, supporting null, (? T), (or ...), (pid M), (tuple ...), (values ...), and pure->eff fn).
func xanKindCompatP(actual any, expected any) any {
	if (alTruthy(xanKindHasAnyP(expected)) || alTruthy(xanKindHasAnyP(actual))) {
		return nil
	} else if alEqual(actual, expected) {
		return true
	} else if alTruthy(xanUnionKindP(actual)) {
		return xanKindAllCompatP(alTail(actual), expected)
	} else if (alTruthy(xanOptKindP(actual)) && alTruthy(xanUnionKindP(expected))) {
		return alAnd(
			xanKindCompatP(alTail(actual), expected),
			func() any {
				return xanKindCompatP(alSym("null"), expected)
			},
		)
	} else if alTruthy(xanUnionKindP(expected)) {
		return xanKindAnyCompatP(actual, alTail(expected))
	} else if (pairp(actual) &&
		alEq(alHead(actual), alSym("pid")) &&
		pairp(expected) &&
		alEq(alHead(expected), alSym("pid"))) {
		return alAnd(
			xanKindCompatP(alTail(actual), alTail(expected)),
			func() any {
				return xanKindCompatP(alTail(expected), alTail(actual))
			},
		)
	} else if (alEq(actual, alSym("empty-list")) && alTruthy(xanListKindP(expected))) {
		return true
	} else if (alEq(actual, alSym("null")) &&
		(alEq(expected, alSym("bool")) ||
			alTruthy(xanListKindP(expected)) ||
			alTruthy(xanOptKindP(expected)))) {
		return true
	} else if (alTruthy(xanOptKindP(expected)) && alTruthy(xanOptKindP(actual))) {
		return xanKindCompatP(alTail(actual), alTail(expected))
	} else if (alTruthy(xanOptKindP(expected)) && (!alTruthy(xanOptKindP(actual)))) {
		return xanKindCompatP(actual, alTail(expected))
	} else if (alTruthy(xanTupleKindP(actual)) && alTruthy(xanTupleKindP(expected))) {
		return xanKindListCompatP(alTail(actual), alTail(expected))
	} else if (alTruthy(xanValuesKindP(actual)) && alTruthy(xanValuesKindP(expected))) {
		return xanKindListCompatP(alTail(actual), alTail(expected))
	} else if (alTruthy(xanValuesKindP(actual)) && (xanProperListLen(alTail(actual)) == 1)) {
		return xanKindCompatP(alHead(alTail(actual)), expected)
	} else if (alTruthy(xanValuesKindP(expected)) && (xanProperListLen(alTail(expected)) == 1)) {
		return xanKindCompatP(actual, alHead(alTail(expected)))
	} else if (pairp(actual) &&
		alEq(alHead(actual), alSym("fn")) &&
		pairp(expected) &&
		alEq(alHead(expected), alSym("fn-eff"))) {
		return alEqual(alTail(actual), alTail(alTail(expected)))
	} else {
		return nil
	}
}

// True for an unvalidated (utd . K) kind.
func xanUtdP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("utd")))
}

// Strip a top-level unvalidated wrapper, leaving validated kinds unchanged.
func xanStripUtd(k any) any {
	if alTruthy(xanUtdP(k)) {
		return alTail(k)
	} else {
		return k
	}
}

// Kind of a value read from an unchecked position; opaque type parameters and 'any are left unchanged.
func xanUtdKind(k any) any {
	if ((k == nil) || alEq(k, alSym("any")) || alTruthy(xanUtdP(k))) {
		return k
	} else if (pairp(k) && alEq(alHead(k), alSym("tparam"))) {
		return k
	} else {
		return alCons(alSym("utd"), k)
	}
}

// True for an unvalidated int, which may hold a BigInt, a float, nil or any other value at runtime.
func xanUtdIntP(k any) any {
	return alAnd(xanUtdP(k), func() any { return alEq(alTail(k), alSym("int")) })
}

// True for a canonical bool, literal nil, or unvalidated bool, usable only in truthiness positions.
func xanBoolishKindP(k any) any {
	return alOr(
		alEq(k, alSym("bool")),
		func() any {
			return alOr(
				alEq(k, alSym("null")),
				func() any {
					return alAnd(xanUtdP(k), func() any { return alEq(alTail(k), alSym("bool")) })
				},
			)
		},
	)
}

// True for bool, (? bool), or any union/nullable containing bool, none of which are canonicalized at runtime boundaries (V-04).
func xanBoolOrOptBoolP(k any) any {
	if alEq(k, alSym("bool")) {
		return true
	} else if alTruthy(xanOptKindP(k)) {
		return xanBoolOrOptBoolP(alTail(k))
	} else if alTruthy(xanUnionKindP(k)) {
		return xanKindListHasBoolP(alTail(k))
	} else {
		return nil
	}
}

// Unwrap a 1-arg (values T) kind to T while leaving multi-value (values T1 T2 ...) and non-values kinds intact.
func xanUnwrapSingleVal(k any) any {
	if (alTruthy(xanValuesKindP(k)) && (xanProperListLen(alTail(k)) == 1)) {
		return alHead(alTail(k))
	} else {
		return k
	}
}

// True for a multi-value (values T1 T2 ...) kind with 2 or more slots.
func xanMultiValuesKindP(k any) any {
	return alAnd(xanValuesKindP(k), func() any { return (xanProperListLen(alTail(k)) >= 2) })
}

// Pointwise runtime-guarded kind compatibility across equal-length lists of slot kinds.
func xanKindGuardListCompatP(as any, es any, allowBool any) any {
	if ((as == nil) && (es == nil)) {
		return true
	} else if ((as == nil) || (es == nil)) {
		return nil
	} else if alTruthy(xanKindGuardCompatP(alHead(as), alHead(es), allowBool)) {
		return xanKindGuardListCompatP(alTail(as), alTail(es), allowBool)
	} else {
		return nil
	}
}

// Kind compatibility at a runtime-checked boundary (call arg, ctor/updater field, result): the guard re-validates
// the top-level shape, so (utd . K) passes where K is expected; unvalidated bool/(? bool) pass only with allow-bool,
// and unvalidated tuples or non-bool values into (? T) fail closed to prevent V-01/V-02/V-05 laundering.
func xanKindGuardCompatP(actual any, expected any, allowBool any) any {
	if alTruthy(xanKindCompatP(actual, expected)) {
		return true
	} else if (alTruthy(xanValuesKindP(actual)) && alTruthy(xanValuesKindP(expected))) {
		return xanKindGuardListCompatP(alTail(actual), alTail(expected), allowBool)
	} else if (alTruthy(xanValuesKindP(actual)) && (xanProperListLen(alTail(actual)) == 1)) {
		return xanKindGuardCompatP(alHead(alTail(actual)), expected, allowBool)
	} else if (alTruthy(xanValuesKindP(expected)) && (xanProperListLen(alTail(expected)) == 1)) {
		return xanKindGuardCompatP(actual, alHead(alTail(expected)), allowBool)
	} else if (alTruthy(xanUtdP(actual)) && (!alTruthy(xanUtdP(expected)))) {
		inner := alTail(actual)
		if alTruthy(xanTupleKindP(inner)) {
			return nil
		} else if alTruthy(xanOptKindP(expected)) {
			return alAnd(
				allowBool,
				func() any {
					return alAnd(
						xanBoolOrOptBoolP(expected),
						func() any {
							return alAnd(
								alOr(alEq(inner, alSym("bool")), func() any { return xanBoolOrOptBoolP(inner) }),
								func() any {
									return xanKindCompatP(inner, expected)
								},
							)
						},
					)
				},
			)
		} else if alTruthy(xanUnionKindP(expected)) {
			return alAnd(
				allowBool,
				func() any {
					return alAnd(
						xanBoolOrOptBoolP(expected),
						func() any {
							return alAnd(
								alOr(alEq(inner, alSym("bool")), func() any { return xanBoolOrOptBoolP(inner) }),
								func() any {
									return xanKindCompatP(inner, expected)
								},
							)
						},
					)
				},
			)
		} else {
			return alAnd(
				alOr(allowBool, func() any { return (!(alEq(inner, alSym("bool")))) }),
				func() any {
					return xanKindCompatP(inner, expected)
				},
			)
		}
	} else {
		return nil
	}
}

// First pass: collect type arities (tmap: sym -> arity) and raw type aliases (amap: sym -> (vec tparams target)),
// rejecting case-insensitive duplicate type names across struct, data, and type declarations.
func xanCollectTypeArities(forms any, tmap any, amap any, anames any, seenLow any) any {
	if (forms == nil) {
		return alCons(true, []any{tmap, amap, reverse(anames)})
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xanProperListP(f)) && symbolp(alHead(f))) {
			hd := alHead(f)
			if (alEq(hd, alSym("struct")) || alEq(hd, alSym("defstruct")) || alEq(hd, alSym("data"))) {
				if (xanProperListLen(f) < 2) {
					return alCons(nil, alCat("Malformed ", alStr(hd), " declaration"))
				} else {
					hdr := xanParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return xanErrCat("Malformed header in ", alStr(hd))
					} else {
						tn := alHead(hdr)
						tps := alTail(hdr)
						tlow := stringDowncase(alStr(tn))
						ar := xanTmapEntry(tps)
						if (alTruthy(xanSymBangP(tn)) ||
							alTruthy(xanHasSlashP(alStr(tn))) ||
							alTruthy(xanReservedOpP(tn)) ||
							alTruthy(xanBuiltinTypeNameP(tlow))) {
							return alCons(nil, alCat("Cannot redefine reserved type/op '", alStr(tn), "'"))
						} else if (alHas(tmap, tn) || alHas(seenLow, tlow)) {
							return alCons(nil, alCat("Duplicate type declaration '", alStr(tn), "'"))
						} else {
							return xanLetOk(
								(_tc(xanValidateTparams(tps, alCat(alStr(hd), " ", alStr(tn)))))(),
								xanCollectTypeArities(
									alTail(forms),
									alPut(tmap, tn, ar),
									amap,
									anames,
									alPut(seenLow, tlow, true),
								),
							)
						}
					}
				}
			} else if alEq(hd, alSym("type")) {
				if (!(xanProperListLen(f) == 3)) {
					return alCons(nil, "Malformed type alias declaration")
				} else {
					hdr := xanParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return alCons(nil, "Malformed header in type alias")
					} else {
						tn := alHead(hdr)
						tps := alTail(hdr)
						tlow := stringDowncase(alStr(tn))
						ar := xanTmapEntry(tps)
						if (alTruthy(xanSymBangP(tn)) ||
							alTruthy(xanHasSlashP(alStr(tn))) ||
							alTruthy(xanReservedOpP(tn)) ||
							alTruthy(xanBuiltinTypeNameP(tlow))) {
							return alCons(nil, alCat("Cannot redefine reserved type/op '", alStr(tn), "'"))
						} else if (alHas(tmap, tn) || alHas(seenLow, tlow)) {
							return alCons(nil, alCat("Duplicate type declaration '", alStr(tn), "'"))
						} else {
							return xanLetOk(
								(_tc(xanValidateTparams(tps, alCat("type ", alStr(tn)))))(),
								xanCollectTypeArities(
									alTail(forms),
									alPut(tmap, tn, ar),
									alPut(amap, tn, []any{tps, nth(2, f)}),
									alCons(tn, anames),
									alPut(seenLow, tlow, true),
								),
							)
						}
					}
				}
			} else {
				return xanCollectTypeArities(alTail(forms), tmap, amap, anames, seenLow)
			}
		} else {
			return xanCollectTypeArities(alTail(forms), tmap, amap, anames, seenLow)
		}
	}
}

// Tail-recursively count AST nodes in a type expression up to a cap to prevent exponential alias blowup.
func xanTypeNodeCountLoop(stk any, cnt any, cap_2 any) any {
	if (cnt > cap_2) {
		return cnt
	} else if (stk == nil) {
		return cnt
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if pairp(e) {
			return xanTypeNodeCountLoop(alCons(alHead(e), alCons(alTail(e), rem)), alWrap((cnt + 1)), cap_2)
		} else {
			return xanTypeNodeCountLoop(rem, alWrap((cnt + 1)), cap_2)
		}
	}
}

// Return true if a type expression stays within the 2048-node expansion size bound.
func xanTypeSizeOkP(ty any) any {
	return (xanTypeNodeCountLoop([]any{ty}, 0, 2048) <= 2048)
}

// Substitute formal type parameters across a list of type expressions.
func xanSubstTypeList(xs any, subst any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xanSubstTypeList(alTail(xs), subst, alCons(xanSubstType(alHead(xs), subst), acc))
	}
}

// Substitute effect parameters inside a (fn ... eff) annotation, splicing a capability list and dropping a pure
// argument, so instantiating an effect-parameterized alias rewrites !e to the effect actually supplied.
func xanSubstEffList(xs any, subst any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		e := alHead(xs)
		r := func() any { if symbolp(e) { return alMapGetOr(subst, e, e) }; return e }()
		if (r == nil) {
			return xanSubstEffList(alTail(xs), subst, acc)
		} else if (pairp(r) && alTruthy(xanProperListP(r))) {
			return xanSubstEffList(alTail(xs), subst, xanRevAppend(r, acc))
		} else {
			return xanSubstEffList(alTail(xs), subst, alCons(r, acc))
		}
	}
}

// Substitute effect parameters in a function type's effect annotation (a bare token or a capability list).
func xanSubstEff(eff any, subst any) any {
	if (eff == nil) {
		return nil
	} else if symbolp(eff) {
		return alMapGetOr(subst, eff, eff)
	} else if (pairp(eff) && alTruthy(xanProperListP(eff))) {
		return xanSubstEffList(eff, subst, nil)
	} else {
		return eff
	}
}

// Capture-avoiding substitution of type parameter bindings into a normalized alias target expression.
func xanSubstType(ty any, subst any) any {
	if symbolp(ty) {
		return alMapGetOr(subst, ty, ty)
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		hs := stringDowncase(alStr(hd))
		n := xanProperListLen(ty)
		if (alEq(hd, alSym("__xan_nom")) || alEqual(hs, "struct")) {
			return ty
		} else if (alEqual(hs, "?") && (n == 2)) {
			return xanCollapseOptType(xanSubstType(alHead(alTail(ty)), subst))
		} else if (alEqual(hs, "or") && (n >= 3)) {
			sargs := xanSubstTypeList(alTail(ty), subst, nil)
			nr := xanNormalizeOrType(sargs)
			if alTruthy(alHead(nr)) {
				return alTail(nr)
			} else {
				return alCons(alSym("or"), sargs)
			}
		} else if (alEqual(hs, "fn") && ((n == 3) || (n == 4)) && alTruthy(xanProperListP(alHead(alTail(ty))))) {
			ps := xanSubstTypeList(alHead(alTail(ty)), subst, nil)
			rt := xanSubstType(nth(2, ty), subst)
			if (n == 4) {
				return []any{alSym("fn"), ps, rt, xanSubstEff(nth(3, ty), subst)}
			} else {
				return []any{alSym("fn"), ps, rt}
			}
		} else {
			return alCons(hd, xanSubstTypeList(alTail(ty), subst, nil))
		}
	} else {
		return ty
	}
}

// Normalize a list of type argument expressions against the alias DAG during cycle detection.
func xanNormTypeExprList(xs any, tmap any, amap any, tpSet any, visiting any, normMap any, acc any) any {
	if (xs == nil) {
		return alCons(true, alCons(reverse(acc), normMap))
	} else {
		return xanLetOk(
			(r(xanNormTypeExpr(alHead(xs), tmap, amap, tpSet, visiting, normMap)))(),
			xanNormTypeExprList(alTail(xs), tmap, amap, tpSet, visiting, alTail(r), alCons(alHead(r), acc)),
		)
	}
}

// Expand all type alias references within a type expression while detecting alias cycles via DFS,
// wrapping 0-arity nominal struct/data references in (__xan_nom S) so outer type parameters never capture them.
func xanNormTypeExpr(ty any, tmap any, amap any, tpSet any, visiting any, normMap any) any {
	if symbolp(ty) {
		if ((!(tpSet == nil)) && alHas(tpSet, ty)) {
			return alCons(true, alCons(ty, normMap))
		} else if alHas(amap, ty) {
			return xanLetOk(
				(nm1(xanNormOneAlias(ty, tmap, amap, visiting, normMap)))(),
				func() any {
					narec := alGet(nm1, ty)
					atps := alAt(narec, 0)
					anorm := alAt(narec, 1)
					if (!(atps == nil)) {
						return alCons(nil, alCat("Type alias '", alStr(ty), "' expects ", alStr(xanProperListLen(atps)), " type argument(s)"))
					} else {
						return alCons(true, alCons(anorm, nm1))
					}
				}(),
			)
		} else if ((!(tmap == nil)) && alHas(tmap, ty) && (xanTmapArity(tmap, ty) == 0)) {
			return alCons(true, alCons([]any{alSym("__xan_nom"), ty}, normMap))
		} else {
			return alCons(true, alCons(ty, normMap))
		}
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		hs := stringDowncase(alStr(hd))
		args := alTail(ty)
		n := xanProperListLen(ty)
		if (alEqual(hs, "?") && (n == 2)) {
			return xanLetOk(
				(ir(xanNormTypeExpr(alHead(args), tmap, amap, tpSet, visiting, normMap)))(),
				alCons(true, alCons(xanCollapseOptType(alHead(ir)), alTail(ir))),
			)
		} else if (alEqual(hs, "or") && (n >= 3)) {
			return xanLetOk(
				(ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, normMap, nil)))(nr(xanNormalizeOrType(alHead(ar)))),
				alCons(true, alCons(nr, alTail(ar))),
			)
		} else if (alEqual(hs, "fn") && ((n == 3) || (n == 4)) && alTruthy(xanProperListP(alHead(args)))) {
			return xanLetOk(
				(pr(xanNormTypeExprList(alHead(args), tmap, amap, tpSet, visiting, normMap, nil)))(rr(xanNormTypeExpr(alHead(alTail(args)), tmap, amap, tpSet, visiting, alTail(pr)))),
				alCons(true, alCons(func() any { if (n == 4) { return []any{alSym("fn"), alHead(pr), alHead(rr), nth(3, ty)} }; return []any{alSym("fn"), alHead(pr), alHead(rr)} }(), alTail(rr))),
			)
		} else if (alEqual(hs, "struct") && (n == 2) && symbolp(alHead(args))) {
			return xanLetOk(
				(sr(xanNormTypeExpr(alHead(args), tmap, amap, nil, visiting, normMap)))(),
				func() any {
					sraw := alHead(sr)
					sarg := func() any { if (pairp(sraw) && (xanProperListLen(sraw) == 2) && alEq(alHead(sraw), alSym("__xan_nom"))) { return alHead(alTail(sraw)) }; return sraw }()
					return alCons(true, alCons([]any{alSym("struct"), sarg}, alTail(sr)))
				}(),
			)
		} else if alHas(amap, hd) {
			return xanLetOk(
				(nm1(xanNormOneAlias(hd, tmap, amap, visiting, normMap)))(ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, nm1, nil))),
				func() any {
					expArgs := alHead(ar)
					nm2 := alTail(ar)
					narec := alGet(nm2, hd)
					atps := alAt(narec, 0)
					anorm := alAt(narec, 1)
					if (!(xanProperListLen(expArgs) == xanProperListLen(atps))) {
						return alCons(nil, alCat("Type alias '", alStr(hd), "' arity mismatch"))
					} else {
						inst := xanSubstType(anorm, xanBindTparams(atps, expArgs, map[any]any{}))
						if (!alTruthy(xanTypeSizeOkP(inst))) {
							return alCons(nil, alCat("Type alias expansion size limit exceeded for '", alStr(hd), "'"))
						} else {
							return alCons(true, alCons(inst, nm2))
						}
					}
				}(),
			)
		} else {
			return xanLetOk(
				(ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, normMap, nil)))(),
				alCons(true, alCons(alCons(hd, alHead(ar)), alTail(ar))),
			)
		}
	} else {
		return alCons(true, alCons(ty, normMap))
	}
}

// Normalize one type alias via memoized DFS, rejecting direct, mutual, parameterized, and nested cycles.
func xanNormOneAlias(an any, tmap any, amap any, visiting any, normMap any) any {
	if alHas(visiting, an) {
		return alCons(nil, alCat("Cyclic type alias involving '", alStr(an), "'"))
	} else if alHas(normMap, an) {
		return alCons(true, normMap)
	} else {
		arec := alGet(amap, an)
		tps := alAt(arec, 0)
		target := alAt(arec, 1)
		tpSet := xanModBindSyms(tps, map[any]any{})
		return xanLetOk(
			(er(xanNormTypeExpr(target, tmap, amap, tpSet, alPut(visiting, an, true), normMap)))(),
			func() any {
				ntgt := alHead(er)
				nm1 := alTail(er)
				if (!alTruthy(xanTypeSizeOkP(ntgt))) {
					return alCons(nil, alCat("Type alias expansion size limit exceeded for '", alStr(an), "'"))
				} else if (!(alTruthy(xanTypeExprExpandedP(ntgt, tmap, tpSet, tpSet, true)))) {
					return alCons(nil, alCat("Invalid expanded target type in type alias '", alStr(an), "': ", alStr(ntgt)))
				} else {
					return alCons(true, alPut(nm1, an, []any{tps, ntgt}))
				}
			}(),
		)
	}
}

// Verify syntactic well-formedness and arity of every declared type alias target before DAG normalization.
func xanCheckAliasTargets(anames any, tmap any, amap any) any {
	if (anames == nil) {
		return alCons(true, nil)
	} else {
		an := alHead(anames)
		arec := alGet(amap, an)
		tps := alAt(arec, 0)
		target := alAt(arec, 1)
		tpSet := xanModBindSyms(tps, map[any]any{})
		if (!(alTruthy(xanTypeExprP(target, tmap, tpSet, tpSet, true)))) {
			return alCons(nil, alCat("Invalid target type in type alias '", alStr(an), "': ", alStr(target)))
		} else {
			return xanCheckAliasTargets(alTail(anames), tmap, amap)
		}
	}
}

// Normalize all declared type aliases into an alias-free DAG map, rejecting any cycle.
func xanNormAllAliases(anames any, tmap any, amap any, normMap any) any {
	if (anames == nil) {
		return alCons(true, normMap)
	} else {
		return xanLetOk(
			(nm1(xanNormOneAlias(alHead(anames), tmap, amap, map[any]any{}, normMap)))(),
			xanNormAllAliases(alTail(anames), tmap, amap, nm1),
		)
	}
}

// Validate all type alias targets, reject all cycles, and return the normalized alias-expansion map.
func xanValidateAndNormAliases(anames any, tmap any, amap any) any {
	if (anames == nil) {
		return alCons(true, map[any]any{})
	} else {
		return xanLetOk(
			(_chk(xanCheckAliasTargets(anames, tmap, amap)))(),
			xanNormAllAliases(anames, tmap, amap, map[any]any{}),
		)
	}
}

// Expand normalized type aliases across a list of type expressions.
func xanExpandTypeList(xs any, normAmap any, tpSet any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanExpandType(alHead(xs), normAmap, tpSet)))(),
			xanExpandTypeList(alTail(xs), normAmap, tpSet, alCons(r, acc)),
		)
	}
}

// Expand all normalized type aliases in a type expression with capture-avoiding substitution and size cap.
func xanExpandType(ty any, normAmap any, tpSet any) any {
	if symbolp(ty) {
		if ((!(tpSet == nil)) && alHas(tpSet, ty)) {
			return alCons(true, ty)
		} else if alHas(normAmap, ty) {
			narec := alGet(normAmap, ty)
			atps := alAt(narec, 0)
			anorm := alAt(narec, 1)
			if (!(atps == nil)) {
				return alCons(nil, alCat("Type alias '", alStr(ty), "' expects ", alStr(xanProperListLen(atps)), " type argument(s)"))
			} else {
				return alCons(true, anorm)
			}
		} else {
			return alCons(true, ty)
		}
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		hs := stringDowncase(alStr(hd))
		args := alTail(ty)
		n := xanProperListLen(ty)
		if alEq(hd, alSym("__xan_nom")) {
			return alCons(true, ty)
		} else if (alEqual(hs, "?") && (n == 2)) {
			return xanLetOk(
				(ir(xanExpandType(alHead(args), normAmap, tpSet)))(),
				alCons(true, xanCollapseOptType(ir)),
			)
		} else if (alEqual(hs, "or") && (n >= 3)) {
			return xanLetOk(
				(eargs(xanExpandTypeList(args, normAmap, tpSet, nil)))(nr(xanNormalizeOrType(eargs))),
				alCons(true, nr),
			)
		} else if (alEqual(hs, "fn") && ((n == 3) || (n == 4)) && alTruthy(xanProperListP(alHead(args)))) {
			return xanLetOk(
				(pr(xanExpandTypeList(alHead(args), normAmap, tpSet, nil)))(rr(xanExpandType(alHead(alTail(args)), normAmap, tpSet))),
				alCons(true, func() any { if (n == 4) { return []any{alSym("fn"), pr, rr, nth(3, ty)} }; return []any{alSym("fn"), pr, rr} }()),
			)
		} else if (alEqual(hs, "struct") && (n == 2) && symbolp(alHead(args))) {
			return xanLetOk(
				(sr(xanExpandType(alHead(args), normAmap, nil)))(),
				func() any {
					sarg := func() any { if (pairp(sr) && (xanProperListLen(sr) == 2) && alEq(alHead(sr), alSym("__xan_nom"))) { return alHead(alTail(sr)) }; return sr }()
					return alCons(true, []any{alSym("struct"), sarg})
				}(),
			)
		} else if alHas(normAmap, hd) {
			return xanLetOk(
				(expArgs(xanExpandTypeList(args, normAmap, tpSet, nil)))(),
				func() any {
					narec := alGet(normAmap, hd)
					atps := alAt(narec, 0)
					anorm := alAt(narec, 1)
					if (!(xanProperListLen(expArgs) == xanProperListLen(atps))) {
						return alCons(nil, alCat("Type alias '", alStr(hd), "' arity mismatch"))
					} else {
						inst := xanSubstType(anorm, xanBindTparams(atps, expArgs, map[any]any{}))
						if (!alTruthy(xanTypeSizeOkP(inst))) {
							return alCons(nil, alCat("Type alias expansion size limit exceeded for '", alStr(hd), "'"))
						} else {
							return alCons(true, inst)
						}
					}
				}(),
			)
		} else {
			return xanLetOk(
				(expArgs(xanExpandTypeList(args, normAmap, tpSet, nil)))(),
				alCons(true, alCons(hd, expArgs)),
			)
		}
	} else {
		return alCons(true, ty)
	}
}

// Return true if a type expression is a length-indexed vector form such as (i64-vec N), (!u8-vec N) or (vec T N).
func xanTylenIndexedP(ty any) any {
	return alAnd(
		pairp(ty),
		func() any {
			return alAnd(
				xanProperListP(ty),
				func() any {
					return alAnd(
						symbolp(alHead(ty)),
						func() any {
							return func() any {
								bs := xanUnbangTypeStr(alHead(ty))
								n := xanProperListLen(alTail(ty))
								return alOr(
									alAnd(
										alEqual(bs, "vec"),
										func() any {
											return alAnd((n == 2), func() any { return xanTylenLitP(nth(2, ty)) })
										},
									),
									func() any {
										return alAnd(
											xanPackedVecBaseP(bs),
											func() any {
												return alAnd((n == 1), func() any { return xanTylenLitP(alHead(alTail(ty))) })
											},
										)
									},
								)
							}()
						},
					)
				},
			)
		},
	)
}

// Walk every cons cell of a type expression looking for a length index the verifier would not discharge.
func xanTylenFreeLoop(stk any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xanTylenFreeLoop(rem)
		} else if alTruthy(xanTylenIndexedP(e)) {
			return nil
		} else {
			return xanTylenFreeLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		}
	}
}

// Recognize a length index whose base carries no modelled length builtin, which today is exactly the float-lane
// packed vectors (`(f64-vec N)`, `(f32-vec N)`, and their `!`-unique spellings). The verifier models no float lanes,
// so such an index can never become a checked obligation and must fail closed instead of passing vacuously.
func xanTylenUnmodelledP(ty any) any {
	return alAnd(
		xanTylenIndexedP(ty),
		func() any {
			return (xanTylenLenOp(xanUnbangTypeStr(alHead(ty))) == nil)
		},
	)
}

// Walk every cons cell of a type expression looking for a length index on unmodelled float lanes, so the rejection
// names its real cause instead of the generic unchecked-index message.
func xanTylenUnmodelledLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xanTylenUnmodelledLoop(rem)
		} else if alTruthy(xanTylenUnmodelledP(e)) {
			return true
		} else {
			return xanTylenUnmodelledLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		}
	}
}

// True when a type expression nowhere carries a length index the verifier cannot model.
func xanTylenModelledOkP(ty any) any {
	return (xanTylenUnmodelledLoop([]any{ty}) == nil)
}

// Enforce that a length index appears only where the verifier turns it into a checked obligation: the top level of
// a parameter type (implicit requires) or of a def return type (implicit ensures), and only on a base whose length
// the verifier models. Everywhere else it fails closed, so no field, variant, binder, nested annotation or
// unmodelled float lane can assert a length nothing proves. In an effectful signature the index is inert:
// effectful bodies raise no VCs and pure code cannot call them, so nothing assumes it.
func xanTylenPosOkP(ty any, allowTop any) any {
	if (alTruthy(allowTop) && alTruthy(xanTylenIndexedP(ty)) && (!alTruthy(xanTylenUnmodelledP(ty)))) {
		return xanTylenFreeLoop([]any{alTail(ty)})
	} else {
		return xanTylenFreeLoop([]any{ty})
	}
}

// Validate a raw value-position type expression (forbidding top-level (values ...)), expand aliases, and re-validate,
// admitting a top-level length index only where the caller discharges it.
func xanResolveTypeExprIn(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any, allowLen any) any {
	if (!(alTruthy(xanTypeExprP(ty, tmap, tpSet, epSet, nil)))) {
		return alCons(nil, alCat("Invalid type in ", ctx, ": ", alStr(ty)))
	} else {
		return xanLetOk(
			(exp(xanExpandType(ty, normAmap, tpSet)))(),
			func() any {
				if (!(alTruthy(xanTypeExprExpandedP(exp, tmap, tpSet, epSet, nil)))) {
					return alCons(nil, alCat("Invalid expanded type in ", ctx, ": ", alStr(exp)))
				} else if (!alTruthy(xanTylenModelledOkP(exp))) {
					return alCons(nil, alCat("Unmodelled float-lane length index in ", ctx, ": ", alStr(exp)))
				} else if (!(alTruthy(xanTylenPosOkP(exp, allowLen)))) {
					return alCons(nil, alCat("Unchecked vector length index in ", ctx, ": ", alStr(exp)))
				} else {
					return alCons(true, exp)
				}
			}(),
		)
	}
}

// Validate a value-position type expression, rejecting every length index because nothing discharges it here.
func xanResolveTypeExpr(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any) any {
	return xanResolveTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, nil)
}

// Validate a function parameter type, where a top-level length index becomes an implicit requires.
func xanResolveParamTypeExpr(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any) any {
	return xanResolveTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, true)
}

// Validate a raw return-position type expression (permitting top-level (values ...)), expand aliases, and re-validate,
// admitting a top-level length index only where the caller discharges it.
func xanResolveRetTypeExprIn(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any, allowLen any) any {
	if (!(alTruthy(xanTypeExprP(ty, tmap, tpSet, epSet, true)))) {
		return alCons(nil, alCat("Invalid return type in ", ctx, ": ", alStr(ty)))
	} else {
		return xanLetOk(
			(exp(xanExpandType(ty, normAmap, tpSet)))(),
			func() any {
				if (!(alTruthy(xanTypeExprExpandedP(exp, tmap, tpSet, epSet, true)))) {
					return alCons(nil, alCat("Invalid expanded return type in ", ctx, ": ", alStr(exp)))
				} else if (!alTruthy(xanTylenModelledOkP(exp))) {
					return alCons(nil, alCat("Unmodelled float-lane length index in ", ctx, ": ", alStr(exp)))
				} else if (!(alTruthy(xanTylenPosOkP(exp, allowLen)))) {
					return alCons(nil, alCat("Unchecked vector length index in ", ctx, ": ", alStr(exp)))
				} else {
					return alCons(true, exp)
				}
			}(),
		)
	}
}

// Validate a return-position type expression, rejecting every length index because nothing discharges it here.
func xanResolveRetTypeExpr(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any) any {
	return xanResolveRetTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, nil)
}

// Validate a def/defun return type, where a top-level length index becomes an implicit ensures on result.
func xanResolveDefRetTypeExpr(ty any, tmap any, normAmap any, tpSet any, epSet any, ctx any) any {
	return xanResolveRetTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, true)
}

// Verify that a list of binder/parameter/type-param symbols contains only valid, non-duplicate identifiers.
func xanCheckUniqueSyms(syms any, seen any, ctx any) any {
	if (syms == nil) {
		return alCons(true, nil)
	} else {
		s := alHead(syms)
		if ((!symbolp(s)) || (s == nil) || alEq(s, true)) {
			return alCons(nil, alCat("Invalid binder in ", ctx, ": ", alStr(s)))
		} else if alHas(seen, s) {
			return alCons(nil, alCat("Duplicate binder '", alStr(s), "' in ", ctx))
		} else {
			return xanCheckUniqueSyms(alTail(syms), alPut(seen, s, true), ctx)
		}
	}
}

// Parse and validate (name type) field specifications for a struct or ADT variant, expanding type aliases.
func xanParseFieldSpecs(fs any, tmap any, normAmap any, tpSet any, ctx any, seen any, acc any) any {
	if (fs == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(fs)
		if (!(pairp(f) &&
			(xanProperListLen(f) == 2) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			(!(alEq(alHead(f), true))))) {
			return xanErrCat("Malformed field spec in ", ctx)
		} else {
			fnm := alHead(f)
			fty := alHead(alTail(f))
			if alHas(seen, fnm) {
				return alCons(nil, alCat("Duplicate field '", alStr(fnm), "' in ", ctx))
			} else {
				return xanLetOk(
					(ef(xanResolveTypeExpr(fty, tmap, normAmap, tpSet, tpSet, ctx)))(),
					xanParseFieldSpecs(
						alTail(fs),
						tmap,
						normAmap,
						tpSet,
						ctx,
						alPut(seen, fnm, true),
						alCons(alCons(fnm, ef), acc),
					),
				)
			}
		}
	}
}

// Parse ADT variant declarations, checking uniqueness, builtin shadowing, and alias-expanded field types.
func xanParseDataVariants(dname any, vs any, tmap any, normAmap any, tpSet any, vmap any, acc any) any {
	if (vs == nil) {
		return alCons(true, alCons(reverse(acc), vmap))
	} else {
		v := alHead(vs)
		if (symbolp(v) && (!(v == nil)) && (!(alEq(v, true)))) {
			if alTruthy(xanReservedOpP(v)) {
				return alCons(nil, alCat("Data variant cannot shadow builtin '", alStr(v), "'"))
			} else if alHas(vmap, v) {
				return alCons(nil, alCat("Duplicate data variant '", alStr(v), "'"))
			} else {
				vrec := []any{dname, v, nil}
				return xanParseDataVariants(
					dname,
					alTail(vs),
					tmap,
					normAmap,
					tpSet,
					alPut(vmap, v, vrec),
					alCons(alCons(v, nil), acc),
				)
			}
		} else if (pairp(v) &&
			alTruthy(xanProperListP(v)) &&
			symbolp(alHead(v)) &&
			(!(alHead(v) == nil)) &&
			(!(alEq(alHead(v), true)))) {
			vn := alHead(v)
			if alTruthy(xanReservedOpP(vn)) {
				return alCons(nil, alCat("Data variant cannot shadow builtin '", alStr(vn), "'"))
			} else if alHas(vmap, vn) {
				return alCons(nil, alCat("Duplicate data variant '", alStr(vn), "'"))
			} else {
				return xanLetOk(
					(fr(
						xanParseFieldSpecs(
							alTail(v),
							tmap,
							normAmap,
							tpSet,
							alCat("variant ", alStr(vn)),
							map[any]any{},
							nil,
						),
					))(),
					func() any {
						vrec := []any{dname, vn, fr}
						return xanParseDataVariants(
							dname,
							alTail(vs),
							tmap,
							normAmap,
							tpSet,
							alPut(vmap, vn, vrec),
							alCons(alCons(vn, fr), acc),
						)
					}(),
				)
			}
		} else {
			return xanErrCat("Malformed variant in data ", alStr(dname))
		}
	}
}

// Detect cyclic struct definitions (struct A -> struct B -> struct A), respecting bound type parameters and __xan_nom refs.
func xanTypeStructRefs(ty any, smap any, tpSet any, acc any) any {
	if symbolp(ty) {
		if (((tpSet == nil) || (!(alHas(tpSet, ty)))) && alHas(smap, ty)) {
			return alCons(ty, acc)
		} else {
			return acc
		}
	} else if (pairp(ty) && alTruthy(xanProperListP(ty))) {
		hd := alHead(ty)
		if (symbolp(hd) && (alEq(hd, alSym("__xan_nom")) || alEqual(stringDowncase(alStr(hd)), "struct"))) {
			return xanTypeStructRefsList(alTail(ty), smap, nil, acc)
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "fn") &&
			((xanProperListLen(ty) == 3) || (xanProperListLen(ty) == 4)) &&
			alTruthy(xanProperListP(alHead(alTail(ty))))) {
			return xanTypeStructRefs(
				nth(2, ty),
				smap,
				tpSet,
				xanTypeStructRefsList(alHead(alTail(ty)), smap, tpSet, acc),
			)
		} else {
			acc1 := func() any { if (symbolp(hd) && alHas(smap, hd)) { return alCons(hd, acc) }; return acc }()
			return xanTypeStructRefsList(alTail(ty), smap, tpSet, acc1)
		}
	} else {
		return acc
	}
}

// Collect struct names referenced across a list of type expressions for cycle detection.
func xanTypeStructRefsList(xs any, smap any, tpSet any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xanTypeStructRefsList(alTail(xs), smap, tpSet, xanTypeStructRefs(alHead(xs), smap, tpSet, acc))
	}
}

// Collect all struct names referenced in a struct's field types.
func xanStructFieldsRefs(fields any, smap any, tpSet any, acc any) any {
	if (fields == nil) {
		return acc
	} else {
		return xanStructFieldsRefs(
			alTail(fields),
			smap,
			tpSet,
			xanTypeStructRefs(alTail(alHead(fields)), smap, tpSet, acc),
		)
	}
}

// DFS cycle detector rejecting mutually recursive or self-referential struct definitions.
func xanCheckStructCycleDfs(sn any, smap any, visiting any, visited any) any {
	if alHas(visiting, sn) {
		return alCons(nil, alCat("Cyclic struct definition involving '", alStr(sn), "'"))
	} else if alHas(visited, sn) {
		return alCons(true, visited)
	} else {
		srec := alGet(smap, sn)
		tpSet := xanModBindSyms(alAt(srec, 0), map[any]any{})
		refs := xanStructFieldsRefs(alAt(srec, 1), smap, tpSet, nil)
		return xanCheckStructCycleRefs(refs, smap, alPut(visiting, sn, true), visited, sn)
	}
}

// Traverse outgoing struct-type reference edges during struct cycle DFS.
func xanCheckStructCycleRefs(refs any, smap any, visiting any, visited any, cur any) any {
	if (refs == nil) {
		return alCons(true, alPut(visited, cur, true))
	} else {
		return xanLetOk(
			(r(xanCheckStructCycleDfs(alHead(refs), smap, visiting, visited)))(),
			xanCheckStructCycleRefs(alTail(refs), smap, visiting, r, cur),
		)
	}
}

// Verify that no struct definition in the program participates in a value-type cycle.
func xanCheckAllStructCycles(snames any, smap any, visited any) any {
	if (snames == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanCheckStructCycleDfs(alHead(snames), smap, map[any]any{}, visited)))(),
			xanCheckAllStructCycles(alTail(snames), smap, r),
		)
	}
}

// Parse a single trailing &rest parameter (bare xs, typed (xs (list T)), or refined (xs (list T) pred)) for def/defun.
func xanParseRestParam(tail any, tmap any, normAmap any, tpSet any, epSet any, ctx any, seen any, names any, types any, hasT any, reqs any) any {
	if ((tail == nil) || (!pairp(tail)) || (!(alTail(tail) == nil))) {
		return alCons(nil, alCat("Malformed &rest parameter in ", ctx, ": expected exactly one trailing parameter"))
	} else {
		p := alHead(tail)
		if symbolp(p) {
			if ((p == nil) || alEq(p, true) || alTruthy(xanRestKwP(p))) {
				return xanErrCat("Invalid &rest parameter name in ", ctx)
			} else if alHas(seen, p) {
				return alCons(nil, alCat("Duplicate parameter '", alStr(p), "' in ", ctx))
			} else {
				return alCons(true, []any{reverse(alCons(p, names)), reverse(alCons(nil, types)), hasT, reverse(reqs), true})
			}
		} else if (pairp(p) &&
			((xanProperListLen(p) == 2) || (xanProperListLen(p) == 3)) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			(!(alEq(alHead(p), true))) &&
			(!alTruthy(xanRestKwP(alHead(p))))) {
			pn := alHead(p)
			pt := alHead(alTail(p))
			if alHas(seen, pn) {
				return alCons(nil, alCat("Duplicate parameter '", alStr(pn), "' in ", ctx))
			} else {
				return xanLetOk(
					(ept(xanResolveTypeExpr(pt, tmap, normAmap, tpSet, epSet, ctx)))(),
					func() any {
						if (!alTruthy(xanRestTypeValidP(ept))) {
							return alCons(nil, alCat("Invalid &rest parameter type for '", alStr(pn), "' in ", ctx, ": expected list or (list T), got ", alStr(ept)))
						} else {
							nreqs := func() any { if (xanProperListLen(p) == 3) { return alCons(nth(2, p), reqs) }; return reqs }()
							return alCons(true, []any{reverse(alCons(pn, names)), reverse(alCons(ept, types)), true, reverse(nreqs), true})
						}
					}(),
				)
			}
		} else {
			return xanErrCat("Malformed &rest parameter spec in ", ctx)
		}
	}
}

// Parse parameters (with optional inline type, inline refinement, and trailing &rest), expanding type aliases.
// Returns (cons t (vec pnames ptypes has-typed inline-reqs has-rest))
func xanParseParams(ps any, tmap any, normAmap any, tpSet any, epSet any, ctx any, seen any, names any, types any, hasT any, reqs any) any {
	if (ps == nil) {
		return alCons(true, []any{reverse(names), reverse(types), hasT, reverse(reqs), nil})
	} else if (!pairp(ps)) {
		return xanErrCat("Malformed parameter list in ", ctx)
	} else {
		p := alHead(ps)
		if alTruthy(xanRestKwP(p)) {
			return xanParseRestParam(alTail(ps), tmap, normAmap, tpSet, epSet, ctx, seen, names, types, hasT, reqs)
		} else if symbolp(p) {
			if ((p == nil) || alEq(p, true)) {
				return xanErrCat("Invalid parameter name in ", ctx)
			} else if alHas(seen, p) {
				return alCons(nil, alCat("Duplicate parameter '", alStr(p), "' in ", ctx))
			} else {
				return xanParseParams(
					alTail(ps),
					tmap,
					normAmap,
					tpSet,
					epSet,
					ctx,
					alPut(seen, p, true),
					alCons(p, names),
					alCons(nil, types),
					hasT,
					reqs,
				)
			}
		} else if (pairp(p) &&
			((xanProperListLen(p) == 2) || (xanProperListLen(p) == 3)) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			(!(alEq(alHead(p), true))) &&
			(!alTruthy(xanRestKwP(alHead(p))))) {
			pn := alHead(p)
			pt := alHead(alTail(p))
			if alHas(seen, pn) {
				return alCons(nil, alCat("Duplicate parameter '", alStr(pn), "' in ", ctx))
			} else {
				return xanLetOk(
					(ept(xanResolveParamTypeExpr(pt, tmap, normAmap, tpSet, epSet, ctx)))(),
					func() any {
						nreqs := func() any { if (xanProperListLen(p) == 3) { return alCons(nth(2, p), reqs) }; return reqs }()
						return xanParseParams(
							alTail(ps),
							tmap,
							normAmap,
							tpSet,
							epSet,
							ctx,
							alPut(seen, pn, true),
							alCons(pn, names),
							alCons(ept, types),
							true,
							nreqs,
						)
					}(),
				)
			}
		} else {
			return xanErrCat("Malformed parameter spec in ", ctx)
		}
	}
}

// Resolve annotations now, retaining them on binders for the symbolic RHS check.
func xanNormLetBinds(binds any, tmap any, normAmap any, tpSet any, epSet any, ctx any, acc any) any {
	if (binds == nil) {
		return alCons(true, reverse(acc))
	} else if (!pairp(binds)) {
		return xanErrCat("Malformed let bindings in ", ctx)
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xanProperListLen(b) == 2)) { return xanLetLhsParts(alHead(b)) }; return nil }()
		if (lp == nil) {
			return xanErrCat("Malformed let binding in ", ctx)
		} else {
			return xanLetOk(
				(nlhs(
					func() any {
						if symbolp(alHead(b)) {
							return alCons(true, alHead(lp))
						} else {
							return xanLetOk(
								(ty(xanResolveTypeExpr(alTail(lp), tmap, normAmap, tpSet, epSet, ctx)))(),
								alCons(true, []any{alHead(lp), ty}),
							)
						}
					}(),
				))(nrhs(xanNormLetExpr(alHead(alTail(b)), tmap, normAmap, tpSet, epSet, ctx))),
				xanNormLetBinds(
					alTail(binds),
					tmap,
					normAmap,
					tpSet,
					epSet,
					ctx,
					alCons([]any{nlhs, nrhs}, acc),
				),
			)
		}
	}
}

// Resolve annotations on typed let/let*/par-let bindings across a list of expressions.
func xanNormLetList(xs any, tmap any, normAmap any, tpSet any, epSet any, ctx any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanNormLetExpr(alHead(xs), tmap, normAmap, tpSet, epSet, ctx)))(),
			xanNormLetList(alTail(xs), tmap, normAmap, tpSet, epSet, ctx, alCons(r, acc)),
		)
	}
}

// Resolve annotations on typed let bindings inside cond clauses.
func xanNormLetCond(cls any, tmap any, normAmap any, tpSet any, epSet any, ctx any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl))) {
			return xanLetOk(
				(r(xanNormLetList(cl, tmap, normAmap, tpSet, epSet, ctx, nil)))(),
				xanNormLetCond(alTail(cls), tmap, normAmap, tpSet, epSet, ctx, alCons(r, acc)),
			)
		} else {
			return xanNormLetCond(alTail(cls), tmap, normAmap, tpSet, epSet, ctx, alCons(cl, acc))
		}
	}
}

// Resolve annotations on typed let bindings inside case clause bodies while preserving literal keys.
func xanNormLetCase(cls any, tmap any, normAmap any, tpSet any, epSet any, ctx any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl)) && pairp(alTail(cl))) {
			return xanLetOk(
				(r(xanNormLetList(alTail(cl), tmap, normAmap, tpSet, epSet, ctx, nil)))(),
				xanNormLetCase(
					alTail(cls),
					tmap,
					normAmap,
					tpSet,
					epSet,
					ctx,
					alCons(alCons(alHead(cl), r), acc),
				),
			)
		} else {
			return xanNormLetCase(alTail(cls), tmap, normAmap, tpSet, epSet, ctx, alCons(cl, acc))
		}
	}
}

// Resolve annotations on typed let bindings inside match :when guards and clause bodies while preserving patterns.
func xanNormLetMatch(cls any, tmap any, normAmap any, tpSet any, epSet any, ctx any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		sr := xanSplitMatchClause(cl)
		if (alAt(sr, 0) == nil) {
			return xanNormLetMatch(alTail(cls), tmap, normAmap, tpSet, epSet, ctx, alCons(cl, acc))
		} else {
			return xanLetOk(
				(ng(func() any { if alTruthy(alAt(sr, 2)) { return xanNormLetExpr(alAt(sr, 3), tmap, normAmap, tpSet, epSet, ctx) }; return alCons(true, nil) }()))(nb(xanNormLetList(alAt(sr, 4), tmap, normAmap, tpSet, epSet, ctx, nil))),
				func() any {
					ncl := func() any { if alTruthy(alAt(sr, 2)) { return alCons(alAt(sr, 1), alCons(alSym(":when"), alCons(ng, nb))) }; return alCons(alAt(sr, 1), nb) }()
					return xanNormLetMatch(alTail(cls), tmap, normAmap, tpSet, epSet, ctx, alCons(ncl, acc))
				}(),
			)
		}
	}
}

// Recursively resolve typed let/let*/par-let binding annotations in an expression, skipping quotes/patterns.
func xanNormLetExpr(expr any, tmap any, normAmap any, tpSet any, epSet any, ctx any) any {
	if (!(pairp(expr) && alTruthy(xanProperListP(expr)))) {
		return alCons(true, expr)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xanNormLetList(expr, tmap, normAmap, tpSet, epSet, ctx, nil)
		} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alCons(true, expr)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			pairp(args)) {
			return xanLetOk(
				(nb(xanNormLetBinds(alHead(args), tmap, normAmap, tpSet, epSet, ctx, nil)))(nbody(xanNormLetList(alTail(args), tmap, normAmap, tpSet, epSet, ctx, nil))),
				alCons(true, alCons(hd, alCons(nb, nbody))),
			)
		} else if ((alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) && pairp(args) && pairp(alTail(args))) {
			return xanLetOk(
				(np(xanNormLetExpr(alHead(alTail(args)), tmap, normAmap, tpSet, epSet, ctx)))(nbody(xanNormLetList(alTail(alTail(args)), tmap, normAmap, tpSet, epSet, ctx, nil))),
				alCons(true, alCons(hd, alCons(alHead(args), alCons(np, nbody)))),
			)
		} else if (alEq(hd, alSym("cond")) && pairp(args)) {
			return xanLetOk(
				(nc(xanNormLetCond(args, tmap, normAmap, tpSet, epSet, ctx, nil)))(),
				alCons(true, alCons(hd, nc)),
			)
		} else if (alEq(hd, alSym("case")) && pairp(args)) {
			return xanLetOk(
				(ns(xanNormLetExpr(alHead(args), tmap, normAmap, tpSet, epSet, ctx)))(nc(xanNormLetCase(alTail(args), tmap, normAmap, tpSet, epSet, ctx, nil))),
				alCons(true, alCons(hd, alCons(ns, nc))),
			)
		} else if (alEq(hd, alSym("match")) && pairp(args)) {
			return xanLetOk(
				(ns(xanNormLetExpr(alHead(args), tmap, normAmap, tpSet, epSet, ctx)))(nc(xanNormLetMatch(alTail(args), tmap, normAmap, tpSet, epSet, ctx, nil))),
				alCons(true, alCons(hd, alCons(ns, nc))),
			)
		} else if (alEq(hd, alSym("lambda")) && pairp(args)) {
			if (pairp(alTail(args)) &&
				alTruthy(xanArrowSymP(alHead(alTail(args)))) &&
				pairp(alTail(alTail(args)))) {
				return xanLetOk(
					(nbody(xanNormLetList(alTail(alTail(alTail(args))), tmap, normAmap, tpSet, epSet, ctx, nil)))(),
					alCons(true, alCons(hd, alCons(alHead(args), alCons(alHead(alTail(args)), alCons(nth(2, args), nbody))))),
				)
			} else {
				return xanLetOk(
					(nbody(xanNormLetList(alTail(args), tmap, normAmap, tpSet, epSet, ctx, nil)))(),
					alCons(true, alCons(hd, alCons(alHead(args), nbody))),
				)
			}
		} else {
			return xanLetOk(
				(na(xanNormLetList(args, tmap, normAmap, tpSet, epSet, ctx, nil)))(),
				alCons(true, alCons(hd, na)),
			)
		}
	}
}

// Parse contract clauses (requires / ensures / decreases) before function body
func xanParseClauses(rest any, reqs any, ens any, decs any) any {
	if (rest == nil) {
		return []any{reverse(reqs), reverse(ens), reverse(decs), nil}
	} else {
		f := alHead(rest)
		if (pairp(f) && alTruthy(xanProperListP(f)) && symbolp(alHead(f))) {
			if alEq(alHead(f), alSym("requires")) {
				return xanParseClauses(alTail(rest), xanRevAppend(alTail(f), reqs), ens, decs)
			} else if alEq(alHead(f), alSym("ensures")) {
				return xanParseClauses(alTail(rest), reqs, xanRevAppend(alTail(f), ens), decs)
			} else if alEq(alHead(f), alSym("decreases")) {
				return xanParseClauses(alTail(rest), reqs, ens, xanRevAppend(alTail(f), decs))
			} else {
				return []any{reverse(reqs), reverse(ens), reverse(decs), rest}
			}
		} else {
			return []any{reverse(reqs), reverse(ens), reverse(decs), rest}
		}
	}
}

// Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` symbol occur
// anywhere in a form, call heads included (quote and __xa_vec_lit subforms skipped)?
func xanCcRetMentionsResultLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alEqual(stringDowncase(alStr(e)), "result") {
				return true
			} else {
				return xanCcRetMentionsResultLoop(rem)
			}
		} else if pairp(e) {
			hd := alHead(e)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xanCcRetMentionsResultLoop(rem)
			} else {
				return xanCcRetMentionsResultLoop(alCons(alHead(e), alCons(alTail(e), rem)))
			}
		} else {
			return xanCcRetMentionsResultLoop(rem)
		}
	}
}

// Mirror of the compiler's xa-ret-pred-head-p (second return-spec item starts with a refinement predicate).
func xanCcRetPredHeadP(p0 any) any {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return func() any {
						s := stringDowncase(alStr(alHead(p0)))
						return (alEqual(s, "=") ||
							alEqual(s, "<") ||
							alEqual(s, ">") ||
							alEqual(s, "<=") ||
							alEqual(s, ">=") ||
							alEqual(s, "fx=") ||
							alEqual(s, "fx<") ||
							alEqual(s, "fx>") ||
							alEqual(s, "fx<=") ||
							alEqual(s, "fx>=") ||
							alEqual(s, "f64=") ||
							alEqual(s, "f64<") ||
							alEqual(s, "f64>") ||
							alEqual(s, "and") ||
							alEqual(s, "or") ||
							alEqual(s, "not") ||
							alEqual(s, "eq") ||
							alEqual(s, "equal") ||
							alEqual(s, "null") ||
							alEqual(s, "pairp") ||
							alEqual(s, "vecp") ||
							alEqual(s, "pvecp") ||
							alEqual(s, "mapp") ||
							alEqual(s, "numberp") ||
							alEqual(s, "stringp") ||
							alEqual(s, "symbolp"))
					}()
				},
			)
		},
	)
}

// Decide exactly like the compiler's return splitter whether `(T0 P0)` is a refinement (type T0 plus runtime
// ensures P0), so no contract the compiler emits is dropped (e.g. `(list (fail result))`, V-03).
func xanCcRetSplitP(rawret any, tmap any, tpSet any, epSet any) any {
	if (!(pairp(rawret) && (xanProperListLen(rawret) == 2) && pairp(alHead(alTail(rawret))))) {
		return nil
	} else {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		ment := alAnd(
			(!(alHas(tpSet, alSym("result")))),
			func() any {
				return xanCcRetMentionsResultLoop([]any{p0})
			},
		)
		if (!symbolp(t0)) {
			return true
		} else {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "or") ||
				alEqual(ts, "tuple")) {
				return nil
			} else if ((!(tmap == nil)) && alHas(tmap, t0)) {
				if (xanTmapArity(tmap, t0) > 0) {
					return ment
				} else {
					return true
				}
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future") ||
				alEqual(ts, "pid")) {
				if ((!alTruthy(ment)) &&
					symbolp(alHead(p0)) &&
					alEqual(stringDowncase(alStr(alHead(p0))), "or") &&
					alTruthy(xanTypeExprP(p0, tmap, tpSet, epSet, nil))) {
					return nil
				} else {
					return alOr(ment, func() any { return xanCcRetPredHeadP(p0) })
				}
			} else {
				return true
			}
		}
	}
}

// Build the implicit length invariant contributed by a length-indexed vector type, or nil when the type carries
// no length or its element lanes are unmodelled floats (f32-vec/f64-vec stay fail-closed).
func xanTylenFact(ty any, subj any) any {
	if (!(pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty)))) {
		return nil
	} else {
		hd := alHead(ty)
		bs := xanUnbangTypeStr(hd)
		n := xanProperListLen(alTail(ty))
		if (alEqual(bs, "vec") && (n == 2) && alTruthy(xanTylenLitP(nth(2, ty)))) {
			return []any{alSym("="), []any{alSym("vec-len"), subj}, nth(2, ty)}
		} else if (alTruthy(xanPackedVecBaseP(bs)) && (n == 1) && alTruthy(xanTylenLitP(alHead(alTail(ty))))) {
			op := xanTylenLenOp(bs)
			if (op == nil) {
				return nil
			} else {
				return []any{alSym("="), []any{op, subj}, alHead(alTail(ty))}
			}
		} else {
			return nil
		}
	}
}

// Collect, in parameter order, the implicit length invariants a function's length-indexed parameter types assume.
func xanTylenParamFacts(names any, types any, acc any) any {
	if ((names == nil) || (types == nil)) {
		return reverse(acc)
	} else {
		f := xanTylenFact(alHead(types), alHead(names))
		return xanTylenParamFacts(
			alTail(names),
			alTail(types),
			func() any { if (f == nil) { return acc }; return alCons(f, acc) }(),
		)
	}
}

// Build the proof obligation a length-indexed return type adds, so the length is checked rather than assumed.
func xanTylenRetEns(ty any) any {
	f := xanTylenFact(ty, alSym("result"))
	if (f == nil) {
		return nil
	} else {
		return []any{f}
	}
}

// Parse a plain or polymorphic def/defun/def-/defun-local form ->
// (cons t (vec nm pnames ptypes ret-ty cap-mode cap-spec reqs ens decs body fn-tparams fn-eparams has-rest))
func xanParseDefun(f any, tmap any, normAmap any) any {
	if (xanProperListLen(f) < 4) {
		return alCons(nil, "Malformed def/defun form")
	} else {
		hdr := xanParseDefHeader(alHead(alTail(f)))
		ps := nth(2, f)
		if (hdr == nil) {
			return alCons(nil, "Invalid function header")
		} else if alTruthy(xanReservedOpP(alHead(hdr))) {
			return alCons(nil, alCat("Cannot redefine builtin/special op '", alStr(alHead(hdr)), "'"))
		} else if (!alTruthy(xanProperListP(ps))) {
			return xanErrCat("Malformed parameter list in ", alStr(alHead(hdr)))
		} else {
			nm := alHead(hdr)
			rawPs := alTail(hdr)
			return xanLetOk(
				(sp(xanSplitDefParams(rawPs, alCat("function ", alStr(nm)))))(),
				func() any {
					tps := alHead(sp)
					eps := alTail(sp)
					tpSet := xanModBindSyms(tps, map[any]any{})
					epSet := xanModBindSyms(eps, map[any]any{})
					return xanLetOk(
						(pv(xanParseParams(ps, tmap, normAmap, tpSet, epSet, alStr(nm), map[any]any{}, nil, nil, nil, nil)))(),
						func() any {
							pnames := alAt(pv, 0)
							ptypes := alAt(pv, 1)
							ireqs := alAt(pv, 3)
							hasRest := alAt(pv, 4)
							rest0 := alTail(alTail(alTail(f)))
							hasRet := alAnd(
								pairp(rest0),
								func() any {
									return alAnd(xanArrowSymP(alHead(rest0)), func() any { return pairp(alTail(rest0)) })
								},
							)
							retSpec := func() any { if alTruthy(hasRet) { return alHead(alTail(rest0)) }; return nil }()
							retIsRef := alAnd(hasRet, func() any { return xanCcRetSplitP(retSpec, tmap, tpSet, epSet) })
							rawRetTy := func() any { if alTruthy(hasRet) { return func() any { if alTruthy(retIsRef) { return alHead(retSpec) }; return retSpec }() }; return nil }()
							iens := func() any { if alTruthy(retIsRef) { return []any{alHead(alTail(retSpec))} }; return nil }()
							return xanLetOk(
								(_amb(func() any { if (alTruthy(retIsRef) && alTruthy(xanTypeExprP(retSpec, tmap, tpSet, epSet, true))) { return alCons(nil, alCat("Ambiguous return spec in ", alStr(nm), ": the compiler treats it as a refinement because it mentions `result`", " (rename the `result`/`Result` type or alias)")) }; return alCons(true, nil) }()))(
									retTy(
										func() any {
											if alTruthy(hasRet) {
												return xanResolveDefRetTypeExpr(
													rawRetTy,
													tmap,
													normAmap,
													tpSet,
													epSet,
													alCat("return type of ", alStr(nm)),
												)
											} else {
												return alCons(true, nil)
											}
										}(),
									),
								),
								func() any {
									rest1 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest0)) }; return rest0 }()
									hasCap := alAnd(
										pairp(rest1),
										func() any {
											return alAnd(xanCapFormP(alHead(rest1)), func() any { return pairp(alTail(rest1)) })
										},
									)
									cinfo := func() any { if alTruthy(hasCap) { return xanParseFnCapSpec(alHead(rest1), epSet) }; return []any{alSym("pure"), nil, ""} }()
									if (!(alAt(cinfo, 1) == nil)) {
										return alCons(nil, alAt(cinfo, 1))
									} else {
										rest2 := func() any { if alTruthy(hasCap) { return alTail(rest1) }; return rest1 }()
										pureP := alEq(alAt(cinfo, 0), alSym("pure"))
										lreqs := func() any { if alTruthy(pureP) { return xanTylenParamFacts(pnames, ptypes, nil) }; return nil }()
										lens := func() any { if alTruthy(pureP) { return xanTylenRetEns(retTy) }; return nil }()
										clv := xanParseClauses(
											rest2,
											reverse(xanAppendFast(lreqs, ireqs)),
											reverse(xanAppendFast(iens, lens)),
											nil,
										)
										reqs := alAt(clv, 0)
										ens := alAt(clv, 1)
										decs := alAt(clv, 2)
										body := alAt(clv, 3)
										if (body == nil) {
											return alCons(nil, alCat("Empty function body in ", alStr(nm)))
										} else {
											return xanLetOk(
												(reqs1(xanNormLetList(reqs, tmap, normAmap, tpSet, epSet, alStr(nm), nil)))(
													ens1(xanNormLetList(ens, tmap, normAmap, tpSet, epSet, alStr(nm), nil)),
													decs1(xanNormLetList(decs, tmap, normAmap, tpSet, epSet, alStr(nm), nil)),
													body1(xanNormLetList(body, tmap, normAmap, tpSet, epSet, alStr(nm), nil)),
												),
												alCons(true, []any{
													nm,
													pnames,
													ptypes,
													retTy,
													alAt(cinfo, 0),
													alAt(cinfo, 2),
													reqs1,
													ens1,
													decs1,
													body1,
													tps,
													eps,
													hasRest,
												}),
											)
										}
									}
								}(),
							)
						}(),
					)
				}(),
			)
		}
	}
}

// Collect all declarations: structs, datas, defuns, laws
// Returns (cons t (vec smap snames dmap vmap defuns dmap-fns laws effects allowed))
// Generate module-flattened constructor aliases (mod__make-S) when a struct name contains '__'.
func xanStructMakeSymsLoop(nstr any, i any, n any, acc any) any {
	if (alWrap((i + 1)) >= n) {
		return acc
	} else if ((alAt(nstr, i) == 95) && (alAt(nstr, alWrap((i + 1))) == 95)) {
		cand := alSym(alCat(alSub(nstr, 0, i), "__make-", alSub(nstr, alWrap((i + 2)), n)))
		return xanStructMakeSymsLoop(nstr, alWrap((i + 1)), n, alCons(cand, acc))
	} else {
		return xanStructMakeSymsLoop(nstr, alWrap((i + 1)), n, acc)
	}
}

// Return all valid make-S constructor symbol spellings for a struct (plain and module-flattened).
func xanStructMakeSyms(sn any) any {
	nstr := stringDowncase(alStr(sn))
	mk1 := alSym(alCat("make-", nstr))
	return alCons(mk1, xanStructMakeSymsLoop(nstr, 0, alLen(nstr), nil))
}

// Collect generated accessor (S-f) and functional updater (S-with-f) symbols for a struct's fields.
func xanStructFieldOpSyms(nstr any, fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		fn := stringDowncase(alStr(alHead(alHead(fields))))
		return xanStructFieldOpSyms(
			nstr,
			alTail(fields),
			alCons(alSym(alCat(nstr, "-with-", fn)), alCons(alSym(alCat(nstr, "-", fn)), acc)),
		)
	}
}

// Collect all auto-generated predicate, constructor, accessor, and updater symbols for a struct.
func xanStructOpSyms(sn any, fields any) any {
	nstr := stringDowncase(alStr(sn))
	mks := xanStructMakeSyms(sn)
	pr := alSym(alCat(nstr, "-p"))
	return xanAppendFast(alCons(pr, mks), xanStructFieldOpSyms(nstr, fields, nil))
}

// Collect generated field accessor (V-f) symbols for one ADT variant.
func xanDataVarFieldOpSyms(vstr any, fspecs any, acc any) any {
	if (fspecs == nil) {
		return reverse(acc)
	} else {
		fn := stringDowncase(alStr(alHead(alHead(fspecs))))
		return xanDataVarFieldOpSyms(vstr, alTail(fspecs), alCons(alSym(alCat(vstr, "-", fn)), acc))
	}
}

// Collect constructor, predicate, and field-accessor symbols for all variants of an ADT.
func xanDataVarOpSyms(vars any, acc any) any {
	if (vars == nil) {
		return acc
	} else {
		v := alHead(vars)
		vn := alHead(v)
		vstr := stringDowncase(alStr(vn))
		fops := xanDataVarFieldOpSyms(vstr, alTail(v), nil)
		return xanDataVarOpSyms(
			alTail(vars),
			xanAppendFast(acc, alCons(vn, alCons(alSym(alCat(vstr, "-p")), fops))),
		)
	}
}

// Collect all auto-generated predicate, constructor, and accessor symbols for a data declaration.
func xanDataOpSyms(dname any, vars any) any {
	return alCons(alSym(alCat(stringDowncase(alStr(dname)), "-p")), xanDataVarOpSyms(vars, nil))
}

// Reserve generated struct/ADT operator symbols, failing closed on builtin or user-definition collisions.
func xanClaimOpSyms(ops any, used any, allowed any, ctx any) any {
	if (ops == nil) {
		return alCons(true, alCons(used, allowed))
	} else {
		op := alHead(ops)
		if alTruthy(xanReservedOpP(op)) {
			return alCons(nil, alCat("Name collision in ", ctx, ": generated op '", alStr(op), "' collides with reserved/builtin op"))
		} else if alHas(used, op) {
			return alCons(nil, alCat("Name collision in ", ctx, ": generated op '", alStr(op), "' collides with existing definition"))
		} else {
			return xanClaimOpSyms(alTail(ops), alPut(used, op, true), alPut(allowed, op, true), ctx)
		}
	}
}

// Collect and validate all top-level struct, data, type, defun, and law declarations and check struct acyclicity.
func xanCollectDecls(forms any, tmap any, normAmap any, smap any, snames any, dmap any, vmap any, defuns any, fnmap any, laws any, effects any, allowed any, used any) any {
	if (forms == nil) {
		return xanLetOk(
			(cr(xanCheckAllStructCycles(reverse(snames), smap, map[any]any{})))(),
			alCons(true, []any{
				smap,
				reverse(snames),
				dmap,
				vmap,
				reverse(defuns),
				fnmap,
				reverse(laws),
				effects,
				allowed,
			}),
		)
	} else {
		f := alHead(forms)
		if ((!pairp(f)) || (!alTruthy(xanProperListP(f))) || (!symbolp(alHead(f)))) {
			return alCons(nil, "Unsupported non-list top-level form in verified program")
		} else {
			hd := alHead(f)
			if (alEq(hd, alSym("struct")) || alEq(hd, alSym("defstruct"))) {
				hdr := xanParseTypeHeader(alHead(alTail(f)))
				sn := alHead(hdr)
				tps := alTail(hdr)
				tchk := xanValidateTparams(tps, alCat("struct ", alStr(sn)))
				if (alHas(smap, sn) || alHas(dmap, sn)) {
					return alCons(nil, alCat("Duplicate type definition '", alStr(sn), "'"))
				} else if (alHead(tchk) == nil) {
					return tchk
				} else {
					tpSet := xanModBindSyms(tps, map[any]any{})
					return xanLetOk(
						(fr(
							xanParseFieldSpecs(
								alTail(alTail(f)),
								tmap,
								normAmap,
								tpSet,
								alCat("struct ", alStr(sn)),
								map[any]any{},
								nil,
							),
						))(cl(xanClaimOpSyms(xanStructOpSyms(sn, fr), used, allowed, alCat("struct ", alStr(sn))))),
						func() any {
							srec := []any{tps, fr}
							return xanCollectDecls(
								alTail(forms),
								tmap,
								normAmap,
								alPut(smap, sn, srec),
								alCons(sn, snames),
								dmap,
								vmap,
								defuns,
								fnmap,
								laws,
								effects,
								alTail(cl),
								alHead(cl),
							)
						}(),
					)
				}
			} else if alEq(hd, alSym("data")) {
				hdr := xanParseTypeHeader(alHead(alTail(f)))
				dn := alHead(hdr)
				tps := alTail(hdr)
				tchk := xanValidateTparams(tps, alCat("data ", alStr(dn)))
				if (alHas(smap, dn) || alHas(dmap, dn)) {
					return alCons(nil, alCat("Duplicate type definition '", alStr(dn), "'"))
				} else if (alHead(tchk) == nil) {
					return tchk
				} else {
					tpSet := xanModBindSyms(tps, map[any]any{})
					return xanLetOk(
						(vr(xanParseDataVariants(dn, alTail(alTail(f)), tmap, normAmap, tpSet, vmap, nil)))(),
						func() any {
							vlist := alHead(vr)
							vmap1 := alTail(vr)
							drec := []any{tps, vlist}
							if (vlist == nil) {
								return alCons(nil, alCat("Data type '", alStr(dn), "' must have at least one variant"))
							} else {
								return xanLetOk(
									(cl(xanClaimOpSyms(xanDataOpSyms(dn, vlist), used, allowed, alCat("data ", alStr(dn)))))(),
									xanCollectDecls(
										alTail(forms),
										tmap,
										normAmap,
										smap,
										snames,
										alPut(dmap, dn, drec),
										vmap1,
										defuns,
										fnmap,
										laws,
										effects,
										alTail(cl),
										alHead(cl),
									),
								)
							}
						}(),
					)
				}
			} else if alEq(hd, alSym("type")) {
				return xanCollectDecls(
					alTail(forms),
					tmap,
					normAmap,
					smap,
					snames,
					dmap,
					vmap,
					defuns,
					fnmap,
					laws,
					effects,
					allowed,
					used,
				)
			} else if alTruthy(xanDefHeadP(hd)) {
				return xanLetOk(
					(d(xanParseDefun(f, tmap, normAmap)))(),
					func() any {
						nm := alAt(d, 0)
						capMode := alAt(d, 4)
						if (alHas(fnmap, nm) || alHas(used, nm)) {
							return alCons(nil, alCat("Name collision: function '", alStr(nm), "' collides with existing function or struct/data op"))
						} else if (alEq(capMode, alSym("effect")) &&
							((!(alAt(d, 6) == nil)) || (!(alAt(d, 7) == nil)) || (!(alAt(d, 8) == nil)))) {
							return alCons(nil, alCat("Verification error in ", alStr(nm), ": effectful function cannot have requires/ensures/decreases contracts"))
						} else {
							eff1 := func() any { if alEq(capMode, alSym("effect")) { return alPut(effects, nm, alAt(d, 5)) }; return effects }()
							all1 := func() any { if alEq(capMode, alSym("pure")) { return alPut(allowed, nm, true) }; return allowed }()
							return xanCollectDecls(
								alTail(forms),
								tmap,
								normAmap,
								smap,
								snames,
								dmap,
								vmap,
								alCons(d, defuns),
								alPut(fnmap, nm, d),
								laws,
								eff1,
								all1,
								alPut(used, nm, true),
							)
						}
					}(),
				)
			} else if (alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")) || alEq(hd, alSym("verify-theorem"))) {
				if (!alTruthy(xanLawFormValidP(f))) {
					return alCons(nil, "Malformed law/verify-theorem form")
				} else {
					lctx := alCat("law ", alStr(alHead(alTail(f))))
					return xanLetOk(
						(vchk(xanCheckUniqueSyms(nth(2, f), map[any]any{}, lctx)))(
							nlhs(xanNormLetExpr(nth(3, f), tmap, normAmap, map[any]any{}, map[any]any{}, lctx)),
							nrhs(xanNormLetExpr(nth(4, f), tmap, normAmap, map[any]any{}, map[any]any{}, lctx)),
						),
						func() any {
							nf := []any{alHead(f), alHead(alTail(f)), nth(2, f), nlhs, nrhs}
							return xanCollectDecls(
								alTail(forms),
								tmap,
								normAmap,
								smap,
								snames,
								dmap,
								vmap,
								defuns,
								fnmap,
								alCons(nf, laws),
								effects,
								allowed,
								used,
							)
						}(),
					)
				}
			} else if (alEq(hd, alSym("export")) || alEq(hd, alSym("export-c"))) {
				return xanCollectDecls(
					alTail(forms),
					tmap,
					normAmap,
					smap,
					snames,
					dmap,
					vmap,
					defuns,
					fnmap,
					laws,
					effects,
					allowed,
					used,
				)
			} else if alEq(hd, alSym("extern-c")) {
				eff1 := func() any { if (pairp(alTail(f)) && symbolp(alHead(alTail(f)))) { return alPut(effects, alHead(alTail(f)), "!ffi") }; return effects }()
				return xanCollectDecls(
					alTail(forms),
					tmap,
					normAmap,
					smap,
					snames,
					dmap,
					vmap,
					defuns,
					fnmap,
					laws,
					eff1,
					allowed,
					used,
				)
			} else {
				return alCons(nil, alCat("Unsupported top-level form (", alStr(hd), ") in verified program"))
			}
		}
	}
}

// Static Purity + Lexical Shadowing + Duplicate Binder + Match Exhaustiveness Auditor
// Validate match pattern structure, arities, and (or ...) branch consistency while detecting duplicate binders.
func xanPatCollectVars(pat any, vmap any, smap any, seen any, ctx any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return alCons(true, seen)
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) || (alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return alCons(true, seen)
		} else if alHas(seen, pat) {
			return alCons(nil, alCat("Match error: duplicate pattern variable '", alStr(pat), "' in ", ctx))
		} else {
			return alCons(true, alPut(seen, pat, true))
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alCons(true, seen)
		} else if alEq(hd, alSym("or")) {
			if (alTail(pat) == nil) {
				return xanErrCat("Match error: empty (or) pattern in ", ctx)
			} else {
				return xanPatCheckOrAlts(alTail(pat), vmap, smap, seen, ctx, nil)
			}
		} else if alEq(hd, alSym("cons")) {
			if (!(xanProperListLen(alTail(pat)) == 2)) {
				return xanErrCat("Match error: cons pattern expects 2 args in ", ctx)
			} else {
				return xanPatCollectVarsList(alTail(pat), vmap, smap, seen, ctx)
			}
		} else if alHas(vmap, hd) {
			nf := xanProperListLen(alAt(alGet(vmap, hd), 2))
			if (!(xanProperListLen(alTail(pat)) == nf)) {
				return alCons(nil, alCat("Match error: variant '", alStr(hd), "' expects ", alStr(nf), " fields in ", ctx))
			} else {
				return xanPatCollectVarsList(alTail(pat), vmap, smap, seen, ctx)
			}
		} else if alHas(smap, hd) {
			nf := xanProperListLen(alAt(alGet(smap, hd), 1))
			if (!(xanProperListLen(alTail(pat)) == nf)) {
				return alCons(nil, alCat("Match error: struct '", alStr(hd), "' expects ", alStr(nf), " fields in ", ctx))
			} else {
				return xanPatCollectVarsList(alTail(pat), vmap, smap, seen, ctx)
			}
		} else {
			return alCons(nil, alCat("Match error: unknown pattern constructor '", alStr(hd), "' in ", ctx))
		}
	} else {
		return xanErrCat("Match error: invalid pattern in ", ctx)
	}
}

// Validate a sequence of nested match sub-patterns while accumulating bound variables.
func xanPatCollectVarsList(ps any, vmap any, smap any, seen any, ctx any) any {
	if (ps == nil) {
		return alCons(true, seen)
	} else {
		return xanLetOk(
			(r(xanPatCollectVars(alHead(ps), vmap, smap, seen, ctx)))(),
			xanPatCollectVarsList(alTail(ps), vmap, smap, r, ctx),
		)
	}
}

// Check that every key in a list is present in a comparison map.
func xanMapSameKeysLoop[K any, V any](ks []K, m2 map[K]V) bool {
	return xanListAllP(
		func(x any) any {
			return alHas(m2, x)
		},
		ks,
	)
}

// Extract the list of variables bound by a match pattern (excluding wildcards, literals, and nullary ADTs).
func xanPatVarList(pat any, vmap any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) || (alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return acc
		} else {
			return alCons(pat, acc)
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && symbolp(alHead(pat))) {
		if (alEq(alHead(pat), alSym("quote")) ||
			alEq(alHead(pat), alSym("__xa_vec_lit")) ||
			alEq(alHead(pat), alSym("__xan_float"))) {
			return acc
		} else if alEq(alHead(pat), alSym("or")) {
			if pairp(alTail(pat)) {
				return xanPatVarList(alHead(alTail(pat)), vmap, acc)
			} else {
				return acc
			}
		} else {
			return xanPatVarListLoop(alTail(pat), vmap, acc)
		}
	} else {
		return acc
	}
}

// Collect pattern-bound variables across a list of sub-patterns.
func xanPatVarListLoop(ps any, vmap any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xanPatVarListLoop(alTail(ps), vmap, xanPatVarList(alHead(ps), vmap, acc))
	}
}

// Verify that every branch of an (or ...) pattern binds the exact same set of pattern variables.
func xanPatCheckOrAlts(alts any, vmap any, smap any, outerSeen any, ctx any, refInfo any) any {
	if (alts == nil) {
		return alCons(true, func() any { if (refInfo == nil) { return outerSeen }; return alTail(refInfo) }())
	} else {
		return xanLetOk(
			(r(xanPatCollectVars(alHead(alts), vmap, smap, outerSeen, ctx)))(),
			func() any {
				altVars := xanPatVarList(alHead(alts), vmap, nil)
				altMap := r
				if (refInfo == nil) {
					return xanPatCheckOrAlts(alTail(alts), vmap, smap, outerSeen, ctx, alCons(altVars, altMap))
				} else {
					refVars := alHead(refInfo)
					refMap := alTail(refInfo)
					if (alTruthy(xanMapSameKeysLoop(refVars, altMap)) && alTruthy(xanMapSameKeysLoop(altVars, refMap))) {
						return xanPatCheckOrAlts(alTail(alts), vmap, smap, outerSeen, ctx, refInfo)
					} else {
						return alCons(nil, alCat("Match error: (or ...) alternatives bind different variables in ", ctx))
					}
				}
			}(),
		)
	}
}

// Return true if a match pattern always succeeds (wildcard or a variable that is not a nullary ADT constructor).
func xanPatIrrefutableP(pat any, vmap any) any {
	if alEq(pat, alSym("_")) {
		return true
	} else if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		return (!(alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)))
	} else {
		return nil
	}
}

// Return the owning ADT name if a pattern matches a declared ADT constructor, else nil.
func xanPatAdtType(pat any, vmap any) any {
	if (symbolp(pat) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
		return alAt(alGet(vmap, pat), 0)
	} else if (pairp(pat) &&
		alTruthy(xanProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		alHas(vmap, alHead(pat))) {
		return alAt(alGet(vmap, alHead(pat)), 0)
	} else {
		return nil
	}
}

// Return the constructor name if a pattern unconditionally covers that variant (nullary or all-irrefutable subpats).
func xanPatTopCtorCovered(pat any, vmap any) any {
	if (symbolp(pat) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
		return pat
	} else if (pairp(pat) &&
		alTruthy(xanProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		alHas(vmap, alHead(pat))) {
		if alTruthy(xanAllIrrefPatsP(alTail(pat), vmap)) {
			return alHead(pat)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check that every sub-pattern in a constructor pattern is irrefutable.
func xanAllIrrefPatsP(ps any, vmap any) any {
	if (ps == nil) {
		return true
	} else {
		return alAnd(
			xanPatIrrefutableP(alHead(ps), vmap),
			func() any {
				return xanAllIrrefPatsP(alTail(ps), vmap)
			},
		)
	}
}

// Distribute nested `(or ...)` patterns inside constructor arguments into a list of flat patterns (bounded by cap).
func xanDistPatOr(pat any, cap_2 any) any {
	if (cap_2 <= 0) {
		return []any{pat}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && alEq(alHead(pat), alSym("or"))) {
		return xanDistPatOrAlts(alTail(pat), cap_2, nil)
	} else if (pairp(pat) &&
		alTruthy(xanProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(!(alEq(alHead(pat), alSym("quote"))))) {
		argLists := xanDistPatArgs(alTail(pat), cap_2)
		return xanWrapCtorArgLists(alHead(pat), argLists, nil)
	} else {
		return []any{pat}
	}
}

// Flatten alternatives of an `(or ...)` pattern for nested exhaustiveness distribution.
func xanDistPatOrAlts(alts any, cap_2 any, acc any) any {
	if ((alts == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		xs := xanDistPatOr(alHead(alts), cap_2)
		n := xanProperListLen(xs)
		return xanDistPatOrAlts(alTail(alts), alWrap((cap_2 - n)), xanRevAppend(xs, acc))
	}
}

// Cartesian-expand constructor argument lists that may contain nested `(or ...)` patterns, bounded by cap.
func xanDistPatArgs(args any, cap_2 any) any {
	if (args == nil) {
		return []any{nil}
	} else {
		heads := xanDistPatOr(alHead(args), cap_2)
		tails := xanDistPatArgs(alTail(args), cap_2)
		return xanCartConsPats(heads, tails, cap_2, nil)
	}
}

// Prepend each head pattern onto every tail pattern list up to cap total combinations.
func xanCartConsPats(heads any, tails any, cap_2 any, acc any) any {
	if ((heads == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		row := xanConsEachTail(alHead(heads), tails, cap_2, nil)
		n := xanProperListLen(row)
		return xanCartConsPats(alTail(heads), tails, alWrap((cap_2 - n)), xanRevAppend(row, acc))
	}
}

// Prepend one head pattern onto each tail list up to cap entries.
func xanConsEachTail(h any, tails any, cap_2 any, acc any) any {
	if ((tails == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		return xanConsEachTail(h, alTail(tails), alWrap((cap_2 - 1)), alCons(alCons(h, alHead(tails)), acc))
	}
}

// Wrap each expanded constructor argument list back with its constructor head symbol.
func xanWrapCtorArgLists(hd any, argLists any, acc any) any {
	if (argLists == nil) {
		return reverse(acc)
	} else {
		return xanWrapCtorArgLists(hd, alTail(argLists), alCons(alCons(hd, alHead(argLists)), acc))
	}
}

// Push each distributed pattern as a coverage item into acc.
func xanPushOrItems(pats any, hasg any, fromOr any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xanPushOrItems(alTail(pats), hasg, fromOr, alCons([]any{alHead(pats), hasg, fromOr}, acc))
	}
}

// Flatten top-level and nested (or ...) match patterns into individual (pat has-guard from-or) coverage items.
func xanExpandOrItems(pat any, hasg any, fromOr any, acc any) any {
	if (pairp(pat) && alTruthy(xanProperListP(pat)) && alEq(alHead(pat), alSym("or"))) {
		return xanExpandOrAlts(alTail(pat), hasg, acc)
	} else {
		dpats := xanDistPatOr(pat, 64)
		return xanPushOrItems(dpats, hasg, alOr(fromOr, func() any { return (!(alTail(dpats) == nil)) }), acc)
	}
}

// Flatten each alternative of an (or ...) pattern into the coverage item list.
func xanExpandOrAlts(alts any, hasg any, acc any) any {
	if (alts == nil) {
		return acc
	} else {
		return xanExpandOrAlts(alTail(alts), hasg, xanExpandOrItems(alHead(alts), hasg, true, acc))
	}
}

// Expand all clauses of a match expression into a flat list of coverage items for exhaustiveness checking.
func xanExpandMatchClauses(cls any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, "Match error: malformed match clause")
		} else {
			return xanExpandMatchClauses(alTail(cls), xanExpandOrItems(alAt(sr, 1), alAt(sr, 2), nil, acc))
		}
	}
}

// Return true if every variant of an ADT is present in the covered-variant map.
func xanAllVariantsCovP(vlist any, covMap any) any {
	if (vlist == nil) {
		return true
	} else if alHas(covMap, alHead(alHead(vlist))) {
		return xanAllVariantsCovP(alTail(vlist), covMap)
	} else {
		return nil
	}
}

// Return true if any pattern item in a match expression references an ADT constructor.
func xanItemsHasAdtP(items any, vmap any) any {
	if (items == nil) {
		return nil
	} else if (!(xanPatAdtType(alAt(alHead(items), 0), vmap) == nil)) {
		return true
	} else {
		return xanItemsHasAdtP(alTail(items), vmap)
	}
}

// Classify a literal match pattern as 'bool_true (t/'t), 'bool_false (nil/'nil), or nil.
func xanPatBoolLit(pat any) any {
	if alEq(pat, true) {
		return alSym("bool_true")
	} else if (pat == nil) {
		return alSym("bool_false")
	} else if (pairp(pat) && (xanProperListLen(pat) == 2) && alEq(alHead(pat), alSym("quote"))) {
		if alEq(alHead(alTail(pat)), true) {
			return alSym("bool_true")
		} else if (alHead(alTail(pat)) == nil) {
			return alSym("bool_false")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Recursive nested-ADT exhaustiveness checker over unguarded pattern matrix
// Filter expanded match coverage items down to unguarded patterns for nested-ADT exhaustiveness analysis.
func xanUnguardedPats(items any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		if alTruthy(alAt(it, 1)) {
			return xanUnguardedPats(alTail(items), acc)
		} else {
			return xanUnguardedPats(alTail(items), alCons(alAt(it, 0), acc))
		}
	}
}

// Recursively verify whether a column of unguarded patterns exhausts an ADT (up to nesting depth 12).
func xanPatListExhaustiveP(pats any, dmap any, vmap any, depth any) any {
	if ((depth > 12) || (pats == nil)) {
		return nil
	} else if alTruthy(xanAnyIrrefInPatsP(pats, vmap, (depth == 0))) {
		return true
	} else {
		dname := xanFirstAdtInPats(pats, vmap)
		if ((dname == nil) || (!(alHas(dmap, dname)))) {
			return nil
		} else {
			return xanAllVariantsNestedCovP(alAt(alGet(dmap, dname), 1), pats, dmap, vmap, depth)
		}
	}
}

// Return true if any pattern in a column is irrefutable (or top-level t wildcard).
func xanAnyIrrefInPatsP(pats any, vmap any, allowTWild any) any {
	if (pats == nil) {
		return nil
	} else {
		p := alHead(pats)
		if (alTruthy(xanPatIrrefutableP(p, vmap)) || (alTruthy(allowTWild) && alEq(p, true))) {
			return true
		} else {
			return xanAnyIrrefInPatsP(alTail(pats), vmap, allowTWild)
		}
	}
}

// Find the first ADT type referenced in a pattern column to split nested exhaustiveness by constructor.
func xanFirstAdtInPats(pats any, vmap any) any {
	if (pats == nil) {
		return nil
	} else {
		a := xanPatAdtType(alHead(pats), vmap)
		if (!(a == nil)) {
			return a
		} else {
			return xanFirstAdtInPats(alTail(pats), vmap)
		}
	}
}

// Specialize a pattern column to the sub-pattern rows matching one ADT variant constructor.
func xanCollectCtorSubpats(vn any, nf any, pats any, acc any) any {
	if (pats == nil) {
		return reverse(acc)
	} else {
		p := alHead(pats)
		if ((nf == 0) && alEq(p, vn)) {
			return xanCollectCtorSubpats(vn, nf, alTail(pats), alCons(nil, acc))
		} else if (pairp(p) && alEq(alHead(p), vn) && (xanProperListLen(alTail(p)) == nf)) {
			return xanCollectCtorSubpats(vn, nf, alTail(pats), alCons(alTail(p), acc))
		} else {
			return xanCollectCtorSubpats(vn, nf, alTail(pats), acc)
		}
	}
}

// Specialize a multi-column pattern matrix on column-0 ADT constructor `vn` (arity `nf`).
func xanSpecRowsCtor(vn any, nf any, rows any, vmap any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		p0 := alHead(row)
		rest := alTail(row)
		if ((nf == 0) && alEq(p0, vn)) {
			return xanSpecRowsCtor(vn, nf, alTail(rows), vmap, alCons(rest, acc))
		} else if (pairp(p0) && alEq(alHead(p0), vn) && (xanProperListLen(alTail(p0)) == nf)) {
			return xanSpecRowsCtor(vn, nf, alTail(rows), vmap, alCons(xanAppendFast(alTail(p0), rest), acc))
		} else if alTruthy(xanPatIrrefutableP(p0, vmap)) {
			return xanSpecRowsCtor(
				vn,
				nf,
				alTail(rows),
				vmap,
				alCons(xanAppendFast(xanRepeatKind(nf, alSym("_"), nil), rest), acc),
			)
		} else {
			return xanSpecRowsCtor(vn, nf, alTail(rows), vmap, acc)
		}
	}
}

// Keep only matrix rows whose column-0 pattern is irrefutable, dropping column 0.
func xanFilterIrrefCol0(rows any, vmap any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		if alTruthy(xanPatIrrefutableP(alHead(row), vmap)) {
			return xanFilterIrrefCol0(alTail(rows), vmap, alCons(alTail(row), acc))
		} else {
			return xanFilterIrrefCol0(alTail(rows), vmap, acc)
		}
	}
}

// Verify that every variant of an ADT has an exhaustive specialized sub-pattern matrix.
func xanAllVariantsRowsCovP(vlist any, rows any, dmap any, vmap any, depth any) any {
	if (vlist == nil) {
		return true
	} else {
		v := alHead(vlist)
		vn := alHead(v)
		nf := xanProperListLen(alTail(v))
		srows := xanSpecRowsCtor(vn, nf, rows, vmap, nil)
		if alTruthy(xanSubpatRowsExhaustiveP(srows, dmap, vmap, alWrap((depth + 1)))) {
			return xanAllVariantsRowsCovP(alTail(vlist), rows, dmap, vmap, depth)
		} else {
			return nil
		}
	}
}

// Check whether specialized sub-pattern rows for one ADT constructor are exhaustive (supports multi-column nested ADTs).
func xanSubpatRowsExhaustiveP(rows any, dmap any, vmap any, depth any) any {
	if ((depth > 12) || (rows == nil)) {
		return nil
	} else if (alHead(rows) == nil) {
		return true
	} else if (alTail(alHead(rows)) == nil) {
		return xanPatListExhaustiveP(xanMapCar(rows, nil), dmap, vmap, alWrap((depth + 1)))
	} else if alTruthy(xanAnyAllIrrefRowP(rows, vmap)) {
		return true
	} else {
		col0 := xanMapCar(rows, nil)
		dname := xanFirstAdtInPats(col0, vmap)
		if ((!(dname == nil)) && alHas(dmap, dname)) {
			return xanAllVariantsRowsCovP(alAt(alGet(dmap, dname), 1), rows, dmap, vmap, depth)
		} else {
			return xanSubpatRowsExhaustiveP(xanFilterIrrefCol0(rows, vmap, nil), dmap, vmap, alWrap((depth + 1)))
		}
	}
}

// Extract the first element from each sub-pattern row for single-field nested ADT recursion.
func xanMapCar(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xanMapCar(alTail(xs), alCons(alHead(alHead(xs)), acc))
	}
}

// Check whether at least one multi-field constructor row has exclusively irrefutable field patterns.
func xanAnyAllIrrefRowP(rows any, vmap any) any {
	if (rows == nil) {
		return nil
	} else if alTruthy(xanAllIrrefPatsP(alHead(rows), vmap)) {
		return true
	} else {
		return xanAnyAllIrrefRowP(alTail(rows), vmap)
	}
}

// Verify that every variant of an ADT has exhaustive specialized sub-pattern rows.
func xanAllVariantsNestedCovP(vlist any, pats any, dmap any, vmap any, depth any) any {
	if (vlist == nil) {
		return true
	} else {
		v := alHead(vlist)
		vn := alHead(v)
		nf := xanProperListLen(alTail(v))
		rows := xanCollectCtorSubpats(vn, nf, pats, nil)
		if alTruthy(xanSubpatRowsExhaustiveP(rows, dmap, vmap, depth)) {
			return xanAllVariantsNestedCovP(alTail(vlist), pats, dmap, vmap, depth)
		} else {
			return nil
		}
	}
}

// Entrypoint for static match exhaustiveness auditing over ADT, Bool, and guarded match arms.
func xanCheckMatchExhaust(items any, hasAdt any, covWild any, ungBt any, ungBf any, sawGuard any, prevCov any, adtTy any, mixedAdt any, ungAdts any, onlyBool any, dmap any, vmap any, ctx any) any {
	return xanCheckMatchExhaustLoop(
		items,
		items,
		hasAdt,
		covWild,
		ungBt,
		ungBf,
		sawGuard,
		prevCov,
		adtTy,
		mixedAdt,
		ungAdts,
		onlyBool,
		dmap,
		vmap,
		ctx,
	)
}

// Walk expanded match items enforcing guard fallbacks, forbidding t in (or ...), and checking ADT/Bool coverage.
func xanCheckMatchExhaustLoop(allItems any, items any, hasAdt any, covWild any, ungBt any, ungBf any, sawGuard any, prevCov any, adtTy any, mixedAdt any, ungAdts any, onlyBool any, dmap any, vmap any, ctx any) any {
	if (items == nil) {
		adtCov := alAnd(
			(!(adtTy == nil)),
			func() any {
				return alAnd(
					(!alTruthy(mixedAdt)),
					func() any {
						return alAnd(
							alHas(dmap, adtTy),
							func() any {
								return alOr(
									xanAllVariantsCovP(alAt(alGet(dmap, adtTy), 1), ungAdts),
									func() any {
										return xanPatListExhaustiveP(xanUnguardedPats(allItems, nil), dmap, vmap, 0)
									},
								)
							},
						)
					},
				)
			},
		)
		boolCov := alAnd(onlyBool, func() any { return alAnd(ungBt, func() any { return ungBf }) })
		if (alTruthy(sawGuard) && (!alTruthy(covWild)) && (!alTruthy(adtCov)) && (!alTruthy(boolCov))) {
			return alCons(nil, alCat("Match error in ", ctx, ": non-exhaustive match (guarded arm requires unguarded fallback)"))
		} else if (alTruthy(hasAdt) && (!alTruthy(covWild)) && (!alTruthy(adtCov))) {
			return alCons(nil, alCat("Match error in ", ctx, ": non-exhaustive ADT match"))
		} else if (alTruthy(onlyBool) &&
			(alTruthy(ungBt) || alTruthy(ungBf)) &&
			(!alTruthy(covWild)) &&
			(!alTruthy(boolCov))) {
			return alCons(nil, alCat("Match error in ", ctx, ": non-exhaustive Bool match"))
		} else {
			return alCons(true, nil)
		}
	} else {
		it := alHead(items)
		pat := alAt(it, 0)
		hasg := alAt(it, 1)
		fromOr := alAt(it, 2)
		isOrTe := alAnd(fromOr, func() any { return alEq(pat, true) })
		if (alTruthy(hasAdt) && alTruthy(isOrTe)) {
			return alCons(nil, alCat("Match error in ", ctx, ": t inside (or ...) is not an ADT wildcard"))
		} else {
			isLast := (alTail(items) == nil)
			irref := func() any { if alTruthy(isOrTe) { return nil }; return xanPatIrrefutableP(pat, vmap) }()
			atp := xanPatAdtType(pat, vmap)
			nadt := func() any { if (adtTy == nil) { return atp }; return adtTy }()
			nmixed := alOr(
				mixedAdt,
				func() any {
					return ((!(adtTy == nil)) && (!(atp == nil)) && (!(alEq(adtTy, atp))))
				},
			)
			adtDone := alAnd(
				(!(nadt == nil)),
				func() any {
					return alAnd(
						(!alTruthy(nmixed)),
						func() any {
							return alAnd(
								alHas(dmap, nadt),
								func() any {
									return xanAllVariantsCovP(alAt(alGet(dmap, nadt), 1), ungAdts)
								},
							)
						},
					)
				},
			)
			nowPrev := alOr(
				prevCov,
				func() any {
					return alOr(
						covWild,
						func() any {
							return alOr(
								adtDone,
								func() any {
									return alAnd(onlyBool, func() any { return alAnd(ungBt, func() any { return ungBf }) })
								},
							)
						},
					)
				},
			)
			if alTruthy(hasg) {
				if (alTruthy(isLast) && (!alTruthy(nowPrev))) {
					return alCons(nil, alCat("Match error in ", ctx, ": non-exhaustive match (guarded arm requires unguarded fallback)"))
				} else {
					nb := alAnd(
						onlyBool,
						func() any {
							return alOr(irref, func() any { return (!(xanPatBoolLit(pat) == nil)) })
						},
					)
					return xanCheckMatchExhaustLoop(
						allItems,
						alTail(items),
						hasAdt,
						covWild,
						ungBt,
						ungBf,
						true,
						nowPrev,
						nadt,
						nmixed,
						ungAdts,
						nb,
						dmap,
						vmap,
						ctx,
					)
				}
			} else {
				isWc := alOr(
					irref,
					func() any {
						return alAnd(hasAdt, func() any { return ((!alTruthy(fromOr)) && alEq(pat, true)) })
					},
				)
				bl := xanPatBoolLit(pat)
				nbt := alOr(ungBt, func() any { return alEq(bl, alSym("bool_true")) })
				nbf := alOr(ungBf, func() any { return alEq(bl, alSym("bool_false")) })
				cv := xanPatTopCtorCovered(pat, vmap)
				nuadts := func() any { if (cv == nil) { return ungAdts }; return alPut(ungAdts, cv, true) }()
				nb := alAnd(onlyBool, func() any { return alOr(isWc, func() any { return (!(bl == nil)) }) })
				return xanCheckMatchExhaustLoop(
					allItems,
					alTail(items),
					hasAdt,
					alOr(covWild, func() any { return isWc }),
					nbt,
					nbf,
					sawGuard,
					nowPrev,
					nadt,
					nmixed,
					nuadts,
					nb,
					dmap,
					vmap,
					ctx,
				)
			}
		}
	}
}

// Pure expression auditor: purity, value leaks, binder uniqueness, typed bind/lambda validation, builtin shadow, match exhaustiveness
// Validate typed binder/lambda parameter specs against tmap/norm-amap/tp-set/ep-set, rejecting unique '!' types (even via aliases).
func xanAuditTypedSpecs(pspecs any, tctx any, role any, ctx any) any {
	if (pspecs == nil) {
		return alCons(true, nil)
	} else {
		sp := alHead(pspecs)
		if (!(alTruthy(alAt(sp, 1)))) {
			return xanAuditTypedSpecs(alTail(pspecs), tctx, role, ctx)
		} else {
			return xanLetOk(
				(exp(
					xanResolveTypeExpr(
						alAt(sp, 2),
						alAt(tctx, 0),
						alAt(tctx, 1),
						alAt(tctx, 2),
						alAt(tctx, 3),
						alCat(role, " '", alStr(alAt(sp, 0)), "' in ", ctx),
					),
				))(),
				func() any { if alTruthy(xanTypeIsUniqueP(exp)) { return alCons(nil, alCat("Unique '!' type is forbidden in ", role, " '", alStr(alAt(sp, 0)), "' in ", ctx, ": ", alStr(exp))) }; return xanAuditTypedSpecs(alTail(pspecs), tctx, role, ctx) }(),
			)
		}
	}
}

// Validate a typed &rest lambda parameter spec against tctx, enforcing list / (list T) shape and non-unique elements.
func xanAuditRestSpec(hasRest any, rsp any, tctx any, ctx any) any {
	if ((!alTruthy(hasRest)) || (rsp == nil) || (!(alTruthy(alAt(rsp, 1))))) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(exp(
				xanResolveTypeExpr(
					alAt(rsp, 2),
					alAt(tctx, 0),
					alAt(tctx, 1),
					alAt(tctx, 2),
					alAt(tctx, 3),
					alCat("&rest lambda parameter '", alStr(alAt(rsp, 0)), "' in ", ctx),
				),
			))(),
			func() any {
				if alTruthy(xanTypeIsUniqueP(exp)) {
					return alCons(nil, alCat("Unique '!' type is forbidden in &rest lambda parameter '", alStr(alAt(rsp, 0)), "' in ", ctx, ": ", alStr(exp)))
				} else if (!alTruthy(xanRestTypeValidP(exp))) {
					return alCons(nil, alCat("Invalid &rest lambda parameter type for '", alStr(alAt(rsp, 0)), "' in ", ctx, ": expected list or (list T), got ", alStr(exp)))
				} else {
					return alCons(true, nil)
				}
			}(),
		)
	}
}

// Validate embedded typed bind/mv-let, let annotations, and lambda annotations inside let/let*/par-let bindings of effectful bodies.
func xanAuditEffLetBinds(binds any, bnd any, seqP any, tctx any, ctx any) any {
	if (!pairp(binds)) {
		return alCons(true, bnd)
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xanProperListLen(b) == 2)) { return xanLetLhsParts(alHead(b)) }; return nil }()
		if (!(lp == nil)) {
			nm := alHead(lp)
			return xanLetOk(
				(_t(
					func() any {
						if (alTail(lp) == nil) {
							return alCons(true, nil)
						} else {
							return xanResolveTypeExpr(
								alTail(lp),
								alAt(tctx, 0),
								alAt(tctx, 1),
								alAt(tctx, 2),
								alAt(tctx, 3),
								alCat("let binder '", alStr(nm), "' in ", ctx),
							)
						}
					}(),
				))(_r(xanAuditEffExpr(alHead(alTail(b)), bnd, tctx, ctx))),
				func() any {
					nbnd := alPut(bnd, nm, true)
					if alTruthy(seqP) {
						return xanAuditEffLetBinds(alTail(binds), nbnd, true, tctx, ctx)
					} else {
						return xanLetOk(
							(rr(xanAuditEffLetBinds(alTail(binds), bnd, nil, tctx, ctx)))(),
							alCons(true, alPut(rr, nm, true)),
						)
					}
				}(),
			)
		} else {
			return xanAuditEffLetBinds(alTail(binds), bnd, seqP, tctx, ctx)
		}
	}
}

// Validate embedded typed bind/mv-let and lambda annotations across match clauses of effectful bodies.
func xanAuditEffMatch(cls any, bnd any, tctx any, ctx any) any {
	if (!pairp(cls)) {
		return alCons(true, nil)
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return xanAuditEffMatch(alTail(cls), bnd, tctx, ctx)
		} else {
			abnd := xanThreadPatBind(alAt(sr, 1), bnd)
			return xanLetOk(
				(_gr(func() any { if alTruthy(alAt(sr, 2)) { return xanAuditEffExpr(alAt(sr, 3), abnd, tctx, ctx) }; return alCons(true, nil) }()))(_br(xanAuditEffExprList(alAt(sr, 4), abnd, tctx, ctx))),
				xanAuditEffMatch(alTail(cls), bnd, tctx, ctx),
			)
		}
	}
}

// Validate embedded typed bind/mv-let and lambda annotations across case branch bodies of effectful functions.
func xanAuditEffCase(cls any, bnd any, tctx any, ctx any) any {
	if (!pairp(cls)) {
		return alCons(true, nil)
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl)) && pairp(alTail(cl))) {
			return xanLetOk(
				(_r(xanAuditEffExprList(alTail(cl), bnd, tctx, ctx)))(),
				xanAuditEffCase(alTail(cls), bnd, tctx, ctx),
			)
		} else {
			return xanAuditEffCase(alTail(cls), bnd, tctx, ctx)
		}
	}
}

// Validate embedded typed bind/mv-let and lambda annotations across cond clauses of effectful functions.
func xanAuditEffCond(cls any, bnd any, tctx any, ctx any) any {
	if (!pairp(cls)) {
		return alCons(true, nil)
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xanProperListP(cl))) {
			return xanLetOk(
				(_r(xanAuditEffExprList(cl, bnd, tctx, ctx)))(),
				xanAuditEffCond(alTail(cls), bnd, tctx, ctx),
			)
		} else {
			return xanAuditEffCond(alTail(cls), bnd, tctx, ctx)
		}
	}
}

// Validate type annotations inside bind/mv-let and lambda forms within effectful function bodies without restricting effects.
func xanAuditEffExprList(xs any, bnd any, tctx any, ctx any) any {
	if (xs == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(_r(xanAuditEffExpr(alHead(xs), bnd, tctx, ctx)))(),
			xanAuditEffExprList(alTail(xs), bnd, tctx, ctx),
		)
	}
}

// Walk an effectful expression solely to validate embedded typed bind/mv-let and lambda annotations.
func xanAuditEffExpr(expr any, bnd any, tctx any, ctx any) any {
	if ((!pairp(expr)) || (!alTruthy(xanProperListP(expr)))) {
		return alCons(true, nil)
	} else {
		hd := alHead(expr)
		if (!symbolp(hd)) {
			return xanAuditEffExprList(expr, bnd, tctx, ctx)
		} else if (alEq(hd, alSym("quote")) ||
			alEq(hd, alSym("__xa_vec_lit")) ||
			alEq(hd, alSym("__xan_float")) ||
			alHas(bnd, hd)) {
			if alHas(bnd, hd) {
				return xanAuditEffExprList(alTail(expr), bnd, tctx, ctx)
			} else {
				return alCons(true, nil)
			}
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			(xanProperListLen(expr) >= 3)) {
			return xanLetOk(
				(nbnd(xanAuditEffLetBinds(alHead(alTail(expr)), bnd, alEq(hd, alSym("let*")), tctx, ctx)))(),
				xanAuditEffExprList(alTail(alTail(expr)), nbnd, tctx, ctx),
			)
		} else if alEq(hd, alSym("cond")) {
			return xanAuditEffCond(alTail(expr), bnd, tctx, ctx)
		} else if (alEq(hd, alSym("case")) && (xanProperListLen(expr) >= 2)) {
			return xanLetOk(
				(_dk(xanCaseValidateClauses(alTail(alTail(expr)), nil, nil)))(_sr(xanAuditEffExpr(alHead(alTail(expr)), bnd, tctx, ctx))),
				xanAuditEffCase(alTail(alTail(expr)), bnd, tctx, ctx),
			)
		} else if (alEq(hd, alSym("match")) && (xanProperListLen(expr) >= 2)) {
			return xanLetOk(
				(_sr(xanAuditEffExpr(alHead(alTail(expr)), bnd, tctx, ctx)))(),
				xanAuditEffMatch(alTail(alTail(expr)), bnd, tctx, ctx),
			)
		} else if (alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) {
			if (xanProperListLen(expr) < 4) {
				return alCons(nil, alCat("Malformed ", alStr(hd), " in ", ctx))
			} else {
				return xanLetOk(
					(bv(xanParseBindSpecs(alHead(alTail(expr)), alCat(alStr(hd), " in ", ctx))))(
						_bt(xanAuditTypedSpecs(alAt(bv, 1), tctx, alCat(alStr(hd), " binder"), ctx)),
						_pr(xanAuditEffExpr(nth(2, expr), bnd, tctx, ctx)),
					),
					xanAuditEffExprList(alTail(alTail(alTail(expr))), xanModBindSyms(alAt(bv, 0), bnd), tctx, ctx),
				)
			}
		} else if alEq(hd, alSym("lambda")) {
			return xanLetOk(
				(lv(xanSplitLambda(expr, ctx)))(
					_pt(xanAuditTypedSpecs(alAt(lv, 1), tctx, "lambda parameter", ctx)),
					_rst(xanAuditRestSpec(alAt(lv, 6), alAt(lv, 7), tctx, ctx)),
					_rt(
						func() any {
							if alTruthy(alAt(lv, 3)) {
								return xanLetOk(
									(rexp(
										xanResolveRetTypeExpr(
											alAt(lv, 4),
											alAt(tctx, 0),
											alAt(tctx, 1),
											alAt(tctx, 2),
											alAt(tctx, 3),
											alCat("lambda return type in ", ctx),
										),
									))(),
									func() any { if alTruthy(xanTypeIsUniqueP(rexp)) { return alCons(nil, alCat("Unique '!' type is forbidden in lambda return type in ", ctx, ": ", alStr(rexp))) }; return alCons(true, rexp) }(),
								)
							} else {
								return alCons(true, nil)
							}
						}(),
					),
				),
				xanAuditEffExprList(alAt(lv, 5), xanModBindSyms(alAt(lv, 0), bnd), tctx, ctx),
			)
		} else {
			return xanAuditEffExprList(alTail(expr), bnd, tctx, ctx)
		}
	}
}

// Audit let/par-let/let* bindings for purity, well-formedness, and duplicate parallel binders.
func xanAuditLetBinds(binds any, bnd any, seqP any, seen any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if (binds == nil) {
		return alCons(true, bnd)
	} else if (!pairp(binds)) {
		return xanErrCat("Malformed let bindings in ", ctx)
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xanProperListLen(b) == 2)) { return xanLetLhsParts(alHead(b)) }; return nil }()
		if (lp == nil) {
			return xanErrCat("Malformed let binding in ", ctx)
		} else {
			nm := alHead(lp)
			if ((!alTruthy(seqP)) && alHas(seen, nm)) {
				return alCons(nil, alCat("Duplicate binder '", alStr(nm), "' in parallel let/par-let in ", ctx))
			} else {
				return xanLetOk(
					(vr(
						xanAuditExpr(
							alHead(alTail(b)),
							func() any { if alTruthy(seqP) { return bnd }; return bnd }(),
							ctx,
							allowed,
							effects,
							dmap,
							smap,
							vmap,
							tctx,
						),
					))(),
					func() any {
						nbnd := alPut(bnd, nm, true)
						if alTruthy(seqP) {
							return xanAuditLetBinds(alTail(binds), nbnd, true, seen, ctx, allowed, effects, dmap, smap, vmap, tctx)
						} else {
							return xanLetOk(
								(rr(
									xanAuditLetBinds(
										alTail(binds),
										bnd,
										nil,
										alPut(seen, nm, true),
										ctx,
										allowed,
										effects,
										dmap,
										smap,
										vmap,
										tctx,
									),
								))(),
								alCons(true, alPut(rr, nm, true)),
							)
						}
					}(),
				)
			}
		}
	}
}

// Run the static purity, hygiene, and exhaustiveness audit over every expression in a list.
func xanAuditExprList(xs any, bnd any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if (xs == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanAuditExpr(alHead(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(),
			xanAuditExprList(alTail(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
		)
	}
}

// Audit cond clauses, rejecting unbound 'else (Alien cond uses t) and auditing tests/bodies.
func xanAuditCondClauses(cls any, bnd any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2))) {
			return xanErrCat("Malformed cond clause in ", ctx)
		} else if (alEq(alHead(cl), alSym("else")) && (!(alHas(bnd, alSym("else"))))) {
			return alCons(nil, alCat("Invalid cond clause in ", ctx, ": cond uses t, not unbound else"))
		} else {
			return xanLetOk(
				(r(xanAuditExprList(cl, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(),
				xanAuditCondClauses(alTail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
			)
		}
	}
}

// Audit case branch bodies for purity and hygiene.
func xanAuditCaseClauses(cls any, bnd any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2))) {
			return xanErrCat("Malformed case clause in ", ctx)
		} else {
			return xanLetOk(
				(r(xanAuditExprList(alTail(cl), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(),
				xanAuditCaseClauses(alTail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
			)
		}
	}
}

// Audit match clause patterns, :when guards, and bodies with pattern variables in scope.
func xanAuditMatchClauses(cls any, bnd any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return xanErrCat("Match error: malformed match clause in ", ctx)
		} else {
			return xanLetOk(
				(pr(xanPatCollectVars(alAt(sr, 1), vmap, smap, map[any]any{}, ctx)))(),
				func() any {
					pvars := xanPatVarList(alAt(sr, 1), vmap, nil)
					abnd := xanModBindSyms(pvars, bnd)
					return xanLetOk(
						(gr(func() any { if alTruthy(alAt(sr, 2)) { return xanAuditExpr(alAt(sr, 3), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx) }; return alCons(true, nil) }()))(br(xanAuditExprList(alAt(sr, 4), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx))),
						xanAuditMatchClauses(alTail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
					)
				}(),
			)
		}
	}
}

// Static purity and hygiene auditor rejecting impure ops, effectful/special value leaks, local-var calls, and non-exhaustive matches.
func xanAuditExpr(expr any, bnd any, ctx any, allowed any, effects any, dmap any, smap any, vmap any, tctx any) any {
	if vecp(expr) {
		return alCons(true, nil)
	} else if (!pairp(expr)) {
		if (symbolp(expr) && (!(expr == nil)) && (!(alEq(expr, true))) && (!(alHas(bnd, expr)))) {
			if (alTruthy(xanImpureOpP(expr)) || alHas(effects, expr)) {
				return alCons(nil, alCat("Purity violation in ", ctx, ": effectful op/function cannot be used as value: ", alStr(expr)))
			} else if alTruthy(xanSpecialHeadP(expr)) {
				return alCons(nil, alCat("Purity violation in ", ctx, ": special form cannot be used as bare value: ", alStr(expr)))
			} else if (alHas(vmap, expr) || alHas(allowed, expr)) {
				return alCons(true, nil)
			} else {
				return alCons(true, nil)
			}
		} else {
			return alCons(true, nil)
		}
	} else if (!alTruthy(xanProperListP(expr))) {
		return xanErrCat("Improper call form in ", ctx)
	} else {
		hd := alHead(expr)
		if (!symbolp(hd)) {
			return alCons(nil, alCat("Purity violation in ", ctx, ": non-symbol call head"))
		} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return alCons(true, nil)
		} else if alTruthy(xanImpureOpP(hd)) {
			return alCons(nil, alCat("Purity violation in ", ctx, ": forbidden impure form (", alStr(hd), " ...)"))
		} else if alHas(bnd, hd) {
			return alCons(nil, alCat("Hygiene violation in ", ctx, ": cannot call local variable '", alStr(hd), "' in call-head position"))
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			if (xanProperListLen(expr) < 3) {
				return alCons(nil, alCat("Malformed ", alStr(hd), " in ", ctx))
			} else {
				return xanLetOk(
					(br(
						xanAuditLetBinds(
							alHead(alTail(expr)),
							bnd,
							alEq(hd, alSym("let*")),
							map[any]any{},
							ctx,
							allowed,
							effects,
							dmap,
							smap,
							vmap,
							tctx,
						),
					))(),
					xanAuditExprList(alTail(alTail(expr)), br, ctx, allowed, effects, dmap, smap, vmap, tctx),
				)
			}
		} else if (alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) {
			if (xanProperListLen(expr) < 4) {
				return alCons(nil, alCat("Malformed ", alStr(hd), " in ", ctx))
			} else {
				return xanLetOk(
					(bv(xanParseBindSpecs(alHead(alTail(expr)), alCat(alStr(hd), " in ", ctx))))(_bt(xanAuditTypedSpecs(alAt(bv, 1), tctx, alCat(alStr(hd), " binder"), ctx))),
					func() any {
						prod := nth(2, expr)
						return xanLetOk(
							(pr(func() any { if (pairp(prod) && alEq(alHead(prod), alSym("values")) && alTruthy(xanProperListP(prod))) { return func() any { if (alTail(prod) == nil) { return alCons(nil, alCat("Malformed (values) in ", ctx, ": requires at least 1 argument")) }; return xanAuditExprList(alTail(prod), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) }() }; return xanAuditExpr(prod, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) }()))(),
							func() any {
								nbnd := xanModBindSyms(alAt(bv, 0), bnd)
								return xanAuditExprList(
									alTail(alTail(alTail(expr))),
									nbnd,
									ctx,
									allowed,
									effects,
									dmap,
									smap,
									vmap,
									tctx,
								)
							}(),
						)
					}(),
				)
			}
		} else if alEq(hd, alSym("lambda")) {
			return xanLetOk(
				(lv(xanSplitLambda(expr, ctx)))(
					_pt(xanAuditTypedSpecs(alAt(lv, 1), tctx, "lambda parameter", ctx)),
					_rst(xanAuditRestSpec(alAt(lv, 6), alAt(lv, 7), tctx, ctx)),
					_rt(
						func() any {
							if alTruthy(alAt(lv, 3)) {
								return xanLetOk(
									(rexp(
										xanResolveRetTypeExpr(
											alAt(lv, 4),
											alAt(tctx, 0),
											alAt(tctx, 1),
											alAt(tctx, 2),
											alAt(tctx, 3),
											alCat("lambda return type in ", ctx),
										),
									))(),
									func() any { if alTruthy(xanTypeIsUniqueP(rexp)) { return alCons(nil, alCat("Unique '!' type is forbidden in lambda return type in ", ctx, ": ", alStr(rexp))) }; return alCons(true, rexp) }(),
								)
							} else {
								return alCons(true, nil)
							}
						}(),
					),
				),
				func() any {
					if alTruthy(alAt(lv, 6)) {
						return alCons(nil, alCat("Verification error in ", ctx, ": variadic &rest lambda is not modeled in pure verification (fails closed)"))
					} else {
						nbnd := xanModBindSyms(alAt(lv, 0), bnd)
						return xanAuditExprList(alAt(lv, 5), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
					}
				}(),
			)
		} else if alEq(hd, alSym("values")) {
			if (xanProperListLen(alTail(expr)) < 1) {
				return alCons(nil, alCat("Malformed (values) in ", ctx, ": requires at least 1 argument"))
			} else {
				return xanAuditExprList(alTail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
			}
		} else if alEq(hd, alSym("cond")) {
			return xanAuditCondClauses(alTail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
		} else if alEq(hd, alSym("case")) {
			if (xanProperListLen(expr) < 2) {
				return xanErrCat("Malformed case in ", ctx)
			} else {
				return xanLetOk(
					(dk(xanCaseValidateClauses(alTail(alTail(expr)), nil, nil)))(sr(xanAuditExpr(alHead(alTail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))),
					xanAuditCaseClauses(alTail(alTail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
				)
			}
		} else if alEq(hd, alSym("match")) {
			if (xanProperListLen(expr) < 2) {
				return xanErrCat("Malformed match in ", ctx)
			} else {
				return xanLetOk(
					(sr(xanAuditExpr(alHead(alTail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(items(xanExpandMatchClauses(alTail(alTail(expr)), nil))),
					func() any {
						hasAdt := xanItemsHasAdtP(items, vmap)
						return xanLetOk(
							exr(
								xanCheckMatchExhaust(
									items,
									hasAdt,
									nil,
									nil,
									nil,
									nil,
									nil,
									nil,
									nil,
									map[any]any{},
									true,
									dmap,
									vmap,
									ctx,
								),
							)(),
							xanAuditMatchClauses(alTail(alTail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx),
						)
					}(),
				)
			}
		} else if alHas(effects, hd) {
			return alCons(nil, alCat("Purity violation in ", ctx, ": pure code cannot call effectful function ", alStr(hd)))
		} else if (alTruthy(xanPureSpecialP(hd)) || alTruthy(xanPureBuiltinP(hd)) || alHas(allowed, hd)) {
			return xanAuditExprList(alTail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
		} else {
			return alCons(nil, alCat("Purity/verification error in ", ctx, ": disallowed or unknown op (", alStr(hd), " ...)"))
		}
	}
}

// Call Graph & Recursion / Mutual-Cycle Analysis
// Collect user-defined function calls within an expression for call-graph and recursion analysis.
func xanCollectCallsExpr(expr any, fnmap any, bnd any, acc any) any {
	if (!pairp(expr)) {
		return acc
	} else if (!alTruthy(xanProperListP(expr))) {
		return acc
	} else {
		hd := alHead(expr)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit")) || alEq(hd, alSym("__xan_float"))) {
			return acc
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			bs := alHead(alTail(expr))
			a1 := xanCollectCallsBinds(bs, fnmap, bnd, alEq(hd, alSym("let*")), acc)
			nb := xanBindLetNames(bs, bnd)
			return xanCollectCallsList(alTail(alTail(expr)), fnmap, nb, a1)
		} else if (alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) {
			a1 := xanCollectCallsExpr(nth(2, expr), fnmap, bnd, acc)
			nb := xanModBindSyms(xanExtractBinderNames(alHead(alTail(expr)), nil), bnd)
			return xanCollectCallsList(alTail(alTail(alTail(expr))), fnmap, nb, a1)
		} else if alEq(hd, alSym("lambda")) {
			nb := xanModBindSyms(xanExtractBinderNames(alHead(alTail(expr)), nil), bnd)
			lrest := alTail(alTail(expr))
			lbody := func() any { if (pairp(lrest) && alTruthy(xanArrowSymP(alHead(lrest))) && pairp(alTail(lrest))) { return alTail(alTail(lrest)) }; return lrest }()
			return xanCollectCallsList(lbody, fnmap, nb, acc)
		} else if alEq(hd, alSym("cond")) {
			return xanCollectCallsCond(alTail(expr), fnmap, bnd, acc)
		} else if alEq(hd, alSym("case")) {
			return xanCollectCallsCase(
				alTail(alTail(expr)),
				fnmap,
				bnd,
				xanCollectCallsExpr(alHead(alTail(expr)), fnmap, bnd, acc),
			)
		} else if alEq(hd, alSym("match")) {
			return xanCollectCallsMatch(
				alTail(alTail(expr)),
				fnmap,
				bnd,
				xanCollectCallsExpr(alHead(alTail(expr)), fnmap, bnd, acc),
			)
		} else {
			a1 := func() any { if (symbolp(hd) && (!(alHas(bnd, hd))) && alHas(fnmap, hd)) { return alCons(hd, acc) }; return acc }()
			return xanCollectCallsList(alTail(expr), fnmap, bnd, a1)
		}
	}
}

// Add all variable names from a let binding list into the lexical shadow map during call collection.
func xanBindLetNames(bs any, bnd any) any {
	if (bs == nil) {
		return bnd
	} else {
		return xanBindLetNames(alTail(bs), alPut(bnd, alHead(xanLetLhsParts(alHead(alHead(bs)))), true))
	}
}

// Collect user function calls inside let/let*/par-let binding RHS expressions.
func xanCollectCallsBinds(bs any, fnmap any, bnd any, seqP any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		b := alHead(bs)
		a1 := xanCollectCallsExpr(alHead(alTail(b)), fnmap, bnd, acc)
		nb := func() any { if alTruthy(seqP) { return alPut(bnd, alHead(xanLetLhsParts(alHead(b))), true) }; return bnd }()
		return xanCollectCallsBinds(alTail(bs), fnmap, nb, seqP, a1)
	}
}

// Collect user function calls across a list of expressions.
func xanCollectCallsList(xs any, fnmap any, bnd any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xanCollectCallsList(alTail(xs), fnmap, bnd, xanCollectCallsExpr(alHead(xs), fnmap, bnd, acc))
	}
}

// Collect user function calls across all cond clause tests and bodies.
func xanCollectCallsCond(cls any, fnmap any, bnd any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		return xanCollectCallsCond(alTail(cls), fnmap, bnd, xanCollectCallsList(alHead(cls), fnmap, bnd, acc))
	}
}

// Collect user function calls across all case branch bodies.
func xanCollectCallsCase(cls any, fnmap any, bnd any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		return xanCollectCallsCase(
			alTail(cls),
			fnmap,
			bnd,
			xanCollectCallsList(alTail(alHead(cls)), fnmap, bnd, acc),
		)
	}
}

// Collect user function calls across match :when guards and bodies.
func xanCollectCallsMatch(cls any, fnmap any, bnd any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		__th_1 := func() any { if alTruthy(alAt(sr, 2)) { return xanCollectCallsExpr(alAt(sr, 3), fnmap, bnd, acc) }; return acc }()
		__th_2 := xanCollectCallsList(alAt(sr, 4), fnmap, bnd, __th_1)
		return xanCollectCallsMatch(alTail(cls), fnmap, bnd, __th_2)
	}
}

// Deduplicate a list of callee symbols while preserving order.
func xanDedupSyms(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alHas(seen, alHead(xs)) {
		return xanDedupSyms(alTail(xs), seen, acc)
	} else {
		return xanDedupSyms(alTail(xs), alPut(seen, alHead(xs), true), alCons(alHead(xs), acc))
	}
}

// The purity audit already rejected calls from pure functions into effectful
// functions. Verification also skips effectful bodies, so their edges cannot
// affect pure recursion or contract checks.
func xanBuildCg(defuns any, fnmap any, cg any) any {
	if (defuns == nil) {
		return cg
	} else {
		d := alHead(defuns)
		if alEq(alAt(d, 4), alSym("effect")) {
			return xanBuildCg(alTail(defuns), fnmap, cg)
		} else {
			nm := alAt(d, 0)
			bnd := xanModBindSyms(alAt(d, 1), map[any]any{})
			reqs := alAt(d, 6)
			ens := alAt(d, 7)
			decs := alAt(d, 8)
			c0 := xanCollectCallsList(alAt(d, 9), fnmap, bnd, nil)
			c1 := func() any { if (reqs == nil) { return c0 }; return xanCollectCallsList(reqs, fnmap, bnd, c0) }()
			c2 := func() any { if (ens == nil) { return c1 }; return xanCollectCallsList(ens, fnmap, alPut(bnd, alSym("result"), true), c1) }()
			c3 := func() any { if (decs == nil) { return c2 }; return xanCollectCallsList(decs, fnmap, bnd, c2) }()
			cs := func() any { if (alTail(c3) == nil) { return c3 }; return xanDedupSyms(c3, map[any]any{}, nil) }()
			return xanBuildCg(
				alTail(defuns),
				fnmap,
				func() any { if (cs == nil) { return cg }; return alPut(cg, nm, cs) }(),
			)
		}
	}
}

// Gabow's path-based SCC pass uses an explicit DFS stack with pending
// edge lists and function-name finish markers. The active path holds vertices
// awaiting a component and candidates holds possible component roots.
func xanCgTrimRoots(candidates any, preorder any) any {
	if (cdar(candidates) > preorder) {
		return xanCgTrimRoots(alTail(candidates), preorder)
	} else {
		return candidates
	}
}

// Pop an entire multi-node SCC off Gabow's active stack and classify every member as 'mutual.
func xanCgClose(active any, root any, seen any) any {
	fn := caar(active)
	rest := alTail(active)
	newSeen := alPut(seen, fn, alSym("mutual"))
	if alEq(fn, root) {
		return alCons(rest, newSeen)
	} else {
		return xanCgClose(rest, root, newSeen)
	}
}

// Skip Gabow DFS when a function's outgoing edges all point to leaf functions with no outgoing edges.
func xanCgNonterminalEdgeP(edges any, cg any) any {
	return alAnd(
		(!(edges == nil)),
		func() any {
			return alOr(alHas(cg, alHead(edges)), func() any { return xanCgNonterminalEdgeP(alTail(edges), cg) })
		},
	)
}

// A positive preorder is live only within this scan. Finished vertices
// remain memoized as 'acyclic, 'self, or 'mutual for subsequent roots.
func xanCgScan(stack any, cg any, seen any, active any, candidates any, preorder any) any {
	if (stack == nil) {
		return seen
	} else if (alHead(stack) == nil) {
		return xanCgScan(alTail(stack), cg, seen, active, candidates, preorder)
	} else if symbolp(alHead(stack)) {
		fn := alHead(stack)
		if (!(alEq(fn, caar(candidates)))) {
			return xanCgScan(alTail(stack), cg, seen, active, candidates, preorder)
		} else if alEq(fn, caar(active)) {
			return xanCgScan(
				alTail(stack),
				cg,
				alPut(seen, fn, func() any { if alTruthy(member(fn, alGet(cg, fn))) { return alSym("self") }; return alSym("acyclic") }()),
				alTail(active),
				alTail(candidates),
				preorder,
			)
		} else {
			closed := xanCgClose(active, fn, seen)
			return xanCgScan(alTail(stack), cg, alTail(closed), alHead(closed), alTail(candidates), preorder)
		}
	} else {
		edges := alHead(stack)
		fn := alHead(edges)
		rest := alCons(alTail(edges), alTail(stack))
		index := alGet(seen, fn)
		if numberp(index) {
			return xanCgScan(rest, cg, seen, active, xanCgTrimRoots(candidates, index), preorder)
		} else if (index == nil) {
			outgoing := alGet(cg, fn)
			if (outgoing == nil) {
				return xanCgScan(rest, cg, seen, active, candidates, preorder)
			} else {
				entry := alCons(fn, preorder)
				return xanCgScan(
					alCons(outgoing, alCons(fn, rest)),
					cg,
					alPut(seen, fn, preorder),
					alCons(entry, active),
					alCons(entry, candidates),
					alWrap((preorder + 1)),
				)
			}
		} else {
			return xanCgScan(rest, cg, seen, active, candidates, preorder)
		}
	}
}

// Launch Gabow's path-based SCC scan from one unvisited call-graph root function.
func xanCgScanRoot(fn any, outgoing any, cg any, seen any) any {
	if (!(alTruthy(xanCgNonterminalEdgeP(outgoing, cg)))) {
		return seen
	} else {
		entry := alCons(fn, 1)
		return xanCgScan([]any{outgoing, fn}, cg, alPut(seen, fn, 1), []any{entry}, []any{entry}, 2)
	}
}

// Valid typed signatures always have a return annotation. Untyped functions
// are classified on demand when verification reaches them in source order.
func xanCgScanTyped(defuns any, cg any, seen any) any {
	if (defuns == nil) {
		return seen
	} else {
		d := alHead(defuns)
		fn := alAt(d, 0)
		next := func() any { if (alEq(alAt(d, 4), alSym("effect")) || (alAt(d, 3) == nil) || alHas(seen, fn)) { return seen }; return xanCgScanRoot(fn, alGet(cg, fn), cg, seen) }()
		return xanCgScanTyped(alTail(defuns), cg, next)
	}
}

// Construct a constant linear inequality k <= 0 with empty variable terms.
func xanLinConst(k any) any {
	return alCons(k, nil)
}

// Construct the unit linear expression 1 * x_v <= 0.
func xanLinVar(v any) any {
	return alCons(0, []any{alCons(v, 1)})
}

// Construct the single-term linear expression c * x_v <= 0 (or 0 <= 0 when c = 0).
func xanLinVarC(v any, c any) any {
	if (c == 0) {
		return alCons(0, nil)
	} else {
		return alCons(0, []any{alCons(v, c)})
	}
}

// Scale every sparse (var . coeff) term by an exact BigInt weight, dropping zeroed terms.
func xanLinScaleCoeffs(cs any, w any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else {
		p := alHead(cs)
		nc := (alTail(p) * w)
		if (nc == 0) {
			return xanLinScaleCoeffs(alTail(cs), w, acc)
		} else {
			return xanLinScaleCoeffs(alTail(cs), w, alCons(alCons(alHead(p), nc), acc))
		}
	}
}

// Multiply a canonical linear inequality by an exact BigInt scalar, sharing it for unit weight.
func xanLinScale(lin any, w any) any {
	if (w == 0) {
		return alCons(0, nil)
	} else if alEq(w, 1) {
		return lin
	} else {
		return alCons((alHead(lin) * w), xanLinScaleCoeffs(alTail(lin), w, nil))
	}
}

// Merge two ascending sparse variable-coefficient lists by exact BigInt addition, cancelling zeroes.
func xanLinMergeCoeffs(a any, b any, acc any) any {
	if (a == nil) {
		return xanRevAppend(acc, b)
	} else if (b == nil) {
		return xanRevAppend(acc, a)
	} else {
		pa := alHead(a)
		pb := alHead(b)
		va := alHead(pa)
		vb := alHead(pb)
		if (va < vb) {
			return xanLinMergeCoeffs(alTail(a), b, alCons(pa, acc))
		} else if (va > vb) {
			return xanLinMergeCoeffs(a, alTail(b), alCons(pb, acc))
		} else {
			sc := (alTail(pa) + alTail(pb))
			if (sc == 0) {
				return xanLinMergeCoeffs(alTail(a), alTail(b), acc)
			} else {
				return xanLinMergeCoeffs(alTail(a), alTail(b), alCons(alCons(va, sc), acc))
			}
		}
	}
}

// Add two canonical linear inequalities using exact BigInt arithmetic.
func xanLinAdd(l1 any, l2 any) any {
	return alCons((alHead(l1) + alHead(l2)), xanLinMergeCoeffs(alTail(l1), alTail(l2), nil))
}

// Negate ordered exact nonzero coefficients, sharing the last result cell with the final list.
func xanLinNegCoeffs(cs any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else {
		p := alHead(cs)
		neg := alCons(alHead(p), (0 - alTail(p)))
		rem := alTail(cs)
		if (rem == nil) {
			return xanRevAppend(acc, []any{neg})
		} else {
			return xanLinNegCoeffs(rem, alCons(neg, acc))
		}
	}
}

// Negate a canonical linear form directly: exact negation cannot introduce zero coefficients.
func xanLinNeg(l any) any {
	return alCons((0 - alHead(l)), xanLinNegCoeffs(alTail(l), nil))
}

// Subtract two canonical linear forms (l1 - l2) in exact BigInt arithmetic.
func xanLinSub(l1 any, l2 any) any {
	return xanLinAdd(l1, xanLinNeg(l2))
}

// Return true if a canonical linear inequality is a constant contradiction (c0 <= 0 with c0 > 0).
func xanLinIsContraP(l any) any {
	return ((alTail(l) == nil) && (alHead(l) > 0))
}

// Return true if a canonical linear inequality is a trivial tautology (c0 <= 0 with c0 <= 0).
func xanLinIsTautP(l any) any {
	return ((alTail(l) == nil) && (alHead(l) <= 0))
}

// Look up the exact BigInt coefficient of a variable in an ascending sparse coefficient list.
func xanLinCoeff(cs any, v any) any {
	if (cs == nil) {
		return 0
	} else {
		p := alHead(cs)
		if (alHead(p) == v) {
			return alTail(p)
		} else if (alHead(p) > v) {
			return 0
		} else {
			return xanLinCoeff(alTail(cs), v)
		}
	}
}

// Return the gcd across sparse coefficients, stopping at a unit coefficient.
func xanLinCoeffsGcd(cs any, g any) any {
	if (cs == nil) {
		return g
	} else {
		c := alTail(alHead(cs))
		if (alEq(c, 1) || alEq(c, -1)) {
			return 1
		} else {
			ng := xanGcd(g, c)
			if (ng == 1) {
				return 1
			} else {
				return xanLinCoeffsGcd(alTail(cs), ng)
			}
		}
	}
}

// Verify that a positive divisor d evenly divides every variable coefficient of a linear form.
func xanLinAllDivP(cs any, d any) any {
	if (cs == nil) {
		return true
	} else if (alMod(alTail(alHead(cs)), d) == 0) {
		return xanLinAllDivP(alTail(cs), d)
	} else {
		return nil
	}
}

// Divide every variable coefficient by an exact common divisor d.
func xanLinDivCoeffs(cs any, d any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else {
		p := alHead(cs)
		return xanLinDivCoeffs(alTail(cs), d, alCons(alCons(alHead(p), alDiv(alTail(p), d)), acc))
	}
}

// Exact CG integer division cut: requires d > 0 and d | c_i for all i
func xanLinCgDiv(l any, d any) any {
	if ((d <= 0) || (!(alTruthy(xanLinAllDivP(alTail(l), d))))) {
		return nil
	} else {
		return alCons(xanCeilDiv(alHead(l), d), xanLinDivCoeffs(alTail(l), d, nil))
	}
}

// Check structural validity of linear form against terms table (all vars must be int terms)
// Look up the semantic kind of a term ID in the terms table (mul/fdiv/fmod are always 'int).
func xanTermKind(v any, terms any) any {
	if ((!numberp(v)) || (!(alHas(terms, v)))) {
		return nil
	} else {
		d := alGet(terms, v)
		tag := alAt(d, 0)
		if (alEq(tag, alSym("mul")) ||
			alEq(tag, alSym("fdiv-c")) ||
			alEq(tag, alSym("fmod-c")) ||
			alEq(tag, alSym("fdiv")) ||
			alEq(tag, alSym("fmod"))) {
			return alSym("int")
		} else if alEq(tag, alSym("var")) {
			return alAt(d, 2)
		} else if alEq(tag, alSym("app")) {
			return alAt(d, 3)
		} else {
			return nil
		}
	}
}

// Return true if a term ID denotes an integer-typed symbolic term.
func xanTermIsIntP(v any, terms any) any {
	return alEq(xanTermKind(v, terms), alSym("int"))
}

// Kernel check verifying sparse coefficients are strictly ascending, non-zero, and reference int terms.
func xanLinValidCoeffsP(cs any, prev any, terms any) any {
	if (cs == nil) {
		return true
	} else if (!pairp(cs)) {
		return nil
	} else {
		p := alHead(cs)
		if (!(pairp(p) &&
			numberp(alHead(p)) &&
			numberp(alTail(p)) &&
			(!(alTail(p) == 0)) &&
			((prev == nil) || (prev < alHead(p))) &&
			alTruthy(xanTermIsIntP(alHead(p), terms)))) {
			return nil
		} else {
			return xanLinValidCoeffsP(alTail(cs), alHead(p), terms)
		}
	}
}

// Kernel check verifying a linear inequality is canonically well-formed over integer terms.
func xanLinValidP(l any, terms any) any {
	return alAnd(
		pairp(l),
		func() any {
			return alAnd(numberp(alHead(l)), func() any { return xanLinValidCoeffsP(alTail(l), nil, terms) })
		},
	)
}

// Pure lexicographic order on sparse monomials (guarantees multiplicative monotonicity over Z[x]).
func xanMonoCmp(m1 any, m2 any) any {
	if ((m1 == nil) && (m2 == nil)) {
		return 0
	} else if (m1 == nil) {
		return -1
	} else if (m2 == nil) {
		return 1
	} else {
		p1 := alHead(m1)
		p2 := alHead(m2)
		v1 := alHead(p1)
		v2 := alHead(p2)
		e1 := alTail(p1)
		e2 := alTail(p2)
		if (v1 < v2) {
			return 1
		} else if (v1 > v2) {
			return -1
		} else if (e1 < e2) {
			return -1
		} else if (e1 > e2) {
			return 1
		} else {
			return xanMonoCmp(alTail(m1), alTail(m2))
		}
	}
}

// Multiply two canonical sparse monomials by adding exponents of shared variables.
func xanMonoMul(m1 any, m2 any, acc any) any {
	if (m1 == nil) {
		return xanRevAppend(acc, m2)
	} else if (m2 == nil) {
		return xanRevAppend(acc, m1)
	} else {
		p1 := alHead(m1)
		p2 := alHead(m2)
		v1 := alHead(p1)
		v2 := alHead(p2)
		if (v1 < v2) {
			return xanMonoMul(alTail(m1), m2, alCons(p1, acc))
		} else if (v1 > v2) {
			return xanMonoMul(m1, alTail(m2), alCons(p2, acc))
		} else {
			return xanMonoMul(alTail(m1), alTail(m2), alCons(alCons(v1, (alTail(p1) + alTail(p2))), acc))
		}
	}
}

// Construct a constant multivariate integer polynomial (nil for 0).
func xanPolyConst(k any) any {
	if (k == 0) {
		return nil
	} else {
		return []any{alCons(nil, k)}
	}
}

// Construct a single-variable linear polynomial x_v over Z.
func xanPolyVar(v any) any {
	return []any{alCons([]any{alCons(v, 1)}, 1)}
}

// Add two canonical lex-sorted multivariate polynomials over Z, cancelling zero terms.
func xanPolyAdd(p1 any, p2 any, acc any) any {
	if (p1 == nil) {
		return xanRevAppend(acc, p2)
	} else if (p2 == nil) {
		return xanRevAppend(acc, p1)
	} else {
		t1 := alHead(p1)
		t2 := alHead(p2)
		c := xanMonoCmp(alHead(t1), alHead(t2))
		if (c < 0) {
			return xanPolyAdd(alTail(p1), p2, alCons(t1, acc))
		} else if (c > 0) {
			return xanPolyAdd(p1, alTail(p2), alCons(t2, acc))
		} else {
			sc := (alTail(t1) + alTail(t2))
			if (sc == 0) {
				return xanPolyAdd(alTail(p1), alTail(p2), acc)
			} else {
				return xanPolyAdd(alTail(p1), alTail(p2), alCons(alCons(alHead(t1), sc), acc))
			}
		}
	}
}

// Multiply every term of a multivariate polynomial by an exact BigInt scalar.
func xanPolyScale(p any, k any, acc any) any {
	if ((k == 0) || (p == nil)) {
		return reverse(acc)
	} else {
		t0 := alHead(p)
		return xanPolyScale(alTail(p), k, alCons(alCons(alHead(t0), (alTail(t0) * k)), acc))
	}
}

// Negate a multivariate integer polynomial.
func xanPolyNeg(p any) any {
	return xanPolyScale(p, -1, nil)
}

// Subtract two multivariate integer polynomials (p1 - p2).
func xanPolySub(p1 any, p2 any) any {
	return xanPolyAdd(p1, xanPolyNeg(p2), nil)
}

// Multiply a polynomial by a single (monomial, coefficient) term while preserving lex order.
func xanPolyMulTerm(m any, k any, p any, acc any) any {
	if (p == nil) {
		return reverse(acc)
	} else {
		t0 := alHead(p)
		return xanPolyMulTerm(
			m,
			k,
			alTail(p),
			alCons(alCons(xanMonoMul(m, alHead(t0), nil), (k * alTail(t0))), acc),
		)
	}
}

// Accumulate partial term products for multivariate polynomial multiplication.
func xanPolyMulLoop(p1 any, p2 any, acc any) any {
	if (p1 == nil) {
		return acc
	} else {
		t0 := alHead(p1)
		prod := xanPolyMulTerm(alHead(t0), alTail(t0), p2, nil)
		return xanPolyMulLoop(alTail(p1), p2, xanPolyAdd(acc, prod, nil))
	}
}

// Multiply two canonical multivariate integer polynomials over Z.
func xanPolyMul(p1 any, p2 any) any {
	if ((p1 == nil) || (p2 == nil)) {
		return nil
	} else {
		return xanPolyMulLoop(p1, p2, nil)
	}
}

// Standalone Kernel Check for Pure Ring Polynomial Laws (law / bidi-law / verify-theorem)
// Kernel check ensuring a polynomial law variable or let binder is a non-reserved symbol.
func xanKPolyValidBinderP(s any) any {
	return (symbolp(s) && (!(s == nil)) && (!(alEq(s, true))) && (!alTruthy(xanReservedOpP(s))))
}

// Kernel ring evaluator compiling a pure (+, -, *, let, let*, progn) AST into a canonical polynomial over Z.
func xanKPolyOfAst(expr any, env any) any {
	if numberp(expr) {
		return alCons(true, xanPolyConst(expr))
	} else if symbolp(expr) {
		if ((!(expr == nil)) && (!(alEq(expr, true))) && alHas(env, expr)) {
			return alCons(true, alGet(env, expr))
		} else {
			return alCons(nil, "unbound variable in polynomial law")
		}
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		n := xanProperListLen(args)
		if alHas(env, hd) {
			return xanErrCat("local variable cannot be called in polynomial law: ", alStr(hd))
		} else if alEq(hd, alSym("+")) {
			if (n < 2) {
				return alCons(nil, "bad + arity")
			} else {
				return xanKPolyFoldAdd(args, env, nil)
			}
		} else if alEq(hd, alSym("*")) {
			if (n < 2) {
				return alCons(nil, "bad * arity")
			} else {
				return xanKPolyFoldMul(args, env, xanPolyConst(1))
			}
		} else if alEq(hd, alSym("-")) {
			if (n == 1) {
				return xanLetOk((r(xanKPolyOfAst(alHead(args), env)))(), alCons(true, xanPolyNeg(r)))
			} else if (n >= 2) {
				return xanLetOk((r0(xanKPolyOfAst(alHead(args), env)))(), xanKPolyFoldSub(alTail(args), env, r0))
			} else {
				return alCons(nil, "bad - arity")
			}
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) {
			if ((n < 2) || (!alTruthy(xanProperListP(alHead(args))))) {
				return alCons(nil, "malformed let in law")
			} else {
				return xanLetOk(
					(br(xanKPolyEvalParBinds(alHead(args), env, env, map[any]any{})))(),
					xanKPolyProgn(alTail(args), br),
				)
			}
		} else if alEq(hd, alSym("let*")) {
			if ((n < 2) || (!alTruthy(xanProperListP(alHead(args))))) {
				return alCons(nil, "malformed let* in law")
			} else {
				return xanLetOk((br(xanKPolyEvalSeqBinds(alHead(args), env)))(), xanKPolyProgn(alTail(args), br))
			}
		} else if (alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena"))) {
			if (args == nil) {
				return alCons(nil, "empty progn")
			} else {
				return xanKPolyProgn(args, env)
			}
		} else {
			return xanErrCat("non-polynomial op in law: ", alStr(hd))
		}
	} else {
		return alCons(nil, "non-polynomial expr in law")
	}
}

// Fold n-ary addition into a canonical polynomial in the kernel ring checker.
func xanKPolyFoldAdd(args any, env any, acc any) any {
	if (args == nil) {
		return alCons(true, acc)
	} else {
		return xanLetOk(
			(r(xanKPolyOfAst(alHead(args), env)))(),
			xanKPolyFoldAdd(alTail(args), env, xanPolyAdd(acc, r, nil)),
		)
	}
}

// Fold n-ary multiplication into a canonical polynomial in the kernel ring checker.
func xanKPolyFoldMul(args any, env any, acc any) any {
	if (args == nil) {
		return alCons(true, acc)
	} else {
		return xanLetOk(
			(r(xanKPolyOfAst(alHead(args), env)))(),
			xanKPolyFoldMul(alTail(args), env, xanPolyMul(acc, r)),
		)
	}
}

// Fold left-associative subtraction into a canonical polynomial in the kernel ring checker.
func xanKPolyFoldSub(args any, env any, acc any) any {
	if (args == nil) {
		return alCons(true, acc)
	} else {
		return xanLetOk(
			(r(xanKPolyOfAst(alHead(args), env)))(),
			xanKPolyFoldSub(alTail(args), env, xanPolySub(acc, r)),
		)
	}
}

// Evaluate parallel let/par-let bindings in the kernel ring evaluator while rejecting duplicate binders.
func xanKPolyEvalParBinds(bs any, evalEnv any, outEnv any, seen any) any {
	if (bs == nil) {
		return alCons(true, outEnv)
	} else {
		b := alHead(bs)
		if (!(pairp(b) && (xanProperListLen(b) == 2) && alTruthy(xanKPolyValidBinderP(alHead(b))))) {
			return alCons(nil, "bad let binding")
		} else if alHas(seen, alHead(b)) {
			return alCons(nil, "duplicate let binder")
		} else {
			return xanLetOk(
				(vr(xanKPolyOfAst(alHead(alTail(b)), evalEnv)))(),
				xanKPolyEvalParBinds(
					alTail(bs),
					evalEnv,
					alPut(outEnv, alHead(b), vr),
					alPut(seen, alHead(b), true),
				),
			)
		}
	}
}

// Evaluate sequential let* bindings in the kernel ring evaluator.
func xanKPolyEvalSeqBinds(bs any, env any) any {
	if (bs == nil) {
		return alCons(true, env)
	} else {
		b := alHead(bs)
		if (!(pairp(b) && (xanProperListLen(b) == 2) && alTruthy(xanKPolyValidBinderP(alHead(b))))) {
			return alCons(nil, "bad let* binding")
		} else {
			return xanLetOk(
				(vr(xanKPolyOfAst(alHead(alTail(b)), env)))(),
				xanKPolyEvalSeqBinds(alTail(bs), alPut(env, alHead(b), vr)),
			)
		}
	}
}

// Evaluate a progn/with-arena sequence in the kernel ring evaluator, checking every expression.
func xanKPolyProgn(xs any, env any) any {
	if (alTail(xs) == nil) {
		return xanKPolyOfAst(alHead(xs), env)
	} else {
		return xanLetOk((r(xanKPolyOfAst(alHead(xs), env)))(), xanKPolyProgn(alTail(xs), env))
	}
}

// Map distinct law variables to fresh polynomial indeterminate IDs for kernel ring checking.
func xanKMakePolyEnv(vars any, idx any, env any) any {
	if (vars == nil) {
		return alCons(true, env)
	} else if (!pairp(vars)) {
		return alCons(nil, nil)
	} else {
		v := alHead(vars)
		if ((!alTruthy(xanKPolyValidBinderP(v))) || alHas(env, v)) {
			return alCons(nil, nil)
		} else {
			return xanKMakePolyEnv(alTail(vars), alWrap((idx + 1)), alPut(env, v, xanPolyVar(idx)))
		}
	}
}

// Zero-trust kernel check certifying a ring identity (law/bidi-law/verify-theorem) by canonical polynomial equality.
func xanKCheckPolyLaw(vars any, lhs any, rhs any) any {
	er := xanKMakePolyEnv(vars, 0, map[any]any{})
	if (alHead(er) == nil) {
		return nil
	} else {
		env := alTail(er)
		pl := xanKPolyOfAst(lhs, env)
		pr := xanKPolyOfAst(rhs, env)
		return alAnd(
			alHead(pl),
			func() any {
				return alAnd(alHead(pr), func() any { return alEqual(alTail(pl), alTail(pr)) })
			},
		)
	}
}

// Kernel check for polynomial identity over bank + terms definitions
func xanKPolyOfLinRhs(v any, c0 any, cs any, pmap any) any {
	return xanKPolyLinLoop(v, cs, pmap, xanPolyConst((0 - c0)))
}

// Substitute existing polynomial definitions into the remaining terms of a linear equality RHS.
func xanKPolyLinLoop(v any, cs any, pmap any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		p := alHead(cs)
		u := alHead(p)
		c := alTail(p)
		if (u == v) {
			return xanKPolyLinLoop(v, alTail(cs), pmap, acc)
		} else {
			pu := alMapGetOr(pmap, u, xanPolyVar(u))
			term := xanPolyScale(pu, (0 - c), nil)
			return xanKPolyLinLoop(v, alTail(cs), pmap, xanPolyAdd(acc, term, nil))
		}
	}
}

// Zero-trust kernel replayer verifying acyclic lin-def and mul-def polynomial substitutions against the CG bank.
func xanKPolyReplayDefs(steps any, bank any, bankN any, terms any, pmap any) any {
	if (steps == nil) {
		return alCons(true, pmap)
	} else {
		st := alHead(steps)
		tag := func() any { if pairp(st) { return alHead(st) }; return nil }()
		if (alEq(tag, alSym("lin-def")) && (xanProperListLen(st) == 4)) {
			v := nth(1, st)
			i1 := nth(2, st)
			i2 := nth(3, st)
			if ((!numberp(v)) ||
				alHas(pmap, v) ||
				(!(alTruthy(xanTermIsIntP(v, terms)))) ||
				(!numberp(i1)) ||
				(!numberp(i2)) ||
				(i1 < 0) ||
				(i1 >= bankN) ||
				(i2 < 0) ||
				(i2 >= bankN)) {
				return alCons(nil, nil)
			} else {
				l1 := alGet(bank, i1)
				l2 := alGet(bank, i2)
				s := xanLinAdd(l1, l2)
				if ((alHead(s) == 0) && (alTail(s) == nil) && (xanLinCoeff(alTail(l1), v) == 1)) {
					pv := xanKPolyOfLinRhs(v, alHead(l1), alTail(l1), pmap)
					return xanKPolyReplayDefs(alTail(steps), bank, bankN, terms, alPut(pmap, v, pv))
				} else {
					return alCons(nil, nil)
				}
			}
		} else if (alEq(tag, alSym("mul-def")) && (xanProperListLen(st) == 2)) {
			v := nth(1, st)
			if ((!numberp(v)) || alHas(pmap, v) || (!(alHas(terms, v)))) {
				return alCons(nil, nil)
			} else {
				td := alGet(terms, v)
				if (!(alEq(alAt(td, 0), alSym("mul")))) {
					return alCons(nil, nil)
				} else {
					va := alAt(td, 1)
					vb := alAt(td, 2)
					if ((va == v) ||
						(vb == v) ||
						(!(alTruthy(xanTermIsIntP(va, terms)))) ||
						(!(alTruthy(xanTermIsIntP(vb, terms))))) {
						return alCons(nil, nil)
					} else {
						pa := alMapGetOr(pmap, va, xanPolyVar(va))
						pb := alMapGetOr(pmap, vb, xanPolyVar(vb))
						pv := xanPolyMul(pa, pb)
						return xanKPolyReplayDefs(alTail(steps), bank, bankN, terms, alPut(pmap, v, pv))
					}
				}
			}
		} else {
			return alCons(nil, nil)
		}
	}
}

// Zero-trust kernel check proving v1 = v2 via replayed linear and multiplicative polynomial definitions.
func xanKCheckPolyDefEq(bank any, bankN any, terms any, v1 any, v2 any, defSteps any) any {
	if ((!(alTruthy(xanTermIsIntP(v1, terms)))) ||
		(!(alTruthy(xanTermIsIntP(v2, terms)))) ||
		(!alTruthy(xanProperListP(defSteps)))) {
		return nil
	} else {
		r := xanKPolyReplayDefs(defSteps, bank, bankN, terms, map[any]any{})
		if (alHead(r) == nil) {
			return nil
		} else {
			pmap := alTail(r)
			p1 := alMapGetOr(pmap, v1, xanPolyVar(v1))
			p2 := alMapGetOr(pmap, v2, xanPolyVar(v2))
			return alEqual(p1, p2)
		}
	}
}

// Helper: check if pair (t1 . t2) or (t2 . t1) is in list of pairs (exact BigInt =)
func xanPairMemSymP(xs any, a any, b any) any {
	if (xs == nil) {
		return nil
	} else {
		p := alHead(xs)
		if (((alHead(p) == a) && (alTail(p) == b)) || ((alHead(p) == b) && (alTail(p) == a))) {
			return true
		} else {
			return xanPairMemSymP(alTail(xs), a, b)
		}
	}
}

// Return true for exact integer vector kinds (i64vec, i32vec, u8vec), excluding quantizing f32vec.
func xanExactIntVecKindP(vt any) any {
	return (alEq(vt, alSym("i64vec")) || alEq(vt, alSym("i32vec")) || alEq(vt, alSym("u8vec")))
}

// Kernel check proving two terms are semantically disjoint (distinct ADT ctors, bool lits, or exact str/sym lits).
func xanTermsDisjointP(t1 any, t2 any, terms any) any {
	if ((!numberp(t1)) || (!numberp(t2)) || (!(alHas(terms, t1))) || (!(alHas(terms, t2)))) {
		return nil
	} else {
		d1 := alGet(terms, t1)
		d2 := alGet(terms, t2)
		if (alEq(alAt(d1, 0), alSym("app")) && alEq(alAt(d2, 0), alSym("app"))) {
			op1 := alAt(d1, 1)
			op2 := alAt(d2, 1)
			if (pairp(op1) &&
				alEq(alHead(op1), alSym("ctor")) &&
				pairp(op2) &&
				alEq(alHead(op2), alSym("ctor"))) {
				return (!(alEq(alTail(op1), alTail(op2))))
			} else if (pairp(op1) &&
				alEq(alHead(op1), alSym("bool-lit")) &&
				pairp(op2) &&
				alEq(alHead(op2), alSym("bool-lit"))) {
				return (!(alEq(alTail(op1), alTail(op2))))
			} else if (pairp(op1) && alEq(alHead(op1), alSym("lit")) && pairp(op2) && alEq(alHead(op2), alSym("lit"))) {
				k1 := alAt(d1, 3)
				k2 := alAt(d2, 3)
				return ((alEq(k1, alSym("str")) || alEq(k1, alSym("sym"))) &&
					alEq(k1, k2) &&
					(!(alEqual(alTail(op1), alTail(op2)))))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Kernel Term-Equality Checker (xan-k-check-teq) -- enforces matching term kinds + exact int checks
// Kernel helper verifying pointwise term-equality proofs across argument lists for congruence.
func xanKCheckTeqList(hypsLe any, hypsTeq any, terms any, pfs any, a1 any, a2 any, depth any) any {
	if ((pfs == nil) && (a1 == nil) && (a2 == nil)) {
		return true
	} else if ((!pairp(pfs)) || (!pairp(a1)) || (!pairp(a2))) {
		return nil
	} else {
		return alAnd(
			xanKCheckTeq(hypsLe, hypsTeq, terms, alHead(pfs), alHead(a1), alHead(a2), alWrap((depth + 1))),
			func() any {
				return xanKCheckTeqList(hypsLe, hypsTeq, terms, alTail(pfs), alTail(a1), alTail(a2), depth)
			},
		)
	}
}

// Zero-trust kernel checker for term-equality proofs (refl, hyp, sym, trans, congr, lia-eq, struct-proj, vec axioms, ctor-inj).
func xanKCheckTeq(hypsLe any, hypsTeq any, terms any, pf any, t1 any, t2 any, depth any) any {
	if ((depth > 64) ||
		(!pairp(pf)) ||
		(!alTruthy(xanProperListP(pf))) ||
		(!numberp(t1)) ||
		(!numberp(t2)) ||
		(!(alHas(terms, t1))) ||
		(!(alHas(terms, t2))) ||
		(!(alEqual(xanTermKind(t1, terms), xanTermKind(t2, terms))))) {
		return nil
	} else {
		tag := alHead(pf)
		if alEq(tag, alSym("refl")) {
			return (t1 == t2)
		} else if alEq(tag, alSym("hyp")) {
			return xanPairMemSymP(hypsTeq, t1, t2)
		} else if (alEq(tag, alSym("sym")) && (xanProperListLen(pf) == 2)) {
			return xanKCheckTeq(hypsLe, hypsTeq, terms, alHead(alTail(pf)), t2, t1, alWrap((depth + 1)))
		} else if (alEq(tag, alSym("trans")) && (xanProperListLen(pf) == 4)) {
			mid := nth(1, pf)
			return alAnd(
				numberp(mid),
				func() any {
					return alAnd(
						alHas(terms, mid),
						func() any {
							return alAnd(
								xanKCheckTeq(hypsLe, hypsTeq, terms, nth(2, pf), t1, mid, alWrap((depth + 1))),
								func() any {
									return xanKCheckTeq(hypsLe, hypsTeq, terms, nth(3, pf), mid, t2, alWrap((depth + 1)))
								},
							)
						},
					)
				},
			)
		} else if (alEq(tag, alSym("congr")) && (xanProperListLen(pf) == 2)) {
			d1 := alGet(terms, t1)
			d2 := alGet(terms, t2)
			return alAnd(
				alEq(alAt(d1, 0), alSym("app")),
				func() any {
					return alAnd(
						alEq(alAt(d2, 0), alSym("app")),
						func() any {
							return alAnd(
								alEqual(alAt(d1, 1), alAt(d2, 1)),
								func() any {
									return alAnd(
										xanProperListP(alHead(alTail(pf))),
										func() any {
											return xanKCheckTeqList(hypsLe, hypsTeq, terms, alHead(alTail(pf)), alAt(d1, 2), alAt(d2, 2), depth)
										},
									)
								},
							)
						},
					)
				},
			)
		} else if (alEq(tag, alSym("lia-eq")) && (xanProperListLen(pf) == 3)) {
			if (!(alTruthy(xanTermIsIntP(t1, terms)) && alTruthy(xanTermIsIntP(t2, terms)))) {
				return nil
			} else {
				ltIneq := xanLinAdd(xanLinSub(xanLinVar(t1), xanLinVar(t2)), xanLinConst(1))
				gtIneq := xanLinAdd(xanLinSub(xanLinVar(t2), xanLinVar(t1)), xanLinConst(1))
				return alAnd(
					xanKCheckRefutation(
						alCons(ltIneq, hypsLe),
						hypsTeq,
						nil,
						terms,
						nth(1, pf),
						alWrap((depth + 1)),
					),
					func() any {
						return xanKCheckRefutation(
							alCons(gtIneq, hypsLe),
							hypsTeq,
							nil,
							terms,
							nth(2, pf),
							alWrap((depth + 1)),
						)
					},
				)
			}
		} else if (alEq(tag, alSym("struct-proj")) && (xanProperListLen(pf) == 2)) {
			idx := alHead(alTail(pf))
			d1 := alGet(terms, t1)
			if (!(numberp(idx) &&
				(idx >= 0) &&
				alEq(alAt(d1, 0), alSym("app")) &&
				pairp(alAt(d1, 1)) &&
				alEq(alHead(alAt(d1, 1)), alSym("sget")) &&
				(xanProperListLen(alAt(d1, 2)) == 1))) {
				return nil
			} else {
				op1 := alTail(alAt(d1, 1))
				sn1 := alHead(op1)
				fi1 := alTail(op1)
				arg := alHead(alAt(d1, 2))
				if (!((fi1 == idx) && alHas(terms, arg))) {
					return nil
				} else {
					da := alGet(terms, arg)
					return (alEq(alAt(da, 0), alSym("app")) &&
						pairp(alAt(da, 1)) &&
						alEq(alHead(alAt(da, 1)), alSym("smake")) &&
						alEq(alTail(alAt(da, 1)), sn1) &&
						(idx < xanProperListLen(alAt(da, 2))) &&
						(nth(idx, alAt(da, 2)) == t2))
				}
			}
		} else if (alEq(tag, alSym("vec-ref-set-same")) && (xanProperListLen(pf) == 5)) {
			eqIj := nth(1, pf)
			vlenId := nth(2, pf)
			certGe0 := nth(3, pf)
			certLt := nth(4, pf)
			d1 := alGet(terms, t1)
			if (!(alEq(alAt(d1, 0), alSym("app")) &&
				pairp(alAt(d1, 1)) &&
				alEq(alHead(alAt(d1, 1)), alSym("vref")) &&
				alTruthy(xanExactIntVecKindP(alTail(alAt(d1, 1)))) &&
				(xanProperListLen(alAt(d1, 2)) == 2))) {
				return nil
			} else {
				vt := alTail(alAt(d1, 1))
				vs := nth(0, alAt(d1, 2))
				j := nth(1, alAt(d1, 2))
				if (!(alHas(terms, vs) &&
					alHas(terms, vlenId) &&
					alTruthy(xanTermIsIntP(j, terms)) &&
					alTruthy(xanTermIsIntP(vlenId, terms)))) {
					return nil
				} else {
					ds := alGet(terms, vs)
					dl := alGet(terms, vlenId)
					if (!(alEq(alAt(ds, 0), alSym("app")) &&
						pairp(alAt(ds, 1)) &&
						alEq(alHead(alAt(ds, 1)), alSym("vset")) &&
						alEq(alTail(alAt(ds, 1)), vt) &&
						(xanProperListLen(alAt(ds, 2)) == 3) &&
						alEq(alAt(dl, 0), alSym("app")) &&
						alEq(alAt(dl, 1), alSym("vlen")) &&
						(xanProperListLen(alAt(dl, 2)) == 1) &&
						(alHead(alAt(dl, 2)) == nth(0, alAt(ds, 2))))) {
						return nil
					} else {
						i := nth(1, alAt(ds, 2))
						x := nth(2, alAt(ds, 2))
						return alAnd(
							(x == t2),
							func() any {
								return alAnd(
									xanTermIsIntP(i, terms),
									func() any {
										return alAnd(
											xanTermIsIntP(x, terms),
											func() any {
												return alAnd(
													xanKCheckTeq(hypsLe, hypsTeq, terms, eqIj, i, j, alWrap((depth + 1))),
													func() any {
														return alAnd(
															xanKCheckRefutation(
																alCons(xanLinAdd(xanLinVar(i), xanLinConst(1)), hypsLe),
																hypsTeq,
																nil,
																terms,
																certGe0,
																alWrap((depth + 1)),
															),
															func() any {
																return xanKCheckRefutation(
																	alCons(xanLinSub(xanLinVar(vlenId), xanLinVar(i)), hypsLe),
																	hypsTeq,
																	nil,
																	terms,
																	certLt,
																	alWrap((depth + 1)),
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
				}
			}
		} else if (alEq(tag, alSym("vec-ref-make")) && (xanProperListLen(pf) == 3)) {
			certGe0 := nth(1, pf)
			certLt := nth(2, pf)
			d1 := alGet(terms, t1)
			if (!(alEq(alAt(d1, 0), alSym("app")) &&
				pairp(alAt(d1, 1)) &&
				alEq(alHead(alAt(d1, 1)), alSym("vref")) &&
				alTruthy(xanExactIntVecKindP(alTail(alAt(d1, 1)))) &&
				(xanProperListLen(alAt(d1, 2)) == 2))) {
				return nil
			} else {
				vt := alTail(alAt(d1, 1))
				vm := nth(0, alAt(d1, 2))
				j := nth(1, alAt(d1, 2))
				if (!(alHas(terms, vm) && alTruthy(xanTermIsIntP(j, terms)))) {
					return nil
				} else {
					dm := alGet(terms, vm)
					if (!(alEq(alAt(dm, 0), alSym("app")) &&
						pairp(alAt(dm, 1)) &&
						alEq(alHead(alAt(dm, 1)), alSym("vmake")) &&
						alEq(alTail(alAt(dm, 1)), vt) &&
						(xanProperListLen(alAt(dm, 2)) == 2))) {
						return nil
					} else {
						n := nth(0, alAt(dm, 2))
						x := nth(1, alAt(dm, 2))
						return alAnd(
							(x == t2),
							func() any {
								return alAnd(
									xanTermIsIntP(n, terms),
									func() any {
										return alAnd(
											xanTermIsIntP(x, terms),
											func() any {
												return alAnd(
													xanKCheckRefutation(
														alCons(xanLinAdd(xanLinVar(j), xanLinConst(1)), hypsLe),
														hypsTeq,
														nil,
														terms,
														certGe0,
														alWrap((depth + 1)),
													),
													func() any {
														return xanKCheckRefutation(
															alCons(xanLinSub(xanLinVar(n), xanLinVar(j)), hypsLe),
															hypsTeq,
															nil,
															terms,
															certLt,
															alWrap((depth + 1)),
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
				}
			}
		} else if (alEq(tag, alSym("ctor-inj")) && (xanProperListLen(pf) == 5)) {
			c1 := nth(1, pf)
			c2 := nth(2, pf)
			idx := nth(3, pf)
			eqC := nth(4, pf)
			if (!(numberp(c1) &&
				numberp(c2) &&
				alHas(terms, c1) &&
				alHas(terms, c2) &&
				numberp(idx) &&
				(idx >= 0))) {
				return nil
			} else {
				d1 := alGet(terms, c1)
				d2 := alGet(terms, c2)
				return alAnd(
					alEq(alAt(d1, 0), alSym("app")),
					func() any {
						return alAnd(
							alEq(alAt(d2, 0), alSym("app")),
							func() any {
								return alAnd(
									pairp(alAt(d1, 1)),
									func() any {
										return alAnd(
											alEq(alHead(alAt(d1, 1)), alSym("ctor")),
											func() any {
												return alAnd(
													alEqual(alAt(d1, 1), alAt(d2, 1)),
													func() any {
														return alAnd(
															(idx < xanProperListLen(alAt(d1, 2))),
															func() any {
																return alAnd(
																	(idx < xanProperListLen(alAt(d2, 2))),
																	func() any {
																		return alAnd(
																			(nth(idx, alAt(d1, 2)) == t1),
																			func() any {
																				return alAnd(
																					(nth(idx, alAt(d2, 2)) == t2),
																					func() any {
																						return xanKCheckTeq(hypsLe, hypsTeq, terms, eqC, c1, c2, alWrap((depth + 1)))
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
		} else {
			return nil
		}
	}
}

// Kernel CG Bank Loader & Step Replayer
// Load initial linear inequality hypotheses into the kernel's 0-indexed CG proof bank.
func xanKLoadBank(hyps any, idx any, bank any) any {
	if (hyps == nil) {
		return alCons(idx, bank)
	} else {
		return xanKLoadBank(alTail(hyps), alWrap((idx + 1)), alPut(bank, idx, alHead(hyps)))
	}
}

// Kernel check computing a strictly positive-weight Farkas linear combination of existing bank inequalities.
func xanKEvalComb(wlist any, bank any, bankN any, acc any) any {
	if (wlist == nil) {
		return alCons(true, acc)
	} else if (!pairp(wlist)) {
		return alCons(nil, nil)
	} else {
		p := alHead(wlist)
		if (!(pairp(p) &&
			numberp(alHead(p)) &&
			numberp(alTail(p)) &&
			(alHead(p) >= 0) &&
			(alHead(p) < bankN) &&
			(alTail(p) > 0))) {
			return alCons(nil, nil)
		} else {
			scaled := xanLinScale(alGet(bank, alHead(p)), alTail(p))
			return xanKEvalComb(alTail(wlist), bank, bankN, xanLinAdd(acc, scaled))
		}
	}
}

// Check if inequality is strictly single-variable s*x_v + k <= 0 with s in {1, -1}
func xanKExtractUnitBound(lin any, expectedV any) any {
	cs := alTail(lin)
	if (pairp(cs) && (alTail(cs) == nil) && (alHead(alHead(cs)) == expectedV)) {
		s := alTail(alHead(cs))
		if ((s == 1) || (s == -1)) {
			return alCons(s, alHead(lin))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Zero-trust kernel step replayer verifying comb, div, mccormick, mul-const, mul-sq, fdiv/fmod, poly-eq, and teq-le deductions.
func xanKReplayCg(steps any, bank any, bankN any, hypsLe any, hypsTeq any, terms any, depth any) any {
	if (steps == nil) {
		return alCons(true, alCons(bankN, bank))
	} else if (!pairp(steps)) {
		return alCons(nil, nil)
	} else {
		st := alHead(steps)
		tag := func() any { if (pairp(st) && alTruthy(xanProperListP(st))) { return alHead(st) }; return nil }()
		if (alEq(tag, alSym("comb")) &&
			(xanProperListLen(st) == 2) &&
			pairp(alHead(alTail(st))) &&
			alTruthy(xanProperListP(alHead(alTail(st))))) {
			cr := xanKEvalComb(alHead(alTail(st)), bank, bankN, xanLinConst(0))
			if (alHead(cr) == nil) {
				return alCons(nil, nil)
			} else {
				return xanKReplayCg(
					alTail(steps),
					alPut(bank, bankN, alTail(cr)),
					alWrap((bankN + 1)),
					hypsLe,
					hypsTeq,
					terms,
					depth,
				)
			}
		} else if (alEq(tag, alSym("div")) && (xanProperListLen(st) == 3)) {
			idx := nth(1, st)
			d := nth(2, st)
			if (!(numberp(idx) && numberp(d) && (idx >= 0) && (idx < bankN) && (d > 0))) {
				return alCons(nil, nil)
			} else {
				res := xanLinCgDiv(alGet(bank, idx), d)
				if (res == nil) {
					return alCons(nil, nil)
				} else {
					return xanKReplayCg(
						alTail(steps),
						alPut(bank, bankN, res),
						alWrap((bankN + 1)),
						hypsLe,
						hypsTeq,
						terms,
						depth,
					)
				}
			}
		} else if (alEq(tag, alSym("mccormick")) && (xanProperListLen(st) == 4)) {
			mv := nth(1, st)
			i1 := nth(2, st)
			i2 := nth(3, st)
			if (!(numberp(mv) &&
				alHas(terms, mv) &&
				numberp(i1) &&
				numberp(i2) &&
				(i1 >= 0) &&
				(i1 < bankN) &&
				(i2 >= 0) &&
				(i2 < bankN))) {
				return alCons(nil, nil)
			} else {
				td := alGet(terms, mv)
				if (!(alEq(alAt(td, 0), alSym("mul")))) {
					return alCons(nil, nil)
				} else {
					va := alAt(td, 1)
					vb := alAt(td, 2)
					if (!(alTruthy(xanTermIsIntP(va, terms)) && alTruthy(xanTermIsIntP(vb, terms)))) {
						return alCons(nil, nil)
					} else {
						b1 := xanKExtractUnitBound(alGet(bank, i1), va)
						b2 := xanKExtractUnitBound(alGet(bank, i2), vb)
						if ((b1 == nil) || (b2 == nil)) {
							return alCons(nil, nil)
						} else {
							s1 := alHead(b1)
							k1 := alTail(b1)
							s2 := alHead(b2)
							k2 := alTail(b2)
							l0 := xanLinConst((0 - (k1 * k2)))
							l1 := xanLinAdd(l0, xanLinVarC(mv, (0 - (s1 * s2))))
							l2 := xanLinAdd(l1, xanLinVarC(va, (0 - (s1 * k2))))
							l3 := xanLinAdd(l2, xanLinVarC(vb, (0 - (s2 * k1))))
							return xanKReplayCg(
								alTail(steps),
								alPut(bank, bankN, l3),
								alWrap((bankN + 1)),
								hypsLe,
								hypsTeq,
								terms,
								depth,
							)
						}
					}
				}
			}
		} else if (alEq(tag, alSym("mul-const")) && (xanProperListLen(st) == 6)) {
			mv := nth(1, st)
			wa := nth(2, st)
			i1 := nth(3, st)
			i2 := nth(4, st)
			side := nth(5, st)
			if (!(numberp(mv) &&
				alHas(terms, mv) &&
				numberp(wa) &&
				((wa == 0) || (wa == 1)) &&
				numberp(side) &&
				((side == 1) || (side == -1)) &&
				numberp(i1) &&
				numberp(i2) &&
				(i1 >= 0) &&
				(i1 < bankN) &&
				(i2 >= 0) &&
				(i2 < bankN))) {
				return alCons(nil, nil)
			} else {
				td := alGet(terms, mv)
				if (!(alEq(alAt(td, 0), alSym("mul")))) {
					return alCons(nil, nil)
				} else {
					va := alAt(td, 1)
					vb := alAt(td, 2)
					if (!(alTruthy(xanTermIsIntP(va, terms)) && alTruthy(xanTermIsIntP(vb, terms)))) {
						return alCons(nil, nil)
					} else {
						vc := func() any { if (wa == 0) { return va }; return vb }()
						vo := func() any { if (wa == 0) { return vb }; return va }()
						b1 := xanKExtractUnitBound(alGet(bank, i1), vc)
						b2 := xanKExtractUnitBound(alGet(bank, i2), vc)
						if ((!(b1 == nil)) &&
							(!(b2 == nil)) &&
							(alHead(b1) == 1) &&
							(alHead(b2) == -1) &&
							((alTail(b1) + alTail(b2)) == 0)) {
							c := alTail(b2)
							eqLin := xanLinSub(xanLinVar(mv), xanLinVarC(vo, c))
							res := func() any { if (side == 1) { return eqLin }; return xanLinNeg(eqLin) }()
							return xanKReplayCg(
								alTail(steps),
								alPut(bank, bankN, res),
								alWrap((bankN + 1)),
								hypsLe,
								hypsTeq,
								terms,
								depth,
							)
						} else {
							return alCons(nil, nil)
						}
					}
				}
			}
		} else if (alEq(tag, alSym("mul-sq")) && (xanProperListLen(st) == 2)) {
			mv := nth(1, st)
			if (!(numberp(mv) && alHas(terms, mv))) {
				return alCons(nil, nil)
			} else {
				td := alGet(terms, mv)
				if (alEq(alAt(td, 0), alSym("mul")) &&
					(alAt(td, 1) == alAt(td, 2)) &&
					alTruthy(xanTermIsIntP(alAt(td, 1), terms))) {
					return xanKReplayCg(
						alTail(steps),
						alPut(bank, bankN, xanLinVarC(mv, -1)),
						alWrap((bankN + 1)),
						hypsLe,
						hypsTeq,
						terms,
						depth,
					)
				} else {
					return alCons(nil, nil)
				}
			}
		} else if (alEq(tag, alSym("fdiv-c")) && (xanProperListLen(st) == 3)) {
			qv := nth(1, st)
			w := nth(2, st)
			if (!(numberp(qv) && alHas(terms, qv) && numberp(w) && ((w == 1) || (w == 2)))) {
				return alCons(nil, nil)
			} else {
				td := alGet(terms, qv)
				if (!(alEq(alAt(td, 0), alSym("fdiv-c")))) {
					return alCons(nil, nil)
				} else {
					va := alAt(td, 1)
					d := alAt(td, 2)
					if ((!(alTruthy(xanTermIsIntP(va, terms)))) || (!numberp(d)) || (d == 0)) {
						return alCons(nil, nil)
					} else {
						res := func() any {
							if (d > 0) {
								if (w == 1) {
									return xanLinSub(xanLinVarC(qv, d), xanLinVar(va))
								} else {
									return xanLinAdd(xanLinSub(xanLinVar(va), xanLinVarC(qv, d)), xanLinConst((1 - d)))
								}
							} else if (w == 1) {
								return xanLinSub(xanLinVar(va), xanLinVarC(qv, d))
							} else {
								return xanLinAdd(xanLinSub(xanLinVarC(qv, d), xanLinVar(va)), xanLinConst((d + 1)))
							}
						}()
						return xanKReplayCg(
							alTail(steps),
							alPut(bank, bankN, res),
							alWrap((bankN + 1)),
							hypsLe,
							hypsTeq,
							terms,
							depth,
						)
					}
				}
			}
		} else if (alEq(tag, alSym("fmod-c")) && (xanProperListLen(st) == 4)) {
			rv := nth(1, st)
			qv := nth(2, st)
			w := nth(3, st)
			if (!(numberp(rv) &&
				numberp(qv) &&
				alHas(terms, rv) &&
				alHas(terms, qv) &&
				numberp(w) &&
				(w >= 1) &&
				(w <= 4))) {
				return alCons(nil, nil)
			} else {
				tr := alGet(terms, rv)
				tq := alGet(terms, qv)
				if (!(alEq(alAt(tr, 0), alSym("fmod-c")) &&
					alEq(alAt(tq, 0), alSym("fdiv-c")) &&
					(alAt(tr, 1) == alAt(tq, 1)) &&
					alTruthy(xanTermIsIntP(alAt(tr, 1), terms)) &&
					numberp(alAt(tr, 2)) &&
					numberp(alAt(tq, 2)) &&
					(alAt(tr, 2) == alAt(tq, 2)) &&
					(!(alAt(tr, 2) == 0)))) {
					return alCons(nil, nil)
				} else {
					va := alAt(tr, 1)
					d := alAt(tr, 2)
					res := func() any {
						if (w == 1) {
							return xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(va)), xanLinVarC(qv, d))
						} else if (w == 2) {
							return xanLinSub(xanLinSub(xanLinVar(va), xanLinVar(rv)), xanLinVarC(qv, d))
						} else if (w == 3) {
							if (d > 0) {
								return xanLinVarC(rv, -1)
							} else {
								return xanLinVar(rv)
							}
						} else {
							if (d > 0) {
								return xanLinAdd(xanLinVar(rv), xanLinConst((1 - d)))
							} else {
								return xanLinAdd(xanLinVarC(rv, -1), xanLinConst((d + 1)))
							}
						}
					}()
					return xanKReplayCg(
						alTail(steps),
						alPut(bank, bankN, res),
						alWrap((bankN + 1)),
						hypsLe,
						hypsTeq,
						terms,
						depth,
					)
				}
			}
		} else if (alEq(tag, alSym("fdiv-var")) && (xanProperListLen(st) == 6)) {
			qv := nth(1, st)
			rv := nth(2, st)
			pv := nth(3, st)
			isign := nth(4, st)
			w := nth(5, st)
			if (!(numberp(qv) &&
				numberp(rv) &&
				numberp(pv) &&
				alHas(terms, qv) &&
				alHas(terms, rv) &&
				alHas(terms, pv) &&
				numberp(isign) &&
				(isign >= 0) &&
				(isign < bankN) &&
				numberp(w) &&
				(w >= 1) &&
				(w <= 4))) {
				return alCons(nil, nil)
			} else {
				tq := alGet(terms, qv)
				tr := alGet(terms, rv)
				tp := alGet(terms, pv)
				if (!(alEq(alAt(tq, 0), alSym("fdiv")) &&
					alEq(alAt(tr, 0), alSym("fmod")) &&
					alEq(alAt(tp, 0), alSym("mul")) &&
					(alAt(tq, 1) == alAt(tr, 1)) &&
					(alAt(tq, 2) == alAt(tr, 2)) &&
					(alAt(tp, 1) == qv) &&
					(alAt(tp, 2) == alAt(tq, 2)) &&
					alTruthy(xanTermIsIntP(alAt(tq, 1), terms)) &&
					alTruthy(xanTermIsIntP(alAt(tq, 2), terms)))) {
					return alCons(nil, nil)
				} else {
					va := alAt(tq, 1)
					vd := alAt(tq, 2)
					sb := xanKExtractUnitBound(alGet(bank, isign), vd)
					isPos := ((!(sb == nil)) && (alHead(sb) == -1) && (alTail(sb) >= 1))
					isNeg := ((!(sb == nil)) && (alHead(sb) == 1) && (alTail(sb) >= 1))
					if (!(alTruthy(isPos) || alTruthy(isNeg))) {
						return alCons(nil, nil)
					} else {
						res := func() any {
							if (w == 1) {
								return xanLinSub(xanLinAdd(xanLinVar(pv), xanLinVar(rv)), xanLinVar(va))
							} else if (w == 2) {
								return xanLinSub(xanLinVar(va), xanLinAdd(xanLinVar(pv), xanLinVar(rv)))
							} else if (w == 3) {
								if alTruthy(isPos) {
									return xanLinVarC(rv, -1)
								} else {
									return xanLinVar(rv)
								}
							} else {
								if alTruthy(isPos) {
									return xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(vd)), xanLinConst(1))
								} else {
									return xanLinAdd(xanLinSub(xanLinVar(vd), xanLinVar(rv)), xanLinConst(1))
								}
							}
						}()
						return xanKReplayCg(
							alTail(steps),
							alPut(bank, bankN, res),
							alWrap((bankN + 1)),
							hypsLe,
							hypsTeq,
							terms,
							depth,
						)
					}
				}
			}
		} else if (alEq(tag, alSym("poly-eq")) && (xanProperListLen(st) == 5)) {
			v1 := nth(1, st)
			v2 := nth(2, st)
			dsteps := nth(3, st)
			side := nth(4, st)
			if (numberp(side) &&
				((side == 1) || (side == -1)) &&
				alTruthy(xanProperListP(dsteps)) &&
				alTruthy(xanKCheckPolyDefEq(bank, bankN, terms, v1, v2, dsteps))) {
				res := func() any { if (side == 1) { return xanLinSub(xanLinVar(v1), xanLinVar(v2)) }; return xanLinSub(xanLinVar(v2), xanLinVar(v1)) }()
				return xanKReplayCg(
					alTail(steps),
					alPut(bank, bankN, res),
					alWrap((bankN + 1)),
					hypsLe,
					hypsTeq,
					terms,
					depth,
				)
			} else {
				return alCons(nil, nil)
			}
		} else if (alEq(tag, alSym("teq-le")) && (xanProperListLen(st) == 5)) {
			v1 := nth(1, st)
			v2 := nth(2, st)
			epf := nth(3, st)
			side := nth(4, st)
			if (numberp(side) &&
				((side == 1) || (side == -1)) &&
				alTruthy(xanTermIsIntP(v1, terms)) &&
				alTruthy(xanTermIsIntP(v2, terms)) &&
				alTruthy(xanKCheckTeq(hypsLe, hypsTeq, terms, epf, v1, v2, alWrap((depth + 1))))) {
				res := func() any { if (side == 1) { return xanLinSub(xanLinVar(v1), xanLinVar(v2)) }; return xanLinSub(xanLinVar(v2), xanLinVar(v1)) }()
				return xanKReplayCg(
					alTail(steps),
					alPut(bank, bankN, res),
					alWrap((bankN + 1)),
					hypsLe,
					hypsTeq,
					terms,
					depth,
				)
			} else {
				return alCons(nil, nil)
			}
		} else {
			return alCons(nil, nil)
		}
	}
}

// Index the immutable hypothesis list directly for the sparse, no-derivation proof path.
// local
func xanKHypAt(hyps []any, idx int64) any {
	if (hyps == nil) {
		return nil
	} else if (idx == 0) {
		return alHead(hyps)
	} else {
		return xanKHypAt(alTail(hyps), alWrap((idx - 1)))
	}
}

// Replay a single combination using the same positive integral weights and exact linear arithmetic as the bank.
// local
func xanKCombHyps(weights []any, hyps []any, n int64, acc any) struct{ Head bool; Tail any } {
	if (weights == nil) {
		return alCons(true, acc)
	} else {
		p := alHead(weights)
		if (!(pairp(p) &&
			numberp(alHead(p)) &&
			numberp(alTail(p)) &&
			(alHead(p) >= 0) &&
			(alHead(p) < n) &&
			(alTail(p) > 0))) {
			return alCons(nil, nil)
		} else {
			scaled := xanLinScale(xanKHypAt(hyps, alHead(p)), alTail(p))
			return xanKCombHyps(alTail(weights), hyps, n, xanLinAdd(acc, scaled))
		}
	}
}

// Main Zero-Trust Proof Kernel Entrypoint
func xanKCheckRefutation(hypsLe any, hypsTeq any, hypsTne any, terms any, cert any, depth any) any {
	if ((depth > 64) || (!pairp(cert)) || (!alTruthy(xanProperListP(cert)))) {
		return nil
	} else {
		tag := alHead(cert)
		if (alEq(tag, alSym("cg")) && (xanProperListLen(cert) == 3)) {
			steps := nth(1, cert)
			cidx := nth(2, cert)
			if (!(numberp(cidx) && (cidx >= 0) && alTruthy(xanProperListP(steps)))) {
				return nil
			} else if (steps == nil) {
				return alAnd(
					(cidx < xanProperListLen(hypsLe)),
					func() any {
						return xanLinIsContraP(xanKHypAt(hypsLe, cidx))
					},
				)
			} else if ((alTail(steps) == nil) &&
				pairp(alHead(steps)) &&
				alEq(caar(steps), alSym("comb")) &&
				(xanProperListLen(alHead(steps)) == 2) &&
				(cidx == xanProperListLen(hypsLe))) {
				weights := alHead(alTail(alHead(steps)))
				return alAnd(
					pairp(weights),
					func() any {
						return alAnd(
							xanProperListP(weights),
							func() any {
								return func() any {
									r := xanKCombHyps(weights, hypsLe, cidx, xanLinConst(0))
									return alAnd(alHead(r), func() any { return xanLinIsContraP(alTail(r)) })
								}()
							},
						)
					},
				)
			} else {
				loaded := xanKLoadBank(hypsLe, 0, map[any]any{})
				rr := xanKReplayCg(steps, alTail(loaded), alHead(loaded), hypsLe, hypsTeq, terms, depth)
				return alAnd(
					alHead(rr),
					func() any {
						return alAnd(
							(cidx < alHead(alTail(rr))),
							func() any {
								return xanLinIsContraP(alGet(alTail(alTail(rr)), cidx))
							},
						)
					},
				)
			}
		} else if (alEq(tag, alSym("split")) && (xanProperListLen(cert) == 5)) {
			lexpr := nth(1, cert)
			k := nth(2, cert)
			lcert := nth(3, cert)
			rcert := nth(4, cert)
			if (!(alTruthy(xanLinValidP(lexpr, terms)) && numberp(k))) {
				return nil
			} else {
				leftLe := xanLinAdd(lexpr, xanLinConst((0 - k)))
				rightLe := xanLinAdd(xanLinNeg(lexpr), xanLinConst((k + 1)))
				return alAnd(
					xanKCheckRefutation(alCons(leftLe, hypsLe), hypsTeq, hypsTne, terms, lcert, alWrap((depth + 1))),
					func() any {
						return xanKCheckRefutation(
							alCons(rightLe, hypsLe),
							hypsTeq,
							hypsTne,
							terms,
							rcert,
							alWrap((depth + 1)),
						)
					},
				)
			}
		} else if (alEq(tag, alSym("teq-contra")) && (xanProperListLen(cert) == 4)) {
			t1 := nth(1, cert)
			t2 := nth(2, cert)
			epf := nth(3, cert)
			return alAnd(
				numberp(t1),
				func() any {
					return alAnd(
						numberp(t2),
						func() any {
							return alAnd(
								xanPairMemSymP(hypsTne, t1, t2),
								func() any {
									return xanKCheckTeq(hypsLe, hypsTeq, terms, epf, t1, t2, alWrap((depth + 1)))
								},
							)
						},
					)
				},
			)
		} else if (alEq(tag, alSym("ctor-disjoint")) && (xanProperListLen(cert) == 4)) {
			t1 := nth(1, cert)
			t2 := nth(2, cert)
			epf := nth(3, cert)
			return alAnd(
				numberp(t1),
				func() any {
					return alAnd(
						numberp(t2),
						func() any {
							return alAnd(
								xanTermsDisjointP(t1, t2, terms),
								func() any {
									return xanKCheckTeq(hypsLe, hypsTeq, terms, epf, t1, t2, alWrap((depth + 1)))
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
}

// Append a directed equality-proof edge to one node's adjacency list in the CC proof graph.
func xanSAdjAddOne(adj any, a any, b any, pf any) any {
	return alPut(adj, a, alCons(alCons(b, pf), alGet(adj, a)))
}

// Insert a bidirectional equality proof edge (forward and sym) into the CC proof graph.
func xanSAdjAdd(adj any, a any, b any, pf any) any {
	if (a == b) {
		return adj
	} else {
		return xanSAdjAddOne(xanSAdjAddOne(adj, a, b, pf), b, a, []any{alSym("sym"), pf})
	}
}

// Seed the congruence-closure proof graph with all path term-equality hypotheses.
func xanSCcInitHyps(hypsTeq any, adj any) any {
	if (hypsTeq == nil) {
		return adj
	} else {
		p := alHead(hypsTeq)
		return xanSCcInitHyps(alTail(hypsTeq), xanSAdjAdd(adj, alHead(p), alTail(p), []any{alSym("hyp")}))
	}
}

// O(1) amortized two-stack BFS shortest path from src to dst in adj -> proof or nil
func xanSCcBfsStep(edges any, cur int64, pf any, qfront any, qback any, dst int64, adj any, visited XanIntUSet) any {
	if (!(edges == nil)) {
		e := alHead(edges)
		nxt := alHead(e)
		epf := alTail(e)
		if alHas(visited, nxt) {
			return xanSCcBfsStep(alTail(edges), cur, pf, qfront, qback, dst, adj, visited)
		} else {
			npf := func() any { if alEq(alHead(pf), alSym("refl")) { return epf }; return []any{alSym("trans"), cur, pf, epf} }()
			if (nxt == dst) {
				return npf
			} else {
				return xanSCcBfsStep(
					alTail(edges),
					cur,
					pf,
					qfront,
					alCons(alCons(nxt, npf), qback),
					dst,
					adj,
					alPut(visited, nxt, true),
				)
			}
		}
	} else if (!(qfront == nil)) {
		item := alHead(qfront)
		ncur := alHead(item)
		npf := alTail(item)
		if (ncur == dst) {
			return npf
		} else {
			return xanSCcBfsStep(alGet(adj, ncur), ncur, npf, alTail(qfront), qback, dst, adj, visited)
		}
	} else if (!(qback == nil)) {
		nf := reverse(qback)
		item := alHead(nf)
		ncur := alHead(item)
		npf := alTail(item)
		if (ncur == dst) {
			return npf
		} else {
			return xanSCcBfsStep(alGet(adj, ncur), ncur, npf, alTail(nf), nil, dst, adj, visited)
		}
	} else {
		return nil
	}
}

// Query the CC proof graph for a shortest certified term-equality proof between two term IDs.
func xanSCcFindProof(adj any, src any, dst any) any {
	if (src == dst) {
		return []any{alSym("refl"), src}
	} else if ((alLen(adj) == 0) || (alGet(adj, src) == nil) || (alGet(adj, dst) == nil)) {
		return nil
	} else {
		var v0 XanIntUSet = alPut(map[any]any{}, src, true)
		return xanSCcBfsStep(alGet(adj, src), src, []any{alSym("refl"), src}, nil, nil, dst, adj, v0)
	}
}

// Add struct-proj edges directly from terms table
func xanSCcAddStructProjs(tids any, terms any, adj any) any {
	if (tids == nil) {
		return adj
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		if (alEq(alAt(td, 0), alSym("app")) &&
			pairp(alAt(td, 1)) &&
			alEq(alHead(alAt(td, 1)), alSym("sget")) &&
			(xanProperListLen(alAt(td, 2)) == 1)) {
			op := alTail(alAt(td, 1))
			sn := alHead(op)
			fi := alTail(op)
			arg := alHead(alAt(td, 2))
			if alHas(terms, arg) {
				da := alGet(terms, arg)
				if (alEq(alAt(da, 0), alSym("app")) &&
					pairp(alAt(da, 1)) &&
					alEq(alHead(alAt(da, 1)), alSym("smake")) &&
					alEq(alTail(alAt(da, 1)), sn) &&
					(fi < xanProperListLen(alAt(da, 2)))) {
					return xanSCcAddStructProjs(
						alTail(tids),
						terms,
						xanSAdjAdd(adj, tid, nth(fi, alAt(da, 2)), []any{alSym("struct-proj"), fi}),
					)
				} else {
					return xanSCcAddStructProjs(alTail(tids), terms, adj)
				}
			} else {
				return xanSCcAddStructProjs(alTail(tids), terms, adj)
			}
		} else {
			return xanSCcAddStructProjs(alTail(tids), terms, adj)
		}
	}
}

// Group app terms by (op . kind), preserving deterministic first-seen tid order (never merging distinct kinds).
func xanSCcGroupAppsLoop(tids any, terms any, acc any, opOrder any) any {
	if (tids == nil) {
		return alCons(acc, opOrder)
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		if alEq(alAt(td, 0), alSym("app")) {
			key := alCons(alAt(td, 1), alAt(td, 3))
			old := alGet(acc, key)
			ord1 := func() any { if (old == nil) { return alCons(key, opOrder) }; return opOrder }()
			return xanSCcGroupAppsLoop(alTail(tids), terms, alPut(acc, key, alCons(tid, old)), ord1)
		} else {
			return xanSCcGroupAppsLoop(alTail(tids), terms, acc, opOrder)
		}
	}
}

// Keep only operator buckets with at least two application terms since singleton buckets can never form a congruence pair.
func xanSCcMultiBuckets(ks any, opmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		b := alGet(opmap, alHead(ks))
		if (pairp(b) && pairp(alTail(b))) {
			return xanSCcMultiBuckets(alTail(ks), opmap, alCons(reverse(b), acc))
		} else {
			return xanSCcMultiBuckets(alTail(ks), opmap, acc)
		}
	}
}

// Group application term IDs by operator symbol and discard singletons to accelerate congruence-closure pair scanning.
func xanSCcBuildBuckets(tids any, terms any) any {
	gr := xanSCcGroupAppsLoop(tids, terms, map[any]any{}, nil)
	return xanSCcMultiBuckets(alTail(gr), alHead(gr), nil)
}

// Congruence closure step over app terms
// Collect CC equality proofs for every corresponding pair of arguments to derive a 'congr edge.
func xanSCcArgsProofs(a1 any, a2 any, adj any, acc any) any {
	if ((a1 == nil) && (a2 == nil)) {
		return alCons(true, reverse(acc))
	} else if ((a1 == nil) || (a2 == nil)) {
		return alCons(nil, nil)
	} else {
		p := xanSCcFindProof(adj, alHead(a1), alHead(a2))
		if (p == nil) {
			return alCons(nil, nil)
		} else {
			return xanSCcArgsProofs(alTail(a1), alTail(a2), adj, alCons(p, acc))
		}
	}
}

// Propagate ADT constructor injectivity by adding 'ctor-inj proof edges between fields of equal constructor terms.
func xanSCcInjFields(c1 any, c2 any, a1 any, a2 any, idx any, eqC any, adj any, changed any) any {
	if ((a1 == nil) || (a2 == nil)) {
		return alCons(adj, changed)
	} else {
		u1 := alHead(a1)
		u2 := alHead(a2)
		if (xanSCcFindProof(adj, u1, u2) == nil) {
			return xanSCcInjFields(
				c1,
				c2,
				alTail(a1),
				alTail(a2),
				alWrap((idx + 1)),
				eqC,
				xanSAdjAdd(adj, u1, u2, []any{alSym("ctor-inj"), c1, c2, idx, eqC}),
				true,
			)
		} else {
			return xanSCcInjFields(c1, c2, alTail(a1), alTail(a2), alWrap((idx + 1)), eqC, adj, changed)
		}
	}
}

// Check one pair of matching-operator app terms for constructor injectivity or congruence closure.
func xanSCcPairStep(id1 any, d1 any, rest any, terms any, adj any, changed any) any {
	if (rest == nil) {
		return alCons(adj, changed)
	} else {
		id2 := alHead(rest)
		d2 := alGet(terms, id2)
		existing := xanSCcFindProof(adj, id1, id2)
		if (!(existing == nil)) {
			if (pairp(alAt(d1, 1)) && alEq(alHead(alAt(d1, 1)), alSym("ctor"))) {
				ir := xanSCcInjFields(id1, id2, alAt(d1, 2), alAt(d2, 2), 0, existing, adj, changed)
				return xanSCcPairStep(id1, d1, alTail(rest), terms, alHead(ir), alTail(ir))
			} else {
				return xanSCcPairStep(id1, d1, alTail(rest), terms, adj, changed)
			}
		} else {
			ar := xanSCcArgsProofs(alAt(d1, 2), alAt(d2, 2), adj, nil)
			if alTruthy(alHead(ar)) {
				return xanSCcPairStep(
					id1,
					d1,
					alTail(rest),
					terms,
					xanSAdjAdd(adj, id1, id2, []any{alSym("congr"), alTail(ar)}),
					true,
				)
			} else {
				return xanSCcPairStep(id1, d1, alTail(rest), terms, adj, changed)
			}
		}
	}
}

// Run one pairwise congruence-discovery pass over a single operator bucket, adding newly justified equality edges to `adj`.
func xanSCcRoundBucket(tids any, terms any, adj any, changed any) any {
	if ((tids == nil) || (alTail(tids) == nil)) {
		return alCons(adj, changed)
	} else {
		id1 := alHead(tids)
		d1 := alGet(terms, id1)
		pr := xanSCcPairStep(id1, d1, alTail(tids), terms, adj, changed)
		return xanSCcRoundBucket(alTail(tids), terms, alHead(pr), alTail(pr))
	}
}

// Execute one congruence-closure round across all multi-term operator buckets and report whether any equality was added.
func xanSCcRoundBuckets(buckets any, terms any, adj any, changed any) any {
	if (buckets == nil) {
		return alCons(adj, changed)
	} else {
		br := xanSCcRoundBucket(alHead(buckets), terms, adj, changed)
		return xanSCcRoundBuckets(alTail(buckets), terms, alHead(br), alTail(br))
	}
}

// Repeat bucketed congruence-closure rounds up to `rounds` iterations until a fixed point is reached.
func xanSCcSaturateBuckets(buckets any, terms any, adj any, rounds any) any {
	if ((buckets == nil) || (rounds <= 0)) {
		return adj
	} else {
		r := xanSCcRoundBuckets(buckets, terms, adj, nil)
		if (alTail(r) == nil) {
			return alHead(r)
		} else {
			return xanSCcSaturateBuckets(buckets, terms, alHead(r), alWrap((rounds - 1)))
		}
	}
}

// Iterate congruence and injectivity rounds up to a fixed cap until no new proof edges are added.
func xanSCcSaturate(tids any, terms any, adj any, rounds any) any {
	return xanSCcSaturateBuckets(xanSCcBuildBuckets(tids, terms), terms, adj, rounds)
}

// Scan disequality hypotheses for any pair proved equal in CC, emitting a 'teq-contra certificate.
func xanSCcCheckTne(hypsTne any, adj any) any {
	if (hypsTne == nil) {
		return nil
	} else {
		p := alHead(hypsTne)
		pf := xanSCcFindProof(adj, alHead(p), alTail(p))
		if (!(pf == nil)) {
			return []any{alSym("teq-contra"), alHead(p), alTail(p), pf}
		} else {
			return xanSCcCheckTne(alTail(hypsTne), adj)
		}
	}
}

// Search for a CC equality proof between one term and any later semantically disjoint term.
func xanSCcCheckDisjointInner(id1 any, rest any, terms any, adj any) any {
	if (rest == nil) {
		return nil
	} else {
		id2 := alHead(rest)
		if alTruthy(xanTermsDisjointP(id1, id2, terms)) {
			pf := xanSCcFindProof(adj, id1, id2)
			if (!(pf == nil)) {
				return []any{alSym("ctor-disjoint"), id1, id2, pf}
			} else {
				return xanSCcCheckDisjointInner(id1, alTail(rest), terms, adj)
			}
		} else {
			return xanSCcCheckDisjointInner(id1, alTail(rest), terms, adj)
		}
	}
}

// Check all pairs in a term list for disjoint-constructor/constant conflicts connected in the congruence graph.
func xanSCcCheckDisjointList(tids any, terms any, adj any) any {
	if ((tids == nil) || (alTail(tids) == nil)) {
		return nil
	} else {
		r := xanSCcCheckDisjointInner(alHead(tids), alTail(tids), terms, adj)
		if (!(r == nil)) {
			return r
		} else {
			return xanSCcCheckDisjointList(alTail(tids), terms, adj)
		}
	}
}

// Scan all term pairs for a CC equality between distinct constructors/literals, emitting 'ctor-disjoint.
func xanSCcCheckDisjoint(tids any, terms any, adj any) any {
	if (alLen(adj) == 0) {
		return nil
	} else {
		return xanSCcCheckDisjointList(mapKeys(adj), terms, adj)
	}
}

// Collect connected int pairs from CC to bridge into LIA
func xanSCcCollectIntEqsInner(id1 any, rest any, terms any, adj any, acc any) any {
	if (rest == nil) {
		return acc
	} else {
		id2 := alHead(rest)
		if alTruthy(xanTermIsIntP(id2, terms)) {
			pf := xanSCcFindProof(adj, id1, id2)
			if (!(pf == nil)) {
				return xanSCcCollectIntEqsInner(id1, alTail(rest), terms, adj, alCons([]any{id1, id2, pf}, acc))
			} else {
				return xanSCcCollectIntEqsInner(id1, alTail(rest), terms, adj, acc)
			}
		} else {
			return xanSCcCollectIntEqsInner(id1, alTail(rest), terms, adj, acc)
		}
	}
}

// Collect integer-typed term pairs made equal by congruence closure for Nelson-Oppen propagation into the LIA solver.
func xanSCcCollectIntEqsList(tids any, terms any, adj any, acc any) any {
	if ((tids == nil) || (alTail(tids) == nil)) {
		return acc
	} else {
		id1 := alHead(tids)
		if alTruthy(xanTermIsIntP(id1, terms)) {
			return xanSCcCollectIntEqsList(
				alTail(tids),
				terms,
				adj,
				xanSCcCollectIntEqsInner(id1, alTail(tids), terms, adj, acc),
			)
		} else {
			return xanSCcCollectIntEqsList(alTail(tids), terms, adj, acc)
		}
	}
}

// Harvest all CC-proved equalities between integer-typed terms to bridge into the LIA solver.
func xanSCcCollectIntEqs(tids any, terms any, adj any, acc any) any {
	if (alLen(adj) == 0) {
		return acc
	} else {
		return xanSCcCollectIntEqsList(mapKeys(adj), terms, adj, acc)
	}
}

// Solver state: (vec bank bank-n steps-rev active step-limit)
// Append a derived linear inequality and its kernel-checkable proof step to the solver's CG bank.
func xanSEmitStep(st any, step any, lin any) any {
	bank := alAt(st, 0)
	bn := alAt(st, 1)
	srev := alAt(st, 2)
	act := alAt(st, 3)
	lim := alAt(st, 4)
	nbank := alPut(bank, bn, lin)
	return []any{nbank, alWrap((bn + 1)), alCons(step, srev), alCons(alCons(bn, lin), act), lim}
}

// Load inequalities in bank order, or return the first constant contradiction without building its suffix.
// local
func xanSLoadHyps(hyps []any, idx int64, bank XanIntAnyUMap, actRev []any) any {
	if (hyps == nil) {
		return alCons(nil, []any{bank, idx, nil, reverse(actRev), 6000})
	} else {
		h := alHead(hyps)
		if alTruthy(xanLinIsContraP(h)) {
			return alCons(idx, nil)
		} else {
			return xanSLoadHyps(
				alTail(hyps),
				alWrap((idx + 1)),
				alPut(bank, idx, h),
				alCons(alCons(idx, h), actRev),
			)
		}
	}
}

// Inject CC int equalities into CG bank
func xanSInjectCcEqs(eqs any, st any) any {
	if (eqs == nil) {
		return st
	} else {
		e := alHead(eqs)
		v1 := alAt(e, 0)
		v2 := alAt(e, 1)
		pf := alAt(e, 2)
		st1 := xanSEmitStep(st, []any{alSym("teq-le"), v1, v2, pf, 1}, xanLinSub(xanLinVar(v1), xanLinVar(v2)))
		st2 := xanSEmitStep(
			st1,
			[]any{alSym("teq-le"), v1, v2, pf, -1},
			xanLinSub(xanLinVar(v2), xanLinVar(v1)),
		)
		return xanSInjectCcEqs(alTail(eqs), st2)
	}
}

// Inject fdiv-c, fmod-c, mul-sq axioms for terms in terms table
// Find the matching constant-divisor 'fdiv-c term ID paired with an 'fmod-c remainder term.
func xanSFindFdivCPair(tids any, terms any, va any, d any) any {
	if (tids == nil) {
		return nil
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		if (alEq(alAt(td, 0), alSym("fdiv-c")) && (alAt(td, 1) == va) && (alAt(td, 2) == d)) {
			return tid
		} else {
			return xanSFindFdivCPair(alTail(tids), terms, va, d)
		}
	}
}

// Emit kernel-checkable mul-sq, fdiv-c, and fmod-c defining inequalities for static nonlinear terms.
func xanSInjectStaticNl(tids any, allTids any, terms any, st any) any {
	if (tids == nil) {
		return st
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		tag := alAt(td, 0)
		if (alEq(tag, alSym("mul")) && (alAt(td, 1) == alAt(td, 2))) {
			return xanSInjectStaticNl(
				alTail(tids),
				allTids,
				terms,
				xanSEmitStep(st, []any{alSym("mul-sq"), tid}, xanLinVarC(tid, -1)),
			)
		} else if alEq(tag, alSym("fdiv-c")) {
			va := alAt(td, 1)
			d := alAt(td, 2)
			if (d == 0) {
				return xanSInjectStaticNl(alTail(tids), allTids, terms, st)
			} else {
				l1 := func() any { if (d > 0) { return xanLinSub(xanLinVarC(tid, d), xanLinVar(va)) }; return xanLinSub(xanLinVar(va), xanLinVarC(tid, d)) }()
				l2 := func() any { if (d > 0) { return xanLinAdd(xanLinSub(xanLinVar(va), xanLinVarC(tid, d)), xanLinConst((1 - d))) }; return xanLinAdd(xanLinSub(xanLinVarC(tid, d), xanLinVar(va)), xanLinConst((d + 1))) }()
				st1 := xanSEmitStep(st, []any{alSym("fdiv-c"), tid, 1}, l1)
				st2 := xanSEmitStep(st1, []any{alSym("fdiv-c"), tid, 2}, l2)
				return xanSInjectStaticNl(alTail(tids), allTids, terms, st2)
			}
		} else if alEq(tag, alSym("fmod-c")) {
			va := alAt(td, 1)
			d := alAt(td, 2)
			qv := func() any { if (d == 0) { return nil }; return xanSFindFdivCPair(allTids, terms, va, d) }()
			if (qv == nil) {
				return xanSInjectStaticNl(alTail(tids), allTids, terms, st)
			} else {
				l1 := xanLinAdd(xanLinSub(xanLinVar(tid), xanLinVar(va)), xanLinVarC(qv, d))
				l2 := xanLinSub(xanLinSub(xanLinVar(va), xanLinVar(tid)), xanLinVarC(qv, d))
				l3 := func() any { if (d > 0) { return xanLinVarC(tid, -1) }; return xanLinVar(tid) }()
				l4 := func() any { if (d > 0) { return xanLinAdd(xanLinVar(tid), xanLinConst((1 - d))) }; return xanLinAdd(xanLinVarC(tid, -1), xanLinConst((d + 1))) }()
				st1 := xanSEmitStep(st, []any{alSym("fmod-c"), tid, qv, 1}, l1)
				st2 := xanSEmitStep(st1, []any{alSym("fmod-c"), tid, qv, 2}, l2)
				st3 := xanSEmitStep(st2, []any{alSym("fmod-c"), tid, qv, 3}, l3)
				st4 := xanSEmitStep(st3, []any{alSym("fmod-c"), tid, qv, 4}, l4)
				return xanSInjectStaticNl(alTail(tids), allTids, terms, st4)
			}
		} else {
			return xanSInjectStaticNl(alTail(tids), allTids, terms, st)
		}
	}
}

// GCD normalize active list & deduplicate/subsume identical coeff vectors (keep max c0)
func xanSGcdNormLoop(act any, bank any, bn any, srev any, outAct any) any {
	if (act == nil) {
		return []any{nil, bank, bn, srev, reverse(outAct)}
	} else {
		item := alHead(act)
		idx := alHead(item)
		lin := alTail(item)
		if alTruthy(xanLinIsContraP(lin)) {
			return []any{idx, bank, bn, srev, outAct}
		} else if alTruthy(xanLinIsTautP(lin)) {
			return xanSGcdNormLoop(alTail(act), bank, bn, srev, outAct)
		} else {
			g := xanLinCoeffsGcd(alTail(lin), 0)
			if (g > 1) {
				nlin := xanLinCgDiv(lin, g)
				if alTruthy(xanLinIsContraP(nlin)) {
					return []any{
						bn,
						alPut(bank, bn, nlin),
						alWrap((bn + 1)),
						alCons([]any{alSym("div"), idx, g}, srev),
						outAct,
					}
				} else if alTruthy(xanLinIsTautP(nlin)) {
					return xanSGcdNormLoop(alTail(act), bank, bn, srev, outAct)
				} else {
					return xanSGcdNormLoop(
						alTail(act),
						alPut(bank, bn, nlin),
						alWrap((bn + 1)),
						alCons([]any{alSym("div"), idx, g}, srev),
						alCons(alCons(bn, nlin), outAct),
					)
				}
			} else {
				return xanSGcdNormLoop(alTail(act), bank, bn, srev, alCons(item, outAct))
			}
		}
	}
}

// Pack two small term IDs and their relative unit sign into a disjoint key range.
// The first sign picks k or -1-k, so complementing a packed key still negates the whole vector.
// local
func xanSCsUnitPairKey(p struct{ Head int64; Tail int64 }, q struct{ Head int64; Tail int64 }, fallback []any) any {
	v := alHead(p)
	w := alHead(q)
	c := alTail(p)
	d := alTail(q)
	if ((v >= 0) &&
		(v < w) &&
		(w < 134217728) &&
		(alEq(c, 1) || alEq(c, -1)) &&
		(alEq(d, 1) || alEq(d, -1))) {
		k := alWrap((func() any { if alEq(c, d) { return 54043195528445952 }; return 36028797018963968 }() + alWrap((alWrap((v * 134217728)) + w))))
		if alEq(c, 1) {
			return k
		} else {
			return alWrap((-1 - k))
		}
	} else {
		return fallback
	}
}

// Encode common unit directions as fixnums, using exact structural keys outside the packed ranges.
// local
func xanSCsKey(cs []any) any {
	if (cs == nil) {
		return cs
	} else {
		p := alHead(cs)
		tail := alTail(cs)
		if (tail == nil) {
			v := alHead(p)
			c := alTail(p)
			if ((v < 0) || (v >= 36028797018963968)) {
				return cs
			} else if alEq(c, 1) {
				return v
			} else if alEq(c, -1) {
				return alWrap((-1 - v))
			} else {
				return cs
			}
		} else if (alTail(tail) == nil) {
			return xanSCsUnitPairKey(p, alHead(tail), cs)
		} else {
			return cs
		}
	}
}

// Look up the opposite direction using the fixnum encoding or exact coefficient negation.
// local
func xanSCsOppositeKey(key any) any {
	if numberp(key) {
		return alWrap((-1 - key))
	} else {
		return xanLinNegCoeffs(key, nil)
	}
}

// Deduplicate active inequalities sharing the same coefficient vector, keeping only the tightest constant term.
func xanSDedupActiveLoop(act []any, bestMap XanAnyUMap, keyOrder []any) any {
	if (act == nil) {
		return alCons(nil, xanSDedupCollect(keyOrder, bestMap, nil))
	} else {
		item := alHead(act)
		lin := alTail(item)
		key := xanSCsKey(alTail(lin))
		opp := alGet(bestMap, xanSCsOppositeKey(key))
		if ((!(opp == nil)) && ((alHead(lin) + alHead(alTail(opp))) > 0)) {
			return alCons(alCons(item, opp), nil)
		} else {
			prev := alGet(bestMap, key)
			if (!(prev == nil)) {
				if (alHead(lin) > alHead(alTail(prev))) {
					return xanSDedupActiveLoop(alTail(act), alPut(bestMap, key, item), keyOrder)
				} else {
					return xanSDedupActiveLoop(alTail(act), bestMap, keyOrder)
				}
			} else {
				return xanSDedupActiveLoop(alTail(act), alPut(bestMap, key, item), alCons(key, keyOrder))
			}
		}
	}
}

// Materialize the deduplicated active inequality list from the best-per-direction map.
func xanSDedupCollect(keys any, bestMap any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		return xanSDedupCollect(alTail(keys), bestMap, alCons(alGet(bestMap, alHead(keys)), acc))
	}
}

// Returns (cons contra-idx-or-nil updated-st)
func xanSNormAndDedup(st any) any {
	nr := xanSGcdNormLoop(alAt(st, 3), alAt(st, 0), alAt(st, 1), alAt(st, 2), nil)
	if (!(alAt(nr, 0) == nil)) {
		return alCons(alAt(nr, 0), []any{alAt(nr, 1), alAt(nr, 2), alAt(nr, 3), nil, alAt(st, 4)})
	} else {
		dr := xanSDedupActiveLoop(alAt(nr, 4), map[any]any{}, nil)
		if (!(alHead(dr) == nil)) {
			pair := alHead(dr)
			it1 := alHead(pair)
			it2 := alTail(pair)
			bn := alAt(nr, 2)
			cLin := xanLinConst((alHead(alTail(it1)) + alHead(alTail(it2))))
			step := []any{alSym("comb"), []any{alCons(alHead(it1), 1), alCons(alHead(it2), 1)}}
			nbank := alPut(alAt(nr, 1), bn, cLin)
			return alCons(bn, []any{nbank, alWrap((bn + 1)), alCons(step, alAt(nr, 3)), nil, alAt(st, 4)})
		} else {
			return alCons(nil, []any{alAt(nr, 1), alAt(nr, 2), alAt(nr, 3), alTail(dr), alAt(st, 4)})
		}
	}
}

// Collect tightest unit single-var bounds from active:
// lo-map: v -> (cons k idx) meaning -v + k <= 0 (v >= k)
// hi-map: v -> (cons k idx) meaning  v + k <= 0 (v <= -k)
func xanSCollectBounds(act []any, lom XanIntAnyUMap, him XanIntAnyUMap) any {
	if (act == nil) {
		return alCons(lom, him)
	} else {
		item := alHead(act)
		idx := alHead(item)
		lin := alTail(item)
		cs := alTail(lin)
		if (pairp(cs) && (alTail(cs) == nil)) {
			v := alHead(alHead(cs))
			s := alTail(alHead(cs))
			k := alHead(lin)
			if (s == -1) {
				old := alGet(lom, v)
				if ((old == nil) || (k > alHead(old))) {
					return xanSCollectBounds(alTail(act), alPut(lom, v, alCons(k, idx)), him)
				} else {
					return xanSCollectBounds(alTail(act), lom, him)
				}
			} else if (s == 1) {
				old := alGet(him, v)
				if ((old == nil) || (k > alHead(old))) {
					return xanSCollectBounds(alTail(act), lom, alPut(him, v, alCons(k, idx)))
				} else {
					return xanSCollectBounds(alTail(act), lom, him)
				}
			} else {
				return xanSCollectBounds(alTail(act), lom, him)
			}
		} else {
			return xanSCollectBounds(alTail(act), lom, him)
		}
	}
}

// Emit McCormick + mul-const + fdiv-var steps using discovered bounds
// Emit one McCormick bilinear envelope inequality for a 'mul term from a pair of unit bounds on its factors.
func xanSEmitOneMccormick(mv any, va any, vb any, b1 any, s1 any, b2 any, s2 any, st any, done any) any {
	if ((b1 == nil) || (b2 == nil)) {
		return alCons(st, done)
	} else {
		i1 := alTail(b1)
		k1 := alHead(b1)
		i2 := alTail(b2)
		k2 := alHead(b2)
		dk := alCat("mc:", alStr(mv), ":", alStr(i1), ":", alStr(i2))
		if alHas(done, dk) {
			return alCons(st, done)
		} else {
			l0 := xanLinConst((0 - (k1 * k2)))
			l1 := xanLinAdd(l0, xanLinVarC(mv, (0 - (s1 * s2))))
			l2 := xanLinAdd(l1, xanLinVarC(va, (0 - (s1 * k2))))
			l3 := xanLinAdd(l2, xanLinVarC(vb, (0 - (s2 * k1))))
			st1 := xanSEmitStep(st, []any{alSym("mccormick"), mv, i1, i2}, l3)
			return alCons(st1, alPut(done, dk, true))
		}
	}
}

// Locate the paired 'fmod remainder and 'mul quotient*divisor terms for a variable-divisor 'fdiv term.
func xanSFindFmodAndMul(tids any, terms any, va any, vd any, qv any) any {
	return xanSFindFmodAndMulLoop(tids, terms, va, vd, qv, nil, nil)
}

// Scan term descriptors to match 'fmod(a, d) and 'mul(q, d) for a variable floor-division term.
func xanSFindFmodAndMulLoop(tids any, terms any, va any, vd any, qv any, rv any, pv any) any {
	if (tids == nil) {
		return alCons(rv, pv)
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		tag := alAt(td, 0)
		nrv := func() any { if ((rv == nil) && alEq(tag, alSym("fmod")) && (alAt(td, 1) == va) && (alAt(td, 2) == vd)) { return tid }; return rv }()
		npv := func() any { if ((pv == nil) && alEq(tag, alSym("mul")) && (alAt(td, 1) == qv) && (alAt(td, 2) == vd)) { return tid }; return pv }()
		return xanSFindFmodAndMulLoop(alTail(tids), terms, va, vd, qv, nrv, npv)
	}
}

// Emit mul-const, McCormick bilinear envelopes, and variable-divisor fdiv-var axioms using discovered unit bounds.
func xanSEnrichNl(tids any, allTids any, terms any, lom any, him any, st any, done any) any {
	if (tids == nil) {
		return alCons(st, done)
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		tag := alAt(td, 0)
		if alEq(tag, alSym("mul")) {
			va := alAt(td, 1)
			vb := alAt(td, 2)
			loa := alGet(lom, va)
			hia := alGet(him, va)
			lob := alGet(lom, vb)
			hib := alGet(him, vb)
			r0 := func() any {
				if ((!(loa == nil)) &&
					(!(hia == nil)) &&
					((alHead(loa) + alHead(hia)) == 0) &&
					(!(alHas(done, alCat("mc0:", alStr(tid)))))) {
					c := alHead(loa)
					eqLin := xanLinSub(xanLinVar(tid), xanLinVarC(vb, c))
					s1 := xanSEmitStep(st, []any{alSym("mul-const"), tid, 0, alTail(hia), alTail(loa), 1}, eqLin)
					s2 := xanSEmitStep(
						s1,
						[]any{alSym("mul-const"), tid, 0, alTail(hia), alTail(loa), -1},
						xanLinNeg(eqLin),
					)
					return alCons(s2, alPut(done, alCat("mc0:", alStr(tid)), true))
				} else {
					return alCons(st, done)
				}
			}()
			r1 := func() any {
				if ((!(lob == nil)) &&
					(!(hib == nil)) &&
					((alHead(lob) + alHead(hib)) == 0) &&
					(!(alHas(alTail(r0), alCat("mc1:", alStr(tid)))))) {
					c := alHead(lob)
					eqLin := xanLinSub(xanLinVar(tid), xanLinVarC(va, c))
					s1 := xanSEmitStep(alHead(r0), []any{alSym("mul-const"), tid, 1, alTail(hib), alTail(lob), 1}, eqLin)
					s2 := xanSEmitStep(
						s1,
						[]any{alSym("mul-const"), tid, 1, alTail(hib), alTail(lob), -1},
						xanLinNeg(eqLin),
					)
					return alCons(s2, alPut(alTail(r0), alCat("mc1:", alStr(tid)), true))
				} else {
					return r0
				}
			}()
			r2 := xanSEmitOneMccormick(tid, va, vb, loa, -1, lob, -1, alHead(r1), alTail(r1))
			r3 := xanSEmitOneMccormick(tid, va, vb, hia, 1, hib, 1, alHead(r2), alTail(r2))
			r4 := xanSEmitOneMccormick(tid, va, vb, loa, -1, hib, 1, alHead(r3), alTail(r3))
			r5 := xanSEmitOneMccormick(tid, va, vb, hia, 1, lob, -1, alHead(r4), alTail(r4))
			return xanSEnrichNl(alTail(tids), allTids, terms, lom, him, alHead(r5), alTail(r5))
		} else if alEq(tag, alSym("fdiv")) {
			va := alAt(td, 1)
			vd := alAt(td, 2)
			lod := alGet(lom, vd)
			hid := alGet(him, vd)
			isPos := ((!(lod == nil)) && (alHead(lod) >= 1))
			isNeg := ((!(hid == nil)) && (alHead(hid) >= 1))
			dk := alCat("fdv:", alStr(tid))
			if ((alTruthy(isPos) || alTruthy(isNeg)) && (!(alHas(done, dk)))) {
				rp := xanSFindFmodAndMul(allTids, terms, va, vd, tid)
				rv := alHead(rp)
				pv := alTail(rp)
				if ((rv == nil) || (pv == nil)) {
					return xanSEnrichNl(alTail(tids), allTids, terms, lom, him, st, done)
				} else {
					isign := func() any { if alTruthy(isPos) { return alTail(lod) }; return alTail(hid) }()
					l1 := xanLinSub(xanLinAdd(xanLinVar(pv), xanLinVar(rv)), xanLinVar(va))
					l2 := xanLinSub(xanLinVar(va), xanLinAdd(xanLinVar(pv), xanLinVar(rv)))
					l3 := func() any { if alTruthy(isPos) { return xanLinVarC(rv, -1) }; return xanLinVar(rv) }()
					l4 := func() any { if alTruthy(isPos) { return xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(vd)), xanLinConst(1)) }; return xanLinAdd(xanLinSub(xanLinVar(vd), xanLinVar(rv)), xanLinConst(1)) }()
					s1 := xanSEmitStep(st, []any{alSym("fdiv-var"), tid, rv, pv, isign, 1}, l1)
					s2 := xanSEmitStep(s1, []any{alSym("fdiv-var"), tid, rv, pv, isign, 2}, l2)
					s3 := xanSEmitStep(s2, []any{alSym("fdiv-var"), tid, rv, pv, isign, 3}, l3)
					s4 := xanSEmitStep(s3, []any{alSym("fdiv-var"), tid, rv, pv, isign, 4}, l4)
					return xanSEnrichNl(alTail(tids), allTids, terms, lom, him, s4, alPut(done, dk, true))
				}
			} else {
				return xanSEnrichNl(alTail(tids), allTids, terms, lom, him, st, done)
			}
		} else {
			return xanSEnrichNl(alTail(tids), allTids, terms, lom, him, st, done)
		}
	}
}

// Polynomial equality shortcut over linear defs + mul terms (structural HAMT keys, zero string allocs!)
// Collect opposite inequality pairs (l <= 0 and -l <= 0) representing exact linear equalities in the active set.
func xanSFindLinDefs(act any, seenMap any) any {
	return xanSFindEqPairs(act, map[any]any{}, nil)
}

// Hash-match opposing active inequalities (l and -l) to identify exact equalities in O(n).
func xanSFindEqPairs(act []any, tbl XanAnyUMap, eqs []any) []any {
	if (act == nil) {
		return eqs
	} else {
		it := alHead(act)
		lin := alTail(it)
		csKey := xanSCsKey(alTail(lin))
		oppKey := alCons((0 - alHead(lin)), xanSCsOppositeKey(csKey))
		hit := alGet(tbl, oppKey)
		if (!(hit == nil)) {
			return xanSFindEqPairs(alTail(act), tbl, alCons(alCons(it, hit), eqs))
		} else {
			return xanSFindEqPairs(alTail(act), alPut(tbl, alCons(alHead(lin), csKey), it), eqs)
		}
	}
}

// Iteratively extract acyclic lin-def and mul-def polynomial definitions for the polynomial contradiction shortcut.
func xanSBuildPolyDefs(eqPairs any, mulTids any, terms any, pmap any, dstepsRev any, rounds any) any {
	if (rounds <= 0) {
		return alCons(pmap, reverse(dstepsRev))
	} else {
		r1 := xanSPolyDefPassEqs(eqPairs, pmap, dstepsRev, nil)
		r2 := xanSPolyDefPassMuls(mulTids, terms, alAt(r1, 0), alAt(r1, 1), alAt(r1, 2))
		if (alAt(r2, 2) == nil) {
			return alCons(alAt(r2, 0), reverse(alAt(r2, 1)))
		} else {
			return xanSBuildPolyDefs(eqPairs, mulTids, terms, alAt(r2, 0), alAt(r2, 1), alWrap((rounds - 1)))
		}
	}
}

// Choose an undefined variable with coefficient +1 or -1 in a linear equality to turn into a lin-def.
func xanSFindUndefUnitVar(cs any, pmap any) any {
	return xanSFindUndefUnitLoop(cs, pmap, nil)
}

// Pick the largest-ID undefined unit-coefficient variable in a linear equality.
func xanSFindUndefUnitLoop(cs any, pmap any, best any) any {
	if (cs == nil) {
		return best
	} else {
		p := alHead(cs)
		v := alHead(p)
		c := alTail(p)
		if (((c == 1) || (c == -1)) && (!(alHas(pmap, v)))) {
			if ((best == nil) || (v > alHead(best))) {
				return xanSFindUndefUnitLoop(alTail(cs), pmap, p)
			} else {
				return xanSFindUndefUnitLoop(alTail(cs), pmap, best)
			}
		} else {
			return xanSFindUndefUnitLoop(alTail(cs), pmap, best)
		}
	}
}

// Run one pass recording 'lin-def polynomial definitions from discovered linear equalities.
func xanSPolyDefPassEqs(eqs any, pmap any, dstepsRev any, changed any) any {
	if (eqs == nil) {
		return []any{pmap, dstepsRev, changed}
	} else {
		ep := alHead(eqs)
		it1 := alHead(ep)
		it2 := alTail(ep)
		l1 := alTail(it1)
		uv := xanSFindUndefUnitVar(alTail(l1), pmap)
		if (uv == nil) {
			return xanSPolyDefPassEqs(alTail(eqs), pmap, dstepsRev, changed)
		} else {
			v := alHead(uv)
			c := alTail(uv)
			posIt := func() any { if (c == 1) { return it1 }; return it2 }()
			negIt := func() any { if (c == 1) { return it2 }; return it1 }()
			pl := alTail(posIt)
			pv := xanKPolyOfLinRhs(v, alHead(pl), alTail(pl), pmap)
			return xanSPolyDefPassEqs(
				alTail(eqs),
				alPut(pmap, v, pv),
				alCons([]any{alSym("lin-def"), v, alHead(posIt), alHead(negIt)}, dstepsRev),
				true,
			)
		}
	}
}

// Run one pass recording 'mul-def polynomial definitions for 'mul terms.
func xanSPolyDefPassMuls(tids any, terms any, pmap any, dstepsRev any, changed any) any {
	if (tids == nil) {
		return []any{pmap, dstepsRev, changed}
	} else {
		v := alHead(tids)
		td := alGet(terms, v)
		if (alEq(alAt(td, 0), alSym("mul")) && (!(alHas(pmap, v)))) {
			va := alAt(td, 1)
			vb := alAt(td, 2)
			pa := alMapGetOr(pmap, va, xanPolyVar(va))
			pb := alMapGetOr(pmap, vb, xanPolyVar(vb))
			pv := xanPolyMul(pa, pb)
			return xanSPolyDefPassMuls(
				alTail(tids),
				terms,
				alPut(pmap, v, pv),
				alCons([]any{alSym("mul-def"), v}, dstepsRev),
				true,
			)
		} else {
			return xanSPolyDefPassMuls(alTail(tids), terms, pmap, dstepsRev, changed)
		}
	}
}

// Attempt to refute the active set by finding a strict inequality v1 < v2 whose polynomial normal forms are equal.
func xanSTryPolyContra(act any, allTids any, terms any, st any) any {
	eqs := xanSFindEqPairs(act, map[any]any{}, nil)
	pr := xanSBuildPolyDefs(eqs, allTids, terms, map[any]any{}, nil, 12)
	pmap := alHead(pr)
	dsteps := alTail(pr)
	return xanSScanPolyStrict(act, pmap, dsteps, st)
}

// Scan active strict difference inequalities (v1 - v2 + k <= 0, k > 0) for matching polynomials and emit 'poly-eq.
func xanSScanPolyStrict(act any, pmap any, dsteps any, st any) any {
	if (act == nil) {
		return nil
	} else {
		it := alHead(act)
		idx := alHead(it)
		lin := alTail(it)
		cs := alTail(lin)
		if ((alHead(lin) > 0) && pairp(cs) && pairp(alTail(cs)) && (alTail(alTail(cs)) == nil)) {
			p1 := alHead(cs)
			p2 := alHead(alTail(cs))
			v1 := alHead(p1)
			c1 := alTail(p1)
			v2 := alHead(p2)
			c2 := alTail(p2)
			if (((c1 + c2) == 0) && ((c1 == 1) || (c1 == -1))) {
				pv1 := alMapGetOr(pmap, v1, xanPolyVar(v1))
				pv2 := alMapGetOr(pmap, v2, xanPolyVar(v2))
				if alEqual(pv1, pv2) {
					side := func() any { if (c1 == 1) { return -1 }; return 1 }()
					peqLin := func() any { if (c1 == 1) { return xanLinSub(xanLinVar(v2), xanLinVar(v1)) }; return xanLinSub(xanLinVar(v1), xanLinVar(v2)) }()
					st1 := xanSEmitStep(st, []any{alSym("poly-eq"), v1, v2, dsteps, side}, peqLin)
					peqIdx := alWrap((alAt(st1, 1) - 1))
					cLin := xanLinAdd(lin, peqLin)
					st2 := xanSEmitStep(st1, []any{alSym("comb"), []any{alCons(idx, 1), alCons(peqIdx, 1)}}, cLin)
					cIdx := alWrap((alAt(st2, 1) - 1))
					return []any{alSym("cg"), reverse(alAt(st2, 2)), cIdx}
				} else {
					return xanSScanPolyStrict(alTail(act), pmap, dsteps, st)
				}
			} else {
				return xanSScanPolyStrict(alTail(act), pmap, dsteps, st)
			}
		} else {
			return xanSScanPolyStrict(alTail(act), pmap, dsteps, st)
		}
	}
}

// Collect variables used as operands OR results of mul/fdiv/fmod so unit-eq elim preserves NL structure
func xanSCollectNlVars(tids any, terms any, m any) any {
	if (tids == nil) {
		return m
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		tag := alAt(td, 0)
		if (alEq(tag, alSym("mul")) || alEq(tag, alSym("fdiv")) || alEq(tag, alSym("fmod"))) {
			return xanSCollectNlVars(
				alTail(tids),
				terms,
				alPut(alPut(alPut(m, tid, true), alAt(td, 1), true), alAt(td, 2), true),
			)
		} else {
			return xanSCollectNlVars(alTail(tids), terms, m)
		}
	}
}

// Unit-coefficient equality substitution pass (prefers largest non-NL unit var)
func xanSFindUnitEq(eqs any, nlVars any) any {
	if (eqs == nil) {
		return nil
	} else {
		ep := alHead(eqs)
		it1 := alHead(ep)
		it2 := alTail(ep)
		l1 := alTail(it1)
		uv := xanSPickUnitVar(alTail(l1), nlVars, nil)
		if (!(uv == nil)) {
			return []any{alHead(uv), alTail(uv), it1, it2}
		} else {
			return xanSFindUnitEq(alTail(eqs), nlVars)
		}
	}
}

// Select the largest-ID non-NL variable with coefficient +/-1 for Gaussian unit-equality elimination.
func xanSPickUnitVar(cs any, nlVars any, best any) any {
	if (cs == nil) {
		return best
	} else {
		p := alHead(cs)
		if (((alTail(p) == 1) || (alTail(p) == -1)) && (!(alHas(nlVars, alHead(p))))) {
			if ((best == nil) || (alHead(p) > alHead(best))) {
				return xanSPickUnitVar(alTail(cs), nlVars, p)
			} else {
				return xanSPickUnitVar(alTail(cs), nlVars, best)
			}
		} else {
			return xanSPickUnitVar(alTail(cs), nlVars, best)
		}
	}
}

// Substitute a unit equality across all other active inequalities using certified positive-weight 'comb steps.
func xanSSubstVarLoop(act any, v any, posIdx any, posLin any, negIdx any, negLin any, bank any, bn any, srev any, outAct any) any {
	if (act == nil) {
		return []any{nil, bank, bn, srev, reverse(outAct)}
	} else {
		it := alHead(act)
		idx := alHead(it)
		lin := alTail(it)
		if ((idx == posIdx) || (idx == negIdx)) {
			return xanSSubstVarLoop(alTail(act), v, posIdx, posLin, negIdx, negLin, bank, bn, srev, outAct)
		} else {
			c := xanLinCoeff(alTail(lin), v)
			if (c == 0) {
				return xanSSubstVarLoop(
					alTail(act),
					v,
					posIdx,
					posLin,
					negIdx,
					negLin,
					bank,
					bn,
					srev,
					alCons(it, outAct),
				)
			} else {
				useIdx := func() any { if (c > 0) { return negIdx }; return posIdx }()
				useLin := func() any { if (c > 0) { return negLin }; return posLin }()
				w := xanAbs(c)
				nlin := xanLinAdd(lin, xanLinScale(useLin, w))
				step := []any{alSym("comb"), []any{alCons(idx, 1), alCons(useIdx, w)}}
				if alTruthy(xanLinIsContraP(nlin)) {
					return []any{bn, alPut(bank, bn, nlin), alWrap((bn + 1)), alCons(step, srev), outAct}
				} else if alTruthy(xanLinIsTautP(nlin)) {
					return xanSSubstVarLoop(alTail(act), v, posIdx, posLin, negIdx, negLin, bank, bn, srev, outAct)
				} else {
					return xanSSubstVarLoop(
						alTail(act),
						v,
						posIdx,
						posLin,
						negIdx,
						negLin,
						alPut(bank, bn, nlin),
						alWrap((bn + 1)),
						alCons(step, srev),
						alCons(alCons(bn, nlin), outAct),
					)
				}
			}
		}
	}
}

// Returns (vec contra-idx-or-nil st eq-trace)
func xanSElimUnitEqs(st any, nlVars any, eqTrace any, maxIters any) any {
	if (maxIters <= 0) {
		return []any{nil, st, eqTrace}
	} else {
		eqs := xanSFindEqPairs(alAt(st, 3), map[any]any{}, nil)
		u := xanSFindUnitEq(eqs, nlVars)
		if (u == nil) {
			return []any{nil, st, eqTrace}
		} else {
			v := alAt(u, 0)
			c := alAt(u, 1)
			it1 := alAt(u, 2)
			it2 := alAt(u, 3)
			posIt := func() any { if (c == 1) { return it1 }; return it2 }()
			negIt := func() any { if (c == 1) { return it2 }; return it1 }()
			sr := xanSSubstVarLoop(
				alAt(st, 3),
				v,
				alHead(posIt),
				alTail(posIt),
				alHead(negIt),
				alTail(negIt),
				alAt(st, 0),
				alAt(st, 1),
				alAt(st, 2),
				nil,
			)
			if (!(alAt(sr, 0) == nil)) {
				return []any{alAt(sr, 0), []any{alAt(sr, 1), alAt(sr, 2), alAt(sr, 3), nil, alAt(st, 4)}, eqTrace}
			} else {
				st1 := []any{alAt(sr, 1), alAt(sr, 2), alAt(sr, 3), alAt(sr, 4), alAt(st, 4)}
				nr := xanSNormAndDedup(st1)
				if (!(alHead(nr) == nil)) {
					return []any{alHead(nr), alTail(nr), eqTrace}
				} else {
					return xanSElimUnitEqs(
						alTail(nr),
						nlVars,
						alCons([]any{v, []any{posIt}, []any{negIt}}, eqTrace),
						alWrap((maxIters - 1)),
					)
				}
			}
		}
	}
}

// Fourier-Motzkin variable selection (minimum fill-in |pos|*|neg|) with linear !map counters
func xanSCountSignsFused(act []any, cs []any, pcnt XanIntCntUMap, ncnt XanIntCntUMap, vlist XanIntList, seen XanIntUSet) any {
	if (!(cs == nil)) {
		p := alHead(cs)
		v := alHead(p)
		c := alTail(p)
		isNew := (!(alHas(seen, v)))
		vlist1 := func() any { if alTruthy(isNew) { return alCons(v, vlist) }; return vlist }()
		var seen1 XanIntUSet = func() any { if alTruthy(isNew) { return alPut(seen, v, true) }; return seen }()
		oldP := func() any { if (c > 0) { return alMapGetOr(pcnt, v, 0) }; return 0 }()
		var pcnt1 XanIntCntUMap = func() any { if (c > 0) { return alPut(pcnt, v, alWrap((oldP + 1))) }; return pcnt }()
		oldN := func() any { if (c < 0) { return alMapGetOr(ncnt, v, 0) }; return 0 }()
		var ncnt1 XanIntCntUMap = func() any { if (c < 0) { return alPut(ncnt, v, alWrap((oldN + 1))) }; return ncnt }()
		return xanSCountSignsFused(act, alTail(cs), pcnt1, ncnt1, vlist1, seen1)
	} else if (!(act == nil)) {
		return xanSCountSignsFused(alTail(act), alTail(alTail(alHead(act))), pcnt, ncnt, vlist, seen)
	} else {
		return xanSPickBestVar(vlist, pcnt, ncnt, nil, 0)
	}
}

// Select the next Fourier-Motzkin elimination variable minimizing |pos| * |neg| fill-in.
func xanSPickBestVar(vlist XanIntList, pcnt map[int64]int64, ncnt map[int64]int64, bestV any, bestScore any) any {
	if (vlist == nil) {
		return bestV
	} else {
		v := alHead(vlist)
		pc := alMapGetOr(pcnt, v, 0)
		nc := alMapGetOr(ncnt, v, 0)
		sc := (pc * nc)
		if ((bestV == nil) || (sc < bestScore)) {
			return xanSPickBestVar(alTail(vlist), pcnt, ncnt, v, sc)
		} else {
			return xanSPickBestVar(alTail(vlist), pcnt, ncnt, bestV, bestScore)
		}
	}
}

// Partition active inequalities into positive-, negative-, and zero-coefficient buckets for a chosen variable.
func xanSPartByVar(act any, v any, pos any, neg any, zero any) any {
	if (act == nil) {
		return []any{reverse(pos), reverse(neg), reverse(zero)}
	} else {
		it := alHead(act)
		c := xanLinCoeff(alTail(alTail(it)), v)
		if (c > 0) {
			return xanSPartByVar(alTail(act), v, alCons(it, pos), neg, zero)
		} else if (c < 0) {
			return xanSPartByVar(alTail(act), v, pos, alCons(it, neg), zero)
		} else {
			return xanSPartByVar(alTail(act), v, pos, neg, alCons(it, zero))
		}
	}
}

// Eliminate one variable between a single positive inequality and all negative inequalities via GCD-scaled 'comb steps.
func xanSFmCrossInner(ip any, lp any, a any, negs any, v any, bank any, bn any, srev any, outAct any, lim any) any {
	if (negs == nil) {
		return []any{nil, bank, bn, srev, outAct}
	} else if (bn >= lim) {
		return []any{alSym("budget"), bank, bn, srev, outAct}
	} else {
		nit := alHead(negs)
		in := alHead(nit)
		ln := alTail(nit)
		b := (0 - xanLinCoeff(alTail(ln), v))
		g := xanGcd(a, b)
		wp := alDiv(b, g)
		wq := alDiv(a, g)
		nlin := xanLinAdd(xanLinScale(lp, wp), xanLinScale(ln, wq))
		step := []any{alSym("comb"), []any{alCons(ip, wp), alCons(in, wq)}}
		if alTruthy(xanLinIsContraP(nlin)) {
			return []any{bn, alPut(bank, bn, nlin), alWrap((bn + 1)), alCons(step, srev), outAct}
		} else if alTruthy(xanLinIsTautP(nlin)) {
			return xanSFmCrossInner(ip, lp, a, alTail(negs), v, bank, bn, srev, outAct, lim)
		} else {
			return xanSFmCrossInner(
				ip,
				lp,
				a,
				alTail(negs),
				v,
				alPut(bank, bn, nlin),
				alWrap((bn + 1)),
				alCons(step, srev),
				alCons(alCons(bn, nlin), outAct),
				lim,
			)
		}
	}
}

// Compute all pairwise Fourier-Motzkin cross-combinations for one variable elimination step within the budget.
func xanSFmCross(pos any, negs any, v any, bank any, bn any, srev any, outAct any, lim any) any {
	if (pos == nil) {
		return []any{nil, bank, bn, srev, outAct}
	} else {
		pit := alHead(pos)
		ip := alHead(pit)
		lp := alTail(pit)
		a := xanLinCoeff(alTail(lp), v)
		ir := xanSFmCrossInner(ip, lp, a, negs, v, bank, bn, srev, outAct, lim)
		if (!(alAt(ir, 0) == nil)) {
			return ir
		} else {
			return xanSFmCross(alTail(pos), negs, v, alAt(ir, 1), alAt(ir, 2), alAt(ir, 3), alAt(ir, 4), lim)
		}
	}
}

// FM loop -> (vec status contra-idx-or-nil st trace) where status in 'contra | 'sat | 'budget
func xanSFmLoop(st any, trace any) any {
	act := alAt(st, 3)
	if (act == nil) {
		return []any{alSym("sat"), nil, st, trace}
	} else if (alAt(st, 1) >= alAt(st, 4)) {
		return []any{alSym("budget"), nil, st, trace}
	} else {
		v := xanSCountSignsFused(act, nil, map[any]any{}, map[any]any{}, nil, map[any]any{})
		if (v == nil) {
			return []any{alSym("sat"), nil, st, trace}
		} else {
			pv := xanSPartByVar(act, v, nil, nil, nil)
			pos := alAt(pv, 0)
			neg := alAt(pv, 1)
			zero := alAt(pv, 2)
			ntrace := alCons([]any{v, pos, neg}, trace)
			if ((pos == nil) || (neg == nil)) {
				return xanSFmLoop([]any{alAt(st, 0), alAt(st, 1), alAt(st, 2), zero, alAt(st, 4)}, ntrace)
			} else if (xanProperListLen(zero) > 350) {
				return []any{alSym("budget"), nil, st, trace}
			} else {
				cr := xanSFmCross(pos, neg, v, alAt(st, 0), alAt(st, 1), alAt(st, 2), zero, alAt(st, 4))
				if alEq(alAt(cr, 0), alSym("budget")) {
					return []any{alSym("budget"), nil, st, trace}
				} else if (!(alAt(cr, 0) == nil)) {
					return []any{
						alSym("contra"),
						alAt(cr, 0),
						[]any{alAt(cr, 1), alAt(cr, 2), alAt(cr, 3), nil, alAt(st, 4)},
						ntrace,
					}
				} else {
					st1 := []any{alAt(cr, 1), alAt(cr, 2), alAt(cr, 3), alAt(cr, 4), alAt(st, 4)}
					nr := xanSNormAndDedup(st1)
					if (!(alHead(nr) == nil)) {
						return []any{alSym("contra"), alHead(nr), alTail(nr), ntrace}
					} else {
						return xanSFmLoop(alTail(nr), ntrace)
					}
				}
			}
		}
	}
}

// Exact Rational Witness Back-Substitution to Detect Integer Gaps for Branch-and-Bound
// Rational: (cons num den) with den > 0
func xanRatLeP(r1 any, r2 any) any {
	return ((alHead(r1) * alTail(r2)) <= (alHead(r2) * alTail(r1)))
}

// Return the larger of two exact rational numbers (treating nil as -infinity).
func xanRatMax(r1 any, r2 any) any {
	if (r1 == nil) {
		return r2
	} else if (r2 == nil) {
		return r1
	} else if alTruthy(xanRatLeP(r1, r2)) {
		return r2
	} else {
		return r1
	}
}

// Return the smaller of two exact rational numbers (treating nil as +infinity).
func xanRatMin(r1 any, r2 any) any {
	if (r1 == nil) {
		return r2
	} else if (r2 == nil) {
		return r1
	} else if alTruthy(xanRatLeP(r1, r2)) {
		return r1
	} else {
		return r2
	}
}

// Evaluate all already-assigned variables in a linear form during exact rational back-substitution.
func xanEvalOtherVars(cs any, skipV any, asgn any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		p := alHead(cs)
		u := alHead(p)
		c := alTail(p)
		if (u == skipV) {
			return xanEvalOtherVars(alTail(cs), skipV, asgn, acc)
		} else {
			val := alMapGetOr(asgn, u, 0)
			return xanEvalOtherVars(alTail(cs), skipV, asgn, (acc + (c * val)))
		}
	}
}

// For c*v + rest <= 0 with c > 0 => v <= (-rest)/c
func xanTraceUpper(pos any, v any, asgn any, best any) any {
	if (pos == nil) {
		return best
	} else {
		lin := alTail(alHead(pos))
		c := xanLinCoeff(alTail(lin), v)
		rest := (alHead(lin) + xanEvalOtherVars(alTail(lin), v, asgn, 0))
		cand := alCons((0 - rest), c)
		return xanTraceUpper(alTail(pos), v, asgn, xanRatMin(best, cand))
	}
}

// For (-b)*v + rest <= 0 with b > 0 => v >= rest/b
func xanTraceLower(neg any, v any, asgn any, best any) any {
	if (neg == nil) {
		return best
	} else {
		lin := alTail(alHead(neg))
		b := (0 - xanLinCoeff(alTail(lin), v))
		rest := (alHead(lin) + xanEvalOtherVars(alTail(lin), v, asgn, 0))
		cand := alCons(rest, b)
		return xanTraceLower(alTail(neg), v, asgn, xanRatMax(best, cand))
	}
}

// Returns (cons 'int-sat asgn) or (cons 'gap (cons v k)) where v has fractional gap at floor(hi)=k
func xanSBacksubInt(trace any, asgn any) any {
	if (trace == nil) {
		return alCons(alSym("int-sat"), asgn)
	} else {
		fr := alHead(trace)
		v := alAt(fr, 0)
		lo := xanTraceLower(alAt(fr, 2), v, asgn, nil)
		hi := xanTraceUpper(alAt(fr, 1), v, asgn, nil)
		if ((lo == nil) && (hi == nil)) {
			return xanSBacksubInt(alTail(trace), alPut(asgn, v, 0))
		} else if (lo == nil) {
			k := alDiv(alHead(hi), alTail(hi))
			return xanSBacksubInt(alTail(trace), alPut(asgn, v, k))
		} else if (hi == nil) {
			k := xanCeilDiv(alHead(lo), alTail(lo))
			return xanSBacksubInt(alTail(trace), alPut(asgn, v, k))
		} else {
			ilo := xanCeilDiv(alHead(lo), alTail(lo))
			ihi := alDiv(alHead(hi), alTail(hi))
			if (ilo <= ihi) {
				return xanSBacksubInt(alTail(trace), alPut(asgn, v, ilo))
			} else {
				return alCons(alSym("gap"), alCons(v, ihi))
			}
		}
	}
}

// Single-pass classification of nonlinear terms:
// (vec static-nl-tids dyn-nl-tids has-mul nl-vars)
func xanSClassifyNlLoop(tids XanIntList, terms map[int64]any, snl XanIntList, dnl XanIntList, hasMul bool, nlv XanIntUSet) []any {
	if (tids == nil) {
		return []any{reverse(snl), reverse(dnl), hasMul, nlv}
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		tag := alAt(td, 0)
		if alEq(tag, alSym("mul")) {
			a := alAt(td, 1)
			b := alAt(td, 2)
			snl1 := func() any { if (a == b) { return alCons(tid, snl) }; return snl }()
			var m1 XanIntUSet = alPut(nlv, tid, true)
			var m2 XanIntUSet = alPut(m1, a, true)
			var m3 XanIntUSet = alPut(m2, b, true)
			return xanSClassifyNlLoop(alTail(tids), terms, snl1, alCons(tid, dnl), true, m3)
		} else if alEq(tag, alSym("fdiv")) {
			var m1 XanIntUSet = alPut(nlv, tid, true)
			var m2 XanIntUSet = alPut(m1, alAt(td, 1), true)
			var m3 XanIntUSet = alPut(m2, alAt(td, 2), true)
			return xanSClassifyNlLoop(alTail(tids), terms, snl, alCons(tid, dnl), hasMul, m3)
		} else if alEq(tag, alSym("fmod")) {
			var m1 XanIntUSet = alPut(nlv, tid, true)
			var m2 XanIntUSet = alPut(m1, alAt(td, 1), true)
			var m3 XanIntUSet = alPut(m2, alAt(td, 2), true)
			return xanSClassifyNlLoop(alTail(tids), terms, snl, dnl, hasMul, m3)
		} else if (alEq(tag, alSym("fdiv-c")) || alEq(tag, alSym("fmod-c"))) {
			return xanSClassifyNlLoop(alTail(tids), terms, alCons(tid, snl), dnl, hasMul, nlv)
		} else {
			return xanSClassifyNlLoop(alTail(tids), terms, snl, dnl, hasMul, nlv)
		}
	}
}

// Scan all term IDs to classify nonlinear subterms (squares, products, divisions) for nonlinear bound-tightening lemmas.
func xanSClassifyNl(allTids any, terms any) any {
	return xanSClassifyNlLoop(allTids, terms, nil, nil, nil, map[any]any{})
}

// Certifying single-pass interval bound propagation for nonlinear terms:
// Given active inequalities and current single-var bounds (lom/him), derive tighter
// single-var bounds for variables (e.g. from y+z=w or q+r<=K) using exact CG comb/div steps.
func xanSTryBoundComb(cs any, targetV any, cTarget any, lom any, him any, accW any, accLin any) any {
	if (cs == nil) {
		return alCons(accW, accLin)
	} else {
		p := alHead(cs)
		u := alHead(p)
		cu := alTail(p)
		if (u == targetV) {
			return xanSTryBoundComb(alTail(cs), targetV, cTarget, lom, him, accW, accLin)
		} else {
			b := func() any { if (cu > 0) { return alGet(lom, u) }; return alGet(him, u) }()
			if (b == nil) {
				return nil
			} else {
				w := xanAbs(cu)
				bIdx := alTail(b)
				bK := alHead(b)
				bLin := alCons(bK, []any{alCons(u, func() any { if (cu > 0) { return -1 }; return 1 }())})
				nlin := xanLinAdd(accLin, xanLinScale(bLin, w))
				return xanSTryBoundComb(alTail(cs), targetV, cTarget, lom, him, alCons(alCons(bIdx, w), accW), nlin)
			}
		}
	}
}

// Try tightening each variable's lower or upper bound from one linear inequality by combining it with current bounds on the other variables and emitting proof steps.
func xanSPropOneIneqVars(csRem any, idx any, lin any, lom any, him any, st any, chg any) any {
	if ((csRem == nil) || (alAt(st, 1) >= alAt(st, 4))) {
		return []any{lom, him, st, chg}
	} else {
		p := alHead(csRem)
		v := alHead(p)
		cv := alTail(p)
		res := xanSTryBoundComb(alTail(lin), v, cv, lom, him, []any{alCons(idx, 1)}, lin)
		if (res == nil) {
			return xanSPropOneIneqVars(alTail(csRem), idx, lin, lom, him, st, chg)
		} else {
			wlist := alHead(res)
			rawLin := alTail(res)
			absCv := xanAbs(cv)
			kFinal := func() any { if (absCv > 1) { return xanCeilDiv(alHead(rawLin), absCv) }; return alHead(rawLin) }()
			isLo := (cv < 0)
			oldB := func() any { if alTruthy(isLo) { return alGet(lom, v) }; return alGet(him, v) }()
			if ((!(oldB == nil)) && (kFinal <= alHead(oldB))) {
				return xanSPropOneIneqVars(alTail(csRem), idx, lin, lom, him, st, chg)
			} else {
				st1 := xanSEmitStep(st, []any{alSym("comb"), wlist}, rawLin)
				idx1 := alWrap((alAt(st1, 1) - 1))
				st2 := func() any {
					if (absCv > 1) {
						return xanSEmitStep(
							st1,
							[]any{alSym("div"), idx1, absCv},
							alCons(kFinal, []any{alCons(v, func() any { if alTruthy(isLo) { return -1 }; return 1 }())}),
						)
					} else {
						return st1
					}
				}()
				bIdx := alWrap((alAt(st2, 1) - 1))
				lom1 := func() any { if alTruthy(isLo) { return alPut(lom, v, alCons(kFinal, bIdx)) }; return lom }()
				him1 := func() any { if alTruthy(isLo) { return him }; return alPut(him, v, alCons(kFinal, bIdx)) }()
				return xanSPropOneIneqVars(alTail(csRem), idx, lin, lom1, him1, st2, true)
			}
		}
	}
}

// Sweep one bound-propagation pass over active multi-variable inequalities (skipping unit and >32-variable rows) within the step budget.
func xanSPropBoundsPass(act any, lom any, him any, st any, chg any) any {
	if ((act == nil) || (alAt(st, 1) >= alAt(st, 4))) {
		return []any{lom, him, st, chg}
	} else {
		it := alHead(act)
		idx := alHead(it)
		lin := alTail(it)
		cs := alTail(lin)
		if ((cs == nil) || (alTail(cs) == nil) || (xanProperListLen(cs) > 32)) {
			return xanSPropBoundsPass(alTail(act), lom, him, st, chg)
		} else {
			r := xanSPropOneIneqVars(cs, idx, lin, lom, him, st, chg)
			return xanSPropBoundsPass(alTail(act), alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3))
		}
	}
}

// Iterate alternating-direction linear bound-propagation passes up to `rounds` times until no bound tightens.
func xanSPropBoundsRounds(act any, lom any, him any, st any, rounds any) any {
	if (rounds <= 0) {
		return []any{lom, him, st}
	} else {
		r := xanSPropBoundsPass(act, lom, him, st, nil)
		if (alAt(r, 3) == nil) {
			return []any{alAt(r, 0), alAt(r, 1), alAt(r, 2)}
		} else {
			return xanSPropBoundsRounds(reverse(act), alAt(r, 0), alAt(r, 1), alAt(r, 2), alWrap((rounds - 1)))
		}
	}
}

// Top-level certifying refutation search (with B&B split depth limit & preclassified NL info)
func xanSRefuteLiaEx(hypsLe any, hypsTeq any, allTids any, terms any, ccEqs any, nlInfo any, bbDepth any) any {
	initial := xanSLoadHyps(hypsLe, 0, map[any]any{}, nil)
	c0 := alHead(initial)
	if (!(c0 == nil)) {
		return []any{alSym("cg"), nil, c0}
	} else {
		st0 := alTail(initial)
		staticNl := alAt(nlInfo, 0)
		dynNl := alAt(nlInfo, 1)
		hasMul := alAt(nlInfo, 2)
		nlVars := alAt(nlInfo, 3)
		st1 := func() any { if (ccEqs == nil) { return st0 }; return xanSInjectCcEqs(ccEqs, st0) }()
		st2 := func() any { if (staticNl == nil) { return st1 }; return xanSInjectStaticNl(staticNl, allTids, terms, st1) }()
		nr0 := xanSNormAndDedup(st2)
		if (!(alHead(nr0) == nil)) {
			return []any{alSym("cg"), reverse(alAt(alTail(nr0), 2)), alHead(nr0)}
		} else {
			st3 := alTail(nr0)
			er0 := func() any {
				if (dynNl == nil) {
					return alCons(st3, map[any]any{})
				} else {
					bs0 := xanSCollectBounds(alAt(st3, 3), map[any]any{}, map[any]any{})
					pb0 := xanSPropBoundsRounds(alAt(st3, 3), alHead(bs0), alTail(bs0), st3, 6)
					return xanSEnrichNl(dynNl, allTids, terms, alAt(pb0, 0), alAt(pb0, 1), alAt(pb0, 2), map[any]any{})
				}
			}()
			nr1 := func() any { if (alAt(alHead(er0), 1) == alAt(st3, 1)) { return alCons(nil, alHead(er0)) }; return xanSNormAndDedup(alHead(er0)) }()
			if (!(alHead(nr1) == nil)) {
				return []any{alSym("cg"), reverse(alAt(alTail(nr1), 2)), alHead(nr1)}
			} else {
				polyHit := func() any { if (hasMul == nil) { return nil }; return xanSTryPolyContra(alAt(alTail(nr1), 3), dynNl, terms, alTail(nr1)) }()
				if (!(polyHit == nil)) {
					return polyHit
				} else {
					ue := xanSElimUnitEqs(alTail(nr1), nlVars, nil, 40)
					if (!(alAt(ue, 0) == nil)) {
						return []any{alSym("cg"), reverse(alAt(alAt(ue, 1), 2)), alAt(ue, 0)}
					} else {
						st4 := alAt(ue, 1)
						eqTrace := alAt(ue, 2)
						nr2 := func() any {
							if (dynNl == nil) {
								return alCons(nil, st4)
							} else {
								bs1 := xanSCollectBounds(alAt(st4, 3), map[any]any{}, map[any]any{})
								pb1 := xanSPropBoundsRounds(alAt(st4, 3), alHead(bs1), alTail(bs1), st4, 6)
								er1 := xanSEnrichNl(dynNl, allTids, terms, alAt(pb1, 0), alAt(pb1, 1), alAt(pb1, 2), alTail(er0))
								if (alAt(alHead(er1), 1) == alAt(st4, 1)) {
									return alCons(nil, alHead(er1))
								} else {
									return xanSNormAndDedup(alHead(er1))
								}
							}
						}()
						if (!(alHead(nr2) == nil)) {
							return []any{alSym("cg"), reverse(alAt(alTail(nr2), 2)), alHead(nr2)}
						} else {
							fmr := xanSFmLoop(alTail(nr2), eqTrace)
							if alEq(alAt(fmr, 0), alSym("contra")) {
								return []any{alSym("cg"), reverse(alAt(alAt(fmr, 2), 2)), alAt(fmr, 1)}
							} else if (alEq(alAt(fmr, 0), alSym("sat")) && (bbDepth < 8)) {
								bsr := xanSBacksubInt(alAt(fmr, 3), map[any]any{})
								if alEq(alHead(bsr), alSym("gap")) {
									gv := alHead(alTail(bsr))
									gk := alTail(alTail(bsr))
									lexpr := xanLinVar(gv)
									leftLe := xanLinAdd(lexpr, xanLinConst((0 - gk)))
									rightLe := xanLinAdd(xanLinNeg(lexpr), xanLinConst((gk + 1)))
									lcert := xanSRefuteLiaEx(
										alCons(leftLe, hypsLe),
										hypsTeq,
										allTids,
										terms,
										ccEqs,
										nlInfo,
										alWrap((bbDepth + 1)),
									)
									if (lcert == nil) {
										return nil
									} else {
										rcert := xanSRefuteLiaEx(
											alCons(rightLe, hypsLe),
											hypsTeq,
											allTids,
											terms,
											ccEqs,
											nlInfo,
											alWrap((bbDepth + 1)),
										)
										if (rcert == nil) {
											return nil
										} else {
											return []any{alSym("split"), lexpr, gk, lcert, rcert}
										}
									}
								} else {
									return nil
								}
							} else {
								return nil
							}
						}
					}
				}
			}
		}
	}
}

// Run LIA refutation with on-demand nonlinear term classification before delegating to `xan-s-refute-lia-ex`.
func xanSRefuteLia(hypsLe any, hypsTeq any, allTids any, terms any, ccEqs any, bbDepth any) any {
	return xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs, xanSClassifyNl(allTids, terms), bbDepth)
}

// Full VC Refuter: CC + Vector Read-Over-Write + LIA + Mandatory Kernel Gate
// Build the ordered term ID list without allocating a second copy to reverse it.
// local
func xanSCollectTidsLoop(n int64, acc XanIntList) XanIntList {
	if (n <= 0) {
		return acc
	} else {
		i := alWrap((n - 1))
		return xanSCollectTidsLoop(i, alCons(i, acc))
	}
}

// Find an exact opposing coefficient vector in a short hypothesis prefix. A miss still goes to full search.
// local
func xanSQuickOpposite(hyps []any, idx int64, cs []any, threshold any) *int64 {
	if ((hyps == nil) || (idx > 32)) {
		return nil
	} else if ((caar(hyps) > threshold) && alEqual(cdar(hyps), cs)) {
		return idx
	} else {
		return xanSQuickOpposite(alTail(hyps), alWrap((idx + 1)), cs, threshold)
	}
}

// Build a plain CG certificate for a constant contradiction or two exact opposing inequalities.
// Bank indices are in input order; the unmodified kernel replays all arithmetic and checks the conclusion.
// local
func xanSQuickCg(hyps []any) any {
	if (hyps == nil) {
		return nil
	} else {
		h := alHead(hyps)
		if (alTail(h) == nil) {
			if (alHead(h) > 0) {
				return []any{alSym("cg"), nil, 0}
			} else {
				return nil
			}
		} else if (alTail(hyps) == nil) {
			return nil
		} else {
			idx := xanSQuickOpposite(alTail(hyps), 1, xanLinNegCoeffs(alTail(h), nil), (0 - alHead(h)))
			if (idx == nil) {
				return nil
			} else {
				return []any{
					alSym("cg"),
					[]any{[]any{alSym("comb"), []any{alCons(0, 1), alCons(idx, 1)}}},
					xanProperListLen(hyps),
				}
			}
		}
	}
}

// Attempt a pure LIA refutation using precomputed nonlinear metadata and return the certificate only if the kernel checker verifies it.
func xanSProveLiaOnlyEx(hypsLe any, hypsTeq any, allTids any, terms any, nlInfo any) any {
	cert := alOr(
		xanSQuickCg(hypsLe),
		func() any {
			return xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, nil, nlInfo, 0)
		},
	)
	if ((!(cert == nil)) && alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, nil, terms, cert, 0))) {
		return cert
	} else {
		return nil
	}
}

// Locate an existing 'vlen(v) term ID in the terms table for vector read-over-write axiom instantiation.
func xanSFindVlenId(tids any, terms any, v any) any {
	if (tids == nil) {
		return nil
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		if (alEq(alAt(td, 0), alSym("app")) &&
			alEq(alAt(td, 1), alSym("vlen")) &&
			(xanProperListLen(alAt(td, 2)) == 1) &&
			(alHead(alAt(td, 2)) == v)) {
			return tid
		} else {
			return xanSFindVlenId(alTail(tids), terms, v)
		}
	}
}

// Add exact integer-vector edges using the same nonlinear inventory for every bound proof in this VC.
func xanSCcAddVecAxioms(tids any, allTids any, hypsLe any, hypsTeq any, terms any, nlInfo any, adj any) any {
	if (tids == nil) {
		return adj
	} else {
		tid := alHead(tids)
		td := alGet(terms, tid)
		if (alEq(alAt(td, 0), alSym("app")) &&
			pairp(alAt(td, 1)) &&
			alEq(alHead(alAt(td, 1)), alSym("vref")) &&
			alTruthy(xanExactIntVecKindP(alTail(alAt(td, 1)))) &&
			(xanProperListLen(alAt(td, 2)) == 2)) {
			vt := alTail(alAt(td, 1))
			vs := nth(0, alAt(td, 2))
			j := nth(1, alAt(td, 2))
			ds := alGet(terms, vs)
			if (alEq(alAt(ds, 0), alSym("app")) &&
				pairp(alAt(ds, 1)) &&
				alEq(alHead(alAt(ds, 1)), alSym("vset")) &&
				alEq(alTail(alAt(ds, 1)), vt) &&
				(xanProperListLen(alAt(ds, 2)) == 3)) {
				v0 := nth(0, alAt(ds, 2))
				i := nth(1, alAt(ds, 2))
				x := nth(2, alAt(ds, 2))
				vlenId := xanSFindVlenId(allTids, terms, v0)
				eqIj := func() any {
					if (i == j) {
						return []any{alSym("refl"), i}
					} else {
						clt := xanSProveLiaOnlyEx(
							alCons(xanLinAdd(xanLinSub(xanLinVar(i), xanLinVar(j)), xanLinConst(1)), hypsLe),
							hypsTeq,
							allTids,
							terms,
							nlInfo,
						)
						cgt := xanSProveLiaOnlyEx(
							alCons(xanLinAdd(xanLinSub(xanLinVar(j), xanLinVar(i)), xanLinConst(1)), hypsLe),
							hypsTeq,
							allTids,
							terms,
							nlInfo,
						)
						if ((!(clt == nil)) && (!(cgt == nil))) {
							return []any{alSym("lia-eq"), clt, cgt}
						} else {
							return nil
						}
					}
				}()
				if ((!(vlenId == nil)) && (!(eqIj == nil))) {
					cGe0 := xanSProveLiaOnlyEx(
						alCons(xanLinAdd(xanLinVar(i), xanLinConst(1)), hypsLe),
						hypsTeq,
						allTids,
						terms,
						nlInfo,
					)
					cLt := xanSProveLiaOnlyEx(
						alCons(xanLinSub(xanLinVar(vlenId), xanLinVar(i)), hypsLe),
						hypsTeq,
						allTids,
						terms,
						nlInfo,
					)
					if ((!(cGe0 == nil)) && (!(cLt == nil))) {
						return xanSCcAddVecAxioms(
							alTail(tids),
							allTids,
							hypsLe,
							hypsTeq,
							terms,
							nlInfo,
							xanSAdjAdd(adj, tid, x, []any{alSym("vec-ref-set-same"), eqIj, vlenId, cGe0, cLt}),
						)
					} else {
						return xanSCcAddVecAxioms(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, adj)
					}
				} else {
					return xanSCcAddVecAxioms(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, adj)
				}
			} else if (alEq(alAt(ds, 0), alSym("app")) &&
				pairp(alAt(ds, 1)) &&
				alEq(alHead(alAt(ds, 1)), alSym("vmake")) &&
				alEq(alTail(alAt(ds, 1)), vt) &&
				(xanProperListLen(alAt(ds, 2)) == 2)) {
				n := nth(0, alAt(ds, 2))
				x := nth(1, alAt(ds, 2))
				cGe0 := xanSProveLiaOnlyEx(
					alCons(xanLinAdd(xanLinVar(j), xanLinConst(1)), hypsLe),
					hypsTeq,
					allTids,
					terms,
					nlInfo,
				)
				cLt := xanSProveLiaOnlyEx(
					alCons(xanLinSub(xanLinVar(n), xanLinVar(j)), hypsLe),
					hypsTeq,
					allTids,
					terms,
					nlInfo,
				)
				if ((!(cGe0 == nil)) && (!(cLt == nil))) {
					return xanSCcAddVecAxioms(
						alTail(tids),
						allTids,
						hypsLe,
						hypsTeq,
						terms,
						nlInfo,
						xanSAdjAdd(adj, tid, x, []any{alSym("vec-ref-make"), cGe0, cLt}),
					)
				} else {
					return xanSCcAddVecAxioms(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, adj)
				}
			} else {
				return xanSCcAddVecAxioms(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, adj)
			}
		} else {
			return xanSCcAddVecAxioms(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, adj)
		}
	}
}

// Collect CC-relevant int terms (args of repeated-op app terms, hyps-tne int endpoints, or int nodes already in adj).
// Any int term outside this set has degree 0 in adj, no tne, and no repeated-op app parent, so Nelson-Oppen LIA->CC
// propagation on it can never trigger congr, ctor-inj, ctor-disjoint, or teq-contra.
func xanSAddIntArgs(args XanIntList, terms map[int64]any, m XanIntUSet) XanIntUSet {
	if (args == nil) {
		return m
	} else {
		a := alHead(args)
		if alTruthy(xanTermIsIntP(a, terms)) {
			return xanSAddIntArgs(alTail(args), terms, alPut(m, a, true))
		} else {
			return xanSAddIntArgs(alTail(args), terms, m)
		}
	}
}

// Record all integer-typed argument term IDs from applications in one congruence bucket for targeted Nelson-Oppen equality probing.
func xanSAddBucketIntArgs(tids XanIntList, terms map[int64]any, m XanIntUSet) XanIntUSet {
	if (tids == nil) {
		return m
	} else {
		td := alGet(terms, alHead(tids))
		return xanSAddBucketIntArgs(alTail(tids), terms, xanSAddIntArgs(alAt(td, 2), terms, m))
	}
}

// Aggregate integer-typed application arguments across all multi-term congruence buckets into `m`.
func xanSAddBucketsIntArgs(buckets []XanIntList, terms map[int64]any, m XanIntUSet) XanIntUSet {
	if (buckets == nil) {
		return m
	} else {
		return xanSAddBucketsIntArgs(alTail(buckets), terms, xanSAddBucketIntArgs(alHead(buckets), terms, m))
	}
}

// Record integer-typed endpoints of term-disequality hypotheses in the set of Nelson-Oppen relevant integer terms.
func xanSAddTneInts(hypsTne []struct{ Head int64; Tail int64 }, terms map[int64]any, m XanIntUSet) XanIntUSet {
	if (hypsTne == nil) {
		return m
	} else {
		p := alHead(hypsTne)
		a := alHead(p)
		b := alTail(p)
		var m1 XanIntUSet = func() any { if alTruthy(xanTermIsIntP(a, terms)) { return alPut(m, a, true) }; return m }()
		var m2 XanIntUSet = func() any { if alTruthy(xanTermIsIntP(b, terms)) { return alPut(m1, b, true) }; return m1 }()
		return xanSAddTneInts(alTail(hypsTne), terms, m2)
	}
}

// Record integer-typed nodes present in the congruence adjacency graph as Nelson-Oppen relevant integer terms.
func xanSAddAdjInts(ks XanIntList, terms map[int64]any, m XanIntUSet) XanIntUSet {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		if alTruthy(xanTermIsIntP(k, terms)) {
			return xanSAddAdjInts(alTail(ks), terms, alPut(m, k, true))
		} else {
			return xanSAddAdjInts(alTail(ks), terms, m)
		}
	}
}

// Collect the minimal set of integer term IDs shared across congruence buckets, disequalities, and EUF edges to avoid wasteful Nelson-Oppen probing.
func xanSCcRelevantInts(buckets []XanIntList, hypsTne []struct{ Head int64; Tail int64 }, adj map[int64]any, terms map[int64]any) XanIntList {
	var m0 XanIntUSet = xanSAddBucketsIntArgs(buckets, terms, map[any]any{})
	var m1 XanIntUSet = xanSAddTneInts(hypsTne, terms, m0)
	var m2 XanIntUSet = func() any { if (alLen(adj) == 0) { return m1 }; return xanSAddAdjInts(mapKeys(adj), terms, m1) }()
	return mapKeys(m2)
}

// Propagate LIA-proved equalities between CC-relevant int terms into CC (for congruence on app args!)
// Returns (cons changed-p adj)
func xanSCcAddLiaEqsInner(id1 any, rest any, hypsLe any, hypsTeq any, allTids any, terms any, nlInfo any, adj any, chg any) any {
	if (rest == nil) {
		return alCons(chg, adj)
	} else {
		id2 := alHead(rest)
		if (xanSCcFindProof(adj, id1, id2) == nil) {
			clt := xanSProveLiaOnlyEx(
				alCons(xanLinAdd(xanLinSub(xanLinVar(id1), xanLinVar(id2)), xanLinConst(1)), hypsLe),
				hypsTeq,
				allTids,
				terms,
				nlInfo,
			)
			if (clt == nil) {
				return xanSCcAddLiaEqsInner(id1, alTail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg)
			} else {
				cgt := xanSProveLiaOnlyEx(
					alCons(xanLinAdd(xanLinSub(xanLinVar(id2), xanLinVar(id1)), xanLinConst(1)), hypsLe),
					hypsTeq,
					allTids,
					terms,
					nlInfo,
				)
				if (cgt == nil) {
					return xanSCcAddLiaEqsInner(id1, alTail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg)
				} else {
					return xanSCcAddLiaEqsInner(
						id1,
						alTail(rest),
						hypsLe,
						hypsTeq,
						allTids,
						terms,
						nlInfo,
						xanSAdjAdd(adj, id1, id2, []any{alSym("lia-eq"), clt, cgt}),
						true,
					)
				}
			}
		} else {
			return xanSCcAddLiaEqsInner(id1, alTail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg)
		}
	}
}

// Probe pairs of relevant integer terms via LIA for implied equalities and add justified `'lia-eq` edges to the EUF graph.
func xanSCcAddLiaEqsLoop(tids any, allTids any, hypsLe any, hypsTeq any, terms any, nlInfo any, adj any, chg any) any {
	if ((tids == nil) || (alTail(tids) == nil)) {
		return alCons(chg, adj)
	} else {
		r := xanSCcAddLiaEqsInner(
			alHead(tids),
			alTail(tids),
			hypsLe,
			hypsTeq,
			allTids,
			terms,
			nlInfo,
			adj,
			chg,
		)
		return xanSCcAddLiaEqsLoop(alTail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, alTail(r), alHead(r))
	}
}

// MANDATORY KERNEL-GATED REFUTATION ENTRYPOINT
// Returns (cons 'ok cert) | (cons 'kernel-err msg) | (cons 'unproved nil)
func xanProveRefutationCore(hypsLe any, hypsTeq any, hypsTne any, nextId any, terms any) any {
	allTids := xanSCollectTidsLoop(nextId, nil)
	nlInfo := xanSClassifyNl(allTids, terms)
	buckets := xanSCcBuildBuckets(allTids, terms)
	adj0 := xanSCcInitHyps(hypsTeq, map[any]any{})
	adj1 := xanSCcAddStructProjs(allTids, terms, adj0)
	adj2 := xanSCcAddVecAxioms(allTids, allTids, hypsLe, hypsTeq, terms, nlInfo, adj1)
	adj3 := xanSCcSaturateBuckets(buckets, terms, adj2, 5)
	ccHit := alOr(
		xanSCcCheckTne(hypsTne, adj3),
		func() any {
			return xanSCcCheckDisjoint(allTids, terms, adj3)
		},
	)
	if (!(ccHit == nil)) {
		if alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, ccHit, 0)) {
			return alCons(alSym("ok"), ccHit)
		} else {
			return alCons(alSym("kernel-err"), "Internal kernel rejection on CC certificate")
		}
	} else {
		ccEqs := xanSCcCollectIntEqs(allTids, terms, adj3, nil)
		liaCert := xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs, nlInfo, 0)
		if (!(liaCert == nil)) {
			if alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, liaCert, 0)) {
				return alCons(alSym("ok"), liaCert)
			} else {
				return alCons(alSym("kernel-err"), "Internal kernel rejection on LIA certificate")
			}
		} else {
			ccInts := func() any { if (nextId > 48) { return nil }; return xanSCcRelevantInts(buckets, hypsTne, adj3, terms) }()
			if ((ccInts == nil) || (alTail(ccInts) == nil)) {
				return alCons(alSym("unproved"), nil)
			} else {
				noR := xanSCcAddLiaEqsLoop(ccInts, allTids, hypsLe, hypsTeq, terms, nlInfo, adj3, nil)
				if (alHead(noR) == nil) {
					return alCons(alSym("unproved"), nil)
				} else {
					adj4 := alTail(noR)
					adj5 := xanSCcSaturateBuckets(buckets, terms, adj4, 4)
					ccHit2 := alOr(
						xanSCcCheckTne(hypsTne, adj5),
						func() any {
							return xanSCcCheckDisjoint(allTids, terms, adj5)
						},
					)
					if (!(ccHit2 == nil)) {
						if alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, ccHit2, 0)) {
							return alCons(alSym("ok"), ccHit2)
						} else {
							return alCons(alSym("kernel-err"), "Internal kernel rejection on NO-CC certificate")
						}
					} else {
						ccEqs2 := xanSCcCollectIntEqs(allTids, terms, adj5, nil)
						liaCert2 := func() any { if (ccEqs2 == nil) { return nil }; return xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs2, nlInfo, 0) }()
						if (liaCert2 == nil) {
							return alCons(alSym("unproved"), nil)
						} else if alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, liaCert2, 0)) {
							return alCons(alSym("ok"), liaCert2)
						} else {
							return alCons(alSym("kernel-err"), "Internal kernel rejection on NO-LIA certificate")
						}
					}
				}
			}
		}
	}
}

// Run the refutation prover in a scratch arena, avoiding graph construction for a direct CG contradiction.
func xanProveRefutation(hypsLe any, hypsTeq any, hypsTne any, nextId any, terms any) any {
	// with-arena
	cert := xanSQuickCg(hypsLe)
	if (cert == nil) {
		return xanProveRefutationCore(hypsLe, hypsTeq, hypsTne, nextId, terms)
	} else if alTruthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, cert, 0)) {
		return alCons(alSym("ok"), cert)
	} else {
		return alCons(alSym("kernel-err"), "Internal kernel rejection on direct CG certificate")
	}
}

// Create the initial symbolic state with canonical boolean literal terms t (id 0), nil (id 1), and t != nil.
func xanStInit() any {
	t0 := alPut(alPut(map[any]any{}, 0, []any{alSym("app"), alCons(alSym("bool-lit"), true), nil, alSym("bool")}), 1, []any{alSym("app"), alCons(alSym("bool-lit"), nil), nil, alSym("bool")})
	c0 := alPut(alPut(map[any]any{}, "bool:t", 0), "bool:nil", 1)
	return []any{2, t0, c0, nil, nil, []any{alCons(0, 1)}, 0, 0, nil, nil}
}

// Return the reserved symbolic term ID (0) representing boolean true.
func xanStTrueId() any {
	return 0
}

// Return the reserved symbolic term ID (1) representing boolean false/nil.
func xanStFalseId() any {
	return 1
}

// Return the path's trap-event log: (vec kind term-ids) entries for runtime checks that definitely executed.
func xanStEvs(st any) any {
	return alVecGetOr(st, 8, nil)
}

// Return the equivalence check-mode flag (non-nil: event sites must be justified by the log, never extend it).
func xanStMode(st any) any {
	return alVecGetOr(st, 9, nil)
}

// Allocate a new uncached symbolic term ID with the given descriptor in the state.
func xanStAllocFresh(st any, desc any) any {
	id := alAt(st, 0)
	return alCons(id, []any{
		alWrap((id + 1)),
		alPut(alAt(st, 1), id, desc),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alAt(st, 5),
		alAt(st, 6),
		alAt(st, 7),
		xanStEvs(st),
		xanStMode(st),
	})
}

// Hash-cons a deterministic symbolic term by string key so identical expressions share one term ID.
func xanStAllocCached(st any, key any, desc any) any {
	tc := alAt(st, 2)
	if alHas(tc, key) {
		return alCons(alGet(tc, key), st)
	} else {
		id := alAt(st, 0)
		return alCons(id, []any{
			alWrap((id + 1)),
			alPut(alAt(st, 1), id, desc),
			alPut(tc, key, id),
			alAt(st, 3),
			alAt(st, 4),
			alAt(st, 5),
			alAt(st, 6),
			alAt(st, 7),
			xanStEvs(st),
			xanStMode(st),
		})
	}
}

// Conjoin a canonical linear inequality hypothesis (lin <= 0) onto a symbolic path state.
func xanStAddLe(st any, lin any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alCons(lin, alAt(st, 3)),
		alAt(st, 4),
		alAt(st, 5),
		alAt(st, 6),
		alAt(st, 7),
		xanStEvs(st),
		xanStMode(st),
	}
}

// Conjoin an exact integer equality (lin = 0) as both lin <= 0 and -lin <= 0.
func xanStAddEqInt(st any, lin any) any {
	return xanStAddLe(xanStAddLe(st, lin), xanLinNeg(lin))
}

// Record a term equality hypothesis (t1 = t2), also adding linear equalities when both terms are integers.
func xanStAddTeq(st any, t1 any, t2 any) any {
	if (t1 == t2) {
		return st
	} else {
		s1 := []any{
			alAt(st, 0),
			alAt(st, 1),
			alAt(st, 2),
			alAt(st, 3),
			alCons(alCons(t1, t2), alAt(st, 4)),
			alAt(st, 5),
			alAt(st, 6),
			alAt(st, 7),
			xanStEvs(st),
			xanStMode(st),
		}
		terms := alAt(s1, 1)
		if (alTruthy(xanTermIsIntP(t1, terms)) && alTruthy(xanTermIsIntP(t2, terms))) {
			return xanStAddEqInt(s1, xanLinSub(xanLinVar(t1), xanLinVar(t2)))
		} else {
			return s1
		}
	}
}

// Record a term disequality hypothesis (t1 != t2) onto a symbolic path state.
func xanStAddTne(st any, t1 any, t2 any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alCons(alCons(t1, t2), alAt(st, 5)),
		alAt(st, 6),
		alAt(st, 7),
		xanStEvs(st),
		xanStMode(st),
	}
}

// Increment the state's verified VC and kernel-checked certificate counters.
func xanStBumpVc(st any, nVc any, nCert any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alAt(st, 5),
		alWrap((alAt(st, 6) + nVc)),
		alWrap((alAt(st, 7) + nCert)),
		xanStEvs(st),
		xanStMode(st),
	}
}

// Return the state with a replaced trap-event log and check-mode flag (all path facts and counters kept).
func xanStWithEvs(st any, evs any, mode any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alAt(st, 5),
		alAt(st, 6),
		alAt(st, 7),
		evs,
		mode,
	}
}

// Intern a cached symbolic term constrained to equal a specific exact BigInt constant.
func xanStIntConst(st any, n any) any {
	key := alCat("int:", alStr(n))
	tc := alAt(st, 2)
	if alHas(tc, key) {
		return alCons(alGet(tc, key), st)
	} else {
		ar := xanStAllocCached(st, key, []any{alSym("var"), alCat("__c_", alStr(n)), alSym("int")})
		id := alHead(ar)
		s1 := alTail(ar)
		s2 := xanStAddEqInt(s1, xanLinAdd(xanLinVar(id), xanLinConst((0 - n))))
		return alCons(id, s2)
	}
}

// Intern a cached symbolic literal term (string, symbol, or empty list) with its semantic kind.
func xanStLit(st any, val any, kind any) any {
	key := alCat("lit:", alStr(kind), ":", alStr(val))
	return xanStAllocCached(st, key, []any{alSym("app"), alCons(alSym("lit"), val), nil, kind})
}

// Conjoin lower and upper integer range hypotheses (lo <= vid <= hi) onto a symbolic state.
func xanStAssumeRange(st any, vid any, lo any, hi any) any {
	s1 := xanStAddLe(st, xanLinAdd(xanLinVarC(vid, -1), xanLinConst(lo)))
	s2 := xanStAddLe(s1, xanLinAdd(xanLinVar(vid), xanLinConst((0 - hi))))
	return s2
}

// Intern the cached non-negative container length term vlen(vid) bounded by [0, xan-vlen-max].
func xanStVlen(st any, vid any) any {
	key := alCat("vlen:", alStr(vid))
	tc := alAt(st, 2)
	if alHas(tc, key) {
		return alCons(alGet(tc, key), st)
	} else {
		ar := xanStAllocCached(st, key, []any{alSym("app"), alSym("vlen"), []any{vid}, alSym("int")})
		lid := alHead(ar)
		s1 := xanStAssumeRange(alTail(ar), lid, 0, xanVlenMax())
		return alCons(lid, s1)
	}
}

// Intern the cached positive ADT structural size term sizeof(tid) >= 1 for termination proofs.
func xanStSizeof(st any, tid any) any {
	key := alCat("sizeof:", alStr(tid))
	tc := alAt(st, 2)
	if alHas(tc, key) {
		return alCons(alGet(tc, key), st)
	} else {
		ar := xanStAllocCached(st, key, []any{alSym("app"), alSym("sizeof"), []any{tid}, alSym("int")})
		sid := alHead(ar)
		s1 := xanStAddLe(alTail(ar), xanLinAdd(xanLinVarC(sid, -1), xanLinConst(1)))
		return alCons(sid, s1)
	}
}

// Format a list of argument term IDs into a comma-separated hash-cons key fragment.
func xanIdsKey(ids any, acc any) any {
	if (ids == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xanIdsKey(alTail(ids), alCons(alCat(",", alStr(alHead(ids))), acc))
	}
}

// Intern a cached uninterpreted/interpreted application term (app op arg-ids kind) in the state, keyed by kind.
func xanStApp(st any, opKey any, op any, argIds any, kind any) any {
	key := alCat(opKey, ":", formatSexp(kind), "(", xanIdsKey(argIds, nil), ")")
	return xanStAllocCached(st, key, []any{alSym("app"), op, argIds, kind})
}

// Check if a state is dead (contradictory under current path hypotheses)
// Returns (cons 'dead st-bumped) | (cons 'alive st) | (cons 'kernel-err msg)
func xanStCheckDead(st any) any {
	r := xanProveRefutation(alAt(st, 3), alAt(st, 4), alAt(st, 5), alAt(st, 0), alAt(st, 1))
	if alEq(alHead(r), alSym("ok")) {
		return alCons(alSym("dead"), xanStBumpVc(st, 0, 1))
	} else if alEq(alHead(r), alSym("kernel-err")) {
		return r
	} else {
		return alCons(alSym("alive"), st)
	}
}

// Prove a single linear inequality lin <= 0 on state st (by refuting -lin + 1 <= 0, i.e., lin >= 1)
func xanVcProveLe(st any, lin any, desc any) any {
	negGoal := xanLinAdd(xanLinNeg(lin), xanLinConst(1))
	r := xanProveRefutation(
		alCons(negGoal, alAt(st, 3)),
		alAt(st, 4),
		alAt(st, 5),
		alAt(st, 0),
		alAt(st, 1),
	)
	if alEq(alHead(r), alSym("ok")) {
		return alCons(true, xanStBumpVc(st, 1, 1))
	} else if alEq(alHead(r), alSym("kernel-err")) {
		return alCons(nil, alTail(r))
	} else {
		return xanErrCat("Verification failed: could not prove ", desc)
	}
}

// Prove integer non-zero (v != 0) by refuting v = 0
func xanVcProveNz(st any, vid any, desc any) any {
	hyps1 := alCons(xanLinVar(vid), alCons(xanLinVarC(vid, -1), alAt(st, 3)))
	r := xanProveRefutation(hyps1, alAt(st, 4), alAt(st, 5), alAt(st, 0), alAt(st, 1))
	if alEq(alHead(r), alSym("ok")) {
		return alCons(true, xanStBumpVc(st, 1, 1))
	} else if alEq(alHead(r), alSym("kernel-err")) {
		return alCons(nil, alTail(r))
	} else {
		return xanErrCat("Verification failed: could not prove ", desc)
	}
}

// Prove integer equality v1 = v2
func xanVcProveIntEq(st any, v1 any, v2 any, desc any) any {
	return xanLetOk(
		(r1(xanVcProveLe(st, xanLinSub(xanLinVar(v1), xanLinVar(v2)), desc)))(),
		xanVcProveLe(r1, xanLinSub(xanLinVar(v2), xanLinVar(v1)), desc),
	)
}

// Prove range lo <= vid <= hi
func xanVcProveRange(st any, vid any, lo any, hi any, desc any) any {
	return xanLetOk(
		(r1(
			xanVcProveLe(
				st,
				xanLinAdd(xanLinVarC(vid, -1), xanLinConst(lo)),
				alCat(desc, " >= ", alStr(lo)),
			),
		))(),
		xanVcProveLe(
			r1,
			xanLinAdd(xanLinVar(vid), xanLinConst((0 - hi))),
			alCat(desc, " <= ", alStr(hi)),
		),
	)
}

// Prove all states in a list are dead (used for proving any boolean condition!)
func xanVcRefuteAllStates(sts any, desc any, vcAcc any, certAcc any) any {
	if (sts == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		st := alHead(sts)
		r := xanProveRefutation(alAt(st, 3), alAt(st, 4), alAt(st, 5), alAt(st, 0), alAt(st, 1))
		if alEq(alHead(r), alSym("ok")) {
			return xanVcRefuteAllStates(alTail(sts), desc, alWrap((vcAcc + 1)), alWrap((certAcc + 1)))
		} else if alEq(alHead(r), alSym("kernel-err")) {
			return alCons(nil, alTail(r))
		} else {
			return xanErrCat("Verification failed: could not prove ", desc)
		}
	}
}

// Filter out provably dead states from a list (with branch limit!)
func xanVcPruneStates(sts any, acc any) any {
	if (sts == nil) {
		return alCons(true, reverse(acc))
	} else {
		dr := xanStCheckDead(alHead(sts))
		if alEq(alHead(dr), alSym("kernel-err")) {
			return alCons(nil, alTail(dr))
		} else if alEq(alHead(dr), alSym("dead")) {
			return xanVcPruneStates(alTail(sts), acc)
		} else {
			return xanVcPruneStates(alTail(sts), alCons(alTail(dr), acc))
		}
	}
}

// Filter out provably dead (value, kind, state) evaluation branches using the kernel-gated refuter.
func xanVcPruneBranches(brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		br := alHead(brs)
		dr := xanStCheckDead(alAt(br, 2))
		if alEq(alHead(dr), alSym("kernel-err")) {
			return alCons(nil, alTail(dr))
		} else if alEq(alHead(dr), alSym("dead")) {
			return xanVcPruneBranches(alTail(brs), acc)
		} else {
			return xanVcPruneBranches(alTail(brs), alCons([]any{alAt(br, 0), alAt(br, 1), alTail(dr)}, acc))
		}
	}
}

// Does kind k occur in the kind list ks (exact `equal`, kinds may carry pattern or type text)?
func xanEvKindInP(k any, ks any) any {
	if (ks == nil) {
		return nil
	} else if alEqual(k, alHead(ks)) {
		return true
	} else {
		return xanEvKindInP(k, alTail(ks))
	}
}

// Are terms a and b provably equal on this path (identical ids, or a kernel-certified refutation of a != b)?
func xanEvTermEqP(st any, a any, b any) any {
	if (a == b) {
		return true
	} else if (!(alEqual(xanTermKind(a, alAt(st, 1)), xanTermKind(b, alAt(st, 1))))) {
		return nil
	} else {
		return alEq(alHead(xanStCheckDead(xanStAddTne(st, a, b))), alSym("dead"))
	}
}

// Are two term-id lists of equal length pairwise provably equal on this path?
func xanEvTermsEqP(st any, as any, bs any) any {
	if ((as == nil) && (bs == nil)) {
		return true
	} else if ((as == nil) || (bs == nil)) {
		return nil
	} else if alTruthy(xanEvTermEqP(st, alHead(as), alHead(bs))) {
		return xanEvTermsEqP(st, alTail(as), alTail(bs))
	} else {
		return nil
	}
}

// Does the event log hold an event whose kind is in ks and whose terms are provably equal to tids?
func xanEvLoggedP(st any, ks any, tids any, evs any) any {
	if (evs == nil) {
		return nil
	} else if (alTruthy(xanEvKindInP(alAt(alHead(evs), 0), ks)) &&
		alTruthy(xanEvTermsEqP(st, alAt(alHead(evs), 1), tids))) {
		return true
	} else {
		return xanEvLoggedP(st, ks, tids, alTail(evs))
	}
}

// Append a path fact (never a runtime check) to the trap-event log in every mode, e.g. a `deriv` (r a b) entry.
func xanStAddEvFact(st any, kind any, tids any) any {
	return xanStWithEvs(st, alCons([]any{kind, tids}, xanStEvs(st)), xanStMode(st))
}

// Record an `int-ok` fact for every validated i64 constructor argument: a payload or generic field read back from the
// freshly built value is bound unvalidated, yet is that same integer term. The fact only ever justifies such an exact
// read-back (xan-ev-int-ok-rb-p), never a term that is merely provably equal to the argument.
func xanStAddIntFacts(st any, aids any, aks any) any {
	if ((aids == nil) || (aks == nil)) {
		return st
	} else if alEq(alHead(aks), alSym("int")) {
		return xanStAddIntFacts(
			xanStAddEvFact(st, alSym("int-ok"), []any{alHead(aids)}),
			alTail(aids),
			alTail(aks),
		)
	} else {
		return xanStAddIntFacts(st, alTail(aids), alTail(aks))
	}
}

// Is term id x in the id list xs?
func xanEvIdInP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (x == alHead(xs)) {
		return true
	} else {
		return xanEvIdInP(x, alTail(xs))
	}
}

// Seed the integer-known id set with the terms of logged int/fix61/raw64 checks (runtime checks that executed).
func xanEvIntSeed(evs any, acc any) any {
	if (evs == nil) {
		return acc
	} else if alTruthy(xanEvKindInP(alAt(alHead(evs), 0), []any{alSym("int"), alSym("fix"), alSym("raw")})) {
		return xanEvIntSeed(alTail(evs), alCons(alHead(alAt(alHead(evs), 1)), acc))
	} else {
		return xanEvIntSeed(alTail(evs), acc)
	}
}

// Collect the argument term ids of the `int-ok` facts on this path (validated i64 constructor arguments).
func xanEvIntOkIds(evs any, acc any) any {
	if (evs == nil) {
		return acc
	} else if alEq(alAt(alHead(evs), 0), alSym("int-ok")) {
		return xanEvIntOkIds(alTail(evs), alCons(alHead(alAt(alHead(evs), 1)), acc))
	} else {
		return xanEvIntOkIds(alTail(evs), acc)
	}
}

// Is term tid an exact read-back of a validated i64 constructor argument (an `int-ok` id in oks)? Either that argument's
// own term (a match binder on a constructor term binds the payload term itself) or a struct accessor applied directly to
// an `smake` term whose accessed argument is one. Structural only: a term that is merely provably equal to such an
// argument (through a requires equality that never ran, say) is not a read-back, so an unrelated constructor call on a
// validated x can never stand in for an integer check on an unvalidated element (rev-1 R34 HIGH-2).
func xanEvIntOkRbP(st any, tid any, oks any) any {
	return alOr(
		xanEvIdInP(tid, oks),
		func() any {
			return func() any {
				d := alGet(alAt(st, 1), tid)
				return alAnd(
					(!(d == nil)),
					func() any {
						return alAnd(
							alEq(alAt(d, 0), alSym("app")),
							func() any {
								return alAnd(
									pairp(alAt(d, 1)),
									func() any {
										return alAnd(
											alEq(alHead(alAt(d, 1)), alSym("sget")),
											func() any {
												return alAnd(
													pairp(alAt(d, 2)),
													func() any {
														return func() any {
															sd := alGet(alAt(st, 1), alHead(alAt(d, 2)))
															return alAnd(
																(!(sd == nil)),
																func() any {
																	return alAnd(
																		alEq(alAt(sd, 0), alSym("app")),
																		func() any {
																			return alAnd(
																				pairp(alAt(sd, 1)),
																				func() any {
																					return alAnd(
																						alEq(alHead(alAt(sd, 1)), alSym("smake")),
																						func() any {
																							return alAnd(
																								alEq(alTail(alAt(sd, 1)), alHead(alTail(alAt(d, 1)))),
																								func() any {
																									return func() any {
																										aid := nth(alTail(alTail(alAt(d, 1))), alAt(sd, 2))
																										return alAnd((!(aid == nil)), func() any { return xanEvIdInP(aid, oks) })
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
			}()
		},
	)
}

// Add every derivation operand that is an exact int-ok read-back to an integer-known id set.
func xanEvIntRbSeed(st any, evs any, oks any, acc any) any {
	if (evs == nil) {
		return acc
	} else if alEq(alAt(alHead(evs), 0), alSym("deriv")) {
		ids := alAt(alHead(evs), 1)
		a1 := func() any { if ((!(alTruthy(xanEvIdInP(nth(1, ids), acc)))) && alTruthy(xanEvIntOkRbP(st, nth(1, ids), oks))) { return alCons(nth(1, ids), acc) }; return acc }()
		a2 := func() any { if ((!(alTruthy(xanEvIdInP(nth(2, ids), a1)))) && alTruthy(xanEvIntOkRbP(st, nth(2, ids), oks))) { return alCons(nth(2, ids), a1) }; return a1 }()
		return xanEvIntRbSeed(st, alTail(evs), oks, a2)
	} else {
		return xanEvIntRbSeed(st, alTail(evs), oks, acc)
	}
}

// One closure step over `deriv` (r a b) facts: r known gives a and b; a and b known give r.
func xanEvIntStep(k any, evs any) any {
	if (evs == nil) {
		return k
	} else {
		e := alHead(evs)
		if (!(alEq(alAt(e, 0), alSym("deriv")))) {
			return xanEvIntStep(k, alTail(evs))
		} else {
			ids := alAt(e, 1)
			r := nth(0, ids)
			a := nth(1, ids)
			b := nth(2, ids)
			k1 := func() any {
				if alTruthy(xanEvIdInP(r, k)) {
					ka := func() any { if alTruthy(xanEvIdInP(a, k)) { return k }; return alCons(a, k) }()
					if alTruthy(xanEvIdInP(b, ka)) {
						return ka
					} else {
						return alCons(b, ka)
					}
				} else if (alTruthy(xanEvIdInP(a, k)) && alTruthy(xanEvIdInP(b, k))) {
					return alCons(r, k)
				} else {
					return k
				}
			}()
			return xanEvIntStep(k1, alTail(evs))
		}
	}
}

// Saturate the integer-known id set (each step only grows it; the ids are finite).
func xanEvIntClose(k any, evs any) any {
	k2 := xanEvIntStep(k, evs)
	if (xanProperListLen(k2) == xanProperListLen(k)) {
		return k
	} else {
		return xanEvIntClose(k2, evs)
	}
}

// Does some id of k provably equal term tid on this path?
func xanEvAnyEqP(st any, tid any, k any) any {
	if (k == nil) {
		return nil
	} else if alTruthy(xanEvTermEqP(st, tid, alHead(k))) {
		return true
	} else {
		return xanEvAnyEqP(st, tid, alTail(k))
	}
}

// Is "term tid is an exact integer" established on this path? Either by a logged int, fix61 or raw64 check (on tid or a
// provably equal term), closed under derivations, or by an exact read-back of a validated constructor argument (the
// read-back term itself, or a derivation closed over such read-backs and checks). int-ok facts never close through
// provable equality: an argument x that some constructor received is not an integer check on any term equal to x.
func xanEvIntKnownP(st any, tid any) any {
	evs := xanStEvs(st)
	kc := xanEvIntClose(xanEvIntSeed(evs, nil), evs)
	if alTruthy(xanEvIdInP(tid, kc)) {
		return true
	} else {
		oks := xanEvIntOkIds(evs, nil)
		if ((!(oks == nil)) && alTruthy(xanEvIntOkRbP(st, tid, oks))) {
			return true
		} else if ((!(oks == nil)) &&
			alTruthy(xanEvIdInP(tid, xanEvIntClose(xanEvIntRbSeed(st, evs, oks, kc), evs)))) {
			return true
		} else {
			return xanEvAnyEqP(st, tid, kc)
		}
	}
}

// Is term tid integer-known from exact read-backs alone (an int-ok read-back, or a derivation closed over such
// read-backs only), with no logged check and no provable equality involved?
func xanEvIntRbKnownP(st any, tid any, oks any) any {
	return alOr(
		xanEvIntOkRbP(st, tid, oks),
		func() any {
			return xanEvIdInP(tid, xanEvIntClose(xanEvIntRbSeed(st, xanStEvs(st), oks, nil), xanStEvs(st)))
		},
	)
}

// Can this runtime check never trap? An integer check on an exact read-back of a validated constructor argument (or on a
// derivation over such read-backs), a two-operand numeric check on two of them, or a fix61/raw64 check on one whose range
// is provable. Such a vacuous check is no trap event, so normal mode never logs it: re-reading x out of a constructor of x
// tests nothing, and must never stand in for a real check on another term that a requires equality equates with x
// (rev-1 R34 HIGH-2). In check mode the same check is still justified through xan-ev-int-known-p.
func xanEvVacuousP(st any, kind any, tids any) any {
	oks := xanEvIntOkIds(xanStEvs(st), nil)
	if (oks == nil) {
		return nil
	} else if alEq(kind, alSym("int")) {
		return xanEvIntRbKnownP(st, alHead(tids), oks)
	} else if (alEq(kind, alSym("num2")) || alEq(kind, alSym("num2d")) || alEq(kind, alSym("num2i"))) {
		return alAnd(
			xanEvIntRbKnownP(st, alHead(tids), oks),
			func() any {
				return xanEvIntRbKnownP(st, alHead(alTail(tids)), oks)
			},
		)
	} else if (alEq(kind, alSym("fix")) || alEq(kind, alSym("raw"))) {
		return alAnd(
			xanEvIntRbKnownP(st, alHead(tids), oks),
			func() any {
				return alHead(func() any { if alEq(kind, alSym("fix")) { return xanVcProveRange(st, alHead(tids), xanFxMin(), xanFxMax(), "vacuous fix61 check") }; return xanVcProveRange(st, alHead(tids), xanI64RawMin(), xanI64RawMax(), "vacuous raw64 check") }())
			},
		)
	} else {
		return nil
	}
}

// Error for a runtime check that the other body never performed (so one body may trap where the other returns); the
// equivalence driver prefixes the function name.
func xanEvFail(kind any) any {
	return alCons(nil, alCat("runtime check (", formatSexp(kind), ") performed by one body is missing from the other, so one may trap where the other returns"))
}

// Justify one check-mode event: an identical-kind logged event on provably equal terms, an integer check implied
// by a logged integer/range check (two known-integer operands never trap: a divisor was proved nonzero on this path),
// or a fix61/raw64 range provable from the path once integrality is known.
func xanEvJustify(st any, kind any, tids any) any {
	if alTruthy(xanEvLoggedP(
		st,
		func() any { if alEq(kind, alSym("raw")) { return []any{alSym("raw"), alSym("fix")} }; return []any{kind} }(),
		tids,
		xanStEvs(st),
	)) {
		return alCons(true, st)
	} else if (alEq(kind, alSym("int")) && alTruthy(xanEvIntKnownP(st, alHead(tids)))) {
		return alCons(true, st)
	} else if ((alEq(kind, alSym("num2")) || alEq(kind, alSym("num2d")) || alEq(kind, alSym("num2i"))) &&
		alTruthy(xanEvIntKnownP(st, alHead(tids))) &&
		alTruthy(xanEvIntKnownP(st, alHead(alTail(tids))))) {
		return alCons(true, st)
	} else if ((alEq(kind, alSym("fix")) || alEq(kind, alSym("raw"))) &&
		alTruthy(xanEvIntKnownP(st, alHead(tids)))) {
		r := func() any { if alEq(kind, alSym("fix")) { return xanVcProveRange(st, alHead(tids), xanFxMin(), xanFxMax(), "equivalence fix61 check") }; return xanVcProveRange(st, alHead(tids), xanI64RawMin(), xanI64RawMax(), "equivalence raw64 check") }()
		if alTruthy(alHead(r)) {
			return r
		} else {
			return xanEvFail(kind)
		}
	} else {
		return xanEvFail(kind)
	}
}

// Record (normal mode), justify (check mode) or ignore (mode 'off) one runtime-check event on a path state; a check that
// can never trap (xan-ev-vacuous-p) is not recorded.
func xanStEvent(st any, kind any, tids any) any {
	m := xanStMode(st)
	if (m == nil) {
		if alTruthy(xanEvVacuousP(st, kind, tids)) {
			return alCons(true, st)
		} else {
			return alCons(true, xanStWithEvs(st, alCons([]any{kind, tids}, xanStEvs(st)), nil))
		}
	} else if alEq(m, alSym("off")) {
		return alCons(true, st)
	} else {
		return xanEvJustify(st, kind, tids)
	}
}

// Silence event logging/checking on a state (contract evaluation is never executed by compiled code).
func xanStEvOff(st any) any {
	return xanStWithEvs(st, xanStEvs(st), alSym("off"))
}

// True only in equivalence check mode, where trap-based assumptions are skipped until their event is justified.
func xanStCheckingP(st any) any {
	return alEq(xanStMode(st), true)
}

// Restore the trap-event log and mode of `from` onto `st` after a silenced contract evaluation.
func xanStEvRestore(st any, from any) any {
	return xanStWithEvs(st, xanStEvs(from), xanStMode(from))
}

// Restore the trap-event log and mode of `from` onto every state in a list.
func xanStEvRestoreList(sts any, from any, acc any) any {
	if (sts == nil) {
		return reverse(acc)
	} else {
		return xanStEvRestoreList(alTail(sts), from, alCons(xanStEvRestore(alHead(sts), from), acc))
	}
}

// Reset each (env . state) pair to an empty trap-event log in normal mode (the entry state after a silenced requires).
func xanStEvResetEsts(ests any, acc any) any {
	if (ests == nil) {
		return reverse(acc)
	} else {
		return xanStEvResetEsts(
			alTail(ests),
			alCons(alCons(alHead(alHead(ests)), xanStWithEvs(alTail(alHead(ests)), nil, nil)), acc),
		)
	}
}

// Global VC Environment accessors
// genv = (vec smap dmap vmap fnmap tsigs cg cur-fn cur-p-ids cur-decs cur-adt-ps inline-depth sopmap tctx)
// Return the struct declarations map from the global VC environment.
func xanGeSmap(g any) any {
	return alAt(g, 0)
}

// Return the ADT data declarations map from the global VC environment.
func xanGeDmap(g any) any {
	return alAt(g, 1)
}

// Return the ADT variant-to-declaration map from the global VC environment.
func xanGeVmap(g any) any {
	return alAt(g, 2)
}

// Return the parsed defun declarations map from the global VC environment.
func xanGeFnmap(g any) any {
	return alAt(g, 3)
}

// Return the verified typed function signatures map from the global VC environment.
func xanGeTsigs(g any) any {
	return alAt(g, 4)
}

// Return the pure function call graph from the global VC environment.
func xanGeCg(g any) any {
	return alAt(g, 5)
}

// Return the currently verified function name (or nil in contract/equiv contexts to disable self-IH).
func xanGeCurFn(g any) any {
	return alAt(g, 6)
}

// Return the symbolic parameter term IDs of the currently verified function.
func xanGeCurPids(g any) any {
	return alAt(g, 7)
}

// Return the evaluated entry decreases-measure term IDs for the currently verified recursive function.
func xanGeCurDecs(g any) any {
	return alAt(g, 8)
}

// Return the (param-index . term-id) list of ADT parameters used for structural termination.
func xanGeCurAdts(g any) any {
	return alAt(g, 9)
}

// Return the current non-recursive callee inlining depth (capped at 4).
func xanGeIdepth(g any) any {
	return alAt(g, 10)
}

// Return the struct operator lookup table (make-S, S-f, S-with-f) from the global VC environment.
func xanGeSopmap(g any) any {
	return alAt(g, 11)
}

// Return the type resolution context (vec tmap norm-amap tp-bind tp-set ep-set) from the global VC environment.
func xanGeTctx(g any) any {
	return alAt(g, 12)
}

// Return type parameter kinds for annotations in the current function's expressions.
func xanGeTparams(g any) any {
	tc := alVecGetOr(g, 12, nil)
	if (tc == nil) {
		return nil
	} else {
		return alAt(tc, 2)
	}
}

// Change lexical type scope when entering a callee while preserving the verification context.
func xanGeWithScope(g any, depth any, tpBind any) any {
	otctx := alVecGetOr(g, 12, nil)
	ntctx := func() any { if (otctx == nil) { return nil }; return []any{alAt(otctx, 0), alAt(otctx, 1), tpBind, alAt(otctx, 3), alAt(otctx, 4)} }()
	return []any{
		alAt(g, 0),
		alAt(g, 1),
		alAt(g, 2),
		alAt(g, 3),
		alAt(g, 4),
		alAt(g, 5),
		alAt(g, 6),
		alAt(g, 7),
		alAt(g, 8),
		alAt(g, 9),
		depth,
		alAt(g, 11),
		ntctx,
	}
}

// Clone the global VC environment for inlining a callee with updated depth and callee type context.
func xanGeWithInline(g any, d any, newTctx any) any {
	return []any{
		alAt(g, 0),
		alAt(g, 1),
		alAt(g, 2),
		alAt(g, 3),
		alAt(g, 4),
		alAt(g, 5),
		alAt(g, 6),
		alAt(g, 7),
		alAt(g, 8),
		alAt(g, 9),
		d,
		alAt(g, 11),
		newTctx,
	}
}

// Clone the global VC environment for verifying a lambda body with self-recursion IH disabled.
func xanGeForLambda(g any) any {
	return []any{
		alAt(g, 0),
		alAt(g, 1),
		alAt(g, 2),
		alAt(g, 3),
		alAt(g, 4),
		alAt(g, 5),
		nil,
		alAt(g, 7),
		nil,
		alAt(g, 9),
		alAt(g, 10),
		alAt(g, 11),
		alAt(g, 12),
	}
}

// Constrain vlen(vid) = N for a fixed-arity (tuple T1 ... TN) symbolic term.
func xanStAssumeTupleLen(st any, vid any, tk any) any {
	n := xanProperListLen(alTail(tk))
	lr := xanStVlen(st, vid)
	return xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - n))))
}

// Resolve a raw type expression inside a function body (bind/mv-let/lambda) into (expanded-type . kind).
func xanVcResolveLocalKind(rawTy any, genv any, allowVal any, ctx any) any {
	tctx := xanGeTctx(genv)
	tmap := alAt(tctx, 0)
	normAmap := alAt(tctx, 1)
	tpBind := alAt(tctx, 2)
	tpSet := alAt(tctx, 3)
	epSet := alAt(tctx, 4)
	return xanLetOk(
		(exp(func() any { if alTruthy(allowVal) { return xanResolveRetTypeExpr(rawTy, tmap, normAmap, tpSet, epSet, ctx) }; return xanResolveTypeExpr(rawTy, tmap, normAmap, tpSet, epSet, ctx) }()))(),
		func() any {
			if alTruthy(xanTypeMentionsFutureP(exp, xanGeSmap(genv), xanGeDmap(genv), map[any]any{})) {
				return alCons(nil, alCat("Verification error in ", ctx, ": future / (future T) is impure concurrency and fails closed"))
			} else {
				k := xanTypeKind(exp, xanGeSmap(genv), xanGeDmap(genv), tpBind)
				if (k == nil) {
					return alCons(nil, alCat("Unmodeled type in ", ctx, ": ", alStr(exp)))
				} else {
					return alCons(true, alCons(exp, k))
				}
			}
		}(),
	)
}

// Build type-param binding map from formal tparams and actual type-arg kinds
func xanBindTparams(tps any, ks any, m any) any {
	if ((tps == nil) || (ks == nil)) {
		return m
	} else {
		return xanBindTparams(alTail(tps), alTail(ks), alPut(m, alHead(tps), alHead(ks)))
	}
}

// Unify formal type expression against actual kind to infer polymorphic type parameters (an unvalidated actual
// binds through its validated shape; trust is tracked on values, never inside type arguments).
func xanUnifyOne(fty any, ak0 any, tpSet any, bind any) any {
	ak := xanStripUtd(ak0)
	if (symbolp(fty) && alHas(tpSet, fty)) {
		if alHas(bind, fty) {
			prev := alGet(bind, fty)
			if alTruthy(xanKindCompatP(ak, prev)) {
				return alCons(true, bind)
			} else if (alEq(prev, alSym("empty-list")) && alTruthy(xanListKindP(ak))) {
				return alCons(true, alPut(bind, fty, ak))
			} else if (alEq(prev, alSym("null")) &&
				(alTruthy(xanListKindP(ak)) || alTruthy(xanOptKindP(ak)) || alEq(ak, alSym("bool")))) {
				return alCons(true, alPut(bind, fty, ak))
			} else {
				return alCons(nil, nil)
			}
		} else {
			return alCons(true, alPut(bind, fty, ak))
		}
	} else if (pairp(fty) && alTruthy(xanProperListP(fty)) && symbolp(alHead(fty))) {
		hs := stringDowncase(alStr(alHead(fty)))
		n := xanProperListLen(fty)
		if (alEqual(hs, "?") && (n == 2)) {
			if alTruthy(xanOptKindP(ak)) {
				return xanUnifyOne(alHead(alTail(fty)), alTail(ak), tpSet, bind)
			} else if alEq(ak, alSym("null")) {
				return alCons(true, bind)
			} else {
				return xanUnifyOne(alHead(alTail(fty)), ak, tpSet, bind)
			}
		} else if (alEqual(hs, "tuple") && (n >= 2) && alTruthy(xanTupleKindP(ak))) {
			return xanUnifyList(alTail(fty), alTail(ak), tpSet, bind)
		} else if (alEqual(hs, "values") && (n >= 2) && alTruthy(xanValuesKindP(ak))) {
			return xanUnifyList(alTail(fty), alTail(ak), tpSet, bind)
		} else if (alEqual(hs, "list") && (n == 2) && pairp(ak) && alEq(alHead(ak), alSym("list"))) {
			return xanUnifyOne(alHead(alTail(fty)), alTail(ak), tpSet, bind)
		} else if (alEqual(hs, "pid") && (n == 2) && pairp(ak) && alEq(alHead(ak), alSym("pid"))) {
			return xanUnifyOne(alHead(alTail(fty)), alTail(ak), tpSet, bind)
		} else if (alEqual(hs, "or") &&
			(n >= 3) &&
			alTruthy(xanUnionKindP(ak)) &&
			(xanProperListLen(alTail(fty)) == xanProperListLen(alTail(ak)))) {
			return xanUnifyList(alTail(fty), alTail(ak), tpSet, bind)
		} else if ((alEqual(hs, "vec") || alEqual(hs, "!vec")) &&
			(n == 2) &&
			pairp(ak) &&
			alEq(alHead(ak), alSym("vec"))) {
			return xanUnifyOne(alHead(alTail(fty)), alTail(ak), tpSet, bind)
		} else if (alEqual(hs, "pvec") && (n == 2) && pairp(ak) && alEq(alHead(ak), alSym("pvec"))) {
			return xanUnifyOne(alHead(alTail(fty)), alTail(ak), tpSet, bind)
		} else if ((alEqual(hs, "map") || alEqual(hs, "!map")) &&
			(n == 3) &&
			pairp(ak) &&
			alEq(alHead(ak), alSym("map")) &&
			pairp(alTail(ak))) {
			return xanLetOk(
				(b1(xanUnifyOne(nth(1, fty), alHead(alTail(ak)), tpSet, bind)))(),
				xanUnifyOne(nth(2, fty), alTail(alTail(ak)), tpSet, b1),
			)
		} else if (alEqual(hs, "pair") &&
			(n == 3) &&
			pairp(ak) &&
			alEq(alHead(ak), alSym("pair")) &&
			pairp(alTail(ak))) {
			return xanLetOk(
				(b1(xanUnifyOne(nth(1, fty), alHead(alTail(ak)), tpSet, bind)))(),
				xanUnifyOne(nth(2, fty), alTail(alTail(ak)), tpSet, b1),
			)
		} else if (alEqual(hs, "fn") &&
			((n == 3) || (n == 4)) &&
			alTruthy(xanProperListP(nth(1, fty))) &&
			pairp(ak) &&
			(alEq(alHead(ak), alSym("fn")) || alEq(alHead(ak), alSym("fn-eff")))) {
			akBody := func() any { if alEq(alHead(ak), alSym("fn-eff")) { return alTail(alTail(ak)) }; return alTail(ak) }()
			if pairp(akBody) {
				return xanLetOk(
					(b1(xanUnifyList(nth(1, fty), alHead(akBody), tpSet, bind)))(),
					xanUnifyOne(nth(2, fty), alTail(akBody), tpSet, b1),
				)
			} else {
				return alCons(true, bind)
			}
		} else if (pairp(ak) &&
			(alEq(alHead(ak), alSym("struct")) || alEq(alHead(ak), alSym("data"))) &&
			alEq(alHead(fty), alHead(alTail(ak)))) {
			return xanUnifyList(alTail(fty), alTail(alTail(ak)), tpSet, bind)
		} else {
			return alCons(true, bind)
		}
	} else {
		return alCons(true, bind)
	}
}

// Pointwise-unify formal field types against actual argument kinds to infer generic type parameters.
func xanUnifyList(ftys any, aks any, tpSet any, bind any) any {
	if ((ftys == nil) && (aks == nil)) {
		return alCons(true, bind)
	} else if ((ftys == nil) || (aks == nil)) {
		return alCons(nil, nil)
	} else {
		return xanLetOk(
			(r(xanUnifyOne(alHead(ftys), alHead(aks), tpSet, bind)))(),
			xanUnifyList(alTail(ftys), alTail(aks), tpSet, r),
		)
	}
}

// Extract the list of raw field type expressions from (field-name . field-type) specs.
func xanExtractFieldTypes(fspecs any, acc any) any {
	if (fspecs == nil) {
		return reverse(acc)
	} else {
		return xanExtractFieldTypes(alTail(fspecs), alCons(alTail(alHead(fspecs)), acc))
	}
}

// Resolve every formal type parameter against a unification map, failing if any remains unconstrained.
func xanResolveTpArgs(tps any, bind any, acc any) any {
	if (tps == nil) {
		return alCons(true, reverse(acc))
	} else if alHas(bind, alHead(tps)) {
		return xanResolveTpArgs(alTail(tps), bind, alCons(alGet(bind, alHead(tps)), acc))
	} else {
		return alCons(nil, nil)
	}
}

// Lookup struct op kind: returns nil or (vec 'make sname) | (vec 'get sname fidx fty) | (vec 'with sname fidx fty)
func xanLookupStructOp(sym any, smap any, snames any) any {
	if (snames == nil) {
		return nil
	} else {
		sn := alHead(snames)
		sstr := stringDowncase(alStr(sn))
		srec := alGet(smap, sn)
		fields := alAt(srec, 1)
		if alEq(sym, sym(alCat("make-", sstr))) {
			return []any{alSym("make"), sn, srec}
		} else {
			fr := xanLookupStructFieldOp(sym, sstr, sn, srec, fields, 0)
			if (!(fr == nil)) {
				return fr
			} else {
				return xanLookupStructOp(sym, smap, alTail(snames))
			}
		}
	}
}

// Match a symbol against a struct's generated field accessor (S-f) or updater (S-with-f) names.
func xanLookupStructFieldOp(sym any, sstr any, sn any, srec any, fields any, idx any) any {
	if (fields == nil) {
		return nil
	} else {
		f := alHead(fields)
		fstr := stringDowncase(alStr(alHead(f)))
		if alEq(sym, sym(alCat(sstr, "-", fstr))) {
			return []any{alSym("get"), sn, srec, idx, alTail(f)}
		} else if alEq(sym, sym(alCat(sstr, "-with-", fstr))) {
			return []any{alSym("with"), sn, srec, idx, alTail(f)}
		} else {
			return xanLookupStructFieldOp(sym, sstr, sn, srec, alTail(fields), alWrap((idx + 1)))
		}
	}
}

// Evaluate a list of argument expressions sequentially across branches
// Returns (cons t (list (vec arg-ids arg-kinds st))) | (cons nil err)
// Evaluate argument expressions with optional per-argument expected kinds (bidirectional inference)
func xanVcEvalArgsTyped(args any, expKs any, env any, st any, genv any) any {
	return xanVcEvalArgsTypedLoop(args, expKs, env, []any{[]any{nil, nil, st}}, genv)
}

// Sequentially symbolically evaluate argument expressions across live branches with a 128-branch explosion cap.
func xanVcEvalArgsTypedLoop(args []any, expKs []any, env any, accBrs any, genv any) any {
	if (args == nil) {
		return alCons(true, xanVcRevArgBrs(accBrs, nil))
	} else {
		ek := alListHeadOr(expKs, nil)
		nextEks := func() any { if pairp(expKs) { return alTail(expKs) }; return nil }()
		return xanLetOk(
			(r(xanVcEvalArgsStepK(alHead(args), ek, env, accBrs, genv, nil)))(),
			func() any { if (xanProperListLen(r) > 128) { return alCons(nil, "Verification failed: branch explosion limit (128) exceeded") }; return xanVcEvalArgsTypedLoop(alTail(args), nextEks, env, r, genv) }(),
		)
	}
}

// Evaluate one argument expression with its expected kind across all currently accumulated branches.
func xanVcEvalArgsStepK(arg any, ek any, env any, brs any, genv any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		return xanLetOk(
			(er(xanVcEval(arg, env, alAt(b, 2), genv, ek)))(nacc(xanVcAppendArgResults(er, alAt(b, 0), alAt(b, 1), acc))),
			xanVcEvalArgsStepK(arg, ek, env, alTail(brs), genv, nacc),
		)
	}
}

// Derive bidirectional expected field kinds for an ADT constructor call from an outer expected data kind.
func xanVcExpectedAdtArgKs(cname any, genv any, expK any) any {
	vrec := alGet(xanGeVmap(genv), cname)
	dname := alAt(vrec, 0)
	fspecs := alAt(vrec, 2)
	if (pairp(expK) && alEq(alHead(expK), alSym("data")) && alEq(alHead(alTail(expK)), dname)) {
		drec := alGet(xanGeDmap(genv), dname)
		tpBind := xanBindTparams(alAt(drec, 0), alTail(alTail(expK)), map[any]any{})
		fkr := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
		if alTruthy(alHead(fkr)) {
			return alTail(fkr)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Derive bidirectional expected field kinds for a make-S call from an outer expected struct kind.
func xanVcExpectedStructArgKs(sinfo any, genv any, expK any) any {
	if alEq(alAt(sinfo, 0), alSym("make")) {
		sn := alAt(sinfo, 1)
		srec := alAt(sinfo, 2)
		fspecs := alAt(srec, 1)
		if (pairp(expK) && alEq(alHead(expK), alSym("struct")) && alEq(alHead(alTail(expK)), sn)) {
			tpBind := xanBindTparams(alAt(srec, 0), alTail(alTail(expK)), map[any]any{})
			fkr := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
			if alTruthy(alHead(fkr)) {
				return alTail(fkr)
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Symbolically evaluate a call's argument list without bidirectional expected kinds.
func xanVcEvalArgs(args any, env any, st any, genv any) any {
	return xanVcEvalArgsTyped(args, nil, env, st, genv)
}

// Untyped-expectation sequential argument evaluator enforcing the 128-branch cap.
func xanVcEvalArgsLoop(args any, env any, accBrs any, genv any) any {
	if (args == nil) {
		return alCons(true, xanVcRevArgBrs(accBrs, nil))
	} else {
		return xanLetOk(
			(r(xanVcEvalArgsStep(alHead(args), env, accBrs, genv, nil)))(),
			func() any { if (xanProperListLen(r) > 128) { return alCons(nil, "Verification failed: branch explosion limit (128) exceeded") }; return xanVcEvalArgsLoop(alTail(args), env, r, genv) }(),
		)
	}
}

// Reverse accumulated per-branch argument ID and kind lists back into left-to-right argument order.
func xanVcRevArgBrs(brs any, acc any) any {
	if (brs == nil) {
		return reverse(acc)
	} else {
		b := alHead(brs)
		return xanVcRevArgBrs(
			alTail(brs),
			alCons([]any{reverse(alAt(b, 0)), reverse(alAt(b, 1)), alAt(b, 2)}, acc),
		)
	}
}

// Evaluate one argument expression without an expected kind across all current branches.
func xanVcEvalArgsStep(arg any, env any, brs any, genv any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		return xanLetOk(
			(er(xanVcEval(arg, env, alAt(b, 2), genv, nil)))(nacc(xanVcAppendArgResults(er, alAt(b, 0), alAt(b, 1), acc))),
			xanVcEvalArgsStep(arg, env, alTail(brs), genv, nacc),
		)
	}
}

// Extend accumulated argument ID/kind prefixes with each branch, rejecting multi-value (values ...) args.
func xanVcAppendArgResults(resBrs any, prevIds any, prevKs any, acc any) any {
	if (resBrs == nil) {
		return alCons(true, acc)
	} else {
		rb := alHead(resBrs)
		if alTruthy(xanValuesKindP(alAt(rb, 1))) {
			return alCons(nil, "Multi-value (values ...) cannot be used in a single-value argument position")
		} else {
			return xanVcAppendArgResults(
				alTail(resBrs),
				prevIds,
				prevKs,
				alCons([]any{alCons(alAt(rb, 0), prevIds), alCons(alAt(rb, 1), prevKs), alAt(rb, 2)}, acc),
			)
		}
	}
}

// Prove predicate pred holds on state st -> (cons t st-bumped) | (cons nil err)
func xanVcProvePred(pred any, env any, st any, genv any, desc any) any {
	return xanLetOk(
		(cr(xanVcEvalCond(pred, env, st, genv)))(),
		func() any {
			fsts := alTail(cr)
			return xanLetOk(
				(counts(xanVcRefuteAllStates(fsts, desc, 0, 0)))(),
				alCons(true, xanStBumpVc(
					st,
					func() any { if (alHead(counts) == 0) { return 1 }; return alHead(counts) }(),
					alTail(counts),
				)),
			)
		}(),
	)
}

// Assume predicate pred holds on a list of states -> (cons t true-states) | (cons nil err)
func xanVcAssumePredList(pred any, env any, sts any, genv any, acc any) any {
	if (sts == nil) {
		return xanVcPruneStates(reverse(acc), nil)
	} else {
		return xanLetOk(
			(cr(xanVcEvalCond(pred, env, alHead(sts), genv)))(),
			xanVcAssumePredList(pred, env, alTail(sts), genv, xanRevAppend(alHead(cr), acc)),
		)
	}
}

// Progressively assume a sequence of contract precondition predicates, pruning dead states after each.
func xanVcAssumePreds(preds any, env any, sts any, genv any) any {
	if (preds == nil) {
		return alCons(true, sts)
	} else {
		return xanLetOk(
			(r(xanVcAssumePredList(alHead(preds), env, sts, genv, nil)))(),
			xanVcAssumePreds(alTail(preds), env, r, genv),
		)
	}
}

// Prove every predicate in a contract clause list (requires or ensures) holds on a symbolic state.
func xanVcProvePredsOnSt(preds any, env any, st any, genv any, ctx any) any {
	if (preds == nil) {
		return alCons(true, st)
	} else {
		return xanLetOk(
			(r(xanVcProvePred(alHead(preds), env, st, genv, ctx)))(),
			xanVcProvePredsOnSt(alTail(preds), env, r, genv, ctx),
		)
	}
}

// Evaluate a condition expression into (cons t (cons true-states false-states)) | (cons nil err)
func xanVcEvalCond(expr any, env any, st any, genv any) any {
	if alEq(expr, true) {
		return alCons(true, alCons([]any{st}, nil))
	} else if (expr == nil) {
		return alCons(true, alCons(nil, []any{st}))
	} else if symbolp(expr) {
		if (!(alHas(env, expr))) {
			return xanErrCat("Unbound variable in condition: ", alStr(expr))
		} else {
			bk := alGet(env, expr)
			vid := alHead(bk)
			k := alTail(bk)
			if alEq(k, alSym("null")) {
				return alCons(true, alCons(nil, []any{st}))
			} else if (!alTruthy(xanBoolishKindP(k))) {
				return xanErrCat("Non-bool variable used as condition: ", alStr(expr))
			} else {
				return xanLetOk(
					(tPr(xanVcPruneStates([]any{xanStAddTne(st, vid, xanStFalseId())}, nil)))(fPr(xanVcPruneStates([]any{xanStAddTeq(st, vid, xanStFalseId())}, nil))),
					alCons(true, alCons(tPr, fPr)),
				)
			}
		}
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		alen := xanProperListLen(args)
		if alHas(env, hd) {
			return alCons(nil, alCat("Hygiene violation: cannot call local variable '", alStr(hd), "' in condition"))
		} else if alEq(hd, alSym("not")) {
			if (!(alen == 1)) {
				return xanErrCat("Arity error: 'not' expects 1 argument, got ", alStr(alen))
			} else {
				return xanLetOk(
					(r(xanVcEvalCond(alHead(args), env, st, genv)))(),
					alCons(true, alCons(alTail(r), alHead(r))),
				)
			}
		} else if alEq(hd, alSym("and")) {
			return xanVcCondAnd(args, env, []any{st}, nil, genv)
		} else if alEq(hd, alSym("or")) {
			return xanVcCondOr(args, env, nil, []any{st}, genv)
		} else if (alEq(hd, alSym("<")) ||
			alEq(hd, alSym("<=")) ||
			alEq(hd, alSym(">")) ||
			alEq(hd, alSym(">=")) ||
			alEq(hd, alSym("=")) ||
			alEq(hd, alSym("fx<")) ||
			alEq(hd, alSym("fx<=")) ||
			alEq(hd, alSym("fx>")) ||
			alEq(hd, alSym("fx>=")) ||
			alEq(hd, alSym("fx="))) {
			if (!(alen == 2)) {
				return alCons(nil, alCat("Arity error: '", alStr(hd), "' expects 2 arguments, got ", alStr(alen)))
			} else {
				isFx := (alEq(hd, alSym("fx<")) ||
					alEq(hd, alSym("fx<=")) ||
					alEq(hd, alSym("fx>")) ||
					alEq(hd, alSym("fx>=")) ||
					alEq(hd, alSym("fx=")))
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondCmpBrs(hd, isFx, ar, nil, nil))
			}
		} else if alEq(hd, alSym("equal")) {
			if (!(alen == 2)) {
				return xanErrCat("Arity error: 'equal' expects 2 arguments, got ", alStr(alen))
			} else {
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondEqualBrs(ar, genv, nil, nil))
			}
		} else if alEq(hd, alSym("eq")) {
			if (!(alen == 2)) {
				return xanErrCat("Arity error: 'eq' expects 2 arguments, got ", alStr(alen))
			} else {
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondEqBrs(ar, nil, nil))
			}
		} else if (alEq(hd, alSym("null")) || alEq(hd, alSym("pairp"))) {
			if (!(alen == 1)) {
				return alCons(nil, alCat("Arity error: '", alStr(hd), "' expects 1 argument, got ", alStr(alen)))
			} else {
				return xanLetOk(
					(ar(xanVcEval(alHead(args), env, st, genv, nil)))(),
					xanVcCondListPred(hd, ar, nil, nil),
				)
			}
		} else if alTruthy(xanTypePredOpP(hd)) {
			if (!(alen == 1)) {
				return alCons(nil, alCat("Arity error: '", alStr(hd), "' expects 1 argument, got ", alStr(alen)))
			} else {
				return xanLetOk(
					(ar(xanVcEval(alHead(args), env, st, genv, nil)))(),
					xanVcCondTypePred(hd, ar, nil, nil),
				)
			}
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			if (alen < 2) {
				return alCons(nil, alCat("Malformed ", alStr(hd), " in condition"))
			} else {
				return xanLetOk(
					(br(xanVcEvalLetBinds(alHead(args), env, []any{alCons(env, st)}, alEq(hd, alSym("let*")), genv)))(),
					xanVcCondOverEnvSts(alTail(args), br, genv, nil, nil),
				)
			}
		} else {
			return xanLetOk(
				(er(xanVcEval(expr, env, st, genv, alSym("bool"))))(),
				xanVcCondFromBoolBrs(er, nil, nil),
			)
		}
	} else {
		return alCons(nil, "Unsupported expression in boolean condition")
	}
}

// Extract bare states from a list of (env . state) pairs.
func xanVcEstsStates(ests any, acc any) any {
	if (ests == nil) {
		return reverse(acc)
	} else {
		return xanVcEstsStates(alTail(ests), alCons(alTail(alHead(ests)), acc))
	}
}

// Symbolically split states across short-circuiting (and ...), narrowing non-null vars across conjuncts.
func xanVcCondAndEsts(args any, tests any, fsts any, genv any) any {
	if ((args == nil) || (tests == nil)) {
		return alCons(true, alCons(xanVcEstsStates(tests, nil), fsts))
	} else {
		return xanLetOk(
			(r(xanVcCondMapEsts(alHead(args), tests, genv, nil, nil)))(),
			xanVcCondAndEsts(
				alTail(args),
				alHead(r),
				xanAppendFast(fsts, xanVcEstsStates(alTail(r), nil)),
				genv,
			),
		)
	}
}

// Symbolically split states across short-circuiting (and ...), collecting surviving true and false path sets.
func xanVcCondAnd(args any, env any, tsts any, fsts any, genv any) any {
	return xanVcCondAndEsts(args, xanVcTagEnv(env, tsts, nil), fsts, genv)
}

// Symbolically split states across short-circuiting (or ...), narrowing non-null vars across falsy disjuncts.
func xanVcCondOrEsts(args any, tsts any, fests any, genv any) any {
	if ((args == nil) || (fests == nil)) {
		return alCons(true, alCons(tsts, xanVcEstsStates(fests, nil)))
	} else {
		return xanLetOk(
			(r(xanVcCondMapEsts(alHead(args), fests, genv, nil, nil)))(),
			xanVcCondOrEsts(
				alTail(args),
				xanAppendFast(tsts, xanVcEstsStates(alHead(r), nil)),
				alTail(r),
				genv,
			),
		)
	}
}

// Symbolically split states across short-circuiting (or ...), collecting surviving true and false path sets.
func xanVcCondOr(args any, env any, tsts any, fsts any, genv any) any {
	return xanVcCondOrEsts(args, tsts, xanVcTagEnv(env, fsts, nil), genv)
}

// Evaluate a boolean predicate across a list of states and partition into true- and false-state lists.
func xanVcCondMapList(pred any, env any, sts any, genv any, tacc any, facc any) any {
	if (sts == nil) {
		return alCons(true, alCons(reverse(tacc), reverse(facc)))
	} else {
		return xanLetOk(
			(r(xanVcEvalCond(pred, env, alHead(sts), genv)))(),
			xanVcCondMapList(
				pred,
				env,
				alTail(sts),
				genv,
				xanRevAppend(alHead(r), tacc),
				xanRevAppend(alTail(r), facc),
			),
		)
	}
}

// Evaluate a let/let* body as a boolean condition across each bound (env . state) branch.
func xanVcCondOverEnvSts(body any, ests any, genv any, tacc any, facc any) any {
	if (ests == nil) {
		return alCons(true, alCons(reverse(tacc), reverse(facc)))
	} else {
		es := alHead(ests)
		env1 := alHead(es)
		st1 := alTail(es)
		if (alTail(body) == nil) {
			return xanLetOk(
				(r(xanVcEvalCond(alHead(body), env1, st1, genv)))(),
				xanVcCondOverEnvSts(
					body,
					alTail(ests),
					genv,
					xanRevAppend(alHead(r), tacc),
					xanRevAppend(alTail(r), facc),
				),
			)
		} else {
			return xanLetOk(
				(er(xanVcEvalProgn(body, env1, st1, genv, alSym("bool"))))(fr(xanVcCondFromBoolBrs(er, nil, nil))),
				xanVcCondOverEnvSts(
					body,
					alTail(ests),
					genv,
					xanRevAppend(alHead(fr), tacc),
					xanRevAppend(alTail(fr), facc),
				),
			)
		}
	}
}

// Split bool-valued expression branches into truthy (val != nil) and falsy (val = nil) path states.
func xanVcCondFromBoolBrs(brs any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		vid := alAt(b, 0)
		k := alAt(b, 1)
		st := alAt(b, 2)
		if (!alTruthy(xanBoolishKindP(k))) {
			return xanErrCat("Expected bool expression in condition, got ", alStr(k))
		} else {
			return xanVcCondFromBoolBrs(
				alTail(brs),
				alCons(xanStAddTne(st, vid, xanStFalseId()), tacc),
				alCons(xanStAddTeq(st, vid, xanStFalseId()), facc),
			)
		}
	}
}

// Admissible int operand kinds for a comparison (or a validated-result arithmetic op): both validated, or exactly
// one unvalidated and non-fx (the runtime traps on any non-integer operand there, so exact integer semantics hold).
func xanIntOperandsOkP(ka any, kb any, isFx any) any {
	return alOr(
		(alEq(ka, alSym("int")) && alEq(kb, alSym("int"))),
		func() any {
			return alAnd(
				(!alTruthy(isFx)),
				func() any {
					return alOr(
						alAnd(alEq(ka, alSym("int")), func() any { return xanUtdIntP(kb) }),
						func() any {
							return alAnd(xanUtdIntP(ka), func() any { return alEq(kb, alSym("int")) })
						},
					)
				},
			)
		},
	)
}

// Result kind of a non-fx int arithmetic op, or nil when inadmissible: two unvalidated operands give an unvalidated
// result (float + float does not trap), any validated operand gives a validated int (mixed operands trap).
func xanArithResultKind(ka any, kb any, isFx any) any {
	if alTruthy(xanIntOperandsOkP(ka, kb, isFx)) {
		return alSym("int")
	} else if ((!alTruthy(isFx)) && alTruthy(xanUtdIntP(ka)) && alTruthy(xanUtdIntP(kb))) {
		return alCons(alSym("utd"), alSym("int"))
	} else {
		return nil
	}
}

// Split numeric comparison branches (<, <=, >, >=, =, fx*) into true/false linear constraints, proving fixnum bounds on fx*.
func xanVcCondCmpBrs(op any, isFx any, brs any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		a := nth(0, alAt(b, 0))
		v2 := nth(1, alAt(b, 0))
		ka := nth(0, alAt(b, 1))
		kb := nth(1, alAt(b, 1))
		st0 := alAt(b, 2)
		if (!(alTruthy(xanIntOperandsOkP(ka, kb, isFx)))) {
			return alCons(nil, alCat("Numeric comparison '", alStr(op), "' requires int operands, got ", alStr(ka), " and ", alStr(kb)))
		} else {
			return xanLetOk(
				(sr(
					func() any {
						if alTruthy(isFx) {
							return xanLetOk(
								(r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), alCat(alStr(op), " lhs fixnum"))))(),
								xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), alCat(alStr(op), " rhs fixnum")),
							)
						} else if alTruthy(xanUtdP(ka)) {
							return xanStEvent(st0, alSym("int"), []any{a})
						} else if alTruthy(xanUtdP(kb)) {
							return xanStEvent(st0, alSym("int"), []any{v2})
						} else {
							return alCons(true, st0)
						}
					}(),
				))(),
				func() any {
					st := sr
					dAb := xanLinSub(xanLinVar(a), xanLinVar(v2))
					dBa := xanLinSub(xanLinVar(v2), xanLinVar(a))
					if (alEq(op, alSym("<")) || alEq(op, alSym("fx<"))) {
						return xanVcCondCmpBrs(
							op,
							isFx,
							alTail(brs),
							alCons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1))), tacc),
							alCons(xanStAddLe(st, dBa), facc),
						)
					} else if (alEq(op, alSym("<=")) || alEq(op, alSym("fx<="))) {
						return xanVcCondCmpBrs(
							op,
							isFx,
							alTail(brs),
							alCons(xanStAddLe(st, dAb), tacc),
							alCons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1))), facc),
						)
					} else if (alEq(op, alSym(">")) || alEq(op, alSym("fx>"))) {
						return xanVcCondCmpBrs(
							op,
							isFx,
							alTail(brs),
							alCons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1))), tacc),
							alCons(xanStAddLe(st, dAb), facc),
						)
					} else if (alEq(op, alSym(">=")) || alEq(op, alSym("fx>="))) {
						return xanVcCondCmpBrs(
							op,
							isFx,
							alTail(brs),
							alCons(xanStAddLe(st, dBa), tacc),
							alCons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1))), facc),
						)
					} else {
						return xanVcCondCmpBrs(
							op,
							isFx,
							alTail(brs),
							alCons(xanStAddTeq(st, a, v2), tacc),
							alCons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1))), alCons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1))), facc)),
						)
					}
				}(),
			)
		}
	}
}

// Coinductive check: does kind k have exact mathematical equality (no IEEE-754 floats or untyped containers)?
func xanKindListDecidableEqP(ks any, smap any, dmap any, seen any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(xanKindDecidableEqP(alHead(ks), smap, dmap, seen)) {
		return xanKindListDecidableEqP(alTail(ks), smap, dmap, seen)
	} else {
		return nil
	}
}

// Coinductively check that every field of every variant of an ADT supports exact mathematical equality.
func xanDataVariantsDecidableEqP(vs any, tpBind any, smap any, dmap any, seen any) any {
	if (vs == nil) {
		return true
	} else {
		fkr := xanVcFieldKinds(alTail(alHead(vs)), smap, dmap, tpBind, nil)
		if (alTruthy(alHead(fkr)) && alTruthy(xanKindListDecidableEqP(alTail(fkr), smap, dmap, seen))) {
			return xanDataVariantsDecidableEqP(alTail(vs), tpBind, smap, dmap, seen)
		} else {
			return nil
		}
	}
}

// Coinductively decide whether a semantic kind has exact equality (forbidding IEEE-754 floats and untyped containers).
func xanKindDecidableEqP(k any, smap any, dmap any, seen any) any {
	if (alEq(k, alSym("int")) ||
		alEq(k, alSym("bool")) ||
		alEq(k, alSym("null")) ||
		alEq(k, alSym("str")) ||
		alEq(k, alSym("sym")) ||
		alEq(k, alSym("empty-list")) ||
		alEq(k, alSym("i64vec")) ||
		alEq(k, alSym("i32vec")) ||
		alEq(k, alSym("u8vec"))) {
		return true
	} else if (alEq(k, alSym("float")) ||
		alEq(k, alSym("f32vec")) ||
		alEq(k, alSym("f64vec")) ||
		alEq(k, alSym("vec")) ||
		alEq(k, alSym("map")) ||
		alEq(k, alSym("list"))) {
		return nil
	} else if (pairp(k) && alEq(alHead(k), alSym("list"))) {
		return xanKindDecidableEqP(alTail(k), smap, dmap, seen)
	} else if (pairp(k) && alEq(alHead(k), alSym("opt"))) {
		return xanKindDecidableEqP(alTail(k), smap, dmap, seen)
	} else if (pairp(k) && alEq(alHead(k), alSym("union"))) {
		return xanKindListDecidableEqP(alTail(k), smap, dmap, seen)
	} else if (pairp(k) && alEq(alHead(k), alSym("pair"))) {
		return alAnd(
			xanKindDecidableEqP(alHead(alTail(k)), smap, dmap, seen),
			func() any {
				return xanKindDecidableEqP(alTail(alTail(k)), smap, dmap, seen)
			},
		)
	} else if (pairp(k) && (alEq(alHead(k), alSym("tuple")) || alEq(alHead(k), alSym("values")))) {
		return xanKindListDecidableEqP(alTail(k), smap, dmap, seen)
	} else if (pairp(k) && alEq(alHead(k), alSym("struct"))) {
		key := alStr(k)
		if alHas(seen, key) {
			return true
		} else if (!(alHas(smap, alHead(alTail(k))))) {
			return nil
		} else {
			srec := alGet(smap, alHead(alTail(k)))
			tpBind := xanBindTparams(alAt(srec, 0), alTail(alTail(k)), map[any]any{})
			fkr := xanVcFieldKinds(alAt(srec, 1), smap, dmap, tpBind, nil)
			return alAnd(
				alHead(fkr),
				func() any {
					return xanKindListDecidableEqP(alTail(fkr), smap, dmap, alPut(seen, key, true))
				},
			)
		}
	} else if (pairp(k) && alEq(alHead(k), alSym("data"))) {
		key := alStr(k)
		if alHas(seen, key) {
			return true
		} else if (!(alHas(dmap, alHead(alTail(k))))) {
			return nil
		} else {
			drec := alGet(dmap, alHead(alTail(k)))
			tpBind := xanBindTparams(alAt(drec, 0), alTail(alTail(k)), map[any]any{})
			return xanDataVariantsDecidableEqP(alAt(drec, 1), tpBind, smap, dmap, alPut(seen, key, true))
		}
	} else {
		return nil
	}
}

// May runtime `equal` on validated values of kind k be modelled as term equality? Only for scalars: elements,
// fields and payloads are never checked (NaN, floats, forged slots), so structural equal can be non-reflexive.
func xanKindRuntimeEqualP(k any) any {
	return (alEq(k, alSym("int")) ||
		alEq(k, alSym("bool")) ||
		alEq(k, alSym("str")) ||
		alEq(k, alSym("sym")) ||
		alEq(k, alSym("empty-list")) ||
		alEq(k, alSym("i64vec")) ||
		alEq(k, alSym("i32vec")) ||
		alEq(k, alSym("u8vec")))
}

// Split (equal a b) branches into equality and disequality states, failing closed on floats or mismatched types.
func xanVcCondEqualBrs(brs any, genv any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		a := nth(0, alAt(b, 0))
		v2 := nth(1, alAt(b, 0))
		ka := nth(0, alAt(b, 1))
		kb := nth(1, alAt(b, 1))
		st := alAt(b, 2)
		if (alTruthy(xanUtdP(ka)) || alTruthy(xanUtdP(kb))) {
			return alCons(nil, alCat("equal is unmodeled on an unvalidated value (container element, ADT payload, generic field or bool): ", alStr(ka), " / ", alStr(kb)))
		} else if ((alEq(ka, alSym("bool")) || alEq(ka, alSym("null"))) &&
			(alEq(kb, alSym("bool")) || alEq(kb, alSym("null")))) {
			return xanVcCondEqualBrs(
				alTail(brs),
				genv,
				alCons(xanStAddTeq(st, a, v2), tacc),
				alCons(xanStAddTne(st, a, v2), facc),
			)
		} else if (!(alTruthy(xanKindCompatP(ka, kb)) || alTruthy(xanKindCompatP(kb, ka)))) {
			return alCons(nil, alCat("equal requires matching types, got ", alStr(ka), " and ", alStr(kb)))
		} else if (!((alEq(ka, alSym("empty-list")) && alTruthy(xanListKindP(kb))) ||
			(alEq(kb, alSym("empty-list")) && alTruthy(xanListKindP(ka))) ||
			(alTruthy(xanKindRuntimeEqualP(ka)) && alTruthy(xanKindRuntimeEqualP(kb))))) {
			return alCons(nil, alCat("equal is unmodeled on float/container/struct/ADT type: ", alStr(ka), " / ", alStr(kb)))
		} else if alEq(ka, alSym("int")) {
			dAb := xanLinSub(xanLinVar(a), xanLinVar(v2))
			dBa := xanLinSub(xanLinVar(v2), xanLinVar(a))
			return xanVcCondEqualBrs(
				alTail(brs),
				genv,
				alCons(xanStAddTeq(st, a, v2), tacc),
				alCons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1))), alCons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1))), facc)),
			)
		} else {
			return xanVcCondEqualBrs(
				alTail(brs),
				genv,
				alCons(xanStAddTeq(st, a, v2), tacc),
				alCons(xanStAddTne(st, a, v2), facc),
			)
		}
	}
}

// Split (eq a b) branches safely on proven 61-bit fixnums, booleans, and symbols, rejecting heap/BigInt eq.
func xanVcCondEqBrs(brs any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		a := nth(0, alAt(b, 0))
		v2 := nth(1, alAt(b, 0))
		ka := nth(0, alAt(b, 1))
		kb := nth(1, alAt(b, 1))
		st0 := alAt(b, 2)
		if (alEq(ka, alSym("int")) && alEq(kb, alSym("int"))) {
			return xanLetOk(
				(r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), "eq lhs fixnum")))(r2(xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), "eq rhs fixnum"))),
				func() any {
					st := r2
					dAb := xanLinSub(xanLinVar(a), xanLinVar(v2))
					dBa := xanLinSub(xanLinVar(v2), xanLinVar(a))
					return xanVcCondEqBrs(
						alTail(brs),
						alCons(xanStAddTeq(st, a, v2), tacc),
						alCons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1))), alCons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1))), facc)),
					)
				}(),
			)
		} else if (((alEq(ka, alSym("bool")) || alEq(ka, alSym("null"))) &&
				(alEq(kb, alSym("bool")) || alEq(kb, alSym("null")))) ||
			(alEq(ka, alSym("sym")) && alEq(kb, alSym("sym")))) {
			return xanVcCondEqBrs(
				alTail(brs),
				alCons(xanStAddTeq(st0, a, v2), tacc),
				alCons(xanStAddTne(st0, a, v2), facc),
			)
		} else {
			return alCons(nil, alCat("eq is unmodeled/unsafe on heap or mismatched types: ", alStr(ka), ", ", alStr(kb)))
		}
	}
}

// Return true if every member kind in a list is a validated non-null kind.
func xanAllNonnullValidatedP(ks any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(xanNonnullValidatedKindP(alHead(ks))) {
		return xanAllNonnullValidatedP(alTail(ks))
	} else {
		return nil
	}
}

// Return true if a validated kind can never hold runtime nil (so (null x) is always false).
func xanNonnullValidatedKindP(k any) any {
	if (alEq(k, alSym("int")) ||
		alEq(k, alSym("float")) ||
		alEq(k, alSym("str")) ||
		alEq(k, alSym("sym")) ||
		alEq(k, alSym("slice")) ||
		alEq(k, alSym("pid")) ||
		alEq(k, alSym("i64vec")) ||
		alEq(k, alSym("i32vec")) ||
		alEq(k, alSym("u8vec")) ||
		alEq(k, alSym("f32vec")) ||
		alEq(k, alSym("f64vec")) ||
		alEq(k, alSym("vec")) ||
		alEq(k, alSym("pvec")) ||
		alEq(k, alSym("map")) ||
		alEq(k, alSym("pair")) ||
		alEq(k, alSym("fn"))) {
		return true
	} else if pairp(k) {
		tag := alHead(k)
		return alOr(
			alEq(tag, alSym("vec")),
			func() any {
				return alOr(
					alEq(tag, alSym("pvec")),
					func() any {
						return alOr(
							alEq(tag, alSym("map")),
							func() any {
								return alOr(
									alEq(tag, alSym("pair")),
									func() any {
										return alOr(
											alEq(tag, alSym("pid")),
											func() any {
												return alOr(
													alEq(tag, alSym("fn")),
													func() any {
														return alOr(
															alEq(tag, alSym("fn-eff")),
															func() any {
																return alOr(
																	alEq(tag, alSym("tuple")),
																	func() any {
																		return alOr(
																			alEq(tag, alSym("struct")),
																			func() any {
																				return alOr(
																					alEq(tag, alSym("data")),
																					func() any {
																						return alAnd(alEq(tag, alSym("union")), func() any { return xanAllNonnullValidatedP(alTail(k)) })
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
	} else {
		return nil
	}
}

// Recognize the 1-argument runtime type-discriminating predicates modeled for union and optional narrowing.
func xanTypePredOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stringp"):
		return true
	case alSym("numberp"):
		return true
	case alSym("f64p"):
		return true
	case alSym("symbolp"):
		return true
	case alSym("pidp"):
		return true
	case alSym("slicep"):
		return true
	case alSym("mapp"):
		return true
	case alSym("functionp"):
		return true
	case alSym("vecp"):
		return true
	case alSym("pvecp"):
		return true
	case alSym("i64-vecp"):
		return true
	case alSym("i32-vecp"):
		return true
	case alSym("u8-vecp"):
		return true
	case alSym("f32-vecp"):
		return true
	case alSym("f64-vecp"):
		return true
	default:
		return nil
	}
}

// Recognize any 1-argument narrowing predicate (null, pairp, or a runtime type predicate).
func xanNarrowPredOpP(op any) any {
	return alOr(
		alEq(op, alSym("null")),
		func() any {
			return alOr(alEq(op, alSym("pairp")), func() any { return xanTypePredOpP(op) })
		},
	)
}

// Classify whether runtime predicate op holds on an atomic (non-opt, non-union) kind k: 'yes (always), 'no (never), or 'maybe.
func xanPredKindMatch(op any, k any) any {
	if (alEq(k, alSym("any")) || (pairp(k) && alEq(alHead(k), alSym("tparam")))) {
		return alSym("maybe")
	} else if alEq(op, alSym("null")) {
		if (alEq(k, alSym("null")) || alEq(k, alSym("empty-list"))) {
			return alSym("yes")
		} else if (alEq(k, alSym("bool")) || alTruthy(xanListKindP(k))) {
			return alSym("maybe")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("pairp")) {
		if (alEq(k, alSym("pair")) || (pairp(k) && alEq(alHead(k), alSym("pair")))) {
			return alSym("yes")
		} else if (alEq(k, alSym("list")) || (pairp(k) && alEq(alHead(k), alSym("list")))) {
			return alSym("maybe")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("stringp")) {
		if alEq(k, alSym("str")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("numberp")) {
		if alEq(k, alSym("int")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("f64p")) {
		if alEq(k, alSym("float")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("symbolp")) {
		if alEq(k, alSym("sym")) {
			return alSym("yes")
		} else if alEq(k, alSym("bool")) {
			return alSym("maybe")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("pidp")) {
		if alTruthy(xanPidKindP(k)) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("slicep")) {
		if alEq(k, alSym("slice")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("mapp")) {
		if (alEq(k, alSym("map")) || (pairp(k) && alEq(alHead(k), alSym("map")))) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("functionp")) {
		if (alEq(k, alSym("fn")) ||
			(pairp(k) && (alEq(alHead(k), alSym("fn")) || alEq(alHead(k), alSym("fn-eff"))))) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("i64-vecp")) {
		if alEq(k, alSym("i64vec")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("i32-vecp")) {
		if alEq(k, alSym("i32vec")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("u8-vecp")) {
		if alEq(k, alSym("u8vec")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("f32-vecp")) {
		if alEq(k, alSym("f32vec")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("f64-vecp")) {
		if alEq(k, alSym("f64vec")) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("pvecp")) {
		if (alEq(k, alSym("pvec")) || (pairp(k) && alEq(alHead(k), alSym("pvec")))) {
			return alSym("yes")
		} else if (alTruthy(xanVecKindP(k)) || alTruthy(xanTupleKindP(k))) {
			return alSym("maybe")
		} else {
			return alSym("no")
		}
	} else if alEq(op, alSym("vecp")) {
		if (alTruthy(xanVecKindP(k)) ||
			alTruthy(xanTupleKindP(k)) ||
			alEq(k, alSym("pvec")) ||
			(pairp(k) && alEq(alHead(k), alSym("pvec"))) ||
			(pairp(k) && (alEq(alHead(k), alSym("struct")) || alEq(alHead(k), alSym("data"))))) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else {
		return alSym("maybe")
	}
}

// Expand a validated kind (including opt and union) into its flat list of atomic member kinds (with 'null for opt).
func xanKindAtomicMembers(k any) any {
	if alTruthy(xanOptKindP(k)) {
		return alCons(alSym("null"), xanKindAtomicMembers(alTail(k)))
	} else if alTruthy(xanUnionKindP(k)) {
		return alTail(k)
	} else {
		return []any{k}
	}
}

// Filter atomic member kinds according to predicate op and branch polarity (t keeps 'yes/'maybe; nil keeps 'no/'maybe).
func xanFilterPredMembers(op any, polarity any, ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		m := alHead(ms)
		r := xanPredKindMatch(op, m)
		keep := func() any { if alTruthy(polarity) { return (!(alEq(r, alSym("no")))) }; return (!(alEq(r, alSym("yes")))) }()
		return xanFilterPredMembers(
			op,
			polarity,
			alTail(ms),
			func() any { if alTruthy(keep) { return alCons(m, acc) }; return acc }(),
		)
	}
}

// Compute the narrowed semantic kind for a stripped kind k under (op x) = polarity, or nil if that branch is empty.
func xanNarrowKindByPred(op any, polarity any, k any) any {
	kept := xanFilterPredMembers(op, polarity, xanKindAtomicMembers(k), nil)
	if (kept == nil) {
		return nil
	} else {
		return xanMakeUnionKind(kept)
	}
}

// Return the unique disjoint runtime type-tag ID (1..16) for a pairwise-exclusive predicate, or nil for pvecp.
func xanPredDisjointTag(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("numberp"):
		return 1
	case alSym("stringp"):
		return 2
	case alSym("symbolp"):
		return 3
	case alSym("f64p"):
		return 4
	case alSym("pidp"):
		return 5
	case alSym("slicep"):
		return 6
	case alSym("mapp"):
		return 7
	case alSym("functionp"):
		return 8
	case alSym("i64-vecp"):
		return 9
	case alSym("i32-vecp"):
		return 10
	case alSym("u8-vecp"):
		return 11
	case alSym("f32-vecp"):
		return 12
	case alSym("f64-vecp"):
		return 13
	case alSym("null"):
		return 14
	case alSym("pairp"):
		return 15
	case alSym("vecp"):
		return 16
	default:
		return nil
	}
}

// Return the unique disjoint runtime type-tag ID (1..16) guaranteed for every value of validated kind k, or nil.
func xanKindDisjointTag(k any) any {
	if alEq(k, alSym("int")) {
		return 1
	} else if alEq(k, alSym("str")) {
		return 2
	} else if alEq(k, alSym("sym")) {
		return 3
	} else if alEq(k, alSym("float")) {
		return 4
	} else if alTruthy(xanPidKindP(k)) {
		return 5
	} else if alEq(k, alSym("slice")) {
		return 6
	} else if (alEq(k, alSym("map")) || (pairp(k) && alEq(alHead(k), alSym("map")))) {
		return 7
	} else if (alEq(k, alSym("fn")) ||
		(pairp(k) && (alEq(alHead(k), alSym("fn")) || alEq(alHead(k), alSym("fn-eff"))))) {
		return 8
	} else if alEq(k, alSym("i64vec")) {
		return 9
	} else if alEq(k, alSym("i32vec")) {
		return 10
	} else if alEq(k, alSym("u8vec")) {
		return 11
	} else if alEq(k, alSym("f32vec")) {
		return 12
	} else if alEq(k, alSym("f64vec")) {
		return 13
	} else if (alEq(k, alSym("null")) || alEq(k, alSym("empty-list"))) {
		return 14
	} else if (alEq(k, alSym("pair")) || (pairp(k) && alEq(alHead(k), alSym("pair")))) {
		return 15
	} else if (alTruthy(xanVecKindP(k)) ||
		alTruthy(xanTupleKindP(k)) ||
		alEq(k, alSym("pvec")) ||
		(pairp(k) && alEq(alHead(k), alSym("pvec"))) ||
		(pairp(k) && (alEq(alHead(k), alSym("struct")) || alEq(alHead(k), alSym("data"))))) {
		return 16
	} else {
		return nil
	}
}

// Record val-tag(root-vid) = tag-num in both LIA and CC tables for kernel-certified predicate disjointness.
func xanStAssertValTagEq(st any, rootVid any, tagNum any) any {
	tr := xanStApp(st, "val-tag", alSym("val-tag"), []any{rootVid}, alSym("int"))
	tid := alHead(tr)
	cr := xanStIntConst(alTail(tr), tagNum)
	cid := alHead(cr)
	s1 := xanStAddTeq(alTail(cr), tid, cid)
	return xanStAddEqInt(s1, xanLinAdd(xanLinVar(tid), xanLinConst((0 - tagNum))))
}

// Record val-tag(root-vid) != tag-num in CC without introducing extra linear branch splits.
func xanStAssertValTagNe(st any, rootVid any, tagNum any) any {
	tr := xanStApp(st, "val-tag", alSym("val-tag"), []any{rootVid}, alSym("int"))
	tid := alHead(tr)
	cr := xanStIntConst(alTail(tr), tagNum)
	return xanStAddTne(alTail(cr), tid, alHead(cr))
}

// Build one true-state and false-state pair for a 1-arg predicate on (vid, k, st), respecting utd non-pruning.
func xanVcSplitTypePredOne(op any, vid any, k any, st any) any {
	rootVid := xanVcNarrowRootVid(vid, alAt(st, 1))
	ar := xanStApp(
		st,
		alCat("pred:", alStr(op)),
		alCons(alSym("pred"), op),
		[]any{rootVid},
		alSym("bool"),
	)
	pid := alHead(ar)
	s1 := alTail(ar)
	dtag := xanPredDisjointTag(op)
	tBase := func() any {
		stT := xanStAddTne(s1, pid, xanStFalseId())
		if (dtag == nil) {
			return stT
		} else {
			return xanStAssertValTagEq(stT, rootVid, dtag)
		}
	}()
	fBase := func() any {
		stF := xanStAddTeq(s1, pid, xanStFalseId())
		if (dtag == nil) {
			return stF
		} else {
			return xanStAssertValTagNe(stF, rootVid, dtag)
		}
	}()
	if alTruthy(xanUtdP(k)) {
		return alCons([]any{tBase}, []any{fBase})
	} else {
		posK := xanNarrowKindByPred(op, true, k)
		negK := xanNarrowKindByPred(op, nil, k)
		ptag := func() any { if (posK == nil) { return nil }; return xanKindDisjointTag(posK) }()
		ntag := func() any { if (negK == nil) { return nil }; return xanKindDisjointTag(negK) }()
		tSt := func() any { if ((posK == nil) || (ptag == nil)) { return tBase }; return xanStAssertValTagEq(tBase, rootVid, ptag) }()
		fSt := func() any { if ((negK == nil) || (ntag == nil)) { return fBase }; return xanStAssertValTagEq(fBase, rootVid, ntag) }()
		if (posK == nil) {
			return alCons(nil, []any{fSt})
		} else if (negK == nil) {
			return alCons([]any{tSt}, nil)
		} else {
			return alCons([]any{tSt}, []any{fSt})
		}
	}
}

// Split 1-arg type-predicate branches (stringp, numberp, symbolp, pidp, vecp, etc.) into true/false states;
// unvalidated (utd) operands never prune branches as dead so unverified container elements cannot prove false VCs.
func xanVcCondTypePred(op any, brs any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		vid := alAt(b, 0)
		k := alAt(b, 1)
		st := alAt(b, 2)
		if alTruthy(xanValuesKindP(xanStripUtd(k))) {
			return alCons(nil, alCat(alStr(op), " cannot take multi-value (values ...) operand"))
		} else {
			sp := xanVcSplitTypePredOne(op, vid, k, st)
			return xanVcCondTypePred(
				op,
				alTail(brs),
				xanRevAppend(alHead(sp), tacc),
				xanRevAppend(alTail(sp), facc),
			)
		}
	}
}

// Split (null x) and (pairp x) branches using exact list-length, nullable (? T), union (or ...), or bool nil constraints.
func xanVcCondListPred(op any, brs any, tacc any, facc any) any {
	if (brs == nil) {
		return xanLetOk(
			(tp(xanVcPruneStates(reverse(tacc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(tp, fp)),
		)
	} else {
		b := alHead(brs)
		vid := alAt(b, 0)
		k := alAt(b, 1)
		st := alAt(b, 2)
		if (alEq(op, alSym("null")) && alEq(k, alSym("null"))) {
			return xanVcCondListPred(op, alTail(brs), alCons(st, tacc), facc)
		} else if (alEq(op, alSym("pairp")) && alEq(k, alSym("null"))) {
			return xanVcCondListPred(op, alTail(brs), tacc, alCons(st, facc))
		} else if (alEq(op, alSym("null")) && alTruthy(xanBoolishKindP(k))) {
			return xanVcCondListPred(
				op,
				alTail(brs),
				alCons(xanStAddTeq(st, vid, xanStFalseId()), tacc),
				alCons(xanStAddTne(st, vid, xanStFalseId()), facc),
			)
		} else if (alEq(op, alSym("null")) &&
			(alTruthy(xanOptKindP(k)) || (alTruthy(xanUtdP(k)) && alTruthy(xanOptKindP(alTail(k)))))) {
			bk := xanStripUtd(k)
			nlr := xanStLit(st, nil, bk)
			nid := alHead(nlr)
			s1 := alTail(nlr)
			return xanVcCondListPred(
				op,
				alTail(brs),
				alCons(xanStAddTeq(s1, vid, nid), tacc),
				alCons(xanStAddTne(s1, vid, nid), facc),
			)
		} else if (alEq(op, alSym("null")) && alTruthy(xanNonnullValidatedKindP(k))) {
			return xanVcCondListPred(op, alTail(brs), tacc, alCons(st, facc))
		} else if alTruthy(xanListKindP(k)) {
			lr := xanStVlen(st, vid)
			lid := alHead(lr)
			s1 := alTail(lr)
			eq0 := xanStAddEqInt(s1, xanLinVar(lid))
			ge1 := xanStAddLe(s1, xanLinAdd(xanLinVarC(lid, -1), xanLinConst(1)))
			if alEq(op, alSym("null")) {
				return xanVcCondListPred(op, alTail(brs), alCons(eq0, tacc), alCons(ge1, facc))
			} else {
				return xanVcCondListPred(op, alTail(brs), alCons(ge1, tacc), alCons(eq0, facc))
			}
		} else if (alTruthy(xanUnionKindP(xanStripUtd(k))) ||
			(alEq(op, alSym("pairp")) &&
				(alTruthy(xanOptKindP(xanStripUtd(k))) || alTruthy(xanNonnullValidatedKindP(xanStripUtd(k)))))) {
			sp := xanVcSplitTypePredOne(op, vid, k, st)
			return xanVcCondListPred(
				op,
				alTail(brs),
				xanRevAppend(alHead(sp), tacc),
				xanRevAppend(alTail(sp), facc),
			)
		} else {
			return alCons(nil, alCat(alStr(op), " requires list, union, or nullable operand in verified contract, got ", alStr(k)))
		}
	}
}

// Evaluate let / par-let / let* bindings -> (cons t (list (cons new-env st))) | (cons nil err)
func xanVcEvalLetBinds(binds any, outerEnv any, ests any, seqP any, genv any) any {
	if (binds == nil) {
		return alCons(true, ests)
	} else {
		b := alHead(binds)
		lp := xanLetLhsParts(alHead(b))
		nm := alHead(lp)
		ty := alTail(lp)
		want := func() any { if alTruthy(ty) { return xanTypeKind(ty, xanGeSmap(genv), xanGeDmap(genv), xanGeTparams(genv)) }; return nil }()
		rhs := alHead(alTail(b))
		return xanLetOk(
			(_ty(
				func() any {
					if (alTruthy(ty) &&
						alTruthy(xanTypeMentionsFutureP(ty, xanGeSmap(genv), xanGeDmap(genv), map[any]any{}))) {
						return alCons(nil, alCat("Verification error in let binding ", alStr(nm), ": future / (future T) is impure concurrency and fails closed"))
					} else if (alTruthy(ty) && (want == nil)) {
						return xanErrCat("Unsupported typed let binding: ", alStr(nm))
					} else {
						return alCons(true, nil)
					}
				}(),
			))(r(xanVcEvalOneBind(nm, rhs, want, outerEnv, ests, seqP, genv, nil))),
			func() any { if (xanProperListLen(r) > 128) { return alCons(nil, "Verification failed: branch explosion limit (128) exceeded in let") }; return xanVcEvalLetBinds(alTail(binds), outerEnv, r, seqP, genv) }(),
		)
	}
}

// Symbolically evaluate one let/let*/par-let binding RHS across active (env . state) pairs and bind its result.
func xanVcEvalOneBind(nm any, rhs any, want any, outerEnv any, ests any, seqP any, genv any, acc any) any {
	if (ests == nil) {
		return alCons(true, reverse(acc))
	} else {
		es := alHead(ests)
		curEnv := alHead(es)
		st := alTail(es)
		evalEnv := func() any { if alTruthy(seqP) { return curEnv }; return outerEnv }()
		return xanLetOk(
			(er(
				xanVcEval(
					rhs,
					evalEnv,
					st,
					genv,
					func() any { if alEq(want, alSym("any")) { return nil }; return want }(),
				),
			))(
				_ty(xanVcCheckLetKinds(nm, want, er)),
				nacc(xanVcBindResults(nm, curEnv, er, acc)),
			),
			xanVcEvalOneBind(nm, rhs, want, outerEnv, alTail(ests), seqP, genv, nacc),
		)
	}
}

// Check all RHS exit kinds without granting runtime validation that a let annotation does not perform.
func xanVcCheckLetKinds(nm any, want any, brs any) any {
	if ((want == nil) || alEq(want, alSym("any")) || (brs == nil)) {
		return alCons(true, nil)
	} else {
		got := xanStripUtd(alAt(alHead(brs), 1))
		if (alTruthy(xanKindCompatP(got, want)) || (pairp(got) && alEq(alHead(got), want))) {
			return xanVcCheckLetKinds(nm, want, alTail(brs))
		} else {
			return alCons(nil, alCat("Type mismatch in let binding ", alStr(nm), ": expected ", alStr(want), ", got ", alStr(got)))
		}
	}
}

// Extend a lexical symbolic environment with a newly bound variable across all result branches, rejecting multi-value (values ...).
func xanVcBindResults(nm any, baseEnv any, brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, acc)
	} else {
		b := alHead(brs)
		if alTruthy(xanValuesKindP(alAt(b, 1))) {
			return alCons(nil, alCat("Multi-value (values ...) cannot be bound in let/let*/par-let for '", alStr(nm), "' (use bind/mv-let)"))
		} else {
			return xanVcBindResults(
				nm,
				baseEnv,
				alTail(brs),
				alCons(alCons(alPut(baseEnv, nm, alCons(alAt(b, 0), alAt(b, 1))), alAt(b, 2)), acc),
			)
		}
	}
}

// Evaluate progn over a list of expressions (checking safety on all non-final exprs!)
func xanVcEvalProgn(exprs any, env any, st any, genv any, expK any) any {
	if (exprs == nil) {
		return alCons(nil, "Empty progn")
	} else if (alTail(exprs) == nil) {
		return xanVcEval(alHead(exprs), env, st, genv, expK)
	} else {
		return xanLetOk(
			(er(xanVcEval(alHead(exprs), env, st, genv, nil)))(),
			xanVcEvalPrognRest(alTail(exprs), env, er, genv, expK, nil),
		)
	}
}

// Continue evaluating remaining progn expressions across each branch produced by an earlier side expression.
func xanVcEvalPrognRest(exprs any, env any, brs any, genv any, expK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(er(xanVcEvalProgn(exprs, env, alAt(alHead(brs), 2), genv, expK)))(),
			xanVcEvalPrognRest(exprs, env, alTail(brs), genv, expK, xanRevAppend(er, acc)),
		)
	}
}

// Symbolically evaluate a body expression sequence across every bound (env . state) pair.
func xanVcEvalOverEsts(body any, ests any, genv any, expK any, acc any) any {
	if (ests == nil) {
		return alCons(true, reverse(acc))
	} else {
		es := alHead(ests)
		return xanLetOk(
			(er(xanVcEvalProgn(body, alHead(es), alTail(es), genv, expK)))(),
			xanVcEvalOverEsts(body, alTail(ests), genv, expK, xanRevAppend(er, acc)),
		)
	}
}

// Check constant value of an integer var-id from its term/hyps (for constant divisor/mul detection)
func xanVcKnownConst(vid any, hypsLe any) any {
	return xanVcKnownConstLoop(vid, hypsLe, nil, nil)
}

// Scan unit bounds in linear hypotheses to detect when an integer variable is pinned to an exact constant.
func xanVcKnownConstLoop(vid any, hyps any, lo any, hi any) any {
	if (hyps == nil) {
		if ((!(lo == nil)) && (!(hi == nil)) && (lo == hi)) {
			return lo
		} else {
			return nil
		}
	} else {
		l := alHead(hyps)
		cs := alTail(l)
		if (pairp(cs) && (alTail(cs) == nil) && (alHead(alHead(cs)) == vid)) {
			s := alTail(alHead(cs))
			k := alHead(l)
			if (s == -1) {
				return xanVcKnownConstLoop(
					vid,
					alTail(hyps),
					func() any { if ((lo == nil) || (k > lo)) { return k }; return lo }(),
					hi,
				)
			} else if (s == 1) {
				u := (0 - k)
				return xanVcKnownConstLoop(
					vid,
					alTail(hyps),
					lo,
					func() any { if ((hi == nil) || (u < hi)) { return u }; return hi }(),
				)
			} else {
				return xanVcKnownConstLoop(vid, alTail(hyps), lo, hi)
			}
		} else {
			return xanVcKnownConstLoop(vid, alTail(hyps), lo, hi)
		}
	}
}

// Evaluate binary arithmetic op on arg branches
// Compute exact BigInt 2^k for constant fxshl shift multiplication.
func xanPow2Loop(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xanPow2Loop(alWrap((k - 1)), (acc * 2))
	}
}

// Prove every integer-typed argument in a call or constructor fits within its required runtime domain [lo, hi].
func xanVcProveIntArgsRange(aids any, ks any, lo any, hi any, st any, desc any) any {
	if (aids == nil) {
		return alCons(true, st)
	} else {
		aid := alHead(aids)
		k := alHead(ks)
		if alEq(k, alSym("int")) {
			return xanLetOk(
				(r(xanVcProveRange(st, aid, lo, hi, desc)))(),
				xanVcProveIntArgsRange(alTail(aids), alTail(ks), lo, hi, r, desc),
			)
		} else {
			return xanVcProveIntArgsRange(alTail(aids), alTail(ks), lo, hi, st, desc)
		}
	}
}

// Discharge the i64 range of int and (? i64) boundary args: prove it for validated actuals; assume it for unvalidated
// int args where the boundary has a runtime guard (gs flag); reject unvalidated values at (? i64) boundaries.
func xanVcGuardIntArgs(aids any, aks any, ks any, gs any, lo any, hi any, st any, desc any) any {
	if (aids == nil) {
		return alCons(true, st)
	} else {
		aid := alHead(aids)
		ak := alHead(aks)
		k := alHead(ks)
		g := alHead(gs)
		if alTruthy(xanKindOptOrUnionHasIntP(k)) {
			if alEq(ak, alSym("int")) {
				return xanLetOk(
					(r(xanVcProveRange(st, aid, lo, hi, desc)))(),
					xanVcGuardIntArgs(alTail(aids), alTail(aks), alTail(ks), alTail(gs), lo, hi, r, desc),
				)
			} else if alTruthy(xanUtdP(ak)) {
				return alCons(nil, alCat("Unvalidated value cannot cross ", alStr(k), " boundary in ", desc))
			} else {
				return xanVcGuardIntArgs(alTail(aids), alTail(aks), alTail(ks), alTail(gs), lo, hi, st, desc)
			}
		} else if (!(alEq(k, alSym("int")))) {
			return xanVcGuardIntArgs(alTail(aids), alTail(aks), alTail(ks), alTail(gs), lo, hi, st, desc)
		} else if alTruthy(xanUtdIntP(ak)) {
			return xanVcGuardIntArgs(
				alTail(aids),
				alTail(aks),
				alTail(ks),
				alTail(gs),
				lo,
				hi,
				func() any { if (alTruthy(g) && (xanStMode(st) == nil)) { return xanStAssumeRange(st, aid, lo, hi) }; return st }(),
				desc,
			)
		} else {
			return xanLetOk(
				(r(xanVcProveRange(st, aid, lo, hi, desc)))(),
				xanVcGuardIntArgs(alTail(aids), alTail(aks), alTail(ks), alTail(gs), lo, hi, r, desc),
			)
		}
	}
}

// Symbolically evaluate exact and fixnum arithmetic (+, -, *, /, mod, fx*, fxshl), generating overflow and div!=0 VCs.
func xanVcEvalArithOp(op any, isFx any, brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		ids := alAt(b, 0)
		ks := alAt(b, 1)
		st0 := alAt(b, 2)
		a := nth(0, ids)
		v2 := nth(1, ids)
		ka := nth(0, ks)
		kb := nth(1, ks)
		rk := xanArithResultKind(ka, kb, isFx)
		if (rk == nil) {
			return alCons(nil, alCat("Arithmetic op '", alStr(op), "' requires int operands, got ", alStr(ka), " and ", alStr(kb)))
		} else {
			return xanLetOk(
				(st(
					func() any {
						if alTruthy(isFx) {
							return xanLetOk(
								(r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), alCat(alStr(op), " lhs fixnum"))))(),
								xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), alCat(alStr(op), " rhs fixnum")),
							)
						} else if alTruthy(xanUtdP(rk)) {
							return xanStEvent(
								st0,
								func() any {
									if alEq(op, alSym("mod")) {
										return alSym("num2i")
									} else if alEq(op, alSym("/")) {
										return alSym("num2d")
									} else {
										return alSym("num2")
									}
								}(),
								[]any{a, v2},
							)
						} else if alTruthy(xanUtdP(ka)) {
							return xanStEvent(st0, alSym("int"), []any{a})
						} else if alTruthy(xanUtdP(kb)) {
							return xanStEvent(st0, alSym("int"), []any{v2})
						} else {
							return alCons(true, st0)
						}
					}(),
				))(),
				func() any {
					if alTruthy(xanUtdP(rk)) {
						return xanLetOk(
							(s1(func() any { if (alEq(op, alSym("/")) || alEq(op, alSym("mod"))) { return xanVcProveNz(st, v2, alCat(alStr(op), " divisor != 0")) }; return alCons(true, st) }()))(),
							func() any {
								ar := xanStAllocCached(
									s1,
									alCat("utdarith:", alStr(op), ":", alStr(a), ":", alStr(v2)),
									[]any{alSym("var"), "__utd_arith", alSym("int")},
								)
								s2 := xanStAddEvFact(alTail(ar), alSym("deriv"), []any{alHead(ar), a, v2})
								return xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{alHead(ar), rk, s2}, acc))
							}(),
						)
					} else if (alEq(op, alSym("+")) || alEq(op, alSym("fx+"))) {
						ar := xanStAllocFresh(st, []any{alSym("var"), "__add", alSym("int")})
						rid := alHead(ar)
						s1 := xanStAddEqInt(alTail(ar), xanLinSub(xanLinVar(rid), xanLinAdd(xanLinVar(a), xanLinVar(v2))))
						return xanLetOk(
							(sr1(func() any { if alTruthy(isFx) { return xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx+ result fixnum") }; return alCons(true, s1) }()))(),
							xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{rid, rk, sr1}, acc)),
						)
					} else if (alEq(op, alSym("-")) || alEq(op, alSym("fx-"))) {
						ar := xanStAllocFresh(st, []any{alSym("var"), "__sub", alSym("int")})
						rid := alHead(ar)
						s1 := xanStAddEqInt(alTail(ar), xanLinSub(xanLinVar(rid), xanLinSub(xanLinVar(a), xanLinVar(v2))))
						return xanLetOk(
							(sr1(func() any { if alTruthy(isFx) { return xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx- result fixnum") }; return alCons(true, s1) }()))(),
							xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{rid, rk, sr1}, acc)),
						)
					} else if (alEq(op, alSym("*")) || alEq(op, alSym("fx*"))) {
						ca := xanVcKnownConst(a, alAt(st, 3))
						cb := xanVcKnownConst(v2, alAt(st, 3))
						resPair := func() any {
							if (!(ca == nil)) {
								ar := xanStAllocFresh(st, []any{alSym("var"), "__mulc", alSym("int")})
								rid := alHead(ar)
								s1 := xanStAddEqInt(alTail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(v2, ca)))
								return alCons(rid, s1)
							} else if (!(cb == nil)) {
								ar := xanStAllocFresh(st, []any{alSym("var"), "__mulc", alSym("int")})
								rid := alHead(ar)
								s1 := xanStAddEqInt(alTail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(a, cb)))
								return alCons(rid, s1)
							} else {
								k := alCat("mul:", alStr(a), ":", alStr(v2))
								return xanStAllocCached(st, k, []any{alSym("mul"), a, v2})
							}
						}()
						rid := alHead(resPair)
						s1 := alTail(resPair)
						return xanLetOk(
							(sr1(func() any { if alTruthy(isFx) { return xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx* result fixnum") }; return alCons(true, s1) }()))(),
							xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{rid, rk, sr1}, acc)),
						)
					} else if (alEq(op, alSym("/")) ||
						alEq(op, alSym("mod")) ||
						alEq(op, alSym("fx/")) ||
						alEq(op, alSym("fxmod"))) {
						return xanLetOk(
							(s1(xanVcProveNz(st, v2, alCat(alStr(op), " divisor != 0"))))(),
							func() any {
								cd := xanVcKnownConst(v2, alAt(s1, 3))
								isDiv := (alEq(op, alSym("/")) || alEq(op, alSym("fx/")))
								pair := func() any {
									if ((!(cd == nil)) && (!(cd == 0))) {
										qr := xanStAllocCached(s1, alCat("fdivc:", alStr(a), ":", alStr(cd)), []any{alSym("fdiv-c"), a, cd})
										qid := alHead(qr)
										s2 := alTail(qr)
										if alTruthy(isDiv) {
											return alCons(qid, s2)
										} else {
											return xanStAllocCached(s2, alCat("fmodc:", alStr(a), ":", alStr(cd)), []any{alSym("fmod-c"), a, cd})
										}
									} else {
										qr := xanStAllocCached(s1, alCat("fdiv:", alStr(a), ":", alStr(v2)), []any{alSym("fdiv"), a, v2})
										qid := alHead(qr)
										rr := xanStAllocCached(
											alTail(qr),
											alCat("fmod:", alStr(a), ":", alStr(v2)),
											[]any{alSym("fmod"), a, v2},
										)
										rid := alHead(rr)
										pr := xanStAllocCached(
											alTail(rr),
											alCat("mul:", alStr(qid), ":", alStr(v2)),
											[]any{alSym("mul"), qid, v2},
										)
										return alCons(func() any { if alTruthy(isDiv) { return qid }; return rid }(), alTail(pr))
									}
								}()
								rid := alHead(pair)
								s2 := alTail(pair)
								return xanLetOk(
									(sr1(func() any { if alTruthy(isFx) { return xanVcProveRange(s2, rid, xanFxMin(), xanFxMax(), alCat(alStr(op), " result fixnum")) }; return alCons(true, s2) }()))(),
									xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{rid, rk, sr1}, acc)),
								)
							}(),
						)
					} else if alEq(op, alSym("fxshl")) {
						ck := xanVcKnownConst(v2, alAt(st, 3))
						if ((ck == nil) || (ck < 0) || (ck > 60)) {
							return alCons(nil, "fxshl requires provably constant shift count in 0..60")
						} else {
							mult := xanPow2Loop(ck, 1)
							ar := xanStAllocFresh(st, []any{alSym("var"), "__fxshl", alSym("int")})
							rid := alHead(ar)
							s1 := xanStAddEqInt(alTail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(a, mult)))
							return xanLetOk(
								(sr1(xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fxshl result fixnum")))(),
								xanVcEvalArithOp(op, isFx, alTail(brs), alCons([]any{rid, rk, sr1}, acc)),
							)
						}
					} else {
						return alCons(nil, alCat("Unsupported arithmetic op: ", alStr(op)))
					}
				}(),
			)
		}
	}
}

// Evaluate typed vector operations with FULL runtime bounds, cap & domain safety VCs
// Return the runtime maximum allocation length cap for a typed vector kind.
func xanVcVecCapFor(vt any) any {
	__xar_case_k := vt
	switch __xar_case_k {
	case alSym("i64vec"):
		return xanI64vecCap()
	case alSym("i32vec"):
		return xanI32vecCap()
	case alSym("u8vec"):
		return xanU8vecCap()
	case alSym("f32vec"):
		return xanF32vecCap()
	case alSym("f64vec"):
		return xanI64vecCap()
	default:
		return 0
	}
}

// Prove a vector element value fits within the domain of i64-vec, i32-vec, u8-vec, or f32-vec.
func xanVcProveVecElemRange(st any, vt any, valId any, valK any) any {
	if alEq(vt, alSym("i64vec")) {
		if (!(alEq(valK, alSym("int")))) {
			return alCons(nil, "i64-vec element must be int")
		} else {
			return xanVcProveRange(st, valId, xanI64RawMin(), xanI64RawMax(), "i64-vec element i64")
		}
	} else if alEq(vt, alSym("i32vec")) {
		if (!(alEq(valK, alSym("int")))) {
			return alCons(nil, "i32-vec element must be int")
		} else {
			return xanVcProveRange(st, valId, xanI32Min(), xanI32Max(), "i32-vec element i32")
		}
	} else if alEq(vt, alSym("u8vec")) {
		if (!(alEq(valK, alSym("int")))) {
			return alCons(nil, "u8-vec element must be int")
		} else {
			return xanVcProveRange(st, valId, 0, 255, "u8-vec element u8")
		}
	} else if alEq(vt, alSym("f32vec")) {
		if (alEq(valK, alSym("float")) || alEq(valK, alSym("int"))) {
			return alCons(true, st)
		} else {
			return alCons(nil, "f32-vec element must be float or int")
		}
	} else {
		return alCons(nil, "unknown vector type")
	}
}

// Return the symbolic element kind ('float for f32-vec, 'int for integer vectors).
func xanVcVecElemKind(vt any) any {
	if alEq(vt, alSym("f32vec")) {
		return alSym("float")
	} else {
		return alSym("int")
	}
}

// Return true if every kind in a non-empty list is equal to the first element's kind.
func xanAllKindsEqualLoop(k0 any, ks any) any {
	if (ks == nil) {
		return true
	} else if alEqual(k0, alHead(ks)) {
		return xanAllKindsEqualLoop(k0, alTail(ks))
	} else {
		return nil
	}
}

// Return true if a non-empty tuple element-kind list is homogeneous.
func xanAllKindsEqualP(ks any) any {
	return alAnd(pairp(ks), func() any { return xanAllKindsEqualLoop(alHead(ks), alTail(ks)) })
}

// Symbolically evaluate typed vector ops, tuple vec-len/vec-ref, and len/length, discharging bounds, cap, and domain VCs.
func xanVcEvalVecOp(op any, brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		ids := alAt(b, 0)
		ks := alAt(b, 1)
		st := alAt(b, 2)
		nargs := xanProperListLen(ids)
		if (alEq(op, alSym("i64-vec-len")) ||
			alEq(op, alSym("i32-vec-len")) ||
			alEq(op, alSym("u8-vec-len")) ||
			alEq(op, alSym("f32-vec-len"))) {
			want := func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("i64-vec-len"):
					return alSym("i64vec")
				case alSym("i32-vec-len"):
					return alSym("i32vec")
				case alSym("u8-vec-len"):
					return alSym("u8vec")
				default:
					return alSym("f32vec")
				}
			}()
			if (!((nargs == 1) && alEq(nth(0, ks), want))) {
				return alCons(nil, alCat(alStr(op), " requires 1 arg of type ", alStr(want)))
			} else {
				lr := xanStVlen(st, nth(0, ids))
				return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
			}
		} else if alEq(op, alSym("vec-len")) {
			if (!(nargs == 1)) {
				return alCons(nil, "vec-len requires 1 arg")
			} else {
				k0 := nth(0, ks)
				v0 := nth(0, ids)
				if alTruthy(xanTupleKindP(k0)) {
					s1 := xanStAssumeTupleLen(st, v0, k0)
					lr := xanStVlen(s1, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else if alTruthy(xanVecKindP(k0)) {
					lr := xanStVlen(st, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else {
					return xanErrCat("vec-len unsupported on type ", alStr(k0))
				}
			}
		} else if alEq(op, alSym("vec-ref")) {
			if (!(nargs == 2)) {
				return alCons(nil, "vec-ref requires 2 args")
			} else {
				k0 := nth(0, ks)
				k1 := nth(1, ks)
				vId := nth(0, ids)
				iId := nth(1, ids)
				if (!(alEq(k1, alSym("int")))) {
					return alCons(nil, alCat("vec-ref requires int index, got ", alStr(k1)))
				} else if alTruthy(xanTupleKindP(k0)) {
					elemKs := alTail(k0)
					tn := xanProperListLen(elemKs)
					s1 := xanStAssumeTupleLen(st, vId, k0)
					lr := xanStVlen(s1, vId)
					lid := alHead(lr)
					s1b := alTail(lr)
					c := xanVcKnownConst(iId, alAt(s1b, 3))
					if (!(c == nil)) {
						if ((c < 0) || (c >= tn)) {
							return alCons(nil, alCat("vec-ref tuple index ", alStr(c), " out of bounds for tuple of length ", alStr(tn)))
						} else {
							return xanLetOk(
								(r1(xanVcProveLe(s1b, xanLinVarC(iId, -1), "vec-ref tuple index >= 0")))(
									r2(
										xanVcProveLe(
											r1,
											xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1)),
											"vec-ref tuple index < len",
										),
									),
								),
								func() any {
									ek := nth(c, elemKs)
									vd := alGet(alAt(r2, 1), vId)
									if (alEq(alAt(vd, 0), alSym("app")) &&
										alEq(alAt(vd, 1), alSym("tuple")) &&
										(c < xanProperListLen(alAt(vd, 2)))) {
										return xanVcEvalVecOp(op, alTail(brs), alCons([]any{nth(c, alAt(vd, 2)), ek, r2}, acc))
									} else {
										ar := xanStApp(r2, alCat("tup-ref:", alStr(c)), alCons(alSym("tup-ref"), c), []any{vId}, ek)
										return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(ar), xanUtdKind(ek), alTail(ar)}, acc))
									}
								}(),
							)
						}
					} else if (!alTruthy(xanAllKindsEqualP(elemKs))) {
						return alCons(nil, "vec-ref on heterogeneous tuple requires a provably constant index")
					} else {
						return xanLetOk(
							(r1(xanVcProveLe(s1b, xanLinVarC(iId, -1), "vec-ref tuple index >= 0")))(
								r2(
									xanVcProveLe(
										r1,
										xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1)),
										"vec-ref tuple index < len",
									),
								),
							),
							func() any {
								ek := alHead(elemKs)
								ar := xanStApp(r2, "vref:tuple", alCons(alSym("vref"), alSym("tuple")), []any{vId, iId}, ek)
								return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(ar), xanUtdKind(ek), alTail(ar)}, acc))
							}(),
						)
					}
				} else if (pairp(k0) && alEq(alHead(k0), alSym("vec"))) {
					ek := alTail(k0)
					lr := xanStVlen(st, vId)
					lid := alHead(lr)
					s1 := alTail(lr)
					return xanLetOk(
						(r1(xanVcProveLe(s1, xanLinVarC(iId, -1), "vec-ref index >= 0")))(
							r2(
								xanVcProveLe(
									r1,
									xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1)),
									"vec-ref index < len",
								),
							),
						),
						func() any {
							ar := xanStApp(r2, "vref:vec", alCons(alSym("vref"), alSym("vec")), []any{vId, iId}, ek)
							return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(ar), xanUtdKind(ek), alTail(ar)}, acc))
						}(),
					)
				} else {
					return alCons(nil, alCat("vec-ref requires tuple or parameterized (vec T), got ", alStr(k0)))
				}
			}
		} else if alEq(op, alSym("len")) {
			if (!(nargs == 1)) {
				return alCons(nil, "len requires 1 arg")
			} else {
				k0 := nth(0, ks)
				v0 := nth(0, ids)
				if alTruthy(xanTupleKindP(k0)) {
					s1 := xanStAssumeTupleLen(st, v0, k0)
					lr := xanStVlen(s1, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else if (alEq(k0, alSym("i64vec")) ||
					alEq(k0, alSym("i32vec")) ||
					alEq(k0, alSym("u8vec")) ||
					alEq(k0, alSym("f32vec")) ||
					alEq(k0, alSym("f64vec")) ||
					alEq(k0, alSym("str")) ||
					alTruthy(xanVecKindP(k0)) ||
					alTruthy(xanListKindP(k0))) {
					lr := xanStVlen(st, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else {
					return xanErrCat("len unsupported on type ", alStr(k0))
				}
			}
		} else if alEq(op, alSym("length")) {
			if (!(nargs == 1)) {
				return alCons(nil, "length requires 1 arg")
			} else {
				k0 := nth(0, ks)
				v0 := nth(0, ids)
				if alTruthy(xanTupleKindP(k0)) {
					s1 := xanStAssumeTupleLen(st, v0, k0)
					lr := xanStVlen(s1, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else if (alEq(k0, alSym("str")) || alTruthy(xanVecKindP(k0)) || alTruthy(xanListKindP(k0))) {
					lr := xanStVlen(st, v0)
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(lr), alSym("int"), alTail(lr)}, acc))
				} else {
					return alCons(nil, alCat("length unsupported on typed vector/type ", alStr(k0), " (use len)"))
				}
			}
		} else if (alEq(op, alSym("i64-vec-make")) ||
			alEq(op, alSym("i32-vec-make")) ||
			alEq(op, alSym("u8-vec-make")) ||
			alEq(op, alSym("f32-vec-make"))) {
			if (!(nargs == 2)) {
				return xanErrCat(alStr(op), " requires 2 args")
			} else {
				vt := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("i64-vec-make"):
						return alSym("i64vec")
					case alSym("i32-vec-make"):
						return alSym("i32vec")
					case alSym("u8-vec-make"):
						return alSym("u8vec")
					default:
						return alSym("f32vec")
					}
				}()
				nId := nth(0, ids)
				vId := nth(1, ids)
				if (!(alEq(nth(0, ks), alSym("int")))) {
					return xanErrCat(alStr(op), " size must be int")
				} else {
					return xanLetOk(
						(r1(xanVcProveRange(st, nId, 0, xanVcVecCapFor(vt), alCat(alStr(op), " length cap"))))(r2(xanVcProveVecElemRange(r1, vt, vId, nth(1, ks)))),
						func() any {
							ar := xanStApp(r2, alCat("vmake:", alStr(vt)), alCons(alSym("vmake"), vt), []any{nId, vId}, vt)
							vid := alHead(ar)
							lr := xanStVlen(alTail(ar), vid)
							s3 := xanStAddEqInt(alTail(lr), xanLinSub(xanLinVar(alHead(lr)), xanLinVar(nId)))
							return xanVcEvalVecOp(op, alTail(brs), alCons([]any{vid, vt, s3}, acc))
						}(),
					)
				}
			}
		} else if (alEq(op, alSym("i64-vec-ref")) ||
			alEq(op, alSym("i32-vec-ref")) ||
			alEq(op, alSym("u8-vec-ref")) ||
			alEq(op, alSym("f32-vec-ref"))) {
			if (!(nargs == 2)) {
				return xanErrCat(alStr(op), " requires 2 args")
			} else {
				vt := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("i64-vec-ref"):
						return alSym("i64vec")
					case alSym("i32-vec-ref"):
						return alSym("i32vec")
					case alSym("u8-vec-ref"):
						return alSym("u8vec")
					default:
						return alSym("f32vec")
					}
				}()
				vId := nth(0, ids)
				iId := nth(1, ids)
				if (!(alEq(nth(0, ks), vt) && alEq(nth(1, ks), alSym("int")))) {
					return xanErrCat(alStr(op), " type mismatch")
				} else {
					lr := xanStVlen(st, vId)
					lid := alHead(lr)
					s1 := alTail(lr)
					return xanLetOk(
						(r1(xanVcProveLe(s1, xanLinVarC(iId, -1), alCat(alStr(op), " index >= 0"))))(
							r2(
								xanVcProveLe(
									r1,
									xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1)),
									alCat(alStr(op), " index < len"),
								),
							),
						),
						func() any {
							ek := xanVcVecElemKind(vt)
							ar := xanStApp(r2, alCat("vref:", alStr(vt)), alCons(alSym("vref"), vt), []any{vId, iId}, ek)
							rid := alHead(ar)
							s2 := alTail(ar)
							s3 := func() any {
								if alEq(vt, alSym("u8vec")) {
									return xanStAddLe(xanStAddLe(s2, xanLinVarC(rid, -1)), xanLinAdd(xanLinVar(rid), xanLinConst(-255)))
								} else if alEq(vt, alSym("i32vec")) {
									return xanStAddLe(
										xanStAddLe(s2, xanLinAdd(xanLinVarC(rid, -1), xanLinConst(xanI32Min()))),
										xanLinAdd(xanLinVar(rid), xanLinConst((0 - xanI32Max()))),
									)
								} else if alEq(vt, alSym("i64vec")) {
									return xanStAssumeRange(s2, rid, xanI64RawMin(), xanI64RawMax())
								} else {
									return s2
								}
							}()
							return xanVcEvalVecOp(op, alTail(brs), alCons([]any{rid, ek, s3}, acc))
						}(),
					)
				}
			}
		} else if (alEq(op, alSym("i64-vec-set")) ||
			alEq(op, alSym("i32-vec-set")) ||
			alEq(op, alSym("u8-vec-set")) ||
			alEq(op, alSym("f32-vec-set"))) {
			if (!(nargs == 3)) {
				return xanErrCat(alStr(op), " requires 3 args")
			} else {
				vt := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("i64-vec-set"):
						return alSym("i64vec")
					case alSym("i32-vec-set"):
						return alSym("i32vec")
					case alSym("u8-vec-set"):
						return alSym("u8vec")
					default:
						return alSym("f32vec")
					}
				}()
				vId := nth(0, ids)
				iId := nth(1, ids)
				xId := nth(2, ids)
				if (!(alEq(nth(0, ks), vt) && alEq(nth(1, ks), alSym("int")))) {
					return xanErrCat(alStr(op), " type mismatch")
				} else {
					lr := xanStVlen(st, vId)
					lid := alHead(lr)
					s1 := alTail(lr)
					return xanLetOk(
						(r1(xanVcProveLe(s1, xanLinVarC(iId, -1), alCat(alStr(op), " index >= 0"))))(
							r2(
								xanVcProveLe(
									r1,
									xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1)),
									alCat(alStr(op), " index < len"),
								),
							),
							r3(xanVcProveVecElemRange(r2, vt, xId, nth(2, ks))),
						),
						func() any {
							ar := xanStApp(r3, alCat("vset:", alStr(vt)), alCons(alSym("vset"), vt), []any{vId, iId, xId}, vt)
							nid := alHead(ar)
							nlr := xanStVlen(alTail(ar), nid)
							s4 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), xanLinVar(lid)))
							return xanVcEvalVecOp(op, alTail(brs), alCons([]any{nid, vt, s4}, acc))
						}(),
					)
				}
			}
		} else if (alEq(op, alSym("i32-vec-add")) ||
			alEq(op, alSym("f32-vec-add")) ||
			alEq(op, alSym("i32-vec-dot"))) {
			if (!(nargs == 2)) {
				return xanErrCat(alStr(op), " requires 2 args")
			} else {
				vt := func() any { if alEq(op, alSym("f32-vec-add")) { return alSym("f32vec") }; return alSym("i32vec") }()
				aId := nth(0, ids)
				bId := nth(1, ids)
				if (!(alEq(nth(0, ks), vt) && alEq(nth(1, ks), vt))) {
					return xanErrCat(alStr(op), " type mismatch")
				} else {
					la := xanStVlen(st, aId)
					lb := xanStVlen(alTail(la), bId)
					return xanLetOk(
						(er(xanVcProveIntEq(alTail(lb), alHead(la), alHead(lb), alCat(alStr(op), " equal lengths"))))(),
						func() any {
							if alEq(op, alSym("i32-vec-dot")) {
								ar := xanStApp(er, "i32dot", alSym("i32dot"), []any{aId, bId}, alSym("int"))
								return xanVcEvalVecOp(op, alTail(brs), alCons([]any{alHead(ar), alSym("int"), alTail(ar)}, acc))
							} else {
								ar := xanStApp(er, alCat("vadd:", alStr(vt)), alCons(alSym("vadd"), vt), []any{aId, bId}, vt)
								nid := alHead(ar)
								nlr := xanStVlen(alTail(ar), nid)
								s3 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), xanLinVar(alHead(la))))
								return xanVcEvalVecOp(op, alTail(brs), alCons([]any{nid, vt, s3}, acc))
							}
						}(),
					)
				}
			}
		} else if alEq(op, alSym("f32-vec-scale")) {
			if (!(nargs == 2)) {
				return alCons(nil, "f32-vec-scale requires 2 args")
			} else {
				aId := nth(0, ids)
				kId := nth(1, ids)
				if (!(alEq(nth(0, ks), alSym("f32vec")) && alEq(nth(1, ks), alSym("float")))) {
					return alCons(nil, "f32-vec-scale type mismatch (expected f32-vec and f64)")
				} else {
					la := xanStVlen(st, aId)
					ar := xanStApp(alTail(la), "f32scale", alSym("f32scale"), []any{aId, kId}, alSym("f32vec"))
					nid := alHead(ar)
					nlr := xanStVlen(alTail(ar), nid)
					s3 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), xanLinVar(alHead(la))))
					return xanVcEvalVecOp(op, alTail(brs), alCons([]any{nid, alSym("f32vec"), s3}, acc))
				}
			}
		} else if alEq(op, alSym("u8-vec-find")) {
			if (!(nargs == 3)) {
				return alCons(nil, "u8-vec-find requires 3 args")
			} else {
				vId := nth(0, ids)
				bId := nth(1, ids)
				sId := nth(2, ids)
				if (!(alEq(nth(0, ks), alSym("u8vec")) &&
					alEq(nth(1, ks), alSym("int")) &&
					alEq(nth(2, ks), alSym("int")))) {
					return alCons(nil, "u8-vec-find type mismatch")
				} else {
					lr := xanStVlen(st, vId)
					lid := alHead(lr)
					s1 := alTail(lr)
					return xanLetOk(
						(r1(xanVcProveRange(s1, bId, 0, 255, "u8-vec-find byte")))(
							r2(xanVcProveLe(r1, xanLinVarC(sId, -1), "u8-vec-find start >= 0")),
							r3(xanVcProveLe(r2, xanLinSub(xanLinVar(sId), xanLinVar(lid)), "u8-vec-find start <= len")),
						),
						func() any {
							ar := xanStApp(r3, "u8find", alSym("u8find"), []any{vId, bId, sId}, alSym("int"))
							rid := alHead(ar)
							s4 := xanStAddLe(alTail(ar), xanLinAdd(xanLinVarC(rid, -1), xanLinConst(-1)))
							s5 := xanStAddLe(s4, xanLinAdd(xanLinSub(xanLinVar(rid), xanLinVar(lid)), xanLinConst(1)))
							return xanVcEvalVecOp(op, alTail(brs), alCons([]any{rid, alSym("int"), s5}, acc))
						}(),
					)
				}
			}
		} else if (alEq(op, alSym("i64-vec-sum")) ||
			alEq(op, alSym("i32-vec-sum")) ||
			alEq(op, alSym("u8-vec-sum"))) {
			want := func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("i64-vec-sum"):
					return alSym("i64vec")
				case alSym("i32-vec-sum"):
					return alSym("i32vec")
				default:
					return alSym("u8vec")
				}
			}()
			if (!((nargs == 1) && alEq(nth(0, ks), want))) {
				return alCons(nil, alCat(alStr(op), " requires 1 arg of type ", alStr(want)))
			} else {
				vid := nth(0, ids)
				lr := xanStVlen(st, vid)
				lid := alHead(lr)
				ar := xanStApp(
					alTail(lr),
					alCat("vsum:", alStr(want)),
					alCons(alSym("vsum"), want),
					[]any{vid},
					alSym("int"),
				)
				rid := alHead(ar)
				s0 := alTail(ar)
				s1 := func() any {
					if alEq(op, alSym("u8-vec-sum")) {
						return xanStAddLe(xanStAddLe(s0, xanLinVarC(rid, -1)), xanLinSub(xanLinVar(rid), xanLinVarC(lid, 255)))
					} else if alEq(op, alSym("i32-vec-sum")) {
						return xanStAddLe(
							xanStAddLe(s0, xanLinAdd(xanLinVarC(lid, xanI32Min()), xanLinVarC(rid, -1))),
							xanLinSub(xanLinVar(rid), xanLinVarC(lid, xanI32Max())),
						)
					} else {
						return xanStAddLe(
							xanStAddLe(s0, xanLinAdd(xanLinVarC(lid, xanI64RawMin()), xanLinVarC(rid, -1))),
							xanLinSub(xanLinVar(rid), xanLinVarC(lid, xanI64RawMax())),
						)
					}
				}()
				return xanVcEvalVecOp(op, alTail(brs), alCons([]any{rid, alSym("int"), s1}, acc))
			}
		} else {
			return xanErrCat("Unsupported vector op: ", alStr(op))
		}
	}
}

// Symbolically evaluate safe stdlib helpers (map-get-or, get-or, vec-get-or, pvec-get-or, list-head-or, try-parse-lisp),
// checking argument types and fix61 defaults; element results are opaque terms of unvalidated (utd) kind.
func xanVcEvalSafeStdlib(op any, brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		ids := alAt(b, 0)
		ks := alAt(b, 1)
		st := alAt(b, 2)
		nargs := xanProperListLen(ids)
		if (alEq(op, alSym("map-get-or")) || alEq(op, alSym("get-or"))) {
			if (!(nargs == 3)) {
				return xanErrCat(alStr(op), " requires 3 args")
			} else {
				mk := nth(0, ks)
				kk := nth(1, ks)
				dk := nth(2, ks)
				if (!(pairp(mk) && alEq(alHead(mk), alSym("map")) && pairp(alTail(mk)))) {
					return xanErrCat(alStr(op), " requires parameterized (map K V) container")
				} else {
					expKk := alHead(alTail(mk))
					expVk := alTail(alTail(mk))
					if (!(alTruthy(xanKindCompatP(kk, expKk)) && alTruthy(xanKindCompatP(dk, expVk)))) {
						return xanErrCat(alStr(op), " key/default type mismatch")
					} else {
						return xanLetOk(
							(s1(
								func() any {
									if (alEq(dk, alSym("int")) &&
										(alEq(expVk, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(expVk)))) {
										return xanVcProveRange(st, nth(2, ids), xanFxMin(), xanFxMax(), alCat(alStr(op), " default fix61"))
									} else {
										return alCons(true, st)
									}
								}(),
							))(),
							func() any {
								ar := xanStApp(s1, "map-get-or", alSym("map-get-or"), ids, expVk)
								rid := alHead(ar)
								return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{rid, xanUtdKind(expVk), alTail(ar)}, acc))
							}(),
						)
					}
				}
			}
		} else if alEq(op, alSym("vec-get-or")) {
			if (!(nargs == 3)) {
				return alCons(nil, "vec-get-or requires 3 args")
			} else {
				vk := nth(0, ks)
				ik := nth(1, ks)
				dk := nth(2, ks)
				if (!(pairp(vk) && alEq(alHead(vk), alSym("vec")) && alEq(ik, alSym("int")))) {
					return alCons(nil, "vec-get-or requires parameterized (vec T) and i64 index")
				} else {
					ek := alTail(vk)
					if (!(alTruthy(xanKindCompatP(dk, ek)))) {
						return alCons(nil, "vec-get-or default type mismatch")
					} else {
						return xanLetOk(
							(s1(func() any { if (alEq(dk, alSym("int")) && (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) { return xanVcProveRange(st, nth(2, ids), xanFxMin(), xanFxMax(), "vec-get-or default fix61") }; return alCons(true, st) }()))(),
							func() any {
								ar := xanStApp(s1, "vec-get-or", alSym("vec-get-or"), ids, ek)
								rid := alHead(ar)
								return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{rid, xanUtdKind(ek), alTail(ar)}, acc))
							}(),
						)
					}
				}
			}
		} else if alEq(op, alSym("pvec-get-or")) {
			if (!(nargs == 3)) {
				return alCons(nil, "pvec-get-or requires 3 args")
			} else {
				pvk := nth(0, ks)
				ik := nth(1, ks)
				dk := nth(2, ks)
				if (!(pairp(pvk) && alEq(alHead(pvk), alSym("pvec")) && alEq(ik, alSym("int")))) {
					return alCons(nil, "pvec-get-or requires parameterized (pvec T) and i64 index")
				} else {
					ek := alTail(pvk)
					if (!(alTruthy(xanKindCompatP(dk, ek)))) {
						return alCons(nil, "pvec-get-or default type mismatch")
					} else {
						return xanLetOk(
							(s1(func() any { if (alEq(dk, alSym("int")) && (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) { return xanVcProveRange(st, nth(2, ids), xanFxMin(), xanFxMax(), "pvec-get-or default fix61") }; return alCons(true, st) }()))(),
							func() any {
								ar := xanStApp(s1, "pvec-get-or", alSym("pvec-get-or"), ids, ek)
								rid := alHead(ar)
								return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{rid, xanUtdKind(ek), alTail(ar)}, acc))
							}(),
						)
					}
				}
			}
		} else if alEq(op, alSym("list-head-or")) {
			if (!(nargs == 2)) {
				return alCons(nil, "list-head-or requires 2 args")
			} else {
				lk := nth(0, ks)
				dk := nth(1, ks)
				if alEq(lk, alSym("empty-list")) {
					return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{nth(1, ids), dk, st}, acc))
				} else if (pairp(lk) && alEq(alHead(lk), alSym("list"))) {
					ek := alTail(lk)
					if (!(alTruthy(xanKindCompatP(dk, ek)))) {
						return alCons(nil, "list-head-or default type mismatch")
					} else {
						return xanLetOk(
							(s1(func() any { if (alEq(dk, alSym("int")) && (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) { return xanVcProveRange(st, nth(1, ids), xanFxMin(), xanFxMax(), "list-head-or default fix61") }; return alCons(true, st) }()))(),
							func() any {
								ar := xanStApp(s1, "list-head-or", alSym("list-head-or"), ids, ek)
								rid := alHead(ar)
								return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{rid, xanUtdKind(ek), alTail(ar)}, acc))
							}(),
						)
					}
				} else {
					return alCons(nil, "list-head-or requires parameterized (list T) container")
				}
			}
		} else if alEq(op, alSym("try-parse-lisp")) {
			if (!((nargs == 1) && alEq(nth(0, ks), alSym("str")))) {
				return alCons(nil, "try-parse-lisp requires 1 str argument")
			} else {
				ar := xanStApp(st, "try-parse-lisp", alSym("try-parse-lisp"), ids, alSym("vec"))
				rid := alHead(ar)
				return xanVcEvalSafeStdlib(op, alTail(brs), alCons([]any{rid, alSym("vec"), alTail(ar)}, acc))
			}
		} else {
			return xanErrCat("Unsupported safe stdlib op: ", alStr(op))
		}
	}
}

// Extract (ctor-name . field-ids) if a term ID directly denotes an ADT constructor application.
func xanVcCtorInfoOf(tid any, terms any) any {
	if (!(alHas(terms, tid))) {
		return nil
	} else {
		d := alGet(terms, tid)
		if (alEq(alAt(d, 0), alSym("app")) && pairp(alAt(d, 1)) && alEq(alHead(alAt(d, 1)), alSym("ctor"))) {
			return alCons(alTail(alAt(d, 1)), alAt(d, 2))
		} else {
			return nil
		}
	}
}

// Search path term-equality hypotheses to find a known ADT constructor bound to a scrutinee term.
func xanVcFindBoundCtorLoop(sv any, teqs any, terms any) any {
	if (teqs == nil) {
		return nil
	} else {
		p := alHead(teqs)
		other := func() any {
			if (alHead(p) == sv) {
				return alTail(p)
			} else if (alTail(p) == sv) {
				return alHead(p)
			} else {
				return nil
			}
		}()
		if (other == nil) {
			return xanVcFindBoundCtorLoop(sv, alTail(teqs), terms)
		} else {
			ci := xanVcCtorInfoOf(other, terms)
			if (!(ci == nil)) {
				return ci
			} else {
				return xanVcFindBoundCtorLoop(sv, alTail(teqs), terms)
			}
		}
	}
}

// Return the known ADT constructor and field IDs for a scrutinee term from its descriptor or path equalities.
func xanVcFindBoundCtor(sv any, st any) any {
	c0 := xanVcCtorInfoOf(sv, alAt(st, 1))
	if (!(c0 == nil)) {
		return c0
	} else {
		return xanVcFindBoundCtorLoop(sv, alAt(st, 4), alAt(st, 1))
	}
}

// Is a match pattern catch-all-like (_, else, t, a binding variable, or an (or ...) with such an alternative)?
func xanPatWildLikeP(pat any, vmap any) any {
	if (alEq(pat, alSym("_")) || alEq(pat, alSym("else")) || alEq(pat, true)) {
		return true
	} else if (symbolp(pat) && (!(pat == nil))) {
		return (!(alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)))
	} else if (pairp(pat) && alEq(alHead(pat), alSym("or"))) {
		return xanPatsAnyWildLikeP(alTail(pat), vmap)
	} else {
		return nil
	}
}

// Does any pattern in a list look like a catch-all (see xan-pat-wild-like-p)?
func xanPatsAnyWildLikeP(ps any, vmap any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xanPatWildLikeP(alHead(ps), vmap)) {
		return true
	} else {
		return xanPatsAnyWildLikeP(alTail(ps), vmap)
	}
}

// Match an arm against scrutinee (sv, sk0) -> (cons t (vec matched-env-sts fallthrough-sts)) | (cons nil err); a utd
// scrutinee matches on its stripped kind, binders stay utd, and catch-all or t/nil arms on it fail closed.
func xanVcMatchPat(pat any, sv any, sk0 any, env any, st any, genv any, fromOr any, isTop any) any {
	u := xanUtdP(sk0)
	sk := xanStripUtd(sk0)
	if (alTruthy(u) &&
		alTruthy(isTop) &&
		pairp(sk) &&
		(alEq(alHead(sk), alSym("data")) || alEq(alHead(sk), alSym("struct"))) &&
		alTruthy(xanPatWildLikeP(pat, xanGeVmap(genv)))) {
		return alCons(nil, alCat("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: ", alStr(sk)))
	} else if (alTruthy(u) && (alEq(pat, true) || (pat == nil))) {
		return alCons(nil, alCat("Pattern t/nil on an unvalidated value is unmodeled: ", alStr(sk)))
	} else if (alTruthy(u) && (numberp(pat) || stringp(pat))) {
		return alCons(nil, alCat("Literal pattern on an unvalidated value (payload, element or generic field) is unmodeled: ", alStr(sk)))
	} else if alEq(pat, alSym("_")) {
		return alCons(true, []any{[]any{alCons(env, st)}, nil})
	} else if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		vmap := xanGeVmap(genv)
		if (alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
			if (!(pairp(sk) &&
				alEq(alHead(sk), alSym("data")) &&
				alEq(alHead(alTail(sk)), alAt(alGet(vmap, pat), 0)))) {
				return alCons(nil, alCat("ADT pattern '", alStr(pat), "' does not match scrutinee type ", alStr(sk)))
			} else {
				bc := xanVcFindBoundCtor(sv, st)
				if (!(bc == nil)) {
					if alEq(alHead(bc), pat) {
						return alCons(true, []any{[]any{alCons(env, st)}, nil})
					} else {
						return alCons(true, []any{nil, []any{st}})
					}
				} else {
					cr := xanStApp(st, alCat("ctor:", alStr(pat)), alCons(alSym("ctor"), pat), nil, sk)
					cid := alHead(cr)
					s1 := alTail(cr)
					mSt := xanStAddTeq(s1, sv, cid)
					fSt := xanStAddTne(s1, sv, cid)
					return xanLetOk(
						(mp(xanVcPruneStates([]any{mSt}, nil)))(fp(xanVcPruneStates([]any{fSt}, nil))),
						alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
					)
				}
			}
		} else {
			return alCons(true, []any{[]any{alCons(alPut(env, pat, alCons(sv, sk0)), st)}, nil})
		}
	} else if alEq(pat, true) {
		if alEq(sk, alSym("bool")) {
			return xanLetOk(
				(mp(xanVcPruneStates([]any{xanStAddTeq(st, sv, xanStTrueId())}, nil)))(fp(xanVcPruneStates([]any{xanStAddTne(st, sv, xanStTrueId())}, nil))),
				alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
			)
		} else if (alTruthy(isTop) && (!alTruthy(fromOr)) && pairp(sk) && alEq(alHead(sk), alSym("data"))) {
			return alCons(true, []any{[]any{alCons(env, st)}, nil})
		} else {
			return xanErrCat("Pattern 't' is not a valid wildcard for type ", alStr(sk))
		}
	} else if (pat == nil) {
		if alEq(sk, alSym("bool")) {
			return xanLetOk(
				(mp(xanVcPruneStates([]any{xanStAddTeq(st, sv, xanStFalseId())}, nil)))(fp(xanVcPruneStates([]any{xanStAddTne(st, sv, xanStFalseId())}, nil))),
				alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
			)
		} else if alTruthy(xanListKindP(sk)) {
			lr := xanStVlen(st, sv)
			lid := alHead(lr)
			s1 := alTail(lr)
			return xanLetOk(
				(mp(xanVcPruneStates([]any{xanStAddEqInt(s1, xanLinVar(lid))}, nil)))(fp(xanVcPruneStates([]any{xanStAddLe(s1, xanLinAdd(xanLinVarC(lid, -1), xanLinConst(1)))}, nil))),
				alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
			)
		} else {
			return xanErrCat("Pattern 'nil' does not match type ", alStr(sk))
		}
	} else if numberp(pat) {
		if (!(alEq(sk, alSym("int")))) {
			return alCons(nil, alCat("Integer pattern ", alStr(pat), " does not match type ", alStr(sk)))
		} else {
			mSt := xanStAddEqInt(st, xanLinAdd(xanLinVar(sv), xanLinConst((0 - pat))))
			f1 := xanStAddLe(st, xanLinAdd(xanLinVar(sv), xanLinConst((1 + (0 - pat)))))
			f2 := xanStAddLe(st, xanLinAdd(xanLinVarC(sv, -1), xanLinConst((pat + 1))))
			return xanLetOk(
				(mp(xanVcPruneStates([]any{mSt}, nil)))(fp(xanVcPruneStates([]any{f1, f2}, nil))),
				alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
			)
		}
	} else if stringp(pat) {
		if (!(alEq(sk, alSym("str")))) {
			return xanErrCat("String pattern does not match type ", alStr(sk))
		} else {
			lr := xanStLit(st, pat, alSym("str"))
			lid := alHead(lr)
			s1 := alTail(lr)
			return xanLetOk(
				(mp(xanVcPruneStates([]any{xanStAddTeq(s1, sv, lid)}, nil)))(fp(xanVcPruneStates([]any{xanStAddTne(s1, sv, lid)}, nil))),
				alCons(true, []any{xanVcTagEnv(env, mp, nil), fp}),
			)
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		if alEq(hd, alSym("or")) {
			return xanVcMatchOrAlts(alTail(pat), sv, sk0, env, []any{st}, genv, nil)
		} else if alHas(xanGeVmap(genv), hd) {
			vrec := alGet(xanGeVmap(genv), hd)
			dname := alAt(vrec, 0)
			fspecs := alAt(vrec, 2)
			if (!(pairp(sk) && alEq(alHead(sk), alSym("data")) && alEq(alHead(alTail(sk)), dname))) {
				return alCons(nil, alCat("ADT pattern '", alStr(hd), "' does not match scrutinee type ", alStr(sk)))
			} else {
				drec := alGet(xanGeDmap(genv), dname)
				tpBind := xanBindTparams(alAt(drec, 0), alTail(alTail(sk)), map[any]any{})
				fksR := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
				if (alHead(fksR) == nil) {
					return xanErrCat("Could not resolve ADT field types for ", alStr(hd))
				} else {
					fks := alTail(fksR)
					bc := xanVcFindBoundCtor(sv, st)
					if (!(bc == nil)) {
						if alEq(alHead(bc), hd) {
							return xanVcMatchSubpats(alTail(pat), alTail(bc), fks, []any{alCons(env, st)}, nil, genv)
						} else {
							return alCons(true, []any{nil, []any{st}})
						}
					} else {
						ar := xanVcAllocAdtFields(alTail(pat), fks, st, nil)
						fids := alHead(ar)
						s1 := alTail(ar)
						cr := xanStApp(s1, alCat("ctor:", alStr(hd)), alCons(alSym("ctor"), hd), fids, sk)
						cid := alHead(cr)
						s2 := alTail(cr)
						srSv := xanStSizeof(s2, sv)
						s3 := xanVcAddAdtSizeofEq(alHead(srSv), fids, fks, alTail(srSv))
						mSt := xanStAddTeq(s3, sv, cid)
						fSt := xanStAddTne(s2, sv, cid)
						return xanLetOk(
							(mp(xanVcPruneStates([]any{mSt}, nil)))(fp(xanVcPruneStates([]any{fSt}, nil))),
							xanVcMatchSubpats(alTail(pat), fids, fks, xanVcTagEnv(env, mp, nil), fp, genv),
						)
					}
				}
			}
		} else {
			return xanErrCat("Unsupported match pattern: ", alStr(hd))
		}
	} else {
		return alCons(nil, "Unsupported match pattern")
	}
}

// Pair a symbolic environment with every state in a list.
func xanVcTagEnv(env any, sts any, acc any) any {
	if (sts == nil) {
		return reverse(acc)
	} else {
		return xanVcTagEnv(env, alTail(sts), alCons(alCons(env, alHead(sts)), acc))
	}
}

// Resolve formal struct/ADT field type specs into concrete semantic kinds under a type-parameter binding map.
func xanVcFieldKinds(fspecs any, smap any, dmap any, tpBind any, acc any) any {
	if (fspecs == nil) {
		return alCons(true, reverse(acc))
	} else {
		k := xanTypeKind(alTail(alHead(fspecs)), smap, dmap, tpBind)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xanVcFieldKinds(alTail(fspecs), smap, dmap, tpBind, alCons(k, acc))
		}
	}
}

// Allocate fresh symbolic variables for unpacked ADT constructor fields. No range is assumed: payloads are never
// checked by `match` (a forged or generic payload may be a BigInt, float or any other value).
func xanVcAllocAdtFields(pats any, fks any, st any, acc any) any {
	if (fks == nil) {
		return alCons(reverse(acc), st)
	} else {
		fk := alHead(fks)
		ar := xanStAllocFresh(st, []any{alSym("var"), "__adt_f", fk})
		return xanVcAllocAdtFields(alTail(pats), alTail(fks), alTail(ar), alCons(alHead(ar), acc))
	}
}

// Constrain sizeof(ctor) = 1 + sum(sizeof(adt_field_i)) to enable structural termination proofs.
func xanVcAddAdtSizeofEq(svSz any, fids any, fks any, st any) any {
	r := xanVcSumAdtSizes(fids, fks, st, xanLinConst(1))
	return xanStAddEqInt(alTail(r), xanLinSub(xanLinVar(svSz), alHead(r)))
}

// Sum the structural sizeof terms of all ADT-typed fields of a constructor.
func xanVcSumAdtSizes(fids any, fks any, st any, linAcc any) any {
	if (fids == nil) {
		return alCons(linAcc, st)
	} else {
		k := alHead(fks)
		if (pairp(k) && alEq(alHead(k), alSym("data"))) {
			sr := xanStSizeof(st, alHead(fids))
			return xanVcSumAdtSizes(
				alTail(fids),
				alTail(fks),
				alTail(sr),
				xanLinAdd(linAcc, xanLinVar(alHead(sr))),
			)
		} else {
			return xanVcSumAdtSizes(alTail(fids), alTail(fks), st, linAcc)
		}
	}
}

// Match constructor sub-patterns left-to-right against unpacked field IDs, collecting matched and fallthrough states.
func xanVcMatchSubpats(pats any, fids any, fks any, ests any, fsts any, genv any) any {
	if ((pats == nil) || (ests == nil)) {
		return alCons(true, []any{ests, fsts})
	} else {
		return xanLetOk(
			(r(xanVcMatchSubpatOne(alHead(pats), alHead(fids), alHead(fks), ests, genv, nil, fsts)))(),
			xanVcMatchSubpats(alTail(pats), alTail(fids), alTail(fks), alAt(r, 0), alAt(r, 1), genv),
		)
	}
}

// Match one constructor field pattern, expanding nested ADT fields into disjoint variants when refutable.
// The field value is bound as unvalidated (utd): `match` never checks payload types.
func xanVcMatchSubpatOne(pat any, fid any, fk any, ests any, genv any, macc any, facc any) any {
	if (ests == nil) {
		return alCons(true, []any{reverse(macc), facc})
	} else {
		es := alHead(ests)
		env1 := alHead(es)
		st1 := alTail(es)
		needExp := (pairp(fk) &&
			alEq(alHead(fk), alSym("data")) &&
			(!(alTruthy(xanPatIrrefutableP(pat, xanGeVmap(genv))))))
		return xanLetOk(
			(er(func() any { if alTruthy(needExp) { return xanVcExpandAdtSts(fid, fk, []any{st1}, genv, nil) }; return alCons(true, []any{st1}) }()))(sr(xanVcMatchArmSts(pat, fid, xanUtdKind(fk), env1, er, genv, nil, nil, nil))),
			xanVcMatchSubpatOne(
				pat,
				fid,
				fk,
				alTail(ests),
				genv,
				xanRevAppend(alAt(sr, 0), macc),
				xanRevAppend(alAt(sr, 1), facc),
			),
		)
	}
}

// Evaluate (or ...) pattern alternatives sequentially, threading unmatched states to subsequent alternatives.
func xanVcMatchOrAlts(alts any, sv any, sk any, env any, remSts any, genv any, macc any) any {
	if ((alts == nil) || (remSts == nil)) {
		return alCons(true, []any{reverse(macc), remSts})
	} else {
		return xanLetOk(
			(r(xanVcMatchOrStep(alHead(alts), sv, sk, env, remSts, genv, nil, nil)))(),
			xanVcMatchOrAlts(alTail(alts), sv, sk, env, alAt(r, 1), genv, xanRevAppend(alAt(r, 0), macc)),
		)
	}
}

// Match one (or ...) alternative pattern across all remaining unmatched states.
func xanVcMatchOrStep(pat any, sv any, sk any, env any, sts any, genv any, macc any, facc any) any {
	if (sts == nil) {
		return alCons(true, []any{reverse(macc), reverse(facc)})
	} else {
		return xanLetOk(
			(r(xanVcMatchPat(pat, sv, sk, env, alHead(sts), genv, true, nil)))(),
			xanVcMatchOrStep(
				pat,
				sv,
				sk,
				env,
				alTail(sts),
				genv,
				xanRevAppend(alAt(r, 0), macc),
				xanRevAppend(alAt(r, 1), facc),
			),
		)
	}
}

// Expand a data-typed value sv into disjoint variant states so nested ADT matches close cleanly!
func xanVcExpandAdtVariants(vlist any, sv any, sk any, tpBind any, st any, genv any, acc any) any {
	if (vlist == nil) {
		return xanVcPruneStates(reverse(acc), nil)
	} else {
		v := alHead(vlist)
		vn := alHead(v)
		fspecs := alTail(v)
		fkr := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
		if (alHead(fkr) == nil) {
			return xanErrCat("Could not resolve ADT variant field types for ", alStr(vn))
		} else {
			fks := alTail(fkr)
			ar := xanVcAllocAdtFields(fspecs, fks, st, nil)
			fids := alHead(ar)
			s1 := alTail(ar)
			cr := xanStApp(s1, alCat("ctor:", alStr(vn)), alCons(alSym("ctor"), vn), fids, sk)
			cid := alHead(cr)
			s2 := alTail(cr)
			srSv := xanStSizeof(s2, sv)
			s3 := xanVcAddAdtSizeofEq(alHead(srSv), fids, fks, alTail(srSv))
			s4 := xanStAddTeq(s3, sv, cid)
			return xanVcExpandAdtVariants(alTail(vlist), sv, sk, tpBind, st, genv, alCons(s4, acc))
		}
	}
}

// Expand every unexpanded ADT scrutinee state into disjoint variant cases before matching.
func xanVcExpandAdtSts(sv any, sk any, sts any, genv any, acc any) any {
	if (sts == nil) {
		return alCons(true, reverse(acc))
	} else {
		st := alHead(sts)
		if (pairp(sk) &&
			alEq(alHead(sk), alSym("data")) &&
			alHas(xanGeDmap(genv), alHead(alTail(sk))) &&
			(xanVcFindBoundCtor(sv, st) == nil)) {
			drec := alGet(xanGeDmap(genv), alHead(alTail(sk)))
			tpBind := xanBindTparams(alAt(drec, 0), alTail(alTail(sk)), map[any]any{})
			return xanLetOk(
				(er(xanVcExpandAdtVariants(alAt(drec, 1), sv, sk, tpBind, st, genv, nil)))(),
				xanVcExpandAdtSts(sv, sk, alTail(sts), genv, xanRevAppend(er, acc)),
			)
		} else {
			return xanVcExpandAdtSts(sv, sk, alTail(sts), genv, alCons(st, acc))
		}
	}
}

// Check if pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
func xanPatIsCtorRefutP(p any, vmap any, smap any) any {
	if (symbolp(p) && (!(p == nil)) && alHas(vmap, p) && (alAt(alGet(vmap, p), 2) == nil)) {
		return true
	} else if (pairp(p) && alEq(alHead(p), alSym("or"))) {
		return xanPatsAnyCtorRefutP(alTail(p), vmap, smap)
	} else if (pairp(p) && symbolp(alHead(p)) && (alHas(vmap, alHead(p)) || alHas(smap, alHead(p)))) {
		return true
	} else {
		return nil
	}
}

// True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
func xanPatsAnyCtorRefutP(ps any, vmap any, smap any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xanPatIsCtorRefutP(alHead(ps), vmap, smap)) {
		return true
	} else {
		return xanPatsAnyCtorRefutP(alTail(ps), vmap, smap)
	}
}

// Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives.
func xanPrescanNestedPat(pat any, vmap any, smap any, marks any) any {
	if (pairp(pat) && symbolp(alHead(pat)) && (alHas(vmap, alHead(pat)) || alHas(smap, alHead(pat)))) {
		return xanPrescanCtorArgs(alStr(alHead(pat)), alTail(pat), 0, vmap, smap, marks)
	} else {
		return alCons(true, marks)
	}
}

// Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially.
func xanPrescanCtorArg(k any, a any, vmap any, smap any, marks any) any {
	if (pairp(a) && alEq(alHead(a), alSym("or"))) {
		return xanPrescanArgOr(k, alTail(a), vmap, smap, marks)
	} else if (alHas(marks, k) && alTruthy(xanPatWildLikeP(a, vmap))) {
		return alCons(nil, "Nested catch-all sub-pattern on an unvalidated ADT/struct payload is unmodeled; match every constructor explicitly")
	} else {
		return xanLetOk(
			(m1(xanPrescanNestedPat(a, vmap, smap, marks)))(),
			alCons(true, func() any { if alTruthy(xanPatIsCtorRefutP(a, vmap, smap)) { return alPut(m1, k, true) }; return m1 }()),
		)
	}
}

// Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative.
func xanPrescanArgOr(k any, alts any, vmap any, smap any, marks any) any {
	if (!pairp(alts)) {
		return alCons(true, marks)
	} else {
		return xanLetOk(
			(m1(xanPrescanCtorArg(k, alHead(alts), vmap, smap, marks)))(),
			xanPrescanArgOr(k, alTail(alts), vmap, smap, m1),
		)
	}
}

// Walk constructor sub-patterns `args` from left to right, rejecting marked catch-alls and updating `marks`.
func xanPrescanCtorArgs(cname any, args any, idx any, vmap any, smap any, marks any) any {
	if (!pairp(args)) {
		return alCons(true, marks)
	} else {
		k := alCat(cname, alCat(":", alStr(idx)))
		return xanLetOk(
			(m1(xanPrescanCtorArg(k, alHead(args), vmap, smap, marks)))(),
			xanPrescanCtorArgs(cname, alTail(args), alWrap((idx + 1)), vmap, smap, m1),
		)
	}
}

// Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives.
func xanPrescanTopPat(pat any, sk any, utdAdtP any, vmap any, smap any, marks any) any {
	if (pairp(pat) && alEq(alHead(pat), alSym("or"))) {
		return xanPrescanTopOr(alTail(pat), sk, utdAdtP, vmap, smap, marks)
	} else if (alTruthy(utdAdtP) && alTruthy(xanPatWildLikeP(pat, vmap))) {
		return alCons(nil, alCat("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: ", alStr(sk)))
	} else if ((alLen(marks) > 0) && alTruthy(xanPatWildLikeP(pat, vmap))) {
		return alCons(nil, "Catch-all match arm after a nested ADT/struct payload pattern is unmodeled (forged payload fallthrough); match every constructor explicitly")
	} else {
		return xanPrescanNestedPat(pat, vmap, smap, marks)
	}
}

// Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed.
func xanPrescanTopOr(alts any, sk any, utdAdtP any, vmap any, smap any, marks any) any {
	if (!pairp(alts)) {
		return alCons(true, marks)
	} else {
		return xanLetOk(
			(m1(xanPrescanTopPat(alHead(alts), sk, utdAdtP, vmap, smap, marks)))(),
			xanPrescanTopOr(alTail(alts), sk, utdAdtP, vmap, smap, m1),
		)
	}
}

// Pre-scan ALL clauses of a match before state-reduction short-circuiting so V-05 rejects:
// (1) any catch-all arm on an unvalidated ADT/struct scrutinee (even trailing after exhaustive constructors), and
// (2) any catch-all arm (outer, nested, or later inside an `(or ...)`) following a refutable nested ADT/struct pattern.
func xanVcPrescanMatchUtd(cls any, sk any, utdAdtP any, vmap any, smap any, marks any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, "Malformed match clause")
		} else {
			return xanLetOk(
				(marks2(xanPrescanTopPat(alAt(sr, 1), sk, utdAdtP, vmap, smap, marks)))(),
				xanVcPrescanMatchUtd(alTail(cls), sk, utdAdtP, vmap, smap, marks2),
			)
		}
	}
}

// Match arm dispatcher across all clauses (pre-scans all arms for V-05 soundness, then expands ADT scrutinee!)
func xanVcEvalMatchClauses(cls any, sv any, sk any, env any, sts any, covAdts any, genv any, expK any, accBrs any) any {
	bk := xanStripUtd(sk)
	utdAdtP := alAnd(
		xanUtdP(sk),
		func() any {
			return (pairp(bk) && (alEq(alHead(bk), alSym("data")) || alEq(alHead(bk), alSym("struct"))))
		},
	)
	isAdt := (pairp(bk) && alEq(alHead(bk), alSym("data")))
	return xanLetOk(
		(_chk(xanVcPrescanMatchUtd(cls, bk, utdAdtP, xanGeVmap(genv), xanGeSmap(genv), map[any]any{})))(
			ests(
				func() any {
					if (alTruthy(isAdt) &&
						(!(alTruthy(xanEvCtorTermP(sv, alHead(sts))) && alTruthy(xanEvPatsFlatP(cls, xanGeVmap(genv)))))) {
						return xanStEventList(sts, xanEvMatchKind(cls, xanGeVmap(genv), alHead(sts)), []any{sv}, nil)
					} else {
						return alCons(true, sts)
					}
				}(),
			),
		),
		xanLetOk(
			(er(func() any { if alTruthy(isAdt) { return xanVcExpandAdtSts(sv, bk, ests, genv, nil) }; return alCons(true, ests) }()))(),
			xanVcEvalMatchClausesLoop(cls, sv, sk, env, er, covAdts, genv, expK, accBrs),
		),
	)
}

// Record or justify one trap event on every state of a list.
func xanStEventList(sts any, kind any, tids any, acc any) any {
	if (sts == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(s1(xanStEvent(alHead(sts), kind, tids)))(),
			xanStEventList(alTail(sts), kind, tids, alCons(s1, acc)),
		)
	}
}

// Canonical arity-check shape of a match pattern: binders become `_` (they never trap), constructor heads and
// literals stay, so matches differing only in binder names share one trap-event kind.
func xanEvPatShape(pat any, vmap any) any {
	if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		if (alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
			return pat
		} else {
			return alSym("_")
		}
	} else if (pairp(pat) && alTruthy(xanProperListP(pat)) && (!(alEq(alHead(pat), alSym("quote"))))) {
		return alCons(alHead(pat), xanListMap(
			func(p any) any {
				return xanEvPatShape(p, vmap)
			},
			alTail(pat),
		))
	} else {
		return pat
	}
}

// Is term sv an ADT constructor application built on this path (a freshly constructed, well-formed value)?
func xanEvCtorTermP(sv any, st any) any {
	d := alGet(alAt(st, 1), sv)
	return ((!(d == nil)) &&
		alEq(alAt(d, 0), alSym("app")) &&
		pairp(alAt(d, 1)) &&
		alEq(alHead(alAt(d, 1)), alSym("ctor")))
}

// Is a canonical pattern shape flat: a top-level constructor (or `_`) whose arguments are only `_` or literals, so
// matching it checks just the scrutinee's own tag/arity and never inspects a payload?
func xanEvPatFlatP(sh any, top any) any {
	if alEq(sh, alSym("_")) {
		return true
	} else if ((sh == nil) || alEq(sh, true) || numberp(sh) || stringp(sh)) {
		return true
	} else if symbolp(sh) {
		return top
	} else if (alTruthy(top) && pairp(sh) && alEq(alHead(sh), alSym("or"))) {
		return xanListAllP(
			func(x any) any {
				return xanEvPatFlatP(x, true)
			},
			alTail(sh),
		)
	} else if (alTruthy(top) && pairp(sh) && symbolp(alHead(sh)) && (!(alEq(alHead(sh), alSym("quote"))))) {
		return xanListAllP(
			func(x any) any {
				return xanEvPatFlatP(x, nil)
			},
			alTail(sh),
		)
	} else {
		return nil
	}
}

// Are all clause patterns flat (see xan-ev-pat-flat-p)?
func xanEvPatsFlatP(cls any, vmap any) any {
	return xanListAllP(
		func(cl any) any {
			return xanEvPatFlatP(xanEvPatShape(alAt(xanSplitMatchClause(cl), 1), vmap), true)
		},
		cls,
	)
}

// Trap-event kind of an ADT match: the clause pattern shapes; a `:when` guard decides which later arm runs its checks,
// so a guarded match gets a site-unique kind that no other evaluation can justify (fail closed).
func xanEvMatchKind(cls any, vmap any, st any) any {
	if alTruthy(xanListAnyP(
		func(cl any) any {
			return alAt(xanSplitMatchClause(cl), 2)
		},
		cls,
	)) {
		return alCons(alSym("match-guarded"), alAt(st, 0))
	} else {
		return alCons(alSym("match"), formatSexp(
			xanListMap(
				func(cl any) any {
					return xanEvPatShape(alAt(xanSplitMatchClause(cl), 1), vmap)
				},
				cls,
			),
		))
	}
}

// Retype a matched-ADT branch returning a known constructor `vn` from `(data D s1..sn)` to `exp-k = (data D t1..tn)`
// when `vn`'s instantiated field kinds are identical under both parameter lists (e.g. `(Err e)` / `(None)` short-circuit).
func xanVcRetypeCtorBrs(brs any, expK any, genv any, acc any) any {
	if (brs == nil) {
		return reverse(acc)
	} else {
		b := alHead(brs)
		rid := alAt(b, 0)
		rk := alAt(b, 1)
		st := alAt(b, 2)
		bk := xanStripUtd(rk)
		ek := xanStripUtd(expK)
		b2 := func() any {
			if (pairp(bk) &&
				alEq(alHead(bk), alSym("data")) &&
				pairp(ek) &&
				alEq(alHead(ek), alSym("data")) &&
				alEq(alHead(alTail(bk)), alHead(alTail(ek))) &&
				(!(alEqual(bk, ek)))) {
				ci := xanVcFindBoundCtor(rid, st)
				if (ci == nil) {
					return b
				} else {
					vn := alHead(ci)
					drec := alGet(xanGeDmap(genv), alHead(alTail(bk)))
					vrec := func() any { if (drec == nil) { return nil }; return assoc(vn, alAt(drec, 1)) }()
					if (vrec == nil) {
						return b
					} else {
						fspecs := alTail(vrec)
						tpB := xanBindTparams(alAt(drec, 0), alTail(alTail(bk)), map[any]any{})
						tpE := xanBindTparams(alAt(drec, 0), alTail(alTail(ek)), map[any]any{})
						fkb := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpB, nil)
						fke := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpE, nil)
						if (alTruthy(alHead(fkb)) && alTruthy(alHead(fke)) && alEqual(alTail(fkb), alTail(fke))) {
							return []any{rid, func() any { if alTruthy(xanUtdP(rk)) { return xanUtdKind(ek) }; return ek }(), st}
						} else {
							return b
						}
					}
				}
			} else {
				return b
			}
		}()
		return xanVcRetypeCtorBrs(alTail(brs), expK, genv, alCons(b2, acc))
	}
}

// Walk match clauses, evaluating :when guards and bodies on matched states and failing on reachable fallthrough.
func xanVcEvalMatchClausesLoop(cls any, sv any, sk any, env any, sts any, covAdts any, genv any, expK any, accBrs any) any {
	if (sts == nil) {
		return alCons(true, reverse(accBrs))
	} else if (cls == nil) {
		return alCons(nil, "Match error: reachable non-exhaustive fallthrough in verified function")
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, "Malformed match clause")
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body := alAt(sr, 4)
			return xanLetOk(
				(mr(xanVcMatchArmSts(pat, sv, sk, env, sts, genv, true, nil, nil)))(),
				func() any {
					mEsts := alAt(mr, 0)
					fSts := alAt(mr, 1)
					return xanLetOk(
						(gr(func() any { if alTruthy(hasg) { return xanVcEvalGuardEsts(guard, mEsts, genv, nil, nil) }; return alCons(true, alCons(mEsts, nil)) }()))(),
						func() any {
							runEsts := alHead(gr)
							gfailSts := alTail(gr)
							return xanLetOk(
								(br0(xanVcEvalOverEsts(body, runEsts, genv, expK, nil)))(),
								func() any {
									br := func() any { if (expK == nil) { return br0 }; return xanVcRetypeCtorBrs(br0, expK, genv, nil) }()
									nextSts := xanAppendFast(fSts, gfailSts)
									cv := func() any { if alTruthy(hasg) { return nil }; return xanPatTopCtorCovered(pat, xanGeVmap(genv)) }()
									ncov := func() any { if (cv == nil) { return covAdts }; return alPut(covAdts, cv, true) }()
									return xanVcEvalMatchClausesLoop(
										alTail(cls),
										sv,
										sk,
										env,
										nextSts,
										ncov,
										genv,
										expK,
										xanRevAppend(br, accBrs),
									)
								}(),
							)
						}(),
					)
				}(),
			)
		}
	}
}

// Match a single clause's top-level pattern against every currently surviving fallthrough state.
func xanVcMatchArmSts(pat any, sv any, sk any, env any, sts any, genv any, isTop any, macc any, facc any) any {
	if (sts == nil) {
		return alCons(true, []any{reverse(macc), reverse(facc)})
	} else {
		return xanLetOk(
			(r(xanVcMatchPat(pat, sv, sk, env, alHead(sts), genv, nil, isTop)))(),
			xanVcMatchArmSts(
				pat,
				sv,
				sk,
				env,
				alTail(sts),
				genv,
				isTop,
				xanRevAppend(alAt(r, 0), macc),
				xanRevAppend(alAt(r, 1), facc),
			),
		)
	}
}

// Split pattern-matched (env . state) pairs across a :when guard into guard-true and guard-false paths.
func xanVcEvalGuardEsts(guard any, ests any, genv any, tacc any, facc any) any {
	if (ests == nil) {
		return alCons(true, alCons(reverse(tacc), reverse(facc)))
	} else {
		es := alHead(ests)
		env1 := alHead(es)
		st1 := alTail(es)
		return xanLetOk(
			(r(xanVcEvalCond(guard, env1, st1, genv)))(),
			xanVcEvalGuardEsts(
				guard,
				alTail(ests),
				genv,
				xanRevAppend(xanVcTagEnv(env1, alHead(r), nil), tacc),
				xanRevAppend(alTail(r), facc),
			),
		)
	}
}

// Termination & Decreases Measure Verification on Self-Recursive Calls
func xanVcEvalMeasureExpr(mexpr any, env any, st any, genv any) any {
	return xanLetOk(
		(er(xanVcEval(mexpr, env, st, genv, nil)))(),
		func() any {
			if (!(xanProperListLen(er) == 1)) {
				return alCons(nil, "decreases measure must be deterministic (single branch)")
			} else {
				b := alHead(er)
				id := alAt(b, 0)
				k := alAt(b, 1)
				s1 := alAt(b, 2)
				if alEq(k, alSym("int")) {
					return alCons(true, alCons(id, s1))
				} else if (alEq(k, alSym("i64vec")) ||
					alEq(k, alSym("i32vec")) ||
					alEq(k, alSym("u8vec")) ||
					alEq(k, alSym("f32vec")) ||
					alTruthy(xanListKindP(k))) {
					lr := xanStVlen(s1, id)
					return alCons(true, alCons(alHead(lr), alTail(lr)))
				} else if (pairp(k) && alEq(alHead(k), alSym("data"))) {
					sr := xanStSizeof(s1, id)
					return alCons(true, alCons(alHead(sr), alTail(sr)))
				} else {
					return alCons(nil, alCat("Unsupported decreases measure type: ", alStr(k)))
				}
			}
		}(),
	)
}

// Evaluate all expressions in a (decreases ...) tuple into non-negative integer measure term IDs.
func xanVcEvalMeasures(decs any, env any, st any, genv any, acc any) any {
	if (decs == nil) {
		return alCons(true, alCons(reverse(acc), st))
	} else {
		return xanLetOk(
			(r(xanVcEvalMeasureExpr(alHead(decs), env, st, genv)))(),
			xanVcEvalMeasures(alTail(decs), env, alTail(r), genv, alCons(alHead(r), acc)),
		)
	}
}

// Build lexicographic strict decrease negated states:
// Must prove: all cur_j >= 0, all arg_j >= 0, AND (arg_0 < cur_0 \/ (arg_0 = cur_0 /\ arg_1 < cur_1) \/ ...)
func xanVcProveAllNonneg(ids any, st any, desc any) any {
	if (ids == nil) {
		return alCons(true, st)
	} else {
		return xanLetOk(
			(r(xanVcProveLe(st, xanLinVarC(alHead(ids), -1), alCat(desc, " >= 0"))))(),
			xanVcProveAllNonneg(alTail(ids), r, desc),
		)
	}
}

// V-06: the compiled `decreases` check traps unless every int measure is >= 0 on entry, so prove that under the
// requires for recursive and non-recursive functions alike (list/vector lengths and ADT sizes are never negative).
func xanVcProveEntryMeasures(decs any, env any, st any, genv any, nm any) any {
	if (decs == nil) {
		return alCons(true, st)
	} else {
		return xanLetOk(
			(er(xanVcEval(alHead(decs), env, st, genv, nil)))(),
			func() any {
				if (!(xanProperListLen(er) == 1)) {
					return alCons(nil, "decreases measure must be deterministic (single branch)")
				} else {
					b := alHead(er)
					id := alAt(b, 0)
					k := alAt(b, 1)
					s1 := alAt(b, 2)
					if alEq(k, alSym("int")) {
						return xanLetOk(
							(s2(xanVcProveLe(s1, xanLinVarC(id, -1), alCat("decreases measure >= 0 on entry to ", alStr(nm)))))(),
							xanVcProveEntryMeasures(alTail(decs), env, s2, genv, nm),
						)
					} else {
						return xanVcProveEntryMeasures(alTail(decs), env, s1, genv, nm)
					}
				}
			}(),
		)
	}
}

// Preserve updated VC and certificate counters from a sub-proof without leaking temporary path hypotheses.
func xanStWithCounts(st any, nVc any, nCert any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alAt(st, 5),
		nVc,
		nCert,
		xanStEvs(st),
		xanStMode(st),
	}
}

// Lex decrease check: cur-ids and arg-ids (non-empty same length).
// To prove (a0 < c0 \/ (a0 = c0 /\ rest)):
// Refute (a0 > c0) AND refute (a0 = c0 /\ ~rest), NEVER leaking temporary a0 = c0 into returned state!
func xanVcProveLexDec(curIds any, argIds any, st any) any {
	if (curIds == nil) {
		return alCons(nil, "Verification failed: decreases measure did not strictly decrease")
	} else {
		c0 := alHead(curIds)
		a0 := alHead(argIds)
		return xanLetOk(
			(st1(xanVcProveLe(st, xanLinSub(xanLinVar(a0), xanLinVar(c0)), "decreases measure <= previous")))(),
			func() any {
				stEq := xanStAddEqInt(st1, xanLinSub(xanLinVar(a0), xanLinVar(c0)))
				if (alTail(curIds) == nil) {
					dr := xanStCheckDead(stEq)
					if alEq(alHead(dr), alSym("dead")) {
						return alCons(true, xanStBumpVc(st1, 1, 1))
					} else if alEq(alHead(dr), alSym("kernel-err")) {
						return alCons(nil, alTail(dr))
					} else {
						return alCons(nil, "Verification failed: decreases measure not strictly smaller")
					}
				} else {
					return xanLetOk(
						(r2(xanVcProveLexDec(alTail(curIds), alTail(argIds), stEq)))(),
						alCons(true, xanStWithCounts(st1, alAt(r2, 6), alAt(r2, 7))),
					)
				}
			}(),
		)
	}
}

// Collect entry and recursive-call sizeof term IDs for all ADT parameters in fixed parameter order.
func xanVcCollectAdtSizes(adtPs any, argIds any, st any, cAcc any, aAcc any) any {
	if (adtPs == nil) {
		return []any{reverse(cAcc), reverse(aAcc), st}
	} else {
		p := alHead(adtPs)
		pidx := alHead(p)
		pvid := alTail(p)
		avid := nth(pidx, argIds)
		sr1 := xanStSizeof(st, pvid)
		sr2 := xanStSizeof(alTail(sr1), avid)
		return xanVcCollectAdtSizes(
			alTail(adtPs),
			argIds,
			alTail(sr2),
			alCons(alHead(sr1), cAcc),
			alCons(alHead(sr2), aAcc),
		)
	}
}

// Structural ADT termination: FIXED global lexicographic order over (sizeof(adt_0), ..., sizeof(adt_{k-1})).
// Every sizeof(t) >= 1 >= 0, so lex order over Nat^k is strictly well-founded across all call sites!
func xanVcProveAdtDec(adtPs any, argIds any, st any) any {
	if (adtPs == nil) {
		return alCons(nil, "Verification failed: recursive call requires (decreases ...) or ADT structural param")
	} else {
		sv := xanVcCollectAdtSizes(adtPs, argIds, st, nil, nil)
		cids := alAt(sv, 0)
		aids := alAt(sv, 1)
		st1 := alAt(sv, 2)
		return xanVcProveLexDec(cids, aids, st1)
	}
}

// Return true if any type expression in a list mentions a symbol from tps.
func xanTypeListHasTparamP(xs any, tps any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xanTypeHasTparamP(alHead(xs), tps)) {
		return true
	} else {
		return xanTypeListHasTparamP(alTail(xs), tps)
	}
}

// Return true if a type expression mentions any function type parameter from tps (recursively).
func xanTypeHasTparamP(ty any, tps any) any {
	if (tps == nil) {
		return nil
	} else if symbolp(ty) {
		return (!(member(ty, tps) == nil))
	} else if (pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		s := stringDowncase(alStr(alHead(ty)))
		if (alEq(hd, alSym("__xan_nom")) || alEqual(s, "struct")) {
			return nil
		} else if (alEqual(s, "fn") &&
			((xanProperListLen(ty) == 3) || (xanProperListLen(ty) == 4)) &&
			alTruthy(xanProperListP(alHead(alTail(ty))))) {
			return alOr(
				xanTypeListHasTparamP(alHead(alTail(ty)), tps),
				func() any {
					return xanTypeHasTparamP(nth(2, ty), tps)
				},
			)
		} else {
			return xanTypeListHasTparamP(alTail(ty), tps)
		}
	} else {
		return nil
	}
}

// Apply per-slot utd wrapping to a polymorphic (values ...) return kind for slots mentioning tps.
func xanMarkPolyRetList(rawTys any, instKs any, tps any, acc any) any {
	if ((rawTys == nil) || (instKs == nil)) {
		return reverse(acc)
	} else {
		return xanMarkPolyRetList(
			alTail(rawTys),
			alTail(instKs),
			tps,
			alCons(xanMarkPolyRetKind(alHead(rawTys), alHead(instKs), tps), acc),
		)
	}
}

// Return true if any semantic kind in a list contains an abstract (tparam . sym) kind.
func xanKindListHasTparamP(ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xanKindHasTparamP(alHead(ks))) {
		return true
	} else {
		return xanKindListHasTparamP(alTail(ks))
	}
}

// Return true if a semantic kind contains an abstract (tparam . sym) kind.
func xanKindHasTparamP(k any) any {
	if (!pairp(k)) {
		return nil
	} else if alEq(alHead(k), alSym("tparam")) {
		return true
	} else if (alEq(alHead(k), alSym("utd")) ||
		alEq(alHead(k), alSym("list")) ||
		alEq(alHead(k), alSym("vec")) ||
		alEq(alHead(k), alSym("pvec")) ||
		alEq(alHead(k), alSym("opt")) ||
		alEq(alHead(k), alSym("pid"))) {
		return xanKindHasTparamP(alTail(k))
	} else if (alEq(alHead(k), alSym("tuple")) ||
		alEq(alHead(k), alSym("values")) ||
		alEq(alHead(k), alSym("union"))) {
		return xanKindListHasTparamP(alTail(k))
	} else if (alEq(alHead(k), alSym("map")) || alEq(alHead(k), alSym("pair"))) {
		return alOr(
			xanKindHasTparamP(alHead(alTail(k))),
			func() any {
				return xanKindHasTparamP(alTail(alTail(k)))
			},
		)
	} else if alEq(alHead(k), alSym("fn")) {
		return alOr(
			xanKindListHasTparamP(alHead(alTail(k))),
			func() any {
				return xanKindHasTparamP(alTail(alTail(k)))
			},
		)
	} else if alEq(alHead(k), alSym("fn-eff")) {
		return alOr(
			xanKindListHasTparamP(alHead(alTail(alTail(k)))),
			func() any {
				return xanKindHasTparamP(alTail(alTail(alTail(k))))
			},
		)
	} else if (alEq(alHead(k), alSym("struct")) || alEq(alHead(k), alSym("data"))) {
		return xanKindListHasTparamP(alTail(alTail(k)))
	} else {
		return nil
	}
}

// Mark instantiated return kinds (and individual (values ...) slots) mentioning unguarded type parameters as utd (C6).
func xanMarkPolyRetKind(rawRt any, instK any, tps any) any {
	if (tps == nil) {
		return instK
	} else if (alTruthy(xanValuesKindP(instK)) &&
		pairp(rawRt) &&
		symbolp(alHead(rawRt)) &&
		alEqual(stringDowncase(alStr(alHead(rawRt))), "values")) {
		return alCons(alSym("values"), xanMarkPolyRetList(alTail(rawRt), alTail(instK), tps, nil))
	} else if (alTruthy(xanTypeHasTparamP(rawRt, tps)) && (!alTruthy(xanKindHasTparamP(instK)))) {
		return xanUtdKind(instK)
	} else {
		return instK
	}
}

// Bind callee params to argument ids/kinds: a guarded scalar/non-bool/non-opt/non-tuple param (gs flag) binds an
// unvalidated argument with the formal kind; polymorphic, bool, (? T), and tuple params keep their actual kind.
func xanVcBindCallEnv(pnames any, aids any, aks any, pks any, gs any, env any) any {
	if (pnames == nil) {
		return env
	} else {
		ak := alHead(aks)
		pk := alHead(pks)
		bk := func() any {
			if (alTruthy(xanUtdP(ak)) &&
				alTruthy(alHead(gs)) &&
				(!(pk == nil)) &&
				(!alTruthy(xanBoolOrOptBoolP(pk))) &&
				(!alTruthy(xanOptKindP(pk))) &&
				(!alTruthy(xanUnionKindP(pk))) &&
				(!alTruthy(xanTupleKindP(pk)))) {
				return pk
			} else {
				return ak
			}
		}()
		return xanVcBindCallEnv(
			alTail(pnames),
			alTail(aids),
			alTail(aks),
			alTail(pks),
			alTail(gs),
			alPut(env, alHead(pnames), alCons(alHead(aids), bk)),
		)
	}
}

// Per-parameter validation flags of a signature (xan-vc-bind-call-env, xan-vc-guard-int-args): a parameter mentioning a
// function type parameter is never trusted as its formal kind, since its guard checks only the outer shape.
func xanSigParamGuards(sig any) any {
	tps := alAt(sig, 8)
	ptys := alAt(sig, 9)
	if (tps == nil) {
		return xanRepeatKind(xanProperListLen(alAt(sig, 0)), true, nil)
	} else {
		return xanListMap(
			func(pt any) any {
				return (!(alTruthy(xanTypeHasTparamP(pt, tps))))
			},
			ptys,
		)
	}
}

// Per-parameter runtime-guard flags of a signature for xan-vc-contract-guard-check: the compiler emits an entry guard for
// every parameter whose declared type has a checked code (xan-field-type-guarded-p mirrors xa-norm-type-in), so a
// polymorphic `(list a)`, `(vec a)`, `(G a)`, `(tuple a i64)`, `(map k v)`, `(pair a b)` or `(fn (a) b)` parameter is
// guarded too; only a bare type parameter, `any`, `bool` and their `(? T)` forms are not.
func xanSigParamGuardedP(sig any) any {
	tps := alAt(sig, 8)
	ptys := alAt(sig, 9)
	if (tps == nil) {
		return xanRepeatKind(xanProperListLen(alAt(sig, 0)), true, nil)
	} else {
		return xanListMap(
			func(pt any) any {
				return xanFieldTypeGuardedP(pt, tps)
			},
			ptys,
		)
	}
}

// Does a signature's return type mention any function type parameter (unguarded polymorphic return, C6)?
func xanSigRetBareTparamP(sig any) any {
	return xanTypeHasTparamP(alAt(sig, 10), alAt(sig, 8))
}

// Trap-event kind of a runtime return/field guard check: fix61 for i64, else the guarded kind's printed form.
func xanEvGuardKind(k any) any {
	if alEq(k, alSym("int")) {
		return alSym("fix")
	} else {
		return alCons(alSym("ret"), formatSexp(k))
	}
}

// Apply an inlined callee's runtime return guard to its result branches: an unvalidated result of a guarded concrete
// non-values/non-bool/non-opt/non-tuple kind is validated by the return guard (a trap event); unguarded, values, bool,
// (? T) and tuple results, and every result inside a contract (mode 'off, where no guard runs), stay utd.
func xanVcGuardRetBrs(brs any, retK any, guarded any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		k := alAt(b, 1)
		effRet := xanUnwrapSingleVal(retK)
		if (alTruthy(guarded) &&
			(!alTruthy(xanValuesKindP(retK))) &&
			alTruthy(xanUtdP(k)) &&
			(!(alEq(xanStMode(alAt(b, 2)), alSym("off")))) &&
			(!alTruthy(xanBoolOrOptBoolP(effRet))) &&
			(!alTruthy(xanOptKindP(effRet))) &&
			(!alTruthy(xanUnionKindP(effRet))) &&
			(!alTruthy(xanTupleKindP(effRet))) &&
			alTruthy(xanKindCompatP(alTail(k), effRet))) {
			return xanLetOk(
				(se(xanStEvent(alAt(b, 2), xanEvGuardKind(effRet), []any{alAt(b, 0)})))(),
				xanVcGuardRetBrs(
					alTail(brs),
					retK,
					guarded,
					alCons([]any{
						alAt(b, 0),
						effRet,
						func() any { if alEq(effRet, alSym("int")) { return xanStAssumeRange(se, alAt(b, 0), xanFxMin(), xanFxMax()) }; return se }(),
					}, acc),
				),
			)
		} else {
			return xanVcGuardRetBrs(alTail(brs), retK, guarded, alCons(b, acc))
		}
	}
}

// Verify call argument count and kind compatibility against a function or constructor signature; the callee's
// or constructor's runtime guard re-validates an unvalidated (utd) argument's top-level shape.
func xanVcCheckArgKinds(aks any, pkinds any, fnNm any) any {
	if ((aks == nil) && (pkinds == nil)) {
		return alCons(true, nil)
	} else if ((aks == nil) || (pkinds == nil)) {
		return xanErrCat("Arity mismatch in call to ", alStr(fnNm))
	} else if (!(alTruthy(xanKindGuardCompatP(alHead(aks), alHead(pkinds), true)))) {
		return alCons(nil, alCat("Type mismatch in call to ", alStr(fnNm), ": expected ", alStr(alHead(pkinds)), ", got ", alStr(alHead(aks))))
	} else {
		return xanVcCheckArgKinds(alTail(aks), alTail(pkinds), fnNm)
	}
}

// Constant vector literals #(...) / (__xa_vec_lit ...) have kind 'vec and exact length n.
// Elements can be heterogeneous quoted datums, so do NOT assert element types.
func xanVcEvalVecLit(st any, n any) any {
	ar := xanStAllocFresh(st, []any{alSym("var"), "__vec_lit", alSym("vec")})
	vid := alHead(ar)
	lr := xanStVlen(alTail(ar), vid)
	s2 := xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - n))))
	return alCons(true, []any{[]any{vid, alSym("vec"), s2}})
}

// Evaluate one quoted datum inside a vector literal against an expected tuple slot kind.
func xanVcEvalVecLitDatum(el any, ek any, st any) any {
	if numberp(el) {
		cr := xanStIntConst(st, el)
		id := alHead(cr)
		s1 := alTail(cr)
		if (!(alTruthy(xanKindCompatP(alSym("int"), ek)))) {
			return alCons(nil, alCat("Tuple literal element type mismatch: expected ", alStr(ek), ", got int"))
		} else {
			return xanLetOk(
				(s2(func() any { if (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek))) { return xanVcProveRange(s1, id, xanFxMin(), xanFxMax(), "tuple literal i64 element fix61") }; return alCons(true, s1) }()))(),
				alCons(true, alCons(id, s2)),
			)
		}
	} else if stringp(el) {
		if (!(alTruthy(xanKindCompatP(alSym("str"), ek)))) {
			return alCons(nil, alCat("Tuple literal element type mismatch: expected ", alStr(ek), ", got str"))
		} else {
			ar := xanStLit(st, el, alSym("str"))
			lr := xanStVlen(alTail(ar), alHead(ar))
			s2 := xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - alLen(el)))))
			return alCons(true, alCons(alHead(ar), s2))
		}
	} else if alEq(el, true) {
		if (!(alTruthy(xanKindCompatP(alSym("bool"), ek)))) {
			return alCons(nil, alCat("Tuple literal element type mismatch: expected ", alStr(ek), ", got bool"))
		} else {
			return alCons(true, alCons(xanStTrueId(), st))
		}
	} else if (el == nil) {
		if alTruthy(xanListKindP(ek)) {
			ar := xanStLit(st, nil, ek)
			lr := xanStVlen(alTail(ar), alHead(ar))
			s2 := xanStAddEqInt(alTail(lr), xanLinVar(alHead(lr)))
			return alCons(true, alCons(alHead(ar), s2))
		} else if alTruthy(xanOptKindP(ek)) {
			ar := xanStLit(st, nil, ek)
			return alCons(true, alCons(alHead(ar), alTail(ar)))
		} else if alEq(ek, alSym("bool")) {
			return alCons(true, alCons(xanStFalseId(), st))
		} else {
			return alCons(nil, alCat("Tuple literal element type mismatch: expected ", alStr(ek), ", got nil"))
		}
	} else if symbolp(el) {
		if (!(alTruthy(xanKindCompatP(alSym("sym"), ek)))) {
			return alCons(nil, alCat("Tuple literal element type mismatch: expected ", alStr(ek), ", got sym"))
		} else {
			ar := xanStLit(st, el, alSym("sym"))
			return alCons(true, alCons(alHead(ar), alTail(ar)))
		}
	} else if vecp(el) {
		return xanLetOk(
			(brs(xanVcEvalVecLitTyped(st, xanVecToList(el), ek)))(),
			func() any {
				b := alHead(brs)
				if (!(alTruthy(xanKindCompatP(alAt(b, 1), ek)))) {
					return alCons(nil, alCat("Tuple literal nested vector mismatch: expected ", alStr(ek), ", got ", alStr(alAt(b, 1))))
				} else {
					return alCons(true, alCons(alAt(b, 0), alAt(b, 2)))
				}
			}(),
		)
	} else {
		return alCons(nil, "Unsupported datum in tuple vector literal")
	}
}

// Check all quoted elements of a vector literal against expected tuple element kinds.
func xanVcEvalTupleLitElems(els any, eks any, st any, acc any) any {
	if ((els == nil) && (eks == nil)) {
		return alCons(true, alCons(reverse(acc), st))
	} else if ((els == nil) || (eks == nil)) {
		return alCons(nil, "Tuple literal arity mismatch")
	} else {
		return xanLetOk(
			(r(xanVcEvalVecLitDatum(alHead(els), alHead(eks), st)))(),
			xanVcEvalTupleLitElems(alTail(els), alTail(eks), alTail(r), alCons(alHead(r), acc)),
		)
	}
}

// Evaluate a vector literal against an optional expected tuple kind, verifying arity and per-slot types.
func xanVcEvalVecLitTyped(st any, els any, expK any) any {
	tupK := func() any {
		if alTruthy(xanTupleKindP(expK)) {
			return expK
		} else if (alTruthy(xanOptKindP(expK)) && alTruthy(xanTupleKindP(alTail(expK)))) {
			return alTail(expK)
		} else {
			return nil
		}
	}()
	if (tupK == nil) {
		return xanVcEvalVecLit(st, xanProperListLen(els))
	} else {
		eks := alTail(tupK)
		m := xanProperListLen(eks)
		n := xanProperListLen(els)
		if (!(n == m)) {
			return alCons(nil, alCat("Tuple literal arity mismatch: expected ", alStr(m), ", got ", alStr(n)))
		} else {
			return xanLetOk(
				(er(xanVcEvalTupleLitElems(els, eks, st, nil)))(),
				func() any {
					ids := alHead(er)
					s1 := alTail(er)
					ar := xanStApp(s1, "tuple", alSym("tuple"), ids, tupK)
					tid := alHead(ar)
					s2 := xanStAssumeTupleLen(alTail(ar), tid, tupK)
					return alCons(true, []any{[]any{tid, tupK, s2}})
				}(),
			)
		}
	}
}

// Verify every element kind in a (vec ...) construction fits an expected homogeneous element kind and fix61 bounds.
func xanVcCheckVecHomogElems(aids any, aks any, ek any, st any) any {
	if (aids == nil) {
		return alCons(true, st)
	} else {
		aid := alHead(aids)
		ak := alHead(aks)
		if (!(alTruthy(xanKindGuardCompatP(ak, ek, true)))) {
			return alCons(nil, alCat("vec element type mismatch: expected ", alStr(ek), ", got ", alStr(ak)))
		} else {
			return xanLetOk(
				(s1(func() any { if (alEq(ak, alSym("int")) && (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) { return xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), "vec i64 element fix61") }; return alCons(true, st) }()))(),
				xanVcCheckVecHomogElems(alTail(aids), alTail(aks), ek, s1),
			)
		}
	}
}

// Check whether any kind in a list is unvalidated (utd) or invalid for an inferred tuple slot.
func xanVcInferTupleKinds(aks any, hasUtd any, acc any) any {
	if (aks == nil) {
		return alCons(true, alCons(reverse(acc), hasUtd))
	} else {
		ak := alHead(aks)
		if (alTruthy(xanKindHasAnyP(ak)) || alTruthy(xanValuesKindP(ak))) {
			return alCons(nil, "vec element has unmodeled/multi-value kind")
		} else {
			return xanVcInferTupleKinds(
				alTail(aks),
				alOr(hasUtd, func() any { return xanUtdP(ak) }),
				alCons(xanStripUtd(ak), acc),
			)
		}
	}
}

// Prove fix61 bounds on every validated int slot of a constructed tuple.
func xanVcProveTupleSlotRanges(aids any, aks any, eks any, st any) any {
	if (aids == nil) {
		return alCons(true, st)
	} else {
		aid := alHead(aids)
		ak := alHead(aks)
		ek := alHead(eks)
		return xanLetOk(
			(s1(func() any { if (alEq(ak, alSym("int")) && (alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) { return xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), "tuple i64 element fix61") }; return alCons(true, st) }()))(),
			xanVcProveTupleSlotRanges(alTail(aids), alTail(aks), alTail(eks), s1),
		)
	}
}

// Return true if any semantic kind in a list is unvalidated (utd).
func xanAnyUtdP(ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xanUtdP(alHead(ks))) {
		return true
	} else {
		return xanAnyUtdP(alTail(ks))
	}
}

// Build symbolic tuple or vector terms across all branches of a (vec e1 ... eN) call.
func xanVcEvalVecCtorBrs(brs any, mode any, targetK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		aids := alAt(b, 0)
		aks := alAt(b, 1)
		st := alAt(b, 2)
		n := xanProperListLen(aids)
		if alEq(mode, alSym("tuple")) {
			eks := alTail(targetK)
			return xanLetOk(
				(_tc(xanVcCheckArgKinds(aks, eks, alSym("tuple"))))(s1(xanVcProveTupleSlotRanges(aids, aks, eks, st))),
				func() any {
					ar := xanStApp(s1, "tuple", alSym("tuple"), aids, targetK)
					tid := alHead(ar)
					s2 := xanStAssumeTupleLen(alTail(ar), tid, targetK)
					rk := func() any { if alTruthy(xanAnyUtdP(aks)) { return xanUtdKind(targetK) }; return targetK }()
					return xanVcEvalVecCtorBrs(alTail(brs), mode, targetK, alCons([]any{tid, rk, s2}, acc))
				}(),
			)
		} else if alEq(mode, alSym("pvec-typed")) {
			ek := alTail(targetK)
			return xanLetOk(
				(s1(xanVcCheckVecHomogElems(aids, aks, ek, st)))(),
				func() any {
					ar := xanStApp(s1, "vec", alSym("vec"), aids, targetK)
					vid := alHead(ar)
					lr := xanStVlen(alTail(ar), vid)
					s2 := xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - n))))
					return xanVcEvalVecCtorBrs(alTail(brs), mode, targetK, alCons([]any{vid, targetK, s2}, acc))
				}(),
			)
		} else if alEq(mode, alSym("raw-vec")) {
			ar := xanStAllocFresh(st, []any{alSym("var"), "__vec", alSym("vec")})
			vid := alHead(ar)
			lr := xanStVlen(alTail(ar), vid)
			s2 := xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - n))))
			return xanVcEvalVecCtorBrs(alTail(brs), mode, targetK, alCons([]any{vid, alSym("vec"), s2}, acc))
		} else {
			return xanLetOk(
				(ir(xanVcInferTupleKinds(aks, nil, nil)))(),
				func() any {
					eks := alHead(ir)
					hasUtd := alTail(ir)
					tupK := alCons(alSym("tuple"), eks)
					return xanLetOk(
						(s1(xanVcProveTupleSlotRanges(aids, aks, eks, st)))(),
						func() any {
							ar := xanStApp(s1, "tuple", alSym("tuple"), aids, tupK)
							tid := alHead(ar)
							s2 := xanStAssumeTupleLen(alTail(ar), tid, tupK)
							rk := func() any { if alTruthy(hasUtd) { return xanUtdKind(tupK) }; return tupK }()
							return xanVcEvalVecCtorBrs(alTail(brs), mode, targetK, alCons([]any{tid, rk, s2}, acc))
						}(),
					)
				}(),
			)
		}
	}
}

// Symbolically evaluate (vec e1 ... eN), validating tuple arity/slots when expected or inferring a tuple/vec kind.
func xanVcEvalVecCtor(args any, env any, st any, genv any, expK any) any {
	alen := xanProperListLen(args)
	innerEk := func() any { if alTruthy(xanOptKindP(expK)) { return alTail(expK) }; return expK }()
	if alTruthy(xanTupleKindP(innerEk)) {
		m := xanProperListLen(alTail(innerEk))
		if (!(alen == m)) {
			return alCons(nil, alCat("Tuple arity mismatch: expected ", alStr(m), " elements, got ", alStr(alen)))
		} else {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, alTail(innerEk), env, st, genv)))(),
				xanVcEvalVecCtorBrs(ar, alSym("tuple"), innerEk, nil),
			)
		}
	} else if (pairp(innerEk) && alEq(alHead(innerEk), alSym("vec"))) {
		return xanLetOk(
			(ar(xanVcEvalArgsTyped(args, xanRepeatKind(alen, alTail(innerEk), nil), env, st, genv)))(),
			xanVcEvalVecCtorBrs(ar, alSym("pvec-typed"), innerEk, nil),
		)
	} else if (alEq(innerEk, alSym("vec")) || (alen == 0)) {
		return xanLetOk(
			(ar(xanVcEvalArgs(args, env, st, genv)))(),
			xanVcEvalVecCtorBrs(ar, alSym("raw-vec"), alSym("vec"), nil),
		)
	} else {
		return xanLetOk(
			(ar(xanVcEvalArgs(args, env, st, genv)))(),
			xanVcEvalVecCtorBrs(ar, alSym("infer"), nil, nil),
		)
	}
}

// Peel any synthetic narrowing wrapper (opt-unwrap / union-narrow) to obtain the underlying symbolic root term ID.
func xanVcNarrowRootVid(vid any, terms any) any {
	if (!(alHas(terms, vid))) {
		return vid
	} else {
		d := alGet(terms, vid)
		if (alEq(alAt(d, 0), alSym("app")) &&
			(alEq(alAt(d, 1), alSym("opt-unwrap")) ||
				(pairp(alAt(d, 1)) && alEq(alHead(alAt(d, 1)), alSym("union-narrow")))) &&
			pairp(alAt(d, 2))) {
			return alHead(alAt(d, 2))
		} else {
			return vid
		}
	}
}

// Narrow a union or nullable (? T) variable binding under predicate op with branch polarity across (env . state) pairs.
func xanVcNarrowVarPredInEsts(sym any, op any, polarity any, ests any, acc any) any {
	if (ests == nil) {
		return reverse(acc)
	} else {
		es := alHead(ests)
		env1 := alHead(es)
		st1 := alTail(es)
		if (!(alHas(env1, sym))) {
			return xanVcNarrowVarPredInEsts(sym, op, polarity, alTail(ests), alCons(es, acc))
		} else {
			bk := alGet(env1, sym)
			vid := alHead(bk)
			k := alTail(bk)
			wasUtd := xanUtdP(k)
			baseK := xanStripUtd(k)
			if (!(alTruthy(xanOptKindP(baseK)) || alTruthy(xanUnionKindP(baseK)))) {
				return xanVcNarrowVarPredInEsts(sym, op, polarity, alTail(ests), alCons(es, acc))
			} else {
				newK := xanNarrowKindByPred(op, polarity, baseK)
				if ((newK == nil) || alEqual(newK, baseK)) {
					return xanVcNarrowVarPredInEsts(sym, op, polarity, alTail(ests), alCons(es, acc))
				} else {
					effUtd := alOr(wasUtd, func() any { return xanBoolOrOptBoolP(newK) })
					nk := func() any { if alTruthy(effUtd) { return xanUtdKind(newK) }; return newK }()
					rootVid := xanVcNarrowRootVid(vid, alAt(st1, 1))
					uidPair := func() any {
						if alEq(newK, alSym("null")) {
							return alCons(vid, st1)
						} else {
							return xanStApp(
								st1,
								alCat("union-narrow:", alStr(newK)),
								alCons(alSym("union-narrow"), newK),
								[]any{rootVid},
								newK,
							)
						}
					}()
					uid := alHead(uidPair)
					s2 := alTail(uidPair)
					s3 := func() any {
						if ((!alTruthy(effUtd)) && alEq(newK, alSym("int"))) {
							return xanStAssumeRange(s2, uid, xanFxMin(), xanFxMax())
						} else if ((!alTruthy(effUtd)) && alTruthy(xanTupleKindP(newK))) {
							return xanStAssumeTupleLen(s2, uid, newK)
						} else if ((!alTruthy(effUtd)) &&
							alTruthy(xanListKindP(newK)) &&
							((alEq(op, alSym("pairp")) && alTruthy(polarity)) ||
								(alEq(op, alSym("null")) && (!alTruthy(polarity))))) {
							lr := xanStVlen(s2, uid)
							return xanStAddLe(alTail(lr), xanLinAdd(xanLinVarC(alHead(lr), -1), xanLinConst(1)))
						} else if ((!alTruthy(effUtd)) &&
							alTruthy(xanListKindP(newK)) &&
							alEq(op, alSym("null")) &&
							alTruthy(polarity)) {
							lr := xanStVlen(s2, uid)
							return xanStAddEqInt(alTail(lr), xanLinVar(alHead(lr)))
						} else {
							return s2
						}
					}()
					return xanVcNarrowVarPredInEsts(
						sym,
						op,
						polarity,
						alTail(ests),
						alCons(alCons(alPut(env1, sym, alCons(uid, nk)), s3), acc),
					)
				}
			}
		}
	}
}

// Fold flow-sensitive narrowing over conjuncts of (and c1 c2 ...).
func xanVcNarrowNonnullAnd(cs any, ests any) any {
	if (cs == nil) {
		return ests
	} else {
		return xanVcNarrowNonnullAnd(alTail(cs), xanVcNarrowNonnullEsts(alHead(cs), true, ests))
	}
}

// Fold flow-sensitive narrowing over falsy disjuncts of (or c1 c2 ...).
func xanVcNarrowNonnullOrFalse(cs any, ests any) any {
	if (cs == nil) {
		return ests
	} else {
		return xanVcNarrowNonnullOrFalse(alTail(cs), xanVcNarrowNonnullEsts(alHead(cs), nil, ests))
	}
}

// Narrow union (or ...) and nullable (? T) variables in (env . state) pairs under discriminating predicates and boolean connectives.
func xanVcNarrowNonnullEsts(condE any, polarity any, ests any) any {
	if ((ests == nil) ||
		(!pairp(condE)) ||
		(!alTruthy(xanProperListP(condE))) ||
		(!symbolp(alHead(condE)))) {
		return ests
	} else {
		hd := alHead(condE)
		args := alTail(condE)
		n := xanProperListLen(args)
		env0 := alHead(alHead(ests))
		if (alEq(hd, alSym("not")) && (n == 1) && (!(alHas(env0, alSym("not"))))) {
			return xanVcNarrowNonnullEsts(alHead(args), (!alTruthy(polarity)), ests)
		} else if (alEq(hd, alSym("and")) && alTruthy(polarity) && (!(alHas(env0, alSym("and"))))) {
			return xanVcNarrowNonnullAnd(args, ests)
		} else if (alEq(hd, alSym("or")) && (!alTruthy(polarity)) && (!(alHas(env0, alSym("or"))))) {
			return xanVcNarrowNonnullOrFalse(args, ests)
		} else if (alTruthy(xanNarrowPredOpP(hd)) && (n == 1) && symbolp(alHead(args)) && (!(alHas(env0, hd)))) {
			return xanVcNarrowVarPredInEsts(alHead(args), hd, polarity, ests, nil)
		} else {
			return ests
		}
	}
}

// Return true if any kind in a list is a multi-value (values ...) kind (nested values are forbidden).
func xanVcHasValuesKindP(ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xanValuesKindP(alHead(ks))) {
		return true
	} else {
		return xanVcHasValuesKindP(alTail(ks))
	}
}

// Ensure every branch produced by a 1-arg (values e) wrapper is a single value (never forwarding multi-value (values ...)).
func xanVcCheckSingleValueBrs(brs any) any {
	if (brs == nil) {
		return alCons(true, nil)
	} else if alTruthy(xanValuesKindP(alAt(alHead(brs), 1))) {
		return alCons(nil, "Nested multi-value (values ...) cannot be wrapped inside 1-arg (values ...)")
	} else {
		return xanVcCheckSingleValueBrs(alTail(brs))
	}
}

// Pack evaluated multi-arg (values e1 ... eN) branches into symbolic (app 'values aids (values k1 ... kN)) terms.
func xanVcEvalValuesBrs(brs any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		aids := alAt(b, 0)
		aks := alAt(b, 1)
		st := alAt(b, 2)
		if alTruthy(xanVcHasValuesKindP(aks)) {
			return alCons(nil, "Nested (values ...) is not allowed inside (values ...)")
		} else {
			vk := alCons(alSym("values"), aks)
			ar := xanStApp(st, "values", alSym("values"), aids, vk)
			return xanVcEvalValuesBrs(alTail(brs), alCons([]any{alHead(ar), vk, alTail(ar)}, acc))
		}
	}
}

// Resolve typed bind/mv-let binder specs into expected kinds (nil for bare binders), rejecting unique '!' and future.
func xanVcResolveBindSpecs(pspecs any, genv any, ctx any, acc any) any {
	if (pspecs == nil) {
		return alCons(true, reverse(acc))
	} else {
		sp := alHead(pspecs)
		if (!(alTruthy(alAt(sp, 1)))) {
			return xanVcResolveBindSpecs(alTail(pspecs), genv, ctx, alCons(nil, acc))
		} else {
			return xanLetOk(
				(rk(xanVcResolveLocalKind(alAt(sp, 2), genv, nil, alCat(ctx, " binder '", alStr(alAt(sp, 0)), "'"))))(),
				func() any { if alTruthy(xanTypeIsUniqueP(alHead(rk))) { return alCons(nil, alCat("Unique '!' type is forbidden in ", ctx, " binder '", alStr(alAt(sp, 0)), "'")) }; return xanVcResolveBindSpecs(alTail(pspecs), genv, ctx, alCons(alTail(rk), acc)) }(),
			)
		}
	}
}

// Return true if every entry in a binder-kind list carries an explicit resolved kind.
func xanVcAllNonnullP(xs any) any {
	if (xs == nil) {
		return true
	} else if (alHead(xs) == nil) {
		return nil
	} else {
		return xanVcAllNonnullP(alTail(xs))
	}
}

// Project opaque multi-value return slots into deterministic (val-slot i) symbolic terms, preserving utd/bool/opt-bool.
// Inside a contract (mode 'off) the producing call never runs, so no slot inherits the callee's verified fix61/tuple
// facts: each slot is an unvalidated term (an actual bind of the same call in a body hash-conses to that term and adds
// its facts there).
func xanVcProjectValSlots(vid any, slotKs any, idx any, st any, idsAcc any, ksAcc any) any {
	if (slotKs == nil) {
		return []any{reverse(idsAcc), reverse(ksAcc), st}
	} else {
		sk := alHead(slotKs)
		baseSk := xanStripUtd(sk)
		inContract := alEq(xanStMode(st), alSym("off"))
		bk := func() any {
			if alTruthy(xanUtdP(sk)) {
				return sk
			} else if alTruthy(inContract) {
				return xanUtdKind(baseSk)
			} else if alTruthy(xanBoolOrOptBoolP(sk)) {
				return xanUtdKind(sk)
			} else {
				return sk
			}
		}()
		ar := xanStApp(st, alCat("val-slot:", alStr(idx)), alCons(alSym("val-slot"), idx), []any{vid}, baseSk)
		sid := alHead(ar)
		s1 := alTail(ar)
		s2 := func() any {
			if alTruthy(inContract) {
				return s1
			} else if alEq(bk, alSym("int")) {
				return xanStAssumeRange(s1, sid, xanFxMin(), xanFxMax())
			} else if alTruthy(xanTupleKindP(bk)) {
				return xanStAssumeTupleLen(s1, sid, bk)
			} else {
				return s1
			}
		}()
		return xanVcProjectValSlots(
			vid,
			alTail(slotKs),
			alWrap((idx + 1)),
			s2,
			alCons(sid, idsAcc),
			alCons(bk, ksAcc),
		)
	}
}

// Bind extracted multi-value slot terms into env while checking explicit binder type annotations and fix61 bounds.
func xanVcBindOneSlotList(names any, bks any, slotIds any, slotKs any, env any, st any, ctx any) any {
	if ((names == nil) && (slotIds == nil)) {
		return alCons(true, alCons(env, st))
	} else if ((names == nil) || (slotIds == nil)) {
		return alCons(nil, alCat("Arity mismatch in ", ctx))
	} else {
		nm := alHead(names)
		bk := alHead(bks)
		sid := alHead(slotIds)
		sk := alHead(slotKs)
		if (bk == nil) {
			return xanVcBindOneSlotList(
				alTail(names),
				alTail(bks),
				alTail(slotIds),
				alTail(slotKs),
				alPut(env, nm, alCons(sid, sk)),
				st,
				ctx,
			)
		} else if (!(alTruthy(xanKindGuardCompatP(sk, bk, true)))) {
			return alCons(nil, alCat("Type mismatch in ", ctx, " for binder '", alStr(nm), "': expected ", alStr(bk), ", got ", alStr(sk)))
		} else {
			return xanLetOk(
				(s1(func() any { if (alEq(sk, alSym("int")) && (alEq(bk, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(bk)))) { return xanVcProveRange(st, sid, xanFxMin(), xanFxMax(), alCat(ctx, " i64 binder fix61")) }; return alCons(true, st) }()))(),
				func() any {
					boundK := func() any {
						if alTruthy(xanUtdP(sk)) {
							return sk
						} else if (alTruthy(xanOptKindP(bk)) || alTruthy(xanUnionKindP(bk))) {
							return bk
						} else if alEq(bk, alSym("bool")) {
							if alEq(sk, alSym("null")) {
								return alSym("bool")
							} else {
								return sk
							}
						} else {
							return sk
						}
					}()
					return xanVcBindOneSlotList(
						alTail(names),
						alTail(bks),
						alTail(slotIds),
						alTail(slotKs),
						alPut(env, nm, alCons(sid, boundK)),
						s1,
						ctx,
					)
				}(),
			)
		}
	}
}

// Convert direct (values ...) producer arg branches into bound (env . state) pairs for bind/mv-let.
func xanVcBindFromArgBrs(names any, bks any, abrs any, env any, ctx any, acc any) any {
	if (abrs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(abrs)
		return xanLetOk(
			(es(xanVcBindOneSlotList(names, bks, alAt(b, 0), alAt(b, 1), env, alAt(b, 2), ctx)))(),
			xanVcBindFromArgBrs(names, bks, alTail(abrs), env, ctx, alCons(es, acc)),
		)
	}
}

// Convert general producer evaluation branches into bound (env . state) pairs for bind/mv-let.
func xanVcBindFromProdBrs(names any, bks any, pbrs any, env any, ctx any, acc any) any {
	if (pbrs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(pbrs)
		pid := alAt(b, 0)
		pk := alAt(b, 1)
		st := alAt(b, 2)
		pd := alGet(alAt(st, 1), pid)
		pv := func() any {
			if (alEq(alAt(pd, 0), alSym("app")) &&
				alEq(alAt(pd, 1), alSym("values")) &&
				alTruthy(xanValuesKindP(pk))) {
				return []any{alAt(pd, 2), alTail(pk), st}
			} else if alTruthy(xanValuesKindP(pk)) {
				return xanVcProjectValSlots(pid, alTail(pk), 0, st, nil, nil)
			} else {
				return []any{[]any{pid}, []any{pk}, st}
			}
		}()
		return xanLetOk(
			(es(xanVcBindOneSlotList(names, bks, alAt(pv, 0), alAt(pv, 1), env, alAt(pv, 2), ctx)))(),
			xanVcBindFromProdBrs(names, bks, alTail(pbrs), env, ctx, alCons(es, acc)),
		)
	}
}

// Symbolically evaluate (bind specs prod body...) and (mv-let specs prod body...) with full (values ...) propagation.
func xanVcEvalBind(hd any, args any, env any, st any, genv any, expK any) any {
	if (xanProperListLen(args) < 3) {
		return xanErrCat("Malformed ", alStr(hd))
	} else {
		ctx := alStr(hd)
		rawSpecs := nth(0, args)
		prod := nth(1, args)
		body := alTail(alTail(args))
		return xanLetOk(
			(bv(xanParseBindSpecs(rawSpecs, ctx)))(bks(xanVcResolveBindSpecs(alAt(bv, 1), genv, ctx, nil))),
			func() any {
				names := alAt(bv, 0)
				nb := xanProperListLen(names)
				if (pairp(prod) && alTruthy(xanProperListP(prod)) && alEq(alHead(prod), alSym("values"))) {
					if (!(xanProperListLen(alTail(prod)) == nb)) {
						return alCons(nil, alCat("Arity mismatch in ", ctx, ": expected ", alStr(nb), " value(s), got ", alStr(xanProperListLen(alTail(prod)))))
					} else {
						return xanLetOk(
							(abrs(xanVcEvalArgsTyped(alTail(prod), bks, env, st, genv)))(ests(xanVcBindFromArgBrs(names, bks, abrs, env, ctx, nil))),
							xanVcEvalOverEsts(body, ests, genv, expK, nil),
						)
					}
				} else {
					prodEk := func() any { if alTruthy(xanVcAllNonnullP(bks)) { return func() any { if (nb == 1) { return alHead(bks) }; return alCons(alSym("values"), bks) }() }; return nil }()
					return xanLetOk(
						(pbrs(xanVcEval(prod, env, st, genv, prodEk)))(ests(xanVcBindFromProdBrs(names, bks, pbrs, env, ctx, nil))),
						xanVcEvalOverEsts(body, ests, genv, expK, nil),
					)
				}
			}(),
		)
	}
}

// Resolve mixed bare/typed lambda parameter specs against optional expected fn parameter kinds, rejecting unique '!'.
// Returns `(cons t (cons fn-pkinds env-pkinds))`: unannotated params emit zero AOT entry guard, so `env-pkinds` binds them as unvalidated (`utd`).
func xanVcResolveLambdaParams(pspecs any, expPks any, genv any, fnAcc any, envAcc any) any {
	if (pspecs == nil) {
		return alCons(true, alCons(reverse(fnAcc), reverse(envAcc)))
	} else {
		sp := alHead(pspecs)
		epk := func() any { if pairp(expPks) { return alHead(expPks) }; return nil }()
		nextEpks := func() any { if pairp(expPks) { return alTail(expPks) }; return nil }()
		if alTruthy(alAt(sp, 1)) {
			return xanLetOk(
				(rk(
					xanVcResolveLocalKind(
						alAt(sp, 2),
						genv,
						nil,
						alCat("lambda parameter '", alStr(alAt(sp, 0)), "'"),
					),
				))(),
				func() any {
					if alTruthy(xanTypeIsUniqueP(alHead(rk))) {
						return alCons(nil, alCat("Unique '!' type is forbidden in lambda parameter '", alStr(alAt(sp, 0)), "'"))
					} else {
						return xanVcResolveLambdaParams(
							alTail(pspecs),
							nextEpks,
							genv,
							alCons(alTail(rk), fnAcc),
							alCons(alTail(rk), envAcc),
						)
					}
				}(),
			)
		} else {
			fk := func() any { if (epk == nil) { return alSym("any") }; return epk }()
			ek := func() any { if (epk == nil) { return alSym("any") }; return xanUtdKind(epk) }()
			return xanVcResolveLambdaParams(alTail(pspecs), nextEpks, genv, alCons(fk, fnAcc), alCons(ek, envAcc))
		}
	}
}

// Return per-parameter runtime-guard booleans for lambda specs (t only for explicitly annotated ((x T)) params).
func xanVcLambdaParamGuards(pspecs any, acc any) any {
	if (pspecs == nil) {
		return reverse(acc)
	} else {
		return xanVcLambdaParamGuards(alTail(pspecs), alCons((!(alAt(alHead(pspecs), 1) == nil)), acc))
	}
}

// Validate one exit branch against an expected return kind (handling 1-arg/multi-arg values, (? i64), utd, and fix61).
// `guarded-ret-p` is true only when AOT emits a runtime return guard (`def` non-`values` return or `lambda` with explicit
// `-> RetType`); without it an unvalidated (utd) result is rejected instead of being promoted.
func xanVcCheckRetValue(rid any, rk any, retK any, guardedRetP any, st any, nm any) any {
	effRet := xanUnwrapSingleVal(retK)
	effRk := xanUnwrapSingleVal(rk)
	if ((guardedRetP == nil) &&
		(alTruthy(xanUtdP(effRk)) ||
			(alTruthy(xanValuesKindP(effRk)) && alTruthy(xanAnyUtdP(alTail(effRk)))))) {
		return alCons(nil, alCat("Unvalidated value cannot be returned across unguarded return in ", nm, ": ", alStr(rk)))
	} else if (!(alTruthy(xanKindGuardCompatP(effRk, effRet, nil)))) {
		return alCons(nil, alCat("Return type mismatch in ", nm, ": expected ", alStr(retK), ", got ", alStr(rk)))
	} else if (alTruthy(xanValuesKindP(effRet)) && alTruthy(xanValuesKindP(effRk))) {
		rd := alGet(alAt(st, 1), rid)
		if (alEq(alAt(rd, 0), alSym("app")) && alEq(alAt(rd, 1), alSym("values"))) {
			return xanVcCheckValuesRetRanges(alAt(rd, 2), alTail(effRk), alTail(effRet), guardedRetP, st, nm)
		} else if ((guardedRetP == nil) && alTruthy(xanAnyUtdP(alTail(effRk)))) {
			return alCons(nil, alCat("Unvalidated value cannot be returned in unguarded (values ...) in ", nm))
		} else if alTruthy(guardedRetP) {
			pv := xanVcProjectValSlots(rid, alTail(effRk), 0, st, nil, nil)
			return xanVcCheckValuesRetRanges(
				alAt(pv, 0),
				alAt(pv, 1),
				alTail(effRet),
				guardedRetP,
				alAt(pv, 2),
				nm,
			)
		} else {
			return alCons(true, st)
		}
	} else if alTruthy(xanKindOptOrUnionHasIntP(effRet)) {
		if alEq(effRk, alSym("int")) {
			return xanVcProveRange(
				st,
				rid,
				xanFxMin(),
				xanFxMax(),
				alCat("return ", alStr(effRet), " fix61 in ", nm),
			)
		} else if alTruthy(xanUtdP(effRk)) {
			return alCons(nil, alCat("Unvalidated value cannot be returned as ", alStr(effRet), " in ", nm))
		} else {
			return alCons(true, st)
		}
	} else if ((guardedRetP == nil) && alTruthy(xanUtdP(effRk)) && (!alTruthy(xanBoolOrOptBoolP(effRet)))) {
		return alCons(nil, alCat("Unvalidated value cannot be returned without runtime return guard in ", nm))
	} else if (!(alEq(effRet, alSym("int")))) {
		if (alTruthy(guardedRetP) && alTruthy(xanUtdP(effRk)) && (!alTruthy(xanBoolOrOptBoolP(effRet)))) {
			return xanStEvent(st, xanEvGuardKind(effRet), []any{rid})
		} else {
			return alCons(true, st)
		}
	} else if alTruthy(xanUtdP(effRk)) {
		if alTruthy(guardedRetP) {
			return xanLetOk(
				(se(xanStEvent(st, alSym("fix"), []any{rid})))(),
				alCons(true, xanStAssumeRange(se, rid, xanFxMin(), xanFxMax())),
			)
		} else {
			return alCons(nil, alCat("Unvalidated value cannot be returned across unguarded i64 return in ", nm))
		}
	} else {
		return xanVcProveRange(st, rid, xanFxMin(), xanFxMax(), alCat("return i64 fix61 in ", nm))
	}
}

// Verify all exit branches of a lambda body against an explicit or inferred return kind, utd soundness, and fix61 bounds.
func xanVcCheckLambdaBrs(brs any, retK any, hasRet any, infK any, vcAcc any, certAcc any) any {
	if (brs == nil) {
		if (infK == nil) {
			return alCons(nil, "Lambda body produced no reachable branches")
		} else {
			return alCons(true, []any{infK, vcAcc, certAcc})
		}
	} else {
		b := alHead(brs)
		rid := alAt(b, 0)
		rk := alAt(b, 1)
		st := alAt(b, 2)
		if (!(retK == nil)) {
			return xanLetOk(
				(stR(xanVcCheckRetValue(rid, rk, retK, hasRet, st, "lambda")))(),
				xanVcCheckLambdaBrs(
					alTail(brs),
					retK,
					hasRet,
					retK,
					alWrap((vcAcc + alAt(stR, 6))),
					alWrap((certAcc + alAt(stR, 7))),
				),
			)
		} else {
			effRk := xanUnwrapSingleVal(rk)
			if (alTruthy(xanUtdP(effRk)) ||
				(alTruthy(xanValuesKindP(effRk)) && alTruthy(xanAnyUtdP(alTail(effRk))))) {
				return alCons(nil, alCat("Unvalidated value cannot be returned from unannotated lambda: ", alStr(rk)))
			} else {
				nextK := func() any {
					if (infK == nil) {
						return effRk
					} else if alTruthy(xanKindCompatP(effRk, infK)) {
						return infK
					} else if alTruthy(xanKindCompatP(infK, effRk)) {
						return effRk
					} else {
						return nil
					}
				}()
				if ((nextK == nil) || alTruthy(xanKindHasAnyP(nextK))) {
					return alCons(nil, alCat("Lambda branches have incompatible or unmodeled return types: ", alStr(infK), " vs ", alStr(rk)))
				} else {
					return xanLetOk(
						(stR(xanVcCheckRetValue(rid, effRk, nextK, nil, st, "lambda")))(),
						xanVcCheckLambdaBrs(
							alTail(brs),
							nil,
							nil,
							nextK,
							alWrap((vcAcc + alAt(stR, 6))),
							alWrap((certAcc + alAt(stR, 7))),
						),
					)
				}
			}
		}
	}
}

// Symbolically verify (lambda params [-> RetType] body...) and return a pure fn-typed term without leaking inner hyps.
func xanVcEvalLambda(expr any, env any, st any, genv any, expK any) any {
	return xanLetOk(
		(lv(xanSplitLambda(expr, "verified function")))(),
		func() any {
			if alTruthy(alAt(lv, 6)) {
				return alCons(nil, "Verification error: variadic &rest lambda is not modeled in verified pure code (fails closed)")
			} else {
				pnames := alAt(lv, 0)
				pspecs := alAt(lv, 1)
				hasRet := alAt(lv, 3)
				rawRet := alAt(lv, 4)
				body := alAt(lv, 5)
				np := xanProperListLen(pnames)
				pguards := xanVcLambdaParamGuards(pspecs, nil)
				innerEk := func() any { if alTruthy(xanOptKindP(expK)) { return alTail(expK) }; return expK }()
				ekBody := func() any {
					if (pairp(innerEk) && alEq(alHead(innerEk), alSym("fn"))) {
						return alTail(innerEk)
					} else if (pairp(innerEk) && alEq(alHead(innerEk), alSym("fn-eff"))) {
						return alTail(alTail(innerEk))
					} else {
						return nil
					}
				}()
				expPks := func() any { if (pairp(ekBody) && (xanProperListLen(alHead(ekBody)) == np)) { return alHead(ekBody) }; return nil }()
				expRk := func() any { if pairp(ekBody) { return alTail(ekBody) }; return nil }()
				return xanLetOk(
					(pkPair(xanVcResolveLambdaParams(pspecs, expPks, genv, nil, nil)))(
						retK(
							func() any {
								if alTruthy(hasRet) {
									return xanLetOk(
										(rk(xanVcResolveLocalKind(rawRet, genv, true, "lambda return type")))(),
										func() any { if alTruthy(xanTypeIsUniqueP(alHead(rk))) { return alCons(nil, alCat("Unique '!' type is forbidden in lambda return type: ", alStr(alHead(rk)))) }; return alCons(true, alTail(rk)) }(),
									)
								} else {
									return alCons(true, expRk)
								}
							}(),
						),
					),
					func() any {
						pkinds := alHead(pkPair)
						envPkinds := alTail(pkPair)
						baseVc := alAt(st, 6)
						baseCert := alAt(st, 7)
						stIn := xanStWithEvs(xanStWithCounts(st, 0, 0), nil, nil)
						pv := xanVcAllocParamsG(pnames, envPkinds, pguards, 0, stIn, env, nil, nil, true)
						st1 := alAt(pv, 0)
						lamEnv := alAt(pv, 1)
						gLam := xanGeForLambda(genv)
						return xanLetOk(
							(brs(xanVcEvalProgn(body, lamEnv, st1, gLam, retK)))(chk(xanVcCheckLambdaBrs(brs, retK, hasRet, nil, 0, 0))),
							func() any {
								finalRk := alAt(chk, 0)
								fnK := alCons(alSym("fn"), alCons(pkinds, finalRk))
								stCnt := xanStWithCounts(st, alWrap((baseVc + alAt(chk, 1))), alWrap((baseCert + alAt(chk, 2))))
								lamDesc := []any{pnames, pkinds, pguards, hasRet, finalRk, body, env}
								ar := xanStAllocFresh(stCnt, []any{alSym("var"), "__lambda", fnK, lamDesc})
								return alCons(true, []any{[]any{alHead(ar), fnK, alTail(ar)}})
							}(),
						)
					}(),
				)
			}
		}(),
	)
}

// Partition symbolic `or` operand branches into truthy short-circuit results and falsy continuation states.
func xanVcEvalOrSplitBrs(brs any, tbrAcc any, fstAcc any) any {
	if (brs == nil) {
		return alCons(true, alCons(reverse(tbrAcc), reverse(fstAcc)))
	} else {
		b := alHead(brs)
		vid := alAt(b, 0)
		k := alAt(b, 1)
		s1 := alAt(b, 2)
		if (!alTruthy(xanBoolishKindP(k))) {
			return xanErrCat("Expected bool operand in value-position 'or', got ", alStr(k))
		} else {
			return xanLetOk(
				(tPr(xanVcPruneStates([]any{xanStAddTne(s1, vid, xanStFalseId())}, nil)))(fPr(xanVcPruneStates([]any{xanStAddTeq(s1, vid, xanStFalseId())}, nil))),
				func() any {
					tbrs := xanVcStsToBrs(tPr, vid, k, nil)
					return xanVcEvalOrSplitBrs(alTail(brs), xanRevAppend(tbrs, tbrAcc), xanRevAppend(fPr, fstAcc))
				}(),
			)
		}
	}
}

// Evaluate remaining value-position `or` operands across every narrowed falsy (env . state) pair.
func xanVcEvalOrOnEsts(args any, ests any, genv any, expK any, acc any) any {
	if (ests == nil) {
		return alCons(true, reverse(acc))
	} else {
		es := alHead(ests)
		return xanLetOk(
			(r(xanVcEvalOr(args, alHead(es), alTail(es), genv, expK)))(),
			xanVcEvalOrOnEsts(args, alTail(ests), genv, expK, xanRevAppend(r, acc)),
		)
	}
}

// Symbolically evaluate short-circuiting value-position `(or ...)` without duplicating operand effects or capturing temps.
func xanVcEvalOr(args any, env any, st any, genv any, expK any) any {
	if (args == nil) {
		return alCons(true, []any{[]any{xanStFalseId(), alSym("bool"), st}})
	} else if (alTail(args) == nil) {
		return xanVcEval(alHead(args), env, st, genv, expK)
	} else {
		return xanLetOk(
			(er(xanVcEval(alHead(args), env, st, genv, nil)))(
				sp(xanVcEvalOrSplitBrs(er, nil, nil)),
				fbrs(
					xanVcEvalOrOnEsts(
						alTail(args),
						xanVcNarrowNonnullEsts(alHead(args), nil, xanVcTagEnv(env, alTail(sp), nil)),
						genv,
						expK,
						nil,
					),
				),
			),
			alCons(true, xanAppendFast(alHead(sp), fbrs)),
		)
	}
}

// Evaluate remaining value-position `and` operands across every narrowed truthy (env . state) pair.
func xanVcEvalAndOnEsts(args any, ests any, genv any, expK any, acc any) any {
	if (ests == nil) {
		return alCons(true, reverse(acc))
	} else {
		es := alHead(ests)
		return xanLetOk(
			(r(xanVcEvalAnd(args, alHead(es), alTail(es), genv, expK)))(),
			xanVcEvalAndOnEsts(args, alTail(ests), genv, expK, xanRevAppend(r, acc)),
		)
	}
}

// Symbolically evaluate short-circuiting value-position `(and ...)` returning the final operand or false on short-circuit.
func xanVcEvalAnd(args any, env any, st any, genv any, expK any) any {
	if (args == nil) {
		return alCons(true, []any{[]any{xanStTrueId(), alSym("bool"), st}})
	} else if (alTail(args) == nil) {
		return xanVcEval(alHead(args), env, st, genv, expK)
	} else {
		return xanLetOk(
			(cr(xanVcEvalCond(alHead(args), env, st, genv)))(
				tbrs(
					xanVcEvalAndOnEsts(
						alTail(args),
						xanVcNarrowNonnullEsts(alHead(args), true, xanVcTagEnv(env, alHead(cr), nil)),
						genv,
						expK,
						nil,
					),
				),
				fbrs(xanVcEvalOnSts(nil, env, alTail(cr), genv, expK, nil)),
			),
			alCons(true, xanAppendFast(tbrs, fbrs)),
		)
	}
}

// Main Symbolic Expression Evaluator -> (cons t (list (vec val-id kind st))) | (cons nil err)
func xanVcEval(expr any, env any, st any, genv any, expK any) any {
	if numberp(expr) {
		cr := xanStIntConst(st, expr)
		return alCons(true, []any{[]any{alHead(cr), alSym("int"), alTail(cr)}})
	} else if alEq(expr, true) {
		return alCons(true, []any{[]any{xanStTrueId(), alSym("bool"), st}})
	} else if (expr == nil) {
		if ((!(expK == nil)) && alTruthy(xanListKindP(expK))) {
			ar := xanStLit(st, nil, expK)
			lr := xanStVlen(alTail(ar), alHead(ar))
			s2 := xanStAddEqInt(alTail(lr), xanLinVar(alHead(lr)))
			return alCons(true, []any{[]any{alHead(ar), expK, s2}})
		} else if ((!(expK == nil)) && alTruthy(xanOptKindP(expK))) {
			ar := xanStLit(st, nil, expK)
			return alCons(true, []any{[]any{alHead(ar), expK, alTail(ar)}})
		} else if alEq(expK, alSym("bool")) {
			return alCons(true, []any{[]any{xanStFalseId(), alSym("bool"), st}})
		} else {
			return alCons(true, []any{[]any{xanStFalseId(), alSym("null"), st}})
		}
	} else if stringp(expr) {
		ar := xanStLit(st, expr, alSym("str"))
		lr := xanStVlen(alTail(ar), alHead(ar))
		s2 := xanStAddEqInt(alTail(lr), xanLinAdd(xanLinVar(alHead(lr)), xanLinConst((0 - alLen(expr)))))
		return alCons(true, []any{[]any{alHead(ar), alSym("str"), s2}})
	} else if vecp(expr) {
		return xanVcEvalVecLitTyped(st, xanVecToList(expr), expK)
	} else if symbolp(expr) {
		if alHas(env, expr) {
			bk := alGet(env, expr)
			return alCons(true, []any{[]any{alHead(bk), alTail(bk), st}})
		} else if (alHas(xanGeVmap(genv), expr) && (alAt(alGet(xanGeVmap(genv), expr), 2) == nil)) {
			return alCons(nil, alCat("Nullary ADT constructor '", alStr(expr), "' must be called as (", alStr(expr), ") in expression position"))
		} else {
			return xanErrCat("Unbound variable in verified function: ", alStr(expr))
		}
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		alen := xanProperListLen(args)
		if alHas(env, hd) {
			return alCons(nil, alCat("Hygiene violation: cannot call local variable '", alStr(hd), "'"))
		} else if alEq(hd, alSym("__xan_float")) {
			return alCons(nil, "Unsupported float literal syntax in Alien")
		} else if (alEq(hd, alSym("quote")) && (alen == 1)) {
			qv := alHead(args)
			if symbolp(qv) {
				ar := xanStLit(st, qv, alSym("sym"))
				return alCons(true, []any{[]any{alHead(ar), alSym("sym"), alTail(ar)}})
			} else if (qv == nil) {
				lk := func() any { if ((!(expK == nil)) && alTruthy(xanListKindP(expK))) { return expK }; return alSym("empty-list") }()
				ar := xanStLit(st, nil, lk)
				lr := xanStVlen(alTail(ar), alHead(ar))
				s2 := xanStAddEqInt(alTail(lr), xanLinVar(alHead(lr)))
				return alCons(true, []any{[]any{alHead(ar), lk, s2}})
			} else {
				return alCons(nil, "Unsupported quoted literal in verified contract")
			}
		} else if alEq(hd, alSym("__xa_vec_lit")) {
			return xanVcEvalVecLitTyped(st, args, expK)
		} else if alEq(hd, alSym("and")) {
			return xanVcEvalAnd(args, env, st, genv, expK)
		} else if alEq(hd, alSym("or")) {
			return xanVcEvalOr(args, env, st, genv, expK)
		} else if (alEq(hd, alSym("<")) ||
			alEq(hd, alSym("<=")) ||
			alEq(hd, alSym(">")) ||
			alEq(hd, alSym(">=")) ||
			alEq(hd, alSym("=")) ||
			alEq(hd, alSym("fx<")) ||
			alEq(hd, alSym("fx<=")) ||
			alEq(hd, alSym("fx>")) ||
			alEq(hd, alSym("fx>=")) ||
			alEq(hd, alSym("fx=")) ||
			alEq(hd, alSym("equal")) ||
			alEq(hd, alSym("eq")) ||
			alEq(hd, alSym("not")) ||
			alEq(hd, alSym("null")) ||
			alEq(hd, alSym("pairp")) ||
			alTruthy(xanTypePredOpP(hd))) {
			return xanLetOk(
				(cr(xanVcEvalCond(expr, env, st, genv)))(),
				func() any {
					tbrs := xanVcStsToBrs(alHead(cr), xanStTrueId(), alSym("bool"), nil)
					fbrs := xanVcStsToBrs(alTail(cr), xanStFalseId(), alSym("bool"), nil)
					return alCons(true, xanAppendFast(tbrs, fbrs))
				}(),
			)
		} else if (alEq(hd, alSym("+")) && (alen >= 2)) {
			if (alen == 2) {
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(alSym("+"), nil, ar, nil))
			} else {
				return xanVcEval(
					alCons(alSym("+"), alCons([]any{alSym("+"), nth(0, args), nth(1, args)}, alTail(alTail(args)))),
					env,
					st,
					genv,
					expK,
				)
			}
		} else if (alEq(hd, alSym("*")) && (alen >= 2)) {
			if (alen == 2) {
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(alSym("*"), nil, ar, nil))
			} else {
				return xanVcEval(
					alCons(alSym("*"), alCons([]any{alSym("*"), nth(0, args), nth(1, args)}, alTail(alTail(args)))),
					env,
					st,
					genv,
					expK,
				)
			}
		} else if (alEq(hd, alSym("-")) && (alen == 1)) {
			return xanVcEval([]any{alSym("-"), 0, alHead(args)}, env, st, genv, expK)
		} else if (alEq(hd, alSym("-")) && (alen >= 2)) {
			if (alen == 2) {
				return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(alSym("-"), nil, ar, nil))
			} else {
				return xanVcEval(
					alCons(alSym("-"), alCons([]any{alSym("-"), nth(0, args), nth(1, args)}, alTail(alTail(args)))),
					env,
					st,
					genv,
					expK,
				)
			}
		} else if ((alEq(hd, alSym("/")) || alEq(hd, alSym("mod"))) && (alen == 2)) {
			return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(hd, nil, ar, nil))
		} else if ((alEq(hd, alSym("fx+")) ||
				alEq(hd, alSym("fx-")) ||
				alEq(hd, alSym("fx*")) ||
				alEq(hd, alSym("fx/")) ||
				alEq(hd, alSym("fxmod")) ||
				alEq(hd, alSym("fxshl"))) &&
			(alen == 2)) {
			return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(hd, true, ar, nil))
		} else if (alEq(hd, alSym("if")) && ((alen == 2) || (alen == 3))) {
			condE := nth(0, args)
			tE := nth(1, args)
			eE := func() any { if (alen == 3) { return nth(2, args) }; return nil }()
			return xanLetOk(
				(cr(xanVcEvalCond(condE, env, st, genv)))(),
				func() any {
					tEsts := xanVcNarrowNonnullEsts(condE, true, xanVcTagEnv(env, alHead(cr), nil))
					fEsts := xanVcNarrowNonnullEsts(condE, nil, xanVcTagEnv(env, alTail(cr), nil))
					tr0 := xanVcEvalOverEsts([]any{tE}, tEsts, genv, expK, nil)
					if alTruthy(alHead(tr0)) {
						tk := func() any {
							if ((expK == nil) &&
								pairp(alTail(tr0)) &&
								(!(alEq(alAt(alHead(alTail(tr0)), 1), alSym("empty-list"))))) {
								return xanStripUtd(alAt(alHead(alTail(tr0)), 1))
							} else {
								return expK
							}
						}()
						er0 := xanVcEvalOverEsts([]any{eE}, fEsts, genv, tk, nil)
						er1 := func() any { if ((alHead(er0) == nil) && (expK == nil) && (!(tk == nil))) { return xanVcEvalOverEsts([]any{eE}, fEsts, genv, nil, nil) }; return er0 }()
						if alTruthy(alHead(er1)) {
							return alCons(true, xanAppendFast(alTail(tr0), alTail(er1)))
						} else {
							return er1
						}
					} else if (!(expK == nil)) {
						return tr0
					} else {
						return xanLetOk(
							(er0(xanVcEvalOverEsts([]any{eE}, fEsts, genv, nil, nil)))(),
							func() any {
								ek := func() any { if (pairp(er0) && (!(alEq(alAt(alHead(er0), 1), alSym("empty-list"))))) { return xanStripUtd(alAt(alHead(er0), 1)) }; return nil }()
								if (ek == nil) {
									return tr0
								} else {
									return xanLetOk(
										(tr1(xanVcEvalOverEsts([]any{tE}, tEsts, genv, ek, nil)))(),
										alCons(true, xanAppendFast(tr1, er0)),
									)
								}
							}(),
						)
					}
				}(),
			)
		} else if alEq(hd, alSym("cond")) {
			return xanVcEvalCondClauses(args, []any{alCons(env, st)}, genv, expK, nil)
		} else if (alEq(hd, alSym("case")) && (alen >= 2)) {
			return xanLetOk(
				(ccr(xanCaseValidateClauses(alTail(args), nil, nil)))(sr(xanVcEval(alHead(args), env, st, genv, nil))),
				xanVcEvalCaseBrs(alTail(args), sr, env, genv, expK, nil),
			)
		} else if (alEq(hd, alSym("match")) && (alen >= 2)) {
			return xanLetOk(
				(sr(xanVcEval(alHead(args), env, st, genv, nil)))(),
				xanVcEvalMatchBrs(alTail(args), sr, env, genv, expK, nil),
			)
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			if (alen < 2) {
				return xanErrCat("Malformed ", alStr(hd))
			} else {
				return xanLetOk(
					(br(xanVcEvalLetBinds(alHead(args), env, []any{alCons(env, st)}, alEq(hd, alSym("let*")), genv)))(),
					xanVcEvalOverEsts(alTail(args), br, genv, expK, nil),
				)
			}
		} else if (alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) {
			return xanVcEvalBind(hd, args, env, st, genv, expK)
		} else if alEq(hd, alSym("values")) {
			if (alen == 0) {
				return alCons(nil, "Malformed (values): requires at least 1 argument")
			} else if (alen == 1) {
				ek1 := func() any { if (alTruthy(xanValuesKindP(expK)) && (xanProperListLen(alTail(expK)) == 1)) { return alHead(alTail(expK)) }; return expK }()
				return xanLetOk(
					(er(xanVcEval(alHead(args), env, st, genv, ek1)))(_sv(xanVcCheckSingleValueBrs(er))),
					alCons(true, er),
				)
			} else {
				slotEks := func() any { if (alTruthy(xanValuesKindP(expK)) && (xanProperListLen(alTail(expK)) == alen)) { return alTail(expK) }; return nil }()
				return xanLetOk((ar(xanVcEvalArgsTyped(args, slotEks, env, st, genv)))(), xanVcEvalValuesBrs(ar, nil))
			}
		} else if alEq(hd, alSym("lambda")) {
			return xanVcEvalLambda(expr, env, st, genv, expK)
		} else if (alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena"))) {
			return xanVcEvalProgn(args, env, st, genv, expK)
		} else if (alEq(hd, alSym("cons")) && (alen == 2)) {
			isPair := (pairp(expK) && alEq(alHead(expK), alSym("pair")))
			headEk := func() any {
				if alTruthy(isPair) {
					return alHead(alTail(expK))
				} else if (pairp(expK) && alEq(alHead(expK), alSym("list"))) {
					return alTail(expK)
				} else {
					return nil
				}
			}()
			tailEk := func() any {
				if alTruthy(isPair) {
					return alTail(alTail(expK))
				} else if ((!(expK == nil)) && alTruthy(xanListKindP(expK))) {
					return expK
				} else {
					return alSym("empty-list")
				}
			}()
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{headEk, tailEk}, env, st, genv)))(),
				xanVcEvalConsBrs(ar, expK, nil),
			)
		} else if alEq(hd, alSym("list")) {
			if (args == nil) {
				return xanVcEval(
					nil,
					env,
					st,
					genv,
					func() any { if ((!(expK == nil)) && alTruthy(xanListKindP(expK))) { return expK }; return alSym("empty-list") }(),
				)
			} else {
				return xanVcEval(
					[]any{alSym("cons"), alHead(args), alCons(alSym("list"), alTail(args))},
					env,
					st,
					genv,
					expK,
				)
			}
		} else if alEq(hd, alSym("vec")) {
			return xanVcEvalVecCtor(args, env, st, genv, expK)
		} else if (alEq(hd, alSym("i64-vec-len")) ||
			alEq(hd, alSym("i32-vec-len")) ||
			alEq(hd, alSym("u8-vec-len")) ||
			alEq(hd, alSym("f32-vec-len")) ||
			alEq(hd, alSym("i64-vec-make")) ||
			alEq(hd, alSym("i32-vec-make")) ||
			alEq(hd, alSym("u8-vec-make")) ||
			alEq(hd, alSym("f32-vec-make")) ||
			alEq(hd, alSym("i64-vec-ref")) ||
			alEq(hd, alSym("i32-vec-ref")) ||
			alEq(hd, alSym("u8-vec-ref")) ||
			alEq(hd, alSym("f32-vec-ref")) ||
			alEq(hd, alSym("i64-vec-set")) ||
			alEq(hd, alSym("i32-vec-set")) ||
			alEq(hd, alSym("u8-vec-set")) ||
			alEq(hd, alSym("f32-vec-set")) ||
			alEq(hd, alSym("i32-vec-add")) ||
			alEq(hd, alSym("f32-vec-add")) ||
			alEq(hd, alSym("i32-vec-dot")) ||
			alEq(hd, alSym("f32-vec-scale")) ||
			alEq(hd, alSym("u8-vec-find")) ||
			alEq(hd, alSym("i64-vec-sum")) ||
			alEq(hd, alSym("i32-vec-sum")) ||
			alEq(hd, alSym("u8-vec-sum")) ||
			alEq(hd, alSym("vec-len")) ||
			alEq(hd, alSym("vec-ref")) ||
			alEq(hd, alSym("len")) ||
			alEq(hd, alSym("length"))) {
			return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalVecOp(hd, ar, nil))
		} else if (alEq(hd, alSym("map-get-or")) ||
			alEq(hd, alSym("get-or")) ||
			alEq(hd, alSym("vec-get-or")) ||
			alEq(hd, alSym("pvec-get-or"))) {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{nil, nil, expK}, env, st, genv)))(),
				xanVcEvalSafeStdlib(hd, ar, nil),
			)
		} else if alEq(hd, alSym("list-head-or")) {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{alSym("empty-list"), expK}, env, st, genv)))(),
				xanVcEvalSafeStdlib(hd, ar, nil),
			)
		} else if alEq(hd, alSym("try-parse-lisp")) {
			return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalSafeStdlib(hd, ar, nil))
		} else if alHas(xanGeVmap(genv), hd) {
			eks := xanVcExpectedAdtArgKs(hd, genv, expK)
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, eks, env, st, genv)))(),
				xanVcEvalAdtCtor(hd, ar, genv, expK, nil),
			)
		} else if alHas(xanGeSopmap(genv), hd) {
			sinfo := alGet(xanGeSopmap(genv), hd)
			eks := xanVcExpectedStructArgKs(sinfo, genv, expK)
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, eks, env, st, genv)))(),
				xanVcEvalStructOp(sinfo, ar, genv, expK, nil),
			)
		} else if alHas(xanGeTsigs(genv), hd) {
			sig := alGet(xanGeTsigs(genv), hd)
			pkinds := func() any { if (alAt(sig, 8) == nil) { return alAt(sig, 1) }; return nil }()
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, pkinds, env, st, genv)))(),
				xanVcEvalFnCall(hd, ar, genv, expK, nil),
			)
		} else {
			return alCons(nil, alCat("Unsupported or unmodeled op in verified contract/body: (", alStr(hd), " ...)"))
		}
	} else {
		return alCons(nil, "Unsupported expression in verified function")
	}
}

// Wrap each path state in a list with a shared symbolic result term ID and kind.
func xanVcStsToBrs(sts any, vid any, k any, acc any) any {
	if (sts == nil) {
		return reverse(acc)
	} else {
		return xanVcStsToBrs(alTail(sts), vid, k, alCons([]any{vid, k, alHead(sts)}, acc))
	}
}

// Symbolically evaluate an expression on every state in a list while enforcing the 128-branch cap.
func xanVcEvalOnSts(expr any, env any, sts any, genv any, expK any, acc any) any {
	if (sts == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xanLetOk(
			(r(xanVcEval(expr, env, alHead(sts), genv, expK)))(),
			func() any {
				nacc := xanRevAppend(r, acc)
				if (xanProperListLen(nacc) > 128) {
					return alCons(nil, "Verification failed: branch limit (128) exceeded")
				} else {
					return xanVcEvalOnSts(expr, env, alTail(sts), genv, expK, nacc)
				}
			}(),
		)
	}
}

// Evaluate a cond test predicate across (env . state) pairs, returning narrowed true and false (env . state) lists.
func xanVcCondMapEsts(pred any, ests any, genv any, tacc any, facc any) any {
	if (ests == nil) {
		return alCons(true, alCons(reverse(tacc), reverse(facc)))
	} else {
		es := alHead(ests)
		env1 := alHead(es)
		st1 := alTail(es)
		return xanLetOk(
			(r(xanVcEvalCond(pred, env1, st1, genv)))(),
			xanVcCondMapEsts(
				pred,
				alTail(ests),
				genv,
				xanRevAppend(xanVcNarrowNonnullEsts(pred, true, xanVcTagEnv(env1, alHead(r), nil)), tacc),
				xanRevAppend(xanVcNarrowNonnullEsts(pred, nil, xanVcTagEnv(env1, alTail(r), nil)), facc),
			),
		)
	}
}

// Convert fallthrough (env . state) pairs of a cond expression into nil/false return branches.
func xanVcEstsToFalseBrs(ests any, acc any) any {
	if (ests == nil) {
		return reverse(acc)
	} else {
		return xanVcEstsToFalseBrs(
			alTail(ests),
			alCons([]any{xanStFalseId(), alSym("bool"), alTail(alHead(ests))}, acc),
		)
	}
}

// Symbolically evaluate cond clauses sequentially with nullable narrowing, returning false/nil on fallthrough.
func xanVcEvalCondClauses(cls any, ests any, genv any, expK any, acc any) any {
	if (ests == nil) {
		return alCons(true, reverse(acc))
	} else if (cls == nil) {
		if ((!(expK == nil)) && (alTruthy(xanListKindP(expK)) || alTruthy(xanOptKindP(expK)))) {
			return xanLetOk(
				(fr(xanVcEvalOverEsts([]any{nil}, ests, genv, expK, nil)))(),
				alCons(true, xanRevAppend(acc, fr)),
			)
		} else {
			return alCons(true, xanRevAppend(acc, xanVcEstsToFalseBrs(ests, nil)))
		}
	} else {
		cl := alHead(cls)
		test := alHead(cl)
		body := alTail(cl)
		return xanLetOk(
			(cr(xanVcCondMapEsts(test, ests, genv, nil, nil)))(),
			func() any {
				tests := alHead(cr)
				fests := alTail(cr)
				return xanLetOk(
					(tr(xanVcEvalOverEsts(body, tests, genv, expK, nil)))(),
					xanVcEvalCondClauses(alTail(cls), fests, genv, expK, xanRevAppend(tr, acc)),
				)
			}(),
		)
	}
}

// Validate case clause structure and reject duplicate default (t/else) branches or improper datum lists.
func xanCaseValidateClauses(cls any, seenDef any, seenKeys any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2))) {
			return alCons(nil, "Malformed case clause")
		} else {
			keys := alHead(cl)
			if (alEq(keys, alSym("else")) || alEq(keys, true)) {
				if alTruthy(seenDef) {
					return alCons(nil, "Duplicate else clause in case")
				} else {
					return xanCaseValidateClauses(alTail(cls), true, seenKeys)
				}
			} else if (pairp(keys) && (!alTruthy(xanProperListP(keys)))) {
				return alCons(nil, "Malformed case datum list")
			} else {
				return xanLetOk(
					(sk2(
						xanCaseAddKeys(
							func() any {
								if pairp(keys) {
									return keys
								} else if (keys == nil) {
									return nil
								} else {
									return []any{keys}
								}
							}(),
							seenKeys,
						),
					))(),
					xanCaseValidateClauses(alTail(cls), seenDef, sk2),
				)
			}
		}
	}
}

// Type-prefixed tag of a case datum (compiler parity with xa-chk-case-key-tag: distinct types never collide).
func xanCaseKeyTag(k any) any {
	if (k == nil) {
		return "o:nil"
	} else if symbolp(k) {
		return alCat("y:", stringDowncase(alStr(k)))
	} else if numberp(k) {
		return alCat("n:", alStr(k))
	} else if stringp(k) {
		return alCat("s:", k)
	} else {
		return alCat("o:", formatSexp(k))
	}
}

// Add a clause's datums to the seen tags, failing like the compiler on any key repeated across or within arms.
func xanCaseAddKeys(ks any, seen any) any {
	if (!pairp(ks)) {
		return alCons(true, seen)
	} else {
		tag := xanCaseKeyTag(alHead(ks))
		if alTruthy(member(tag, seen)) {
			return alCons(nil, alCat("Duplicate case key ", func() any { if (alHead(ks) == nil) { return "nil" }; return alStr(alHead(ks)) }()))
		} else {
			return xanCaseAddKeys(alTail(ks), alCons(tag, seen))
		}
	}
}

// Split a state across a case clause's default marker, single datum, or datum list.
func xanVcCaseMatchKeys(keys any, sv any, sk any, st any) any {
	if (alEq(keys, alSym("else")) || alEq(keys, true)) {
		return alCons(true, alCons([]any{st}, nil))
	} else if (keys == nil) {
		return alCons(true, alCons(nil, []any{st}))
	} else if (pairp(keys) && alTruthy(xanProperListP(keys))) {
		return xanVcCaseMatchKeyList(keys, sv, sk, []any{st}, nil)
	} else {
		return xanVcCaseMatchKeyList([]any{keys}, sv, sk, []any{st}, nil)
	}
}

// Match a case clause's list of literal datums sequentially, accumulating matched and unmatched states.
func xanVcCaseMatchKeyList(ks any, sv any, sk any, remSts any, macc any) any {
	if ((ks == nil) || (remSts == nil)) {
		return alCons(true, alCons(reverse(macc), remSts))
	} else {
		k := alHead(ks)
		return xanLetOk(
			(r(xanVcCaseOneKey(k, sv, sk, remSts, nil, nil)))(),
			xanVcCaseMatchKeyList(alTail(ks), sv, sk, alTail(r), xanRevAppend(alHead(r), macc)),
		)
	}
}

// Split states on equality/disequality against one integer, symbol, or string case datum.
func xanVcCaseOneKey(k any, sv any, sk any, sts any, macc any, facc any) any {
	if (sts == nil) {
		return xanLetOk(
			(mp(xanVcPruneStates(reverse(macc), nil)))(fp(xanVcPruneStates(reverse(facc), nil))),
			alCons(true, alCons(mp, fp)),
		)
	} else {
		st := alHead(sts)
		if (numberp(k) && alEq(sk, alSym("int"))) {
			return xanVcCaseOneKey(
				k,
				sv,
				sk,
				alTail(sts),
				alCons(xanStAddEqInt(st, xanLinAdd(xanLinVar(sv), xanLinConst((0 - k)))), macc),
				alCons(xanStAddLe(st, xanLinAdd(xanLinVarC(sv, -1), xanLinConst((k + 1)))), alCons(xanStAddLe(st, xanLinAdd(xanLinVar(sv), xanLinConst((1 + (0 - k))))), facc)),
			)
		} else if (symbolp(k) && alEq(sk, alSym("sym"))) {
			lr := xanStLit(st, k, alSym("sym"))
			return xanVcCaseOneKey(
				k,
				sv,
				sk,
				alTail(sts),
				alCons(xanStAddTeq(alTail(lr), sv, alHead(lr)), macc),
				alCons(xanStAddTne(alTail(lr), sv, alHead(lr)), facc),
			)
		} else if (stringp(k) && alEq(sk, alSym("str"))) {
			lr := xanStLit(st, k, alSym("str"))
			return xanVcCaseOneKey(
				k,
				sv,
				sk,
				alTail(sts),
				alCons(xanStAddTeq(alTail(lr), sv, alHead(lr)), macc),
				alCons(xanStAddTne(alTail(lr), sv, alHead(lr)), facc),
			)
		} else {
			return alCons(nil, "Unsupported case key type in verified function")
		}
	}
}

// Symbolically evaluate case clauses across surviving scrutinee states, returning nil on fallthrough.
func xanVcEvalCaseClauses(cls any, sv any, sk any, env any, sts any, genv any, expK any, acc any) any {
	if (sts == nil) {
		return alCons(true, reverse(acc))
	} else if (cls == nil) {
		if ((!(expK == nil)) && alTruthy(xanListKindP(expK))) {
			return xanLetOk(
				(fr(xanVcEvalOnSts(nil, env, sts, genv, expK, nil)))(),
				alCons(true, xanRevAppend(acc, fr)),
			)
		} else {
			return alCons(true, xanRevAppend(acc, xanVcStsToBrs(sts, xanStFalseId(), alSym("bool"), nil)))
		}
	} else {
		cl := alHead(cls)
		keys := alHead(cl)
		body := alTail(cl)
		return xanLetOk(
			(mr(xanVcCaseSplitSts(keys, sv, sk, sts, nil, nil)))(br(xanVcEvalOverEsts(body, xanVcTagEnv(env, alHead(mr), nil), genv, expK, nil))),
			xanVcEvalCaseClauses(alTail(cls), sv, sk, env, alTail(mr), genv, expK, xanRevAppend(br, acc)),
		)
	}
}

// Partition a list of scrutinee states into those matching a case clause's keys and those falling through.
func xanVcCaseSplitSts(keys any, sv any, sk any, sts any, macc any, facc any) any {
	if (sts == nil) {
		return alCons(true, alCons(reverse(macc), reverse(facc)))
	} else {
		return xanLetOk(
			(r(xanVcCaseMatchKeys(keys, sv, sk, alHead(sts))))(),
			xanVcCaseSplitSts(
				keys,
				sv,
				sk,
				alTail(sts),
				xanRevAppend(alHead(r), macc),
				xanRevAppend(alTail(r), facc),
			),
		)
	}
}

// Dispatch symbolic case evaluation across every branch returned by evaluating the scrutinee.
func xanVcEvalCaseBrs(cls any, sbrs any, env any, genv any, expK any, acc any) any {
	if (sbrs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(sbrs)
		if alTruthy(xanValuesKindP(alAt(b, 1))) {
			return alCons(nil, "Multi-value (values ...) cannot be used as case scrutinee")
		} else {
			return xanLetOk(
				(r(xanVcEvalCaseClauses(cls, alAt(b, 0), alAt(b, 1), env, []any{alAt(b, 2)}, genv, expK, nil)))(),
				xanVcEvalCaseBrs(cls, alTail(sbrs), env, genv, expK, xanRevAppend(r, acc)),
			)
		}
	}
}

// Dispatch symbolic match evaluation across every branch returned by evaluating the scrutinee.
func xanVcEvalMatchBrs(cls any, sbrs any, env any, genv any, expK any, acc any) any {
	if (sbrs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(sbrs)
		if alTruthy(xanValuesKindP(alAt(b, 1))) {
			return alCons(nil, "Multi-value (values ...) cannot be used as match scrutinee")
		} else {
			return xanLetOk(
				(r(
					xanVcEvalMatchClauses(
						cls,
						alAt(b, 0),
						alAt(b, 1),
						env,
						[]any{alAt(b, 2)},
						map[any]any{},
						genv,
						expK,
						nil,
					),
				))(),
				xanVcEvalMatchBrs(cls, alTail(sbrs), env, genv, expK, xanRevAppend(r, acc)),
			)
		}
	}
}

// Symbolically evaluate (cons h t), supporting typed `(pair A B)` construction as well as proper lists with vlen(cons) = vlen(t) + 1.
func xanVcEvalConsBrs(brs any, expK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		hid := nth(0, alAt(b, 0))
		tid := nth(1, alAt(b, 0))
		hk := nth(0, alAt(b, 1))
		tk := nth(1, alAt(b, 1))
		st := alAt(b, 2)
		if (pairp(expK) && alEq(alHead(expK), alSym("pair"))) {
			ak := alHead(alTail(expK))
			bk := alTail(alTail(expK))
			if (!(alTruthy(xanKindCompatP(xanStripUtd(hk), ak)))) {
				return alCons(nil, alCat("cons pair car type mismatch: expected ", alStr(ak), ", got ", alStr(hk)))
			} else if (!(alTruthy(xanKindCompatP(xanStripUtd(tk), bk)))) {
				return alCons(nil, alCat("cons pair cdr type mismatch: expected ", alStr(bk), ", got ", alStr(tk)))
			} else {
				return xanLetOk(
					(s0(func() any { if (alEq(hk, alSym("int")) && (alEq(ak, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ak)))) { return xanVcProveRange(st, hid, xanFxMin(), xanFxMax(), "cons pair car i64 fix61") }; return alCons(true, st) }()))(s1(func() any { if (alEq(tk, alSym("int")) && (alEq(bk, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(bk)))) { return xanVcProveRange(s0, tid, xanFxMin(), xanFxMax(), "cons pair cdr i64 fix61") }; return alCons(true, s0) }())),
					func() any {
						ar := xanStApp(s1, "cons", alSym("cons"), []any{hid, tid}, expK)
						return xanVcEvalConsBrs(alTail(brs), expK, alCons([]any{alHead(ar), expK, alTail(ar)}, acc))
					}(),
				)
			}
		} else if (!alTruthy(xanListKindP(tk))) {
			return xanErrCat("cons tail must be a list in verified function, got ", alStr(tk))
		} else if (pairp(tk) &&
			alEq(alHead(tk), alSym("list")) &&
			(!(alTruthy(xanKindCompatP(xanStripUtd(hk), alTail(tk)))))) {
			return alCons(nil, alCat("cons element type mismatch: expected ", alStr(alTail(tk)), ", got ", alStr(hk)))
		} else {
			lk := func() any {
				if alEq(tk, alSym("empty-list")) {
					return alCons(alSym("list"), xanStripUtd(hk))
				} else if alEq(tk, alSym("list")) {
					return alSym("list")
				} else {
					return tk
				}
			}()
			return xanLetOk(
				(s0(
					func() any {
						if (pairp(lk) &&
							alEq(alHead(lk), alSym("list")) &&
							(alEq(alTail(lk), alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(alTail(lk)))) &&
							alEq(hk, alSym("int"))) {
							return xanVcProveRange(st, hid, xanFxMin(), xanFxMax(), "cons i64 element fix61")
						} else {
							return alCons(true, st)
						}
					}(),
				))(),
				func() any {
					ar := xanStApp(s0, "cons", alSym("cons"), []any{hid, tid}, lk)
					cid := alHead(ar)
					l1 := xanStVlen(alTail(ar), tid)
					l2 := xanStVlen(alTail(l1), cid)
					s3 := xanStAddEqInt(
						alTail(l2),
						xanLinSub(xanLinVar(alHead(l2)), xanLinAdd(xanLinVar(alHead(l1)), xanLinConst(1))),
					)
					return xanVcEvalConsBrs(alTail(brs), expK, alCons([]any{cid, lk, s3}, acc))
				}(),
			)
		}
	}
}

// Does the compiler emit a runtime check for a declared struct/ADT field type (on the generated accessor's return, the
// constructor's parameter and the updater's new value)? Mirrors `xa-norm-type-in`: only a type parameter of the
// declaration, `any`/`val`, `bool` and their `(? T)` forms erase to an unchecked code; every other field type is checked,
// in generic declarations too (a concrete `i64`, `str`, `(list a)`, `(? i64)` or `(tuple ...)` field of `(G a)`).
func xanFieldTypeGuardedP(ty any, tps any) any {
	if symbolp(ty) {
		s := stringDowncase(alStr(ty))
		return (!((!(member(ty, tps) == nil)) ||
			alEqual(s, "any") ||
			alEqual(s, "val") ||
			alEqual(s, "t") ||
			alEqual(s, "nil") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean")))
	} else if (pairp(ty) &&
		alTruthy(xanProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(xanProperListLen(ty) == 2) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?")) {
		return xanFieldTypeGuardedP(alHead(alTail(ty)), tps)
	} else {
		return true
	}
}

// Per-field runtime-guard flags (`xan-field-type-guarded-p`) of a struct's or ADT variant's `(name . type)` field specs,
// used for constructor/updater range assumptions, contract fail-closed checks and accessor trap events.
func xanFieldGuards(fspecs any, tps any, acc any) any {
	if (fspecs == nil) {
		return reverse(acc)
	} else {
		return xanFieldGuards(
			alTail(fspecs),
			tps,
			alCons(xanFieldTypeGuardedP(alTail(alHead(fspecs)), tps), acc),
		)
	}
}

// ADT constructor call (C a1 ... ak)
func xanVcEvalAdtCtor(cname any, brs any, genv any, expK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		aids := alAt(b, 0)
		aks := alAt(b, 1)
		st := alAt(b, 2)
		vrec := alGet(xanGeVmap(genv), cname)
		dname := alAt(vrec, 0)
		fspecs := alAt(vrec, 2)
		drec := alGet(xanGeDmap(genv), dname)
		tps := alAt(drec, 0)
		if alTruthy(xanTypeMentionsFutureP(dname, xanGeSmap(genv), xanGeDmap(genv), map[any]any{})) {
			return alCons(nil, alCat("Verification error: ADT '", alStr(dname), "' contains future/(future T) and fails closed in pure verification"))
		} else if (!(xanProperListLen(aids) == xanProperListLen(fspecs))) {
			return xanErrCat("Arity mismatch in ADT constructor ", alStr(cname))
		} else {
			tpSet := xanModBindSyms(tps, map[any]any{})
			initBind := func() any { if (pairp(expK) && alEq(alHead(expK), alSym("data")) && alEq(alHead(alTail(expK)), dname)) { return xanBindTparams(tps, alTail(alTail(expK)), map[any]any{}) }; return map[any]any{} }()
			ftys := xanExtractFieldTypes(fspecs, nil)
			ur := xanUnifyList(ftys, aks, tpSet, initBind)
			if (alHead(ur) == nil) {
				return xanErrCat("Type mismatch in ADT constructor ", alStr(cname))
			} else {
				tr := xanResolveTpArgs(tps, alTail(ur), nil)
				if (alHead(tr) == nil) {
					return xanErrCat("Cannot infer type parameters for ADT constructor ", alStr(cname))
				} else {
					targs := alTail(tr)
					tpBind := xanBindTparams(tps, targs, map[any]any{})
					fkr := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
					if ((alHead(fkr) == nil) || (alHead(xanVcCheckArgKinds(aks, alTail(fkr), cname)) == nil)) {
						return xanErrCat("Field type mismatch in ADT constructor ", alStr(cname))
					} else {
						rk := alCons(alSym("data"), alCons(dname, targs))
						gs := xanFieldGuards(fspecs, tps, nil)
						ar := xanStApp(st, alCat("ctor:", alStr(cname)), alCons(alSym("ctor"), cname), aids, rk)
						cid := alHead(ar)
						return xanLetOk(
							(cchk(func() any { if alEq(xanStMode(st), alSym("off")) { return xanVcContractGuardCheck(aks, alTail(fkr), gs, cname) }; return alCons(true, nil) }()))(
								se(func() any { if alTruthy(xanAnyUtdP(aks)) { return xanStEvent(alTail(ar), alSym("ctor"), []any{cid}) }; return alCons(true, alTail(ar)) }()),
								brng(
									xanVcGuardIntArgs(
										aids,
										aks,
										alTail(fkr),
										gs,
										xanFxMin(),
										xanFxMax(),
										xanStAddIntFacts(se, aids, aks),
										alCat("ADT ", alStr(cname), " i64 field fix61"),
									),
								),
							),
							func() any {
								sr := xanStSizeof(brng, cid)
								s2 := xanVcAddAdtSizeofEq(
									alHead(sr),
									aids,
									xanListMap(
										func(k any) any {
											return xanStripUtd(k)
										},
										aks,
									),
									alTail(sr),
								)
								return xanVcEvalAdtCtor(cname, alTail(brs), genv, expK, alCons([]any{cid, rk, s2}, acc))
							}(),
						)
					}
				}
			}
		}
	}
}

// Struct ops: make-S, S-f, S-with-f
// Populate the struct-op lookup map with accessor ('get) and updater ('with) descriptors for a struct's fields.
func xanBuildSopmapFields(sn any, sstr any, srec any, fields any, idx any, m any) any {
	if (fields == nil) {
		return m
	} else {
		f := alHead(fields)
		fstr := stringDowncase(alStr(alHead(f)))
		m1 := alPut(m, alSym(alCat(sstr, "-", fstr)), []any{alSym("get"), sn, srec, idx, alTail(f)})
		m2 := alPut(m1, alSym(alCat(sstr, "-with-", fstr)), []any{alSym("with"), sn, srec, idx, alTail(f)})
		return xanBuildSopmapFields(sn, sstr, srec, alTail(fields), alWrap((idx + 1)), m2)
	}
}

// Map every symbol alias in a list to a shared descriptor value.
func xanPutSymList(syms any, val any, m any) any {
	if (syms == nil) {
		return m
	} else {
		return xanPutSymList(alTail(syms), val, alPut(m, alHead(syms), val))
	}
}

// Build the complete struct-op lookup table mapping make-S, S-f, and S-with-f to their descriptors.
func xanBuildSopmap(snames any, smap any, m any) any {
	if (snames == nil) {
		return m
	} else {
		sn := alHead(snames)
		sstr := stringDowncase(alStr(sn))
		srec := alGet(smap, sn)
		__th_1 := m
		__th_2 := xanPutSymList(xanStructMakeSyms(sn), []any{alSym("make"), sn, srec}, __th_1)
		__th_3 := xanBuildSopmapFields(sn, sstr, srec, alAt(srec, 1), 0, __th_2)
		return xanBuildSopmap(alTail(snames), smap, __th_3)
	}
}

// Return true if every field of a struct has integer kind 'int.
func xanStructFieldsAllIntP(fspecs any, smap any, dmap any) any {
	if (fspecs == nil) {
		return true
	} else if alEq(xanTypeKind(alTail(alHead(fspecs)), smap, dmap, nil), alSym("int")) {
		return xanStructFieldsAllIntP(alTail(fspecs), smap, dmap)
	} else {
		return nil
	}
}

// Detect monomorphic 1..6-field all-i64 structs that the compiler stores as raw 64-bit integers instead of fix61.
func xanStructIsRawI64P(srec any, smap any, dmap any) any {
	tps := alAt(srec, 0)
	fspecs := alAt(srec, 1)
	nf := xanProperListLen(fspecs)
	return alAnd(
		(tps == nil),
		func() any {
			return alAnd(
				(nf >= 1),
				func() any {
					return alAnd((nf <= 6), func() any { return xanStructFieldsAllIntP(fspecs, smap, dmap) })
				},
			)
		},
	)
}

// Symbolically evaluate make-S, S-f, and S-with-f (lowering updaters to make-S), checking field types and int bounds.
func xanVcEvalStructOp(sinfo any, brs any, genv any, expK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		aids := alAt(b, 0)
		aks := alAt(b, 1)
		st := alAt(b, 2)
		kind := alAt(sinfo, 0)
		sn := alAt(sinfo, 1)
		srec := alAt(sinfo, 2)
		tps := alAt(srec, 0)
		fspecs := alAt(srec, 1)
		isRaw := xanStructIsRawI64P(srec, xanGeSmap(genv), xanGeDmap(genv))
		intLo := func() any { if alTruthy(isRaw) { return xanI64RawMin() }; return xanFxMin() }()
		intHi := func() any { if alTruthy(isRaw) { return xanI64RawMax() }; return xanFxMax() }()
		if alTruthy(xanTypeMentionsFutureP(sn, xanGeSmap(genv), xanGeDmap(genv), map[any]any{})) {
			return alCons(nil, alCat("Verification error: struct '", alStr(sn), "' contains future/(future T) and fails closed in pure verification"))
		} else if alEq(kind, alSym("make")) {
			if (!(xanProperListLen(aids) == xanProperListLen(fspecs))) {
				return xanErrCat("Arity mismatch in make-", alStr(sn))
			} else {
				tpSet := xanModBindSyms(tps, map[any]any{})
				initBind := func() any { if (pairp(expK) && alEq(alHead(expK), alSym("struct")) && alEq(alHead(alTail(expK)), sn)) { return xanBindTparams(tps, alTail(alTail(expK)), map[any]any{}) }; return map[any]any{} }()
				ftys := xanExtractFieldTypes(fspecs, nil)
				ur := xanUnifyList(ftys, aks, tpSet, initBind)
				if (alHead(ur) == nil) {
					return xanErrCat("Type mismatch in make-", alStr(sn))
				} else {
					tr := xanResolveTpArgs(tps, alTail(ur), nil)
					if (alHead(tr) == nil) {
						return xanErrCat("Cannot infer type params for make-", alStr(sn))
					} else {
						targs := alTail(tr)
						tpBind := xanBindTparams(tps, targs, map[any]any{})
						fkr := xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, nil)
						if ((alHead(fkr) == nil) || (alHead(xanVcCheckArgKinds(aks, alTail(fkr), sn)) == nil)) {
							return xanErrCat("Field type mismatch in make-", alStr(sn))
						} else {
							rk := alCons(alSym("struct"), alCons(sn, targs))
							gs := xanFieldGuards(fspecs, tps, nil)
							ar := xanStApp(st, alCat("smake:", alStr(sn)), alCons(alSym("smake"), sn), aids, rk)
							return xanLetOk(
								(cchk(func() any { if alEq(xanStMode(st), alSym("off")) { return xanVcContractGuardCheck(aks, alTail(fkr), gs, alCat("make-", alStr(sn))) }; return alCons(true, nil) }()))(
									se(func() any { if alTruthy(xanAnyUtdP(aks)) { return xanStEvent(alTail(ar), alSym("make"), []any{alHead(ar)}) }; return alCons(true, alTail(ar)) }()),
									brng(
										xanVcGuardIntArgs(
											aids,
											aks,
											alTail(fkr),
											gs,
											intLo,
											intHi,
											xanStAddIntFacts(se, aids, aks),
											alCat("make-", alStr(sn), func() any { if alTruthy(isRaw) { return " i64 raw64" }; return " i64 fix61" }()),
										),
									),
								),
								xanVcEvalStructOp(sinfo, alTail(brs), genv, expK, alCons([]any{alHead(ar), rk, brng}, acc)),
							)
						}
					}
				}
			}
		} else if alEq(kind, alSym("get")) {
			if (!(xanProperListLen(aids) == 1)) {
				return xanErrCat("Struct accessor expects 1 arg for ", alStr(sn))
			} else {
				sk := xanStripUtd(nth(0, aks))
				sid := nth(0, aids)
				fidx := alAt(sinfo, 3)
				fty := alAt(sinfo, 4)
				if (!(pairp(sk) && alEq(alHead(sk), alSym("struct")) && alEq(alHead(alTail(sk)), sn))) {
					return xanErrCat("Struct accessor type mismatch for ", alStr(sn))
				} else {
					tpBind := xanBindTparams(tps, alTail(alTail(sk)), map[any]any{})
					fk := xanTypeKind(fty, xanGeSmap(genv), xanGeDmap(genv), tpBind)
					if (fk == nil) {
						return alCons(nil, "Could not resolve struct field type")
					} else {
						inContract := alEq(xanStMode(st), alSym("off"))
						checked := ((tps == nil) &&
							(!alTruthy(xanBoolOrOptBoolP(fk))) &&
							(!alTruthy(xanOptKindP(fk))) &&
							(!alTruthy(xanUnionKindP(fk))) &&
							(!alTruthy(xanTupleKindP(fk))))
						fieldGuarded := xanFieldTypeGuardedP(fty, tps)
						rk := func() any { if (alTruthy(checked) && (!alTruthy(inContract))) { return fk }; return xanUtdKind(fk) }()
						ar := xanStApp(
							st,
							alCat("sget:", alStr(sn), ":", alStr(fidx)),
							alCons(alSym("sget"), alCons(sn, fidx)),
							[]any{sid},
							fk,
						)
						gid := alHead(ar)
						s1 := alTail(ar)
						mayTrap := alOr(
							xanUtdP(nth(0, aks)),
							func() any {
								return alAnd(fieldGuarded, func() any { return (!alTruthy(isRaw)) })
							},
						)
						return xanLetOk(
							(s1e(func() any { if alTruthy(mayTrap) { return xanStEvent(s1, alCons(alSym("acc"), alCat(alStr(sn), ":", alStr(fidx))), []any{sid}) }; return alCons(true, s1) }()))(),
							func() any {
								s1b := func() any { if (alTruthy(checked) && alEq(fk, alSym("int")) && (!alTruthy(inContract))) { return xanStAssumeRange(s1e, gid, intLo, intHi) }; return s1e }()
								sd := alGet(alAt(s1b, 1), sid)
								s2 := func() any {
									if (alEq(alAt(sd, 0), alSym("app")) &&
										pairp(alAt(sd, 1)) &&
										alEq(alHead(alAt(sd, 1)), alSym("smake")) &&
										alEq(alTail(alAt(sd, 1)), sn)) {
										return xanStAddTeq(s1b, gid, nth(fidx, alAt(sd, 2)))
									} else {
										return s1b
									}
								}()
								return xanVcEvalStructOp(sinfo, alTail(brs), genv, expK, alCons([]any{gid, rk, s2}, acc))
							}(),
						)
					}
				}
			}
		} else if alEq(kind, alSym("with")) {
			if (!(xanProperListLen(aids) == 2)) {
				return xanErrCat("Struct updater expects 2 args for ", alStr(sn))
			} else {
				sk := xanStripUtd(nth(0, aks))
				sid := nth(0, aids)
				vid := nth(1, aids)
				vk := nth(1, aks)
				fidx := alAt(sinfo, 3)
				fty := alAt(sinfo, 4)
				if (!(pairp(sk) && alEq(alHead(sk), alSym("struct")) && alEq(alHead(alTail(sk)), sn))) {
					return xanErrCat("Struct updater type mismatch for ", alStr(sn))
				} else {
					tpBind := xanBindTparams(tps, alTail(alTail(sk)), map[any]any{})
					fk := xanTypeKind(fty, xanGeSmap(genv), xanGeDmap(genv), tpBind)
					fg := xanFieldTypeGuardedP(fty, tps)
					if ((fk == nil) || (!(alTruthy(xanKindGuardCompatP(vk, fk, true))))) {
						return xanErrCat("Struct updater value type mismatch for ", alStr(sn))
					} else {
						return xanLetOk(
							(cchk(
								func() any {
									if alEq(xanStMode(st), alSym("off")) {
										return xanVcContractGuardCheck(
											[]any{nth(0, aks), vk},
											[]any{sk, fk},
											[]any{true, fg},
											alCat(stringDowncase(alStr(sn)), "-with-", alStr(alHead(nth(fidx, fspecs)))),
										)
									} else {
										return alCons(true, nil)
									}
								}(),
							))(
								se(func() any { if (alTruthy(xanUtdP(nth(0, aks))) || alTruthy(xanUtdP(vk))) { return xanStEvent(st, alCons(alSym("with"), alCat(alStr(sn), ":", alStr(fidx))), []any{sid, vid}) }; return alCons(true, st) }()),
								brng(
									xanVcGuardIntArgs(
										[]any{vid},
										[]any{vk},
										[]any{fk},
										[]any{fg},
										intLo,
										intHi,
										se,
										alCat(alStr(sn), "-with i64", func() any { if alTruthy(isRaw) { return " raw64" }; return " fix61" }()),
									),
								),
								fr(xanVcBuildUpdatedFields(sn, fspecs, tpBind, sid, fidx, vid, 0, brng, genv, nil)),
							),
							func() any {
								fids := alHead(fr)
								s1 := alTail(fr)
								ar := xanStApp(s1, alCat("smake:", alStr(sn)), alCons(alSym("smake"), sn), fids, sk)
								return xanVcEvalStructOp(
									sinfo,
									alTail(brs),
									genv,
									expK,
									alCons([]any{alHead(ar), sk, alTail(ar)}, acc),
								)
							}(),
						)
					}
				}
			}
		} else {
			return alCons(nil, "Unknown struct op")
		}
	}
}

// Build the field-ID vector for S-with-f(s, v) by projecting unchanged fields via sget and substituting v at fidx.
func xanVcBuildUpdatedFields(sn any, fspecs any, tpBind any, sid any, fidx any, vid any, cur any, st any, genv any, acc any) any {
	if (fspecs == nil) {
		return alCons(true, alCons(reverse(acc), st))
	} else if (cur == fidx) {
		return xanVcBuildUpdatedFields(
			sn,
			alTail(fspecs),
			tpBind,
			sid,
			fidx,
			vid,
			alWrap((cur + 1)),
			st,
			genv,
			alCons(vid, acc),
		)
	} else {
		fk := xanTypeKind(alTail(alHead(fspecs)), xanGeSmap(genv), xanGeDmap(genv), tpBind)
		if (fk == nil) {
			return alCons(nil, "Could not resolve struct field type")
		} else {
			ar := xanStApp(
				st,
				alCat("sget:", alStr(sn), ":", alStr(cur)),
				alCons(alSym("sget"), alCons(sn, cur)),
				[]any{sid},
				fk,
			)
			return xanVcBuildUpdatedFields(
				sn,
				alTail(fspecs),
				tpBind,
				sid,
				fidx,
				vid,
				alWrap((cur + 1)),
				alTail(ar),
				genv,
				alCons(alHead(ar), acc),
			)
		}
	}
}

// Instantiate a monomorphic or polymorphic function signature against call-site argument and expected return kinds.
func xanVcInstFnSig(sig any, aks any, expK any, smap any, dmap any, fname any) any {
	fnTps := alAt(sig, 8)
	if (fnTps == nil) {
		return alCons(true, []any{alAt(sig, 1), alAt(sig, 2), nil})
	} else {
		ptypes := alAt(sig, 9)
		retTy := alAt(sig, 10)
		tpSet := xanModBindSyms(fnTps, map[any]any{})
		ur0 := xanUnifyList(ptypes, aks, tpSet, map[any]any{})
		if (alHead(ur0) == nil) {
			return xanErrCat("Type mismatch in polymorphic call to ", alStr(fname))
		} else {
			ur1 := func() any { if (!(expK == nil)) { return xanUnifyOne(retTy, expK, tpSet, alTail(ur0)) }; return ur0 }()
			if (alHead(ur1) == nil) {
				return xanErrCat("Return type mismatch in polymorphic call to ", alStr(fname))
			} else {
				tr := xanResolveTpArgs(fnTps, alTail(ur1), nil)
				if (alHead(tr) == nil) {
					return xanErrCat("Cannot infer type parameters in call to ", alStr(fname))
				} else {
					tpBind := xanBindTparams(fnTps, alTail(tr), map[any]any{})
					pkr := xanTypedParamKindsIn(ptypes, smap, dmap, tpBind, nil)
					rk := xanTypeKind(retTy, smap, dmap, tpBind)
					if ((alHead(pkr) == nil) || (rk == nil)) {
						return xanErrCat("Could not instantiate polymorphic signature of ", alStr(fname))
					} else {
						return alCons(true, []any{alTail(pkr), rk, tpBind})
					}
				}
			}
		}
	}
}

// Contracts never run, so a call inside a requires/ensures/decreases/law predicate must not lean on its parameter guards:
// an unvalidated argument for a runtime-guarded (non-bool, non-any) parameter fails closed instead of being assumed.
func xanVcContractGuardCheck(aks any, pkinds any, gs any, fname any) any {
	if ((aks == nil) || (pkinds == nil) || (gs == nil)) {
		return alCons(true, nil)
	} else if (alTruthy(alHead(gs)) &&
		alTruthy(xanUtdP(alHead(aks))) &&
		(!(alEq(alHead(pkinds), alSym("any")))) &&
		(!alTruthy(xanBoolOrOptBoolP(alHead(pkinds))))) {
		return alCons(nil, alCat("Contract calls ", alStr(fname), " with an unvalidated argument for a runtime-guarded parameter; ", "contracts never run that guard, so the call is unmodeled (validate the value first)"))
	} else {
		return xanVcContractGuardCheck(alTail(aks), alTail(pkinds), alTail(gs), fname)
	}
}

// User Function Call Evaluator (Preconditions, Termination, IH / Non-Rec Inlining)
func xanVcEvalFnCall(fname any, brs any, genv any, expK any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		aids := alAt(b, 0)
		aks := alAt(b, 1)
		st0 := alAt(b, 2)
		sig := alGet(xanGeTsigs(genv), fname)
		pnames := alAt(sig, 0)
		formalRetK := alAt(sig, 2)
		reqs := alAt(sig, 3)
		ens := alAt(sig, 4)
		decs := alAt(sig, 5)
		isRec := alAt(sig, 6)
		return xanLetOk(
			(inst(xanVcInstFnSig(sig, aks, expK, xanGeSmap(genv), xanGeDmap(genv), fname)))(),
			func() any {
				pkinds := alAt(inst, 0)
				rawRetK := alAt(inst, 1)
				retK := xanUnwrapSingleVal(rawRetK)
				instTpBind := alAt(inst, 2)
				gCall := func() any {
					if alHas(xanGeFnmap(genv), fname) {
						dc := alGet(xanGeFnmap(genv), fname)
						otctx := xanGeTctx(genv)
						ntctx := []any{
							alAt(otctx, 0),
							alAt(otctx, 1),
							instTpBind,
							xanModBindSyms(alAt(dc, 10), map[any]any{}),
							xanModBindSyms(alAt(dc, 11), map[any]any{}),
						}
						return xanGeWithInline(genv, xanGeIdepth(genv), ntctx)
					} else {
						return xanGeWithScope(genv, xanGeIdepth(genv), instTpBind)
					}
				}()
				gs := xanSigParamGuards(sig)
				retGuarded := ((!alTruthy(xanSigRetBareTparamP(sig))) && (!alTruthy(xanValuesKindP(formalRetK))))
				resK := xanUnwrapSingleVal(xanMarkPolyRetKind(alAt(sig, 10), rawRetK, alAt(sig, 8)))
				inContract := alEq(xanStMode(st0), alSym("off"))
				outK := func() any { if (alTruthy(inContract) && (!alTruthy(xanValuesKindP(resK)))) { return xanUtdKind(resK) }; return resK }()
				return xanLetOk(
					(tchk(xanVcCheckArgKinds(aks, pkinds, fname)))(
						cchk(func() any { if alTruthy(inContract) { return xanVcContractGuardCheck(aks, pkinds, xanSigParamGuardedP(sig), fname) }; return alCons(true, nil) }()),
						stA(
							xanVcGuardIntArgs(
								aids,
								aks,
								pkinds,
								gs,
								xanFxMin(),
								xanFxMax(),
								st0,
								alCat("call to ", alStr(fname), " i64 arg fix61"),
							),
						),
					),
					func() any {
						cenv := xanVcBindCallEnv(pnames, aids, aks, pkinds, gs, map[any]any{})
						return xanLetOk(
							(st1r(xanVcProvePredsOnSt(reqs, cenv, xanStEvOff(stA), gCall, alCat("requires of ", alStr(fname)))))(),
							func() any {
								st1 := xanStEvRestore(st1r, stA)
								if alEq(fname, xanGeCurFn(genv)) {
									return xanLetOk(
										(s3r(
											func() any {
												if (!(xanGeCurDecs(genv) == nil)) {
													return xanLetOk(
														(mr(xanVcEvalMeasures(decs, cenv, xanStEvOff(st1), gCall, nil)))(),
														func() any {
															argDecs := alHead(mr)
															s2 := alTail(mr)
															return xanLetOk(
																(nn1(xanVcProveAllNonneg(xanGeCurDecs(genv), s2, "decreases current")))(nn2(xanVcProveAllNonneg(argDecs, nn1, "decreases recursive"))),
																xanVcProveLexDec(xanGeCurDecs(genv), argDecs, nn2),
															)
														}(),
													)
												} else {
													return xanVcProveAdtDec(xanGeCurAdts(genv), aids, st1)
												}
											}(),
										))(),
										func() any {
											s3 := xanStEvRestore(s3r, st1)
											ar := xanStApp(s3, alCat("fn:", alStr(fname)), alCons(alSym("fn"), fname), aids, retK)
											rid := alHead(ar)
											return xanLetOk(
												(s4e(xanStEvent(alTail(ar), alCons(alSym("call"), alStr(fname)), aids)))(),
												func() any {
													s4 := func() any {
														if alTruthy(inContract) {
															return s4e
														} else if alEq(xanUnwrapSingleVal(formalRetK), alSym("int")) {
															return xanStAssumeRange(s4e, rid, xanFxMin(), xanFxMax())
														} else if (alTruthy(retGuarded) && alTruthy(xanTupleKindP(resK))) {
															return xanStAssumeTupleLen(s4e, rid, resK)
														} else {
															return s4e
														}
													}()
													ihEnv := alPut(cenv, alSym("result"), alCons(rid, resK))
													return xanLetOk(
														(ihr(
															xanVcAssumePreds(
																func() any { if alTruthy(inContract) { return nil }; return ens }(),
																ihEnv,
																[]any{xanStEvOff(s4)},
																gCall,
															),
														))(),
														xanVcEvalFnCall(
															fname,
															alTail(brs),
															genv,
															expK,
															xanRevAppend(xanVcStsToBrs(xanStEvRestoreList(ihr, s4, nil), rid, outK, nil), acc),
														),
													)
												}(),
											)
										}(),
									)
								} else if ((!alTruthy(isRec)) && (xanGeIdepth(genv) < 4) && alHas(xanGeFnmap(genv), fname)) {
									d := alGet(xanGeFnmap(genv), fname)
									genvIn := xanGeWithInline(gCall, alWrap((xanGeIdepth(genv) + 1)), xanGeTctx(gCall))
									return xanLetOk(
										(ir(xanVcEvalProgn(alAt(d, 9), cenv, st1, genvIn, retK)))(gr(xanVcGuardRetBrs(ir, retK, retGuarded, nil))),
										xanVcEvalFnCall(fname, alTail(brs), genv, expK, xanRevAppend(gr, acc)),
									)
								} else {
									ar := xanStApp(st1, alCat("fn:", alStr(fname)), alCons(alSym("fn"), fname), aids, retK)
									rid := alHead(ar)
									return xanLetOk(
										(s2e(xanStEvent(alTail(ar), alCons(alSym("call"), alStr(fname)), aids)))(),
										func() any {
											s2 := func() any {
												if alTruthy(inContract) {
													return s2e
												} else if alEq(xanUnwrapSingleVal(formalRetK), alSym("int")) {
													return xanStAssumeRange(s2e, rid, xanFxMin(), xanFxMax())
												} else if (alTruthy(retGuarded) && alTruthy(xanTupleKindP(resK))) {
													return xanStAssumeTupleLen(s2e, rid, resK)
												} else {
													return s2e
												}
											}()
											eEnv := alPut(cenv, alSym("result"), alCons(rid, resK))
											return xanLetOk(
												(er(
													xanVcAssumePreds(
														func() any { if alTruthy(inContract) { return nil }; return ens }(),
														eEnv,
														[]any{xanStEvOff(s2)},
														gCall,
													),
												))(),
												xanVcEvalFnCall(
													fname,
													alTail(brs),
													genv,
													expK,
													xanRevAppend(xanVcStsToBrs(xanStEvRestoreList(er, s2, nil), rid, outK, nil), acc),
												),
											)
										}(),
									)
								}
							}(),
						)
					}(),
				)
			}(),
		)
	}
}

// Allocate fresh symbolic variables for a function's or lambda's parameters with per-param runtime-guard flags;
// unguarded (bare lambda) and bool/(? bool) parameters are bound as unvalidated (utd) without fix61/tuple assumptions.
func xanVcAllocParamsG(pnames any, pkinds any, pguards any, idx any, st any, env any, pids any, adtPs any, boundI64P any) any {
	if (pnames == nil) {
		return []any{st, env, reverse(pids), reverse(adtPs)}
	} else {
		pn := alHead(pnames)
		pk := alHead(pkinds)
		pg := func() any { if pairp(pguards) { return alHead(pguards) }; return true }()
		nextPgs := func() any { if pairp(pguards) { return alTail(pguards) }; return nil }()
		ar := xanStAllocFresh(st, []any{alSym("var"), alStr(pn), xanStripUtd(pk)})
		vid := alHead(ar)
		s1 := func() any {
			if (alTruthy(pg) && alTruthy(boundI64P) && alEq(pk, alSym("int"))) {
				return xanStAssumeRange(alTail(ar), vid, xanFxMin(), xanFxMax())
			} else if (alTruthy(pg) && alTruthy(xanTupleKindP(pk))) {
				return xanStAssumeTupleLen(alTail(ar), vid, pk)
			} else {
				return alTail(ar)
			}
		}()
		bk := func() any {
			if (!alTruthy(pg)) {
				return xanUtdKind(pk)
			} else if (alTruthy(xanBoolOrOptBoolP(pk)) || alTruthy(xanKindHasAnyP(pk))) {
				return xanUtdKind(pk)
			} else {
				return pk
			}
		}()
		nadt := func() any { if (alTruthy(pg) && pairp(pk) && alEq(alHead(pk), alSym("data"))) { return alCons(alCons(idx, vid), adtPs) }; return adtPs }()
		return xanVcAllocParamsG(
			alTail(pnames),
			alTail(pkinds),
			nextPgs,
			alWrap((idx + 1)),
			s1,
			alPut(env, pn, alCons(vid, bk)),
			alCons(vid, pids),
			nadt,
			boundI64P,
		)
	}
}

// Allocate fresh symbolic variables for a function's parameters, assuming fix61 bounds on i64 and exact vlen on tuples;
// `bool` and `(? bool)` parameters are never canonicalized at entry, so they are bound as unvalidated (V-04/H2).
func xanVcAllocParams(pnames any, pkinds any, idx any, st any, env any, pids any, adtPs any, boundI64P any) any {
	return xanVcAllocParamsG(pnames, pkinds, nil, idx, st, env, pids, adtPs, boundI64P)
}

// Discharge return compatibility and fix61 bounds across all slots of a multi-value (values T1 ... TN) return.
// Only guarded lambda `-> (values ...)` may promote `(utd . int)` via its runtime slot guard (a logged or justified 'fix
// trap event; any other checked slot's guard on an unvalidated value is a trap event too); unguarded
// `def -> (values ...)` rejects unvalidated slots.
func xanVcCheckValuesRetRanges(aids any, aks any, rks any, guardedRetP any, st any, nm any) any {
	if ((aids == nil) && (rks == nil)) {
		return alCons(true, st)
	} else if ((aids == nil) || (rks == nil)) {
		return alCons(nil, alCat("Return values arity mismatch in ", nm))
	} else {
		aid := alHead(aids)
		ak := alHead(aks)
		rk := alHead(rks)
		if (!(alTruthy(xanKindGuardCompatP(ak, rk, nil)))) {
			return alCons(nil, alCat("Return values slot type mismatch in ", nm, ": expected ", alStr(rk), ", got ", alStr(ak)))
		} else if (alTruthy(xanKindOptOrUnionHasIntP(rk)) && alTruthy(xanUtdP(ak))) {
			return alCons(nil, alCat("Unvalidated value cannot be returned as ", alStr(rk), " in ", nm))
		} else if ((guardedRetP == nil) && alTruthy(xanUtdP(ak))) {
			return alCons(nil, alCat("Unvalidated value cannot be returned in unguarded (values ...) slot in ", nm))
		} else {
			return xanLetOk(
				(s1(
					func() any {
						if (alTruthy(guardedRetP) && alEq(rk, alSym("int")) && alTruthy(xanUtdP(ak))) {
							return xanLetOk(
								(se(xanStEvent(st, alSym("fix"), []any{aid})))(),
								alCons(true, xanStAssumeRange(se, aid, xanFxMin(), xanFxMax())),
							)
						} else if (alTruthy(guardedRetP) &&
							alTruthy(xanUtdP(ak)) &&
							(!(alEq(rk, alSym("any")))) &&
							(!alTruthy(xanBoolOrOptBoolP(rk)))) {
							return xanStEvent(st, xanEvGuardKind(rk), []any{aid})
						} else if (alEq(ak, alSym("int")) && (alEq(rk, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(rk)))) {
							return xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), alCat("return values i64 fix61 in ", nm))
						} else {
							return alCons(true, st)
						}
					}(),
				))(),
				xanVcCheckValuesRetRanges(alTail(aids), alTail(aks), alTail(rks), guardedRetP, s1, nm),
			)
		}
	}
}

// Check return type, fix61 return bounds and ensures on every exit branch; rejects ensures on multi-value returns.
func xanVcCheckEnsuresOnBrs(brs any, retK any, ens any, baseEnv any, genv any, nm any, vcAcc any, certAcc any) any {
	if (brs == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		b := alHead(brs)
		rid := alAt(b, 0)
		rk := alAt(b, 1)
		st := alAt(b, 2)
		effRet := xanUnwrapSingleVal(retK)
		guardedRetP := (!alTruthy(xanValuesKindP(retK)))
		return xanLetOk(
			(stR(xanVcCheckRetValue(rid, rk, retK, guardedRetP, st, alStr(nm))))(),
			func() any {
				if (ens == nil) {
					return xanVcCheckEnsuresOnBrs(
						alTail(brs),
						retK,
						ens,
						baseEnv,
						genv,
						nm,
						alWrap((vcAcc + alAt(stR, 6))),
						alWrap((certAcc + alAt(stR, 7))),
					)
				} else if alTruthy(xanMultiValuesKindP(effRet)) {
					return alCons(nil, alCat("Verification error in ", alStr(nm), ": ensures is not supported on multi-value (values ...) return"))
				} else {
					resEnvK := func() any {
						if (alTruthy(xanOptKindP(effRet)) &&
							(alEq(rk, alSym("null")) || alTruthy(xanNonnullValidatedKindP(rk)))) {
							return rk
						} else if (alTruthy(xanUnionKindP(effRet)) && (!alTruthy(xanUtdP(rk)))) {
							return rk
						} else {
							return effRet
						}
					}()
					eenv := alPut(baseEnv, alSym("result"), alCons(rid, resEnvK))
					return xanLetOk(
						(sf(xanVcProvePredsOnSt(ens, eenv, xanStEvOff(stR), genv, alCat("ensures in ", alStr(nm)))))(),
						xanVcCheckEnsuresOnBrs(
							alTail(brs),
							retK,
							ens,
							baseEnv,
							genv,
							nm,
							alWrap((vcAcc + alAt(sf, 6))),
							alWrap((certAcc + alAt(sf, 7))),
						),
					)
				}
			}(),
		)
	}
}

// Progressively assume requires predicates across (env . state) pairs while narrowing non-null (? T) vars.
func xanVcAssumePredsEsts(preds any, ests any, genv any) any {
	if (preds == nil) {
		return alCons(true, ests)
	} else {
		return xanLetOk(
			(r(xanVcCondMapEsts(alHead(preds), ests, genv, nil, nil)))(),
			xanVcAssumePredsEsts(alTail(preds), alHead(r), genv),
		)
	}
}

// Evaluate a function's own `requires` clauses as a contract (mode 'off: no guard is assumed and no trap event is
// logged, since compiled code never runs them), then reset every resulting (env . state) pair to an empty trap-event log
// in normal mode, so the body (or each --equiv-orig pass) starts from the facts alone and never from a requires event.
func xanVcAssumeRequiresEsts(reqs any, env0 any, st any, genv any) any {
	return xanLetOk(
		(ests(xanVcAssumePredsEsts(reqs, []any{alCons(env0, xanStEvOff(st))}, genv)))(),
		alCons(true, xanStEvResetEsts(ests, nil)),
	)
}

// Verify a single typed defun -> (cons t (vec has-spec vc-cnt cert-cnt)) | (cons nil err)
func xanVcVerifyTypedDefun(d any, sig any, smap any, dmap any, vmap any, fnmap any, tsigs any, cg any, sopmap any, tmap any, normAmap any) any {
	nm := alAt(d, 0)
	pnames := alAt(sig, 0)
	pkinds := alAt(sig, 1)
	retK := alAt(sig, 2)
	reqs := alAt(sig, 3)
	ens := alAt(sig, 4)
	decs := alAt(sig, 5)
	isRec := alAt(sig, 6)
	inMut := alAt(sig, 7)
	fnTps := alAt(d, 10)
	fnEps := alAt(d, 11)
	bnd := xanModBindSyms(pnames, map[any]any{})
	ebnd := alPut(bnd, alSym("result"), true)
	cCalls := xanCollectCallsList(
		reqs,
		fnmap,
		bnd,
		xanCollectCallsList(ens, fnmap, ebnd, xanCollectCallsList(decs, fnmap, bnd, nil)),
	)
	if (alTruthy(isRec) && alTruthy(inMut)) {
		return alCons(nil, alCat("Verification error in ", alStr(nm), ": mutually recursive typed function is not supported"))
	} else if (alTruthy(isRec) && (decs == nil) && (!alTruthy(xanHasAdtKindP(pkinds)))) {
		return alCons(nil, alCat("Verification error in ", alStr(nm), ": recursive typed function requires (decreases ...) or ADT structural param"))
	} else if alTruthy(member(nm, cCalls)) {
		return alCons(nil, alCat("Verification error in ", alStr(nm), ": function cannot call itself (or mutual cycle) inside requires/ensures/decreases"))
	} else {
		st0 := xanStInit()
		pv := xanVcAllocParams(pnames, pkinds, 0, st0, map[any]any{}, nil, nil, true)
		st1 := alAt(pv, 0)
		env0 := alAt(pv, 1)
		pids := alAt(pv, 2)
		adtPs := alAt(pv, 3)
		tpBind := func() any { if (fnTps == nil) { return nil }; return xanBindFnTparams(fnTps, map[any]any{}) }()
		tctx := []any{
			tmap,
			normAmap,
			tpBind,
			xanModBindSyms(fnTps, map[any]any{}),
			xanModBindSyms(fnEps, map[any]any{}),
		}
		gCt := []any{smap, dmap, vmap, fnmap, tsigs, cg, nil, pids, nil, adtPs, 0, sopmap, tctx}
		g0 := []any{smap, dmap, vmap, fnmap, tsigs, cg, nm, pids, nil, adtPs, 0, sopmap, tctx}
		return xanLetOk(
			(reqEsts(xanVcAssumeRequiresEsts(reqs, env0, st1, gCt)))(),
			func() any { if (reqEsts == nil) { return alCons(nil, alCat("Verification error in ", alStr(nm), ": requires precondition is unsatisfiable (vacuous contract rejected)")) }; return xanVcVerifyDefunOnReqSts(d, sig, reqEsts, g0, gCt, decs, ens, retK, 0, 0) }(),
		)
	}
}

// Return true if any parameter kind in a list is an ADT ('data) eligible for structural recursion.
func xanHasAdtKindP(ks any) any {
	if (ks == nil) {
		return nil
	} else if (pairp(alHead(ks)) && alEq(alHead(alHead(ks)), alSym("data"))) {
		return true
	} else {
		return xanHasAdtKindP(alTail(ks))
	}
}

// Evaluate entry decreases measures, symbolically run a defun body, and prove ensures over each requires branch.
func xanVcVerifyDefunOnReqSts(d any, sig any, reqEsts any, g0 any, gCt any, decs any, ens any, retK any, vcAcc any, certAcc any) any {
	if (reqEsts == nil) {
		return alCons(true, []any{((!(alAt(sig, 3) == nil)) || (!(ens == nil)) || (!(decs == nil))), vcAcc, certAcc})
	} else {
		nm := alAt(d, 0)
		es := alHead(reqEsts)
		env0 := alHead(es)
		st := alTail(es)
		return xanLetOk(
			(mr(func() any { if (!(decs == nil)) { return xanVcEvalMeasures(decs, env0, xanStEvOff(st), gCt, nil) }; return alCons(true, alCons(nil, st)) }()))(
				stM0(func() any { if (decs == nil) { return alCons(true, alTail(mr)) }; return xanVcProveEntryMeasures(decs, env0, alTail(mr), gCt, nm) }()),
				stM(alCons(true, xanStEvRestore(stM0, st))),
			),
			func() any {
				curDecs := alHead(mr)
				g1 := []any{
					alAt(g0, 0),
					alAt(g0, 1),
					alAt(g0, 2),
					alAt(g0, 3),
					alAt(g0, 4),
					alAt(g0, 5),
					alAt(g0, 6),
					alAt(g0, 7),
					curDecs,
					alAt(g0, 9),
					0,
					alAt(g0, 11),
					alAt(g0, 12),
				}
				return xanLetOk(
					(br(xanVcEvalProgn(alAt(d, 9), env0, stM, g1, retK)))(er(xanVcCheckEnsuresOnBrs(br, retK, ens, env0, gCt, nm, 0, 0))),
					xanVcVerifyDefunOnReqSts(
						d,
						sig,
						alTail(reqEsts),
						g0,
						gCt,
						decs,
						ens,
						retK,
						alWrap((vcAcc + alHead(er))),
						alWrap((certAcc + alTail(er))),
					),
				)
			}(),
		)
	}
}

// Safety check for untyped pure functions (strict fail-closed whitelist: rejects trapping ops,
// unproved arithmetic/vec/fx ops, bare nullary ADTs, non-values bind, non-exhaustive match,
// recursion, and calls to typed/contracted functions)
// Remove shadowed variable names from the untyped safety checker's constant-vector environment.
func xanDelSyms(syms any, env any) any {
	if (syms == nil) {
		return env
	} else {
		return xanDelSyms(alTail(syms), alDel(env, alHead(syms)))
	}
}

// Recognize a constant (f64 <number>) literal form in the untyped safety checker.
func xanUntypedF64LitP(e any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				xanProperListP(e),
				func() any {
					return (alEq(alHead(e), alSym("f64")) &&
						(xanProperListLen(alTail(e)) == 1) &&
						numberp(alHead(alTail(e))))
				},
			)
		},
	)
}

// Verify a compile-time constant vector element satisfies its typed-vector domain in untyped code.
func xanUntypedElemConstOkP(vt any, e any) any {
	if alEq(vt, alSym("u8vec")) {
		return (numberp(e) && (e >= 0) && (e <= 255))
	} else if alEq(vt, alSym("i32vec")) {
		return (numberp(e) && (e >= xanI32Min()) && (e <= xanI32Max()))
	} else if alEq(vt, alSym("i64vec")) {
		return (numberp(e) && (e >= xanI64RawMin()) && (e <= xanI64RawMax()))
	} else if (alEq(vt, alSym("f32vec")) || alEq(vt, alSym("f64vec"))) {
		return alOr(numberp(e), func() any { return xanUntypedF64LitP(e) })
	} else {
		return nil
	}
}

// Verify every constant element in a literal list fits its target typed-vector domain.
func xanUntypedElemListOkP(vt any, xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xanUntypedElemConstOkP(vt, alHead(xs))) {
		return xanUntypedElemListOkP(vt, alTail(xs))
	} else {
		return nil
	}
}

// Return true if a literal is an integer within signed 61-bit fixnum bounds.
func xanUntypedIsFxLit(x any) any {
	return (numberp(x) && (x >= xanFxMin()) && (x <= xanFxMax()))
}

// Check that every argument in a list is a provably safe integer-constant expression.
func xanUntypedIntConstListP(xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xanUntypedIntConstExprP(alHead(xs))) {
		return xanUntypedIntConstListP(alTail(xs))
	} else {
		return nil
	}
}

// Check that an untyped arithmetic expression consists solely of integer constants with non-zero divisors.
func xanUntypedIntConstExprP(e any) any {
	if numberp(e) {
		return true
	} else if (pairp(e) && alTruthy(xanProperListP(e)) && symbolp(alHead(e))) {
		hd := alHead(e)
		args := alTail(e)
		alen := xanProperListLen(alTail(e))
		if ((alEq(hd, alSym("+")) || alEq(hd, alSym("*"))) && (alen >= 2)) {
			return xanUntypedIntConstListP(args)
		} else if (alEq(hd, alSym("-")) && ((alen == 1) || (alen == 2))) {
			return xanUntypedIntConstListP(args)
		} else if ((alEq(hd, alSym("/")) || alEq(hd, alSym("mod"))) &&
			(alen == 2) &&
			numberp(nth(1, args)) &&
			(!(nth(1, args) == 0))) {
			return xanUntypedIntConstExprP(nth(0, args))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify that a fixnum operation in untyped code operates on constant fixnums with no overflow or div-by-zero.
func xanUntypedFxConstOkP(op any, args any) any {
	if (!(xanProperListLen(args) == 2)) {
		return nil
	} else {
		a := nth(0, args)
		b := nth(1, args)
		if (!(alTruthy(xanUntypedIsFxLit(a)) && alTruthy(xanUntypedIsFxLit(b)))) {
			return nil
		} else if alEq(op, alSym("fx+")) {
			return xanUntypedIsFxLit((a + b))
		} else if alEq(op, alSym("fx-")) {
			return xanUntypedIsFxLit((a - b))
		} else if alEq(op, alSym("fx*")) {
			return xanUntypedIsFxLit((a * b))
		} else if alEq(op, alSym("fx/")) {
			return alAnd((!(b == 0)), func() any { return xanUntypedIsFxLit(alDiv(a, b)) })
		} else if alEq(op, alSym("fxmod")) {
			return alAnd((!(b == 0)), func() any { return xanUntypedIsFxLit(alMod(a, b)) })
		} else if (alEq(op, alSym("fx<")) ||
			alEq(op, alSym("fx<=")) ||
			alEq(op, alSym("fx>")) ||
			alEq(op, alSym("fx>=")) ||
			alEq(op, alSym("fx=")) ||
			alEq(op, alSym("fxand")) ||
			alEq(op, alSym("fxor")) ||
			alEq(op, alSym("fxxor"))) {
			return true
		} else if alEq(op, alSym("fxshl")) {
			return alAnd(
				(b >= 0),
				func() any {
					return alAnd((b <= 60), func() any { return xanUntypedIsFxLit((a * xanPow2Loop(b, 1))) })
				},
			)
		} else if alEq(op, alSym("fxshr")) {
			return ((b >= 0) && (b <= 60))
		} else {
			return nil
		}
	}
}

// Recognize any i64-vec-*, i32-vec-*, u8-vec-*, f32-vec-*, or f64-vec-* operator name.
func xanIsTypedVecOpP(hd any) any {
	s := stringDowncase(alStr(hd))
	return alOr(
		xanStrStartsWithP(s, "i64-vec-"),
		func() any {
			return alOr(
				xanStrStartsWithP(s, "i32-vec-"),
				func() any {
					return alOr(
						xanStrStartsWithP(s, "u8-vec-"),
						func() any {
							return alOr(xanStrStartsWithP(s, "f32-vec-"), func() any { return xanStrStartsWithP(s, "f64-vec-") })
						},
					)
				},
			)
		},
	)
}

// Returns (cons vec-kind len) or nil
func xanUntypedConstVecInfo(expr any, env map[AlSym]any) any {
	if symbolp(expr) {
		return alMapGetOr(env, expr, nil)
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		if ((alEq(hd, alSym("i64-vec-make")) ||
				alEq(hd, alSym("i32-vec-make")) ||
				alEq(hd, alSym("u8-vec-make")) ||
				alEq(hd, alSym("f32-vec-make")) ||
				alEq(hd, alSym("f64-vec-make"))) &&
			(xanProperListLen(args) == 2)) {
			vt := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-make"):
					return alSym("i64vec")
				case alSym("i32-vec-make"):
					return alSym("i32vec")
				case alSym("u8-vec-make"):
					return alSym("u8vec")
				case alSym("f32-vec-make"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			n := nth(0, args)
			v := nth(1, args)
			if (numberp(n) && (n >= 0) && (n <= xanVcVecCapFor(vt)) && alTruthy(xanUntypedElemConstOkP(vt, v))) {
				return alCons(vt, n)
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("i64-vec-set")) ||
				alEq(hd, alSym("i32-vec-set")) ||
				alEq(hd, alSym("u8-vec-set")) ||
				alEq(hd, alSym("f32-vec-set")) ||
				alEq(hd, alSym("f64-vec-set"))) &&
			(xanProperListLen(args) == 3)) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-set"):
					return alSym("i64vec")
				case alSym("i32-vec-set"):
					return alSym("i32vec")
				case alSym("u8-vec-set"):
					return alSym("u8vec")
				case alSym("f32-vec-set"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			vi := xanUntypedConstVecInfo(alHead(args), env)
			if ((!(vi == nil)) && alEq(alHead(vi), want)) {
				return vi
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("i64-vec-from-list")) ||
				alEq(hd, alSym("i32-vec-from-list")) ||
				alEq(hd, alSym("u8-vec-from-list")) ||
				alEq(hd, alSym("f32-vec-from-list")) ||
				alEq(hd, alSym("f64-vec-from-list"))) &&
			(xanProperListLen(args) == 1)) {
			vt := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-from-list"):
					return alSym("i64vec")
				case alSym("i32-vec-from-list"):
					return alSym("i32vec")
				case alSym("u8-vec-from-list"):
					return alSym("u8vec")
				case alSym("f32-vec-from-list"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			a := alHead(args)
			els := func() any {
				if (pairp(a) && alEq(alHead(a), alSym("quote")) && alTruthy(xanProperListP(alHead(alTail(a))))) {
					return alHead(alTail(a))
				} else if (pairp(a) && alEq(alHead(a), alSym("list")) && alTruthy(xanProperListP(alTail(a)))) {
					return alTail(a)
				} else {
					return alSym("bad")
				}
			}()
			if ((!(alEq(els, alSym("bad")))) &&
				(xanProperListLen(els) <= xanVcVecCapFor(vt)) &&
				alTruthy(xanUntypedElemListOkP(vt, els))) {
				return alCons(vt, xanProperListLen(els))
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("i32-vec-add")) ||
				alEq(hd, alSym("f32-vec-add")) ||
				alEq(hd, alSym("f64-vec-add"))) &&
			(xanProperListLen(args) == 2)) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i32-vec-add"):
					return alSym("i32vec")
				case alSym("f32-vec-add"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			v1 := xanUntypedConstVecInfo(nth(0, args), env)
			v2 := xanUntypedConstVecInfo(nth(1, args), env)
			if ((!(v1 == nil)) &&
				(!(v2 == nil)) &&
				alEq(alHead(v1), want) &&
				alEq(alHead(v2), want) &&
				(alTail(v1) == alTail(v2))) {
				return v1
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("f32-vec-scale")) || alEq(hd, alSym("f64-vec-scale"))) &&
			(xanProperListLen(args) == 2)) {
			want := func() any { if alEq(hd, alSym("f32-vec-scale")) { return alSym("f32vec") }; return alSym("f64vec") }()
			vi := xanUntypedConstVecInfo(nth(0, args), env)
			k := nth(1, args)
			if ((!(vi == nil)) && alEq(alHead(vi), want) && alTruthy(xanUntypedF64LitP(k))) {
				return vi
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Require untyped match expressions to include at least one unguarded irrefutable catch-all clause.
func xanUntypedMatchHasCatchallP(cls any, vmap any) any {
	if (cls == nil) {
		return nil
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		if (alTruthy(alAt(sr, 0)) &&
			(!(alTruthy(alAt(sr, 2)))) &&
			alTruthy(xanPatIrrefutableP(alAt(sr, 1), vmap))) {
			return true
		} else {
			return xanUntypedMatchHasCatchallP(alTail(cls), vmap)
		}
	}
}

// Run the fail-closed untyped safety whitelist across a sequence of expressions.
func xanUntypedSafetyList(xs any, bvars any, env any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (xs == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanUntypedSafetyExpr(alHead(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(),
			xanUntypedSafetyList(alTail(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
		)
	}
}

// Audit untyped let/let*/par-let bindings while tracking statically known constant-vector lengths.
func xanUntypedSafetyBinds(bs any, bvars any, outBvars any, env any, outEnv any, seqP any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (bs == nil) {
		return alCons(true, alCons(outBvars, outEnv))
	} else {
		b := alHead(bs)
		lp := xanLetLhsParts(alHead(b))
		nm := alHead(lp)
		ty := alTail(lp)
		rhs := alHead(alTail(b))
		curBv := func() any { if alTruthy(seqP) { return outBvars }; return bvars }()
		curEnv := func() any { if alTruthy(seqP) { return outEnv }; return env }()
		return xanLetOk(
			(r(xanUntypedSafetyExpr(rhs, curBv, curEnv, tsigs, vmap, sopmap, fnmap, ctx)))(),
			func() any {
				vi := xanUntypedConstVecInfo(rhs, curEnv)
				want := func() any { if alTruthy(ty) { return xanTypeKind(ty, nil, nil, nil) }; return nil }()
				got := func() any {
					if (!(vi == nil)) {
						return alHead(vi)
					} else if stringp(rhs) {
						return alSym("str")
					} else if ((rhs == nil) || alEq(rhs, true)) {
						return alSym("bool")
					} else if alTruthy(xanUntypedIntConstExprP(rhs)) {
						return alSym("int")
					} else {
						return nil
					}
				}()
				nbv := alPut(outBvars, nm, true)
				nenv := func() any { if (!(vi == nil)) { return alPut(outEnv, nm, vi) }; return alDel(outEnv, nm) }()
				if (alTruthy(ty) &&
					(!(alEq(want, alSym("any")) ||
						(alTruthy(want) && alTruthy(got) && alTruthy(xanKindCompatP(got, want)))))) {
					return alCons(nil, alCat("Cannot verify typed let binding ", alStr(nm), " in untyped ", ctx))
				} else {
					return xanUntypedSafetyBinds(alTail(bs), bvars, nbv, env, nenv, seqP, tsigs, vmap, sopmap, fnmap, ctx)
				}
			}(),
		)
	}
}

// Strict fail-closed safety checker for untyped pure functions, rejecting trapping ops, recursion, and typed-callee calls.
func xanUntypedSafetyExpr(expr any, bvars any, env any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (numberp(expr) || stringp(expr) || (expr == nil) || alEq(expr, true) || vecp(expr)) {
		return alCons(true, nil)
	} else if symbolp(expr) {
		if alHas(bvars, expr) {
			return alCons(true, nil)
		} else if alHas(vmap, expr) {
			return alCons(nil, alCat("Safety error in untyped ", ctx, ": nullary/ADT constructor '", alStr(expr), "' cannot be used bare in expression position"))
		} else {
			return alCons(nil, alCat("Safety error in untyped ", ctx, ": unbound or unverified symbol '", alStr(expr), "'"))
		}
	} else if (!pairp(expr)) {
		return alCons(nil, alCat("Safety error in untyped ", ctx, ": unsupported literal value"))
	} else if (!alTruthy(xanProperListP(expr))) {
		return alCons(nil, alCat("Safety error in untyped ", ctx, ": improper list expression"))
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		alen := xanProperListLen(args)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
			return alCons(true, nil)
		} else if alEq(hd, alSym("__xan_float")) {
			return alCons(nil, alCat("Safety error in untyped ", ctx, ": unsupported float literal syntax in Alien"))
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
			return xanLetOk(
				(br(
					xanUntypedSafetyBinds(
						alHead(args),
						bvars,
						bvars,
						env,
						env,
						alEq(hd, alSym("let*")),
						tsigs,
						vmap,
						sopmap,
						fnmap,
						ctx,
					),
				))(),
				xanUntypedSafetyList(alTail(args), alHead(br), alTail(br), tsigs, vmap, sopmap, fnmap, ctx),
			)
		} else if (alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) {
			rawVars := alHead(args)
			prod := alHead(alTail(args))
			body := alTail(alTail(args))
			return xanLetOk(
				(bv(xanParseBindSpecs(rawVars, alCat(alStr(hd), " in ", ctx))))(),
				func() any {
					if alTruthy(alAt(bv, 2)) {
						return alCons(nil, alCat("Safety error in untyped ", ctx, ": typed ", alStr(hd), " binders require type annotations on enclosing function"))
					} else if (!(pairp(prod) &&
						alEq(alHead(prod), alSym("values")) &&
						alTruthy(xanProperListP(prod)) &&
						(xanProperListLen(alAt(bv, 0)) == xanProperListLen(alTail(prod))))) {
						return alCons(nil, alCat("Safety error in untyped ", ctx, ": ", alStr(hd), " requires (values ...) producer with matching arity"))
					} else {
						return xanLetOk(
							(pr(xanUntypedSafetyList(alTail(prod), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(),
							xanUntypedSafetyList(
								body,
								xanModBindSyms(alAt(bv, 0), bvars),
								xanDelSyms(alAt(bv, 0), env),
								tsigs,
								vmap,
								sopmap,
								fnmap,
								ctx,
							),
						)
					}
				}(),
			)
		} else if (alEq(hd, alSym("if")) && ((alen == 2) || (alen == 3))) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if ((alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena"))) && (alen >= 1)) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if (alEq(hd, alSym("and")) || alEq(hd, alSym("or"))) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if (alEq(hd, alSym("not")) && (alen == 1)) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if alEq(hd, alSym("cond")) {
			return xanUntypedSafetyCond(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if (alEq(hd, alSym("case")) && (alen >= 2)) {
			return xanLetOk(
				(ccr(xanCaseValidateClauses(alTail(args), nil, nil)))(sr(xanUntypedSafetyExpr(alHead(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))),
				xanUntypedSafetyCase(alTail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
			)
		} else if (alEq(hd, alSym("match")) && (alen >= 2)) {
			if (!(alTruthy(xanUntypedMatchHasCatchallP(alTail(args), vmap)))) {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": match requires an unconditional wildcard/variable catch-all clause"))
			} else {
				return xanLetOk(
					(sr(xanUntypedSafetyExpr(alHead(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(),
					xanUntypedSafetyMatch(alTail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
				)
			}
		} else if alHas(tsigs, hd) {
			sig := alGet(tsigs, hd)
			if ((alAt(sig, 0) == nil) && (alAt(sig, 3) == nil) && (alAt(sig, 8) == nil) && (alen == 0)) {
				return alCons(true, nil)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": cannot call typed/contracted function '", alStr(hd), "' from untyped function (add type annotations to caller)"))
			}
		} else if ((alEq(hd, alSym("null")) ||
				alEq(hd, alSym("pairp")) ||
				alEq(hd, alSym("numberp")) ||
				alEq(hd, alSym("stringp")) ||
				alEq(hd, alSym("symbolp")) ||
				alEq(hd, alSym("vecp")) ||
				alEq(hd, alSym("pvecp")) ||
				alEq(hd, alSym("mapp")) ||
				alEq(hd, alSym("pidp")) ||
				alEq(hd, alSym("f64p")) ||
				alEq(hd, alSym("slicep")) ||
				alEq(hd, alSym("functionp")) ||
				alEq(hd, alSym("i64-vecp")) ||
				alEq(hd, alSym("f64-vecp")) ||
				alEq(hd, alSym("f32-vecp")) ||
				alEq(hd, alSym("i32-vecp")) ||
				alEq(hd, alSym("u8-vecp")) ||
				alEq(hd, alSym("str"))) &&
			(alen == 1)) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if ((alEq(hd, alSym("equal")) || alEq(hd, alSym("cons"))) && (alen == 2)) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if (alEq(hd, alSym("list")) || alEq(hd, alSym("vec"))) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if (alEq(hd, alSym("map")) && (alMod(alen, 2) == 0)) {
			return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
		} else if ((alEq(hd, alSym("make-map")) || alEq(hd, alSym("pvec-empty"))) && (alen == 0)) {
			return alCons(true, nil)
		} else if (alEq(hd, alSym("f64")) && (alen == 1) && numberp(alHead(args))) {
			return alCons(true, nil)
		} else if (alEq(hd, alSym("fx+")) ||
			alEq(hd, alSym("fx-")) ||
			alEq(hd, alSym("fx*")) ||
			alEq(hd, alSym("fx/")) ||
			alEq(hd, alSym("fxmod")) ||
			alEq(hd, alSym("fx<")) ||
			alEq(hd, alSym("fx<=")) ||
			alEq(hd, alSym("fx>")) ||
			alEq(hd, alSym("fx>=")) ||
			alEq(hd, alSym("fx=")) ||
			alEq(hd, alSym("fxand")) ||
			alEq(hd, alSym("fxor")) ||
			alEq(hd, alSym("fxxor")) ||
			alEq(hd, alSym("fxshl")) ||
			alEq(hd, alSym("fxshr"))) {
			if alTruthy(xanUntypedFxConstOkP(hd, args)) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable fixnum bounds/overflow in (", alStr(hd), " ...)"))
			}
		} else if (alEq(hd, alSym("+")) ||
			alEq(hd, alSym("-")) ||
			alEq(hd, alSym("*")) ||
			alEq(hd, alSym("/")) ||
			alEq(hd, alSym("mod"))) {
			if alTruthy(xanUntypedIntConstExprP(expr)) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable integer operands/divisor in (", alStr(hd), " ...)"))
			}
		} else if (alEq(hd, alSym("<")) ||
			alEq(hd, alSym("<=")) ||
			alEq(hd, alSym(">")) ||
			alEq(hd, alSym(">=")) ||
			alEq(hd, alSym("="))) {
			if ((alen == 2) && alTruthy(xanUntypedIntConstListP(args))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable integer comparison in (", alStr(hd), " ...)"))
			}
		} else if (alEq(hd, alSym("eq")) && (alen == 2)) {
			a := nth(0, args)
			b := nth(1, args)
			if ((pairp(a) && alEq(alHead(a), alSym("quote")) && symbolp(alHead(alTail(a)))) ||
				(pairp(b) && alEq(alHead(b), alSym("quote")) && symbolp(alHead(alTail(b)))) ||
				(a == nil) ||
				(b == nil) ||
				alEq(a, true) ||
				alEq(b, true) ||
				alTruthy(xanUntypedIsFxLit(a)) ||
				alTruthy(xanUntypedIsFxLit(b))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": eq on potentially heap/bigint values"))
			}
		} else if (alEq(hd, alSym("i64-vec-make")) ||
			alEq(hd, alSym("i32-vec-make")) ||
			alEq(hd, alSym("u8-vec-make")) ||
			alEq(hd, alSym("f32-vec-make")) ||
			alEq(hd, alSym("f64-vec-make"))) {
			vt := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-make"):
					return alSym("i64vec")
				case alSym("i32-vec-make"):
					return alSym("i32vec")
				case alSym("u8-vec-make"):
					return alSym("u8vec")
				case alSym("f32-vec-make"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			if ((alen == 2) &&
				numberp(nth(0, args)) &&
				(nth(0, args) >= 0) &&
				(nth(0, args) <= xanVcVecCapFor(vt)) &&
				alTruthy(xanUntypedElemConstOkP(vt, nth(1, args)))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable cap/element domain in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("i64-vec-from-list")) ||
			alEq(hd, alSym("i32-vec-from-list")) ||
			alEq(hd, alSym("u8-vec-from-list")) ||
			alEq(hd, alSym("f32-vec-from-list")) ||
			alEq(hd, alSym("f64-vec-from-list"))) {
			if (!(xanUntypedConstVecInfo(expr, env) == nil)) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable literal list/domain in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("i64-vec-len")) ||
			alEq(hd, alSym("i32-vec-len")) ||
			alEq(hd, alSym("u8-vec-len")) ||
			alEq(hd, alSym("f32-vec-len")) ||
			alEq(hd, alSym("f64-vec-len")) ||
			alEq(hd, alSym("i64-vec-sum")) ||
			alEq(hd, alSym("i32-vec-sum")) ||
			alEq(hd, alSym("u8-vec-sum")) ||
			alEq(hd, alSym("f32-vec-sum")) ||
			alEq(hd, alSym("f64-vec-sum"))) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-len"), alSym("i64-vec-sum"):
					return alSym("i64vec")
				case alSym("i32-vec-len"), alSym("i32-vec-sum"):
					return alSym("i32vec")
				case alSym("u8-vec-len"), alSym("u8-vec-sum"):
					return alSym("u8vec")
				case alSym("f32-vec-len"), alSym("f32-vec-sum"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			vi := func() any { if (alen == 1) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			if ((!(vi == nil)) && alEq(alHead(vi), want)) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable vector type in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("i64-vec-ref")) ||
			alEq(hd, alSym("i32-vec-ref")) ||
			alEq(hd, alSym("u8-vec-ref")) ||
			alEq(hd, alSym("f32-vec-ref")) ||
			alEq(hd, alSym("f64-vec-ref"))) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-ref"):
					return alSym("i64vec")
				case alSym("i32-vec-ref"):
					return alSym("i32vec")
				case alSym("u8-vec-ref"):
					return alSym("u8vec")
				case alSym("f32-vec-ref"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			vi := func() any { if (alen == 2) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			idx := func() any { if (alen == 2) { return nth(1, args) }; return nil }()
			if ((!(vi == nil)) && alEq(alHead(vi), want) && numberp(idx) && (idx >= 0) && (idx < alTail(vi))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable kind/bounds in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("i64-vec-set")) ||
			alEq(hd, alSym("i32-vec-set")) ||
			alEq(hd, alSym("u8-vec-set")) ||
			alEq(hd, alSym("f32-vec-set")) ||
			alEq(hd, alSym("f64-vec-set"))) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i64-vec-set"):
					return alSym("i64vec")
				case alSym("i32-vec-set"):
					return alSym("i32vec")
				case alSym("u8-vec-set"):
					return alSym("u8vec")
				case alSym("f32-vec-set"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			vi := func() any { if (alen == 3) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			idx := func() any { if (alen == 3) { return nth(1, args) }; return nil }()
			val := func() any { if (alen == 3) { return nth(2, args) }; return nil }()
			if ((!(vi == nil)) &&
				alEq(alHead(vi), want) &&
				numberp(idx) &&
				(idx >= 0) &&
				(idx < alTail(vi)) &&
				alTruthy(xanUntypedElemConstOkP(want, val))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable kind/bounds/domain in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("i32-vec-add")) ||
			alEq(hd, alSym("f32-vec-add")) ||
			alEq(hd, alSym("f64-vec-add")) ||
			alEq(hd, alSym("i32-vec-dot")) ||
			alEq(hd, alSym("f32-vec-dot")) ||
			alEq(hd, alSym("f64-vec-dot"))) {
			want := func() any {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("i32-vec-add"), alSym("i32-vec-dot"):
					return alSym("i32vec")
				case alSym("f32-vec-add"), alSym("f32-vec-dot"):
					return alSym("f32vec")
				default:
					return alSym("f64vec")
				}
			}()
			v1 := func() any { if (alen == 2) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			v2 := func() any { if (alen == 2) { return xanUntypedConstVecInfo(nth(1, args), env) }; return nil }()
			if ((!(v1 == nil)) &&
				(!(v2 == nil)) &&
				alEq(alHead(v1), want) &&
				alEq(alHead(v2), want) &&
				(alTail(v1) == alTail(v2))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable kind/equal lengths in ", alStr(hd)))
			}
		} else if (alEq(hd, alSym("f32-vec-scale")) || alEq(hd, alSym("f64-vec-scale"))) {
			want := func() any { if alEq(hd, alSym("f32-vec-scale")) { return alSym("f32vec") }; return alSym("f64vec") }()
			vi := func() any { if (alen == 2) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			k := func() any { if (alen == 2) { return nth(1, args) }; return nil }()
			if ((!(vi == nil)) && alEq(alHead(vi), want) && alTruthy(xanUntypedF64LitP(k))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable kind/float scalar in ", alStr(hd)))
			}
		} else if alEq(hd, alSym("u8-vec-find")) {
			vi := func() any { if (alen == 3) { return xanUntypedConstVecInfo(nth(0, args), env) }; return nil }()
			b := func() any { if (alen == 3) { return nth(1, args) }; return nil }()
			s := func() any { if (alen == 3) { return nth(2, args) }; return nil }()
			if ((!(vi == nil)) &&
				alEq(alHead(vi), alSym("u8vec")) &&
				numberp(b) &&
				(b >= 0) &&
				(b <= 255) &&
				numberp(s) &&
				(s >= 0) &&
				(s <= alTail(vi))) {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			} else {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": unprovable kind/bounds in u8-vec-find"))
			}
		} else if alTruthy(xanIsTypedVecOpP(hd)) {
			return alCons(nil, alCat("Safety error in untyped ", ctx, ": unverified typed vector op ", alStr(hd)))
		} else if (alHas(fnmap, hd) && (!(alHas(tsigs, hd))) && (!(alHas(sopmap, hd))) && (!(alHas(vmap, hd)))) {
			fd := alGet(fnmap, hd)
			wantN := xanProperListLen(alAt(fd, 1))
			if alTruthy(alAt(fd, 12)) {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": cannot call variadic &rest function ", alStr(hd)))
			} else if (!(alen == wantN)) {
				return alCons(nil, alCat("Safety error in untyped ", ctx, ": arity mismatch calling ", alStr(hd)))
			} else {
				return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
			}
		} else {
			return alCons(nil, alCat("Safety error in untyped ", ctx, ": unverified or potentially trapping op (", alStr(hd), " ...) requires type annotations"))
		}
	}
}

// Audit all cond clauses under the untyped safety whitelist.
func xanUntypedSafetyCond(cls any, bvars any, env any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanUntypedSafetyList(alHead(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(),
			xanUntypedSafetyCond(alTail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
		)
	}
}

// Audit all case branch bodies under the untyped safety whitelist.
func xanUntypedSafetyCase(cls any, bvars any, env any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(r(xanUntypedSafetyList(alTail(alHead(cls)), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(),
			xanUntypedSafetyCase(alTail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
		)
	}
}

// Audit match :when guards and bodies under the untyped safety whitelist while tracking shadowed pattern variables.
func xanUntypedSafetyMatch(cls any, bvars any, env any, tsigs any, vmap any, sopmap any, fnmap any, ctx any) any {
	if (cls == nil) {
		return alCons(true, nil)
	} else {
		sr := xanSplitMatchClause(alHead(cls))
		pvars := xanPatVarList(alAt(sr, 1), vmap, nil)
		bv1 := xanModBindSyms(pvars, bvars)
		env1 := xanDelSyms(pvars, env)
		return xanLetOk(
			(gr(func() any { if alTruthy(alAt(sr, 2)) { return xanUntypedSafetyExpr(alAt(sr, 3), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx) }; return alCons(true, nil) }()))(br(xanUntypedSafetyList(alAt(sr, 4), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx))),
			xanUntypedSafetyMatch(alTail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx),
		)
	}
}

// Verify a law / bidi-law / verify-theorem
func xanVcVerifyLaw(lawForm any, smap any, dmap any, vmap any, fnmap any, tsigs any, cg any, sopmap any, tmap any, normAmap any) any {
	lnm := nth(1, lawForm)
	lvars := nth(2, lawForm)
	lhs := nth(3, lawForm)
	rhs := nth(4, lawForm)
	if alTruthy(xanKCheckPolyLaw(lvars, lhs, rhs)) {
		return alCons(true, alCons(1, 1))
	} else {
		pkinds := xanRepeatKind(xanProperListLen(lvars), alSym("int"), nil)
		st0 := xanStInit()
		pv := xanVcAllocParams(lvars, pkinds, 0, st0, map[any]any{}, nil, nil, nil)
		st1 := alAt(pv, 0)
		env0 := alAt(pv, 1)
		tctx := []any{tmap, normAmap, nil, map[any]any{}, map[any]any{}}
		g0 := []any{smap, dmap, vmap, fnmap, tsigs, cg, nil, alAt(pv, 2), nil, nil, 0, sopmap, tctx}
		return xanLetOk(
			(sf(
				xanVcProvePred(
					[]any{alSym("equal"), lhs, rhs},
					env0,
					xanStEvOff(st1),
					g0,
					alCat("law ", alStr(lnm)),
				),
			))(),
			alCons(true, alCons(alAt(sf, 6), alAt(sf, 7))),
		)
	}
}

// Build a list repeating a single semantic kind n times (for universally quantified law variables).
func xanRepeatKind(n any, k any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xanRepeatKind(alWrap((n - 1)), k, alCons(k, acc))
	}
}

// Return true if any element in a parameter-type list carries an explicit type annotation.
func xanHasAnyNonnullP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (!(alHead(xs) == nil)) {
		return true
	} else {
		return xanHasAnyNonnullP(alTail(xs))
	}
}

// Bind a function's explicit type parameters to distinct opaque (tparam . sym) kinds for parametric verification.
func xanBindFnTparams(tps any, m any) any {
	if (tps == nil) {
		return m
	} else {
		return xanBindFnTparams(alTail(tps), alPut(m, alHead(tps), alCons(alSym("tparam"), alHead(tps))))
	}
}

// Resolve every parameter type annotation in a typed signature under a type-parameter binding map.
func xanTypedParamKindsIn(ptypes any, smap any, dmap any, tpBind any, acc any) any {
	if (ptypes == nil) {
		return alCons(true, reverse(acc))
	} else {
		k := xanTypeKind(alHead(ptypes), smap, dmap, tpBind)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xanTypedParamKindsIn(alTail(ptypes), smap, dmap, tpBind, alCons(k, acc))
		}
	}
}

// Build typed signatures table for all fully-typed pure defuns (reject partially-typed signatures and pure future types!)
// Build a typed signature vector for a defun; when allow-eff-p is true, also builds signatures for typed !e functions.
func xanTryBuildTsigCore(d any, smap any, dmap any, recursion any, allowEffP any) any {
	nm := alAt(d, 0)
	pnames := alAt(d, 1)
	ptypes := alAt(d, 2)
	retTy := alAt(d, 3)
	capMode := alAt(d, 4)
	reqs := alAt(d, 6)
	ens := alAt(d, 7)
	decs := alAt(d, 8)
	fnTps := alAt(d, 10)
	fnEps := alAt(d, 11)
	hasC := ((!(reqs == nil)) || (!(ens == nil)) || (!(decs == nil)))
	hasT := alOr(
		(!(retTy == nil)),
		func() any {
			return alOr(xanHasAnyNonnullP(ptypes), func() any { return ((!(fnTps == nil)) || (!(fnEps == nil))) })
		},
	)
	if (((!alTruthy(allowEffP)) && alEq(capMode, alSym("effect"))) ||
		(!(alTruthy(hasC) || alTruthy(hasT)))) {
		return alCons(true, nil)
	} else if alTruthy(alAt(d, 12)) {
		return alCons(nil, alCat("Verification error in ", alStr(nm), ": variadic &rest function is not modeled in pure verification (fails closed)"))
	} else if (((!(retTy == nil)) && alTruthy(xanTypeMentionsFutureP(retTy, smap, dmap, map[any]any{}))) ||
		alTruthy(xanTypeListMentionsFutureP(ptypes, smap, dmap, map[any]any{}))) {
		return alCons(nil, alCat("Verification error in ", alStr(nm), ": future / (future T) is impure concurrency and fails closed in pure verification"))
	} else {
		tpBind := func() any { if (fnTps == nil) { return nil }; return xanBindFnTparams(fnTps, map[any]any{}) }()
		retK := func() any { if (retTy == nil) { return nil }; return xanTypeKind(retTy, smap, dmap, tpBind) }()
		pkr := xanTypedParamKindsIn(ptypes, smap, dmap, tpBind, nil)
		if ((retK == nil) || (alHead(pkr) == nil)) {
			return alCons(nil, alCat("Verification error in ", alStr(nm), ": cannot verify contract or partially-typed/unmodeled signature"))
		} else {
			kind := alGet(recursion, nm)
			return alCons(true, []any{
				pnames,
				alTail(pkr),
				retK,
				reqs,
				ens,
				decs,
				(alEq(kind, alSym("self")) || alEq(kind, alSym("mutual"))),
				alEq(kind, alSym("mutual")),
				fnTps,
				ptypes,
				retTy,
			})
		}
	}
}

// Build a typed signature vector for a pure defun, skipping effectful and untyped functions.
func xanTryBuildTsig(d any, smap any, dmap any, recursion any) any {
	return xanTryBuildTsigCore(d, smap, dmap, recursion, nil)
}

// Build the verified typed-signature table for all fully-typed pure defuns, rejecting partially-typed signatures.
func xanBuildTsigs(defuns any, smap any, dmap any, recursion any, tsigs any) any {
	if (defuns == nil) {
		return alCons(true, tsigs)
	} else {
		d := alHead(defuns)
		return xanLetOk(
			(r(xanTryBuildTsig(d, smap, dmap, recursion)))(),
			func() any {
				tsigs1 := func() any { if (r == nil) { return tsigs }; return alPut(tsigs, alAt(d, 0), r) }()
				return xanBuildTsigs(alTail(defuns), smap, dmap, recursion, tsigs1)
			}(),
		)
	}
}

// Audit all pure defuns for purity, caps, hygiene, typed bind/lambda, and match exhaustiveness (and validate typed bind/lambda in effectful bodies).
func xanAuditAllDefuns(defuns any, allowed any, effects any, dmap any, smap any, vmap any, tmap any, normAmap any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else {
		d := alHead(defuns)
		nm := alAt(d, 0)
		capMode := alAt(d, 4)
		name := alStr(nm)
		tctx := []any{
			tmap,
			normAmap,
			xanModBindSyms(alAt(d, 10), map[any]any{}),
			xanModBindSyms(alAt(d, 11), map[any]any{}),
		}
		if alEq(capMode, alSym("effect")) {
			return xanLetOk(
				(_er(xanAuditEffExprList(alAt(d, 9), xanModBindSyms(alAt(d, 1), map[any]any{}), tctx, name)))(),
				xanAuditAllDefuns(alTail(defuns), allowed, effects, dmap, smap, vmap, tmap, normAmap),
			)
		} else if alTruthy(alAt(d, 12)) {
			return alCons(nil, alCat("Verification error in ", name, ": variadic &rest function is not modeled in pure verification (fails closed)"))
		} else {
			bnd := xanModBindSyms(alAt(d, 1), map[any]any{})
			reqs := alAt(d, 6)
			ens := alAt(d, 7)
			decs := alAt(d, 8)
			empty := alCons(true, nil)
			return xanLetOk(
				(r1(
					func() any {
						if (reqs == nil) {
							return empty
						} else {
							return xanAuditExprList(
								reqs,
								bnd,
								alCat("requires of ", name),
								allowed,
								effects,
								dmap,
								smap,
								vmap,
								tctx,
							)
						}
					}(),
				))(
					r2(
						func() any {
							if (ens == nil) {
								return empty
							} else {
								return xanAuditExprList(
									ens,
									alPut(bnd, alSym("result"), true),
									alCat("ensures of ", name),
									allowed,
									effects,
									dmap,
									smap,
									vmap,
									tctx,
								)
							}
						}(),
					),
					r3(
						func() any {
							if (decs == nil) {
								return empty
							} else {
								return xanAuditExprList(
									decs,
									bnd,
									alCat("decreases of ", name),
									allowed,
									effects,
									dmap,
									smap,
									vmap,
									tctx,
								)
							}
						}(),
					),
					r4(xanAuditExprList(alAt(d, 9), bnd, name, allowed, effects, dmap, smap, vmap, tctx)),
				),
				xanAuditAllDefuns(alTail(defuns), allowed, effects, dmap, smap, vmap, tmap, normAmap),
			)
		}
	}
}

// Audit all top-level law/bidi-law/verify-theorem forms for duplicate names, purity, and hygiene.
func xanAuditAllLaws(laws any, allowed any, effects any, dmap any, smap any, vmap any, seen any, tmap any, normAmap any) any {
	if (laws == nil) {
		return alCons(true, nil)
	} else {
		f := alHead(laws)
		name := nth(1, f)
		lnm := alStr(name)
		bnd := xanModBindSyms(nth(2, f), map[any]any{})
		tctx := []any{tmap, normAmap, map[any]any{}, map[any]any{}}
		if alHas(seen, name) {
			return alCons(nil, alCat("Duplicate law name '", lnm, "'"))
		} else {
			return xanLetOk(
				(r1(xanAuditExpr(nth(3, f), bnd, alCat("law ", lnm), allowed, effects, dmap, smap, vmap, tctx)))(r2(xanAuditExpr(nth(4, f), bnd, alCat("law ", lnm), allowed, effects, dmap, smap, vmap, tctx))),
				xanAuditAllLaws(
					alTail(laws),
					allowed,
					effects,
					dmap,
					smap,
					vmap,
					alPut(seen, name, true),
					tmap,
					normAmap,
				),
			)
		}
	}
}

// Verify every pure defun (full certifying VC verification for typed defuns; fail-closed whitelist for untyped).
func xanVerifyAllDefuns(defuns any, smap any, dmap any, vmap any, fnmap any, tsigs any, cg any, sopmap any, recursion any, tmap any, normAmap any, specs any, vcs any, certs any) any {
	if (defuns == nil) {
		return alCons(true, []any{specs, vcs, certs})
	} else {
		d := alHead(defuns)
		nm := alAt(d, 0)
		capMode := alAt(d, 4)
		if alEq(capMode, alSym("effect")) {
			return xanVerifyAllDefuns(
				alTail(defuns),
				smap,
				dmap,
				vmap,
				fnmap,
				tsigs,
				cg,
				sopmap,
				recursion,
				tmap,
				normAmap,
				specs,
				vcs,
				certs,
			)
		} else if alHas(tsigs, nm) {
			return xanLetOk(
				(res(
					xanVcVerifyTypedDefun(
						d,
						alGet(tsigs, nm),
						smap,
						dmap,
						vmap,
						fnmap,
						tsigs,
						cg,
						sopmap,
						tmap,
						normAmap,
					),
				))(),
				xanVerifyAllDefuns(
					alTail(defuns),
					smap,
					dmap,
					vmap,
					fnmap,
					tsigs,
					cg,
					sopmap,
					recursion,
					tmap,
					normAmap,
					func() any { if alTruthy(alAt(res, 0)) { return alWrap((specs + 1)) }; return specs }(),
					alWrap((vcs + alAt(res, 1))),
					alWrap((certs + alAt(res, 2))),
				),
			)
		} else {
			known := alGet(recursion, nm)
			outgoing := func() any { if (known == nil) { return alGet(cg, nm) }; return nil }()
			directSelf := member(nm, outgoing)
			next := func() any { if ((outgoing == nil) || alTruthy(directSelf)) { return recursion }; return xanCgScanRoot(nm, outgoing, cg, recursion) }()
			kind := func() any { if (known == nil) { return alGet(next, nm) }; return known }()
			if (alTruthy(directSelf) || alEq(kind, alSym("self")) || alEq(kind, alSym("mutual"))) {
				return alCons(nil, alCat("Verification error in ", alStr(nm), ": recursive untyped pure function is not supported (add type annotations and decreases/ADT measure)"))
			} else {
				bvars := xanModBindSyms(alAt(d, 1), map[any]any{})
				return xanLetOk(
					(sr(xanUntypedSafetyList(alAt(d, 9), bvars, map[any]any{}, tsigs, vmap, sopmap, fnmap, alStr(nm))))(),
					xanVerifyAllDefuns(
						alTail(defuns),
						smap,
						dmap,
						vmap,
						fnmap,
						tsigs,
						cg,
						sopmap,
						next,
						tmap,
						normAmap,
						specs,
						vcs,
						certs,
					),
				)
			}
		}
	}
}

// Verify every law, bidi-law, and verify-theorem via kernel polynomial equality or certifying LIA/CC VCs.
func xanVerifyAllLaws(laws any, smap any, dmap any, vmap any, fnmap any, tsigs any, cg any, sopmap any, tmap any, normAmap any, lcnt any, vcs any, certs any) any {
	if (laws == nil) {
		return alCons(true, []any{lcnt, vcs, certs})
	} else {
		return xanLetOk(
			(vr(xanVcVerifyLaw(alHead(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap)))(),
			xanVerifyAllLaws(
				alTail(laws),
				smap,
				dmap,
				vmap,
				fnmap,
				tsigs,
				cg,
				sopmap,
				tmap,
				normAmap,
				alWrap((lcnt + 1)),
				alWrap((vcs + alHead(vr))),
				alWrap((certs + alTail(vr))),
			),
		)
	}
}

// Normalize one struct/defstruct form's parenthesized field list `(struct S ((f T) ...))` (as emitted by the
// `newtype` macro) into the flat `(struct S (f T) ...)` shape, mirroring the compiler's field-list reader.
func xanNormStructForm(f any) any {
	if (pairp(f) &&
		(alEq(alHead(f), alSym("struct")) || alEq(alHead(f), alSym("defstruct"))) &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f))) &&
		(alTail(alTail(alTail(f))) == nil)) {
		f0 := alHead(alTail(alTail(f)))
		if (pairp(f0) && alTruthy(xanProperListP(f0)) && pairp(alHead(f0))) {
			return alCons(alHead(f), alCons(alHead(alTail(f)), f0))
		} else {
			return f
		}
	} else {
		return f
	}
}

// Apply xan-norm-struct-form to every top-level form and to every form directly inside a module body.
func xanNormStructForms(forms any, acc any) any {
	if (!pairp(forms)) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xanNormStructForms(
			alTail(forms),
			alCons(func() any {
				if (pairp(f) &&
					alEq(alHead(f), alSym("module")) &&
					pairp(alTail(f)) &&
					alTruthy(xanProperListP(f))) {
					return alCons(alSym("module"), alCons(alHead(alTail(f)), xanNormStructForms(alTail(alTail(f)), nil)))
				} else {
					return xanNormStructForm(f)
				}
			}(), acc),
		)
	}
}

// Compiler match semantics: a bare top-level `else` clause head is the non-binding catch-all, so it is rewritten to
// `_` once up front and every later pattern pass treats any remaining `else` as an ordinary binder.
func xanMnormClauses(cls any, racc any) any {
	if (cls == nil) {
		return alCons(true, reverse(racc))
	} else if (!pairp(cls)) {
		return alCons(true, xanRevAppend(racc, cls))
	} else if (pairp(alHead(cls)) &&
		symbolp(alHead(alHead(cls))) &&
		(!(alHead(alHead(cls)) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(alHead(cls)))), "else")) {
		return xanMnormClauses(alTail(cls), alCons(alCons(alSym("_"), alTail(alHead(cls))), racc))
	} else {
		return xanMnormClauses(alTail(cls), alCons(alHead(cls), racc))
	}
}

// Normalizes the clause heads of one `match`/`recv-match` form.
func xanMnormMatchForm(e any) any {
	if alEq(alHead(e), alSym("recv-match")) {
		return xanLetOk((ncls(xanMnormClauses(alTail(e), nil)))(), alCons(true, alCons(alHead(e), ncls)))
	} else if pairp(alTail(e)) {
		return xanLetOk(
			(ncls(xanMnormClauses(alTail(alTail(e)), nil)))(),
			alCons(true, alCons(alHead(e), alCons(alHead(alTail(e)), ncls))),
		)
	} else {
		return alCons(true, e)
	}
}

// Explicit-stack rewriter applying `xan-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
// quoted data is left untouched. Returns `(t . expr)`.
func xanMnormEval(e any, kstk any) any {
	if ((!pairp(e)) ||
		(!alTruthy(xanProperListP(e))) ||
		alEq(alHead(e), alSym("quote")) ||
		alEq(alHead(e), alSym("__xa_vec_lit")) ||
		alEq(alHead(e), alSym("__xan_float")) ||
		alEq(alHead(e), alSym("quasiquote"))) {
		return xanMnormCont(alCons(true, e), kstk)
	} else {
		r := func() any { if (alEq(alHead(e), alSym("match")) || alEq(alHead(e), alSym("recv-match"))) { return xanMnormMatchForm(e) }; return alCons(true, e) }()
		if (alHead(r) == nil) {
			return r
		} else {
			return xanMnormEval(alHead(alTail(r)), alCons([]any{nil, alTail(alTail(r))}, kstk))
		}
	}
}

// Continuation step of `xan-mnorm-eval` rebuilding normalized lists bottom-up.
func xanMnormCont(res any, kstk any) any {
	if (alHead(res) == nil) {
		return res
	} else if (kstk == nil) {
		return res
	} else {
		fr := alHead(kstk)
		done := alCons(alTail(res), alAt(fr, 0))
		todo := alAt(fr, 1)
		if (todo == nil) {
			return xanMnormCont(alCons(true, reverse(done)), alTail(kstk))
		} else {
			return xanMnormEval(alHead(todo), alCons([]any{done, alTail(todo)}, alTail(kstk)))
		}
	}
}

// Most files have no match syntax; skip the rebuilding traversal unless a match head may be present.
// local
func xanMnormNeededP(e any, pending []any) bool {
	if pairp(e) {
		hd := alHead(e)
		return alOr(
			alEq(hd, alSym("match")),
			func() any {
				return alOr(
					alEq(hd, alSym("recv-match")),
					func() any {
						return xanMnormNeededP(hd, alCons(alTail(e), pending))
					},
				)
			},
		)
	} else if (pending == nil) {
		return nil
	} else {
		return xanMnormNeededP(alHead(pending), alTail(pending))
	}
}

// Prepare & audit parsed AST forms -> (cons t (vec smap dmap vmap defuns fnmap laws tsigs cg sopmap recursion tmap norm-amap allowed effects)) | (cons nil err)
func xanPrepareForms(rawForms any) any {
	structForms := xanNormStructForms(rawForms, nil)
	return xanLetOk(
		(nforms(func() any { if alTruthy(xanMnormNeededP(structForms, nil)) { return xanMnormEval(structForms, nil) }; return alCons(true, structForms) }()))(
			flat(xanFlattenModules(nforms)),
			forms(xanExpandThreadForms(flat)),
			tav(xanCollectTypeArities(forms, map[any]any{}, map[any]any{}, nil, map[any]any{})),
			normAmap(xanValidateAndNormAliases(alAt(tav, 2), alAt(tav, 0), alAt(tav, 1))),
			dv(
				xanCollectDecls(
					forms,
					alAt(tav, 0),
					normAmap,
					map[any]any{},
					nil,
					map[any]any{},
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					map[any]any{},
					map[any]any{},
					map[any]any{},
				),
			),
		),
		func() any {
			tmap := alAt(tav, 0)
			smap := alAt(dv, 0)
			snames := alAt(dv, 1)
			dmap := alAt(dv, 2)
			vmap := alAt(dv, 3)
			defuns := alAt(dv, 4)
			fnmap := alAt(dv, 5)
			laws := alAt(dv, 6)
			effects := alAt(dv, 7)
			allowed := alAt(dv, 8)
			return xanLetOk(
				(_a1(xanAuditAllDefuns(defuns, allowed, effects, dmap, smap, vmap, tmap, normAmap)))(_a2(xanAuditAllLaws(laws, allowed, effects, dmap, smap, vmap, map[any]any{}, tmap, normAmap))),
				func() any {
					cg := xanBuildCg(defuns, fnmap, map[any]any{})
					recursion := xanCgScanTyped(defuns, cg, map[any]any{})
					return xanLetOk(
						(tsigs(xanBuildTsigs(defuns, smap, dmap, recursion, map[any]any{})))(),
						alCons(true, []any{
							smap,
							dmap,
							vmap,
							defuns,
							fnmap,
							laws,
							tsigs,
							cg,
							xanBuildSopmap(snames, smap, map[any]any{}),
							recursion,
							tmap,
							normAmap,
							allowed,
							effects,
						}),
					)
				}(),
			)
		}(),
	)
}

// Master Verification Entrypoint for parsed AST forms
// Returns (cons t (vec defun-cnt spec-cnt law-cnt vc-cnt cert-cnt)) | (cons nil err-msg)
func xanVerifyForms(rawForms any) any {
	return xanLetOk(
		p(xanPrepareForms(rawForms))(),
		func() any {
			smap := alAt(p, 0)
			dmap := alAt(p, 1)
			vmap := alAt(p, 2)
			defuns := alAt(p, 3)
			fnmap := alAt(p, 4)
			laws := alAt(p, 5)
			tsigs := alAt(p, 6)
			cg := alAt(p, 7)
			sopmap := alAt(p, 8)
			tmap := alAt(p, 10)
			normAmap := alAt(p, 11)
			return xanLetOk(
				(vd(
					xanVerifyAllDefuns(
						defuns,
						smap,
						dmap,
						vmap,
						fnmap,
						tsigs,
						cg,
						sopmap,
						alAt(p, 9),
						tmap,
						normAmap,
						0,
						0,
						0,
					),
				))(vl(xanVerifyAllLaws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, 0, 0, 0))),
				alCons(true, []any{
					xanProperListLen(defuns),
					alAt(vd, 0),
					alAt(vl, 0),
					alWrap((alAt(vd, 1) + alAt(vl, 1))),
					alWrap((alAt(vd, 2) + alAt(vl, 2))),
				}),
			)
		}(),
	)
}

// Parse an Alien source string with pure try-parse-lisp (failing closed on floats) and run full verification.
func xanVerifySource(src string) XanResPair {
	return xanLetOk(forms(xanParseLisp(src))(), xanVerifyForms(forms))
}

// Kernel-Certified Optimizer Equivalence Verification (--equiv-orig <orig.aln> --file <opt.aln>)
// Recursively normalize a list of subexpressions from fx ops to exact integer ring ops for equiv polynomial checking.
func xanStripFxPolyList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xanStripFxPolyList(alTail(xs), alCons(xanStripFxPoly(alHead(xs)), acc))
	}
}

// Strip verified-safe fx+/fx-/fx*/fxshl into exact ring ops (+, -, *) for kernel polynomial equivalence fallback.
func xanStripFxPoly(expr any) any {
	if (numberp(expr) || symbolp(expr)) {
		return expr
	} else if (pairp(expr) && alTruthy(xanProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		if (alEq(hd, alSym("+")) || alEq(hd, alSym("fx+"))) {
			return alCons(alSym("+"), xanStripFxPolyList(args, nil))
		} else if (alEq(hd, alSym("-")) || alEq(hd, alSym("fx-"))) {
			return alCons(alSym("-"), xanStripFxPolyList(args, nil))
		} else if (alEq(hd, alSym("*")) || alEq(hd, alSym("fx*"))) {
			return alCons(alSym("*"), xanStripFxPolyList(args, nil))
		} else if (alEq(hd, alSym("fxshl")) &&
			(xanProperListLen(args) == 2) &&
			numberp(nth(1, args)) &&
			(nth(1, args) >= 0) &&
			(nth(1, args) <= 60)) {
			return []any{alSym("*"), xanStripFxPoly(nth(0, args)), xanPow2Loop(nth(1, args), 1)}
		} else {
			return expr
		}
	} else {
		return expr
	}
}

// Bind pnames2 into env2 using the exact symbolic (vid . kind) entries allocated for pnames1 in env1.
func xanVcBindAlphaParams(pnames1 any, pnames2 any, env1 any, env2 any) any {
	if ((pnames1 == nil) || (pnames2 == nil)) {
		return env2
	} else {
		return xanVcBindAlphaParams(
			alTail(pnames1),
			alTail(pnames2),
			env1,
			alPut(env2, alHead(pnames2), alGet(env1, alHead(pnames1))),
		)
	}
}

// Prove pointwise value equality across matching element/slot lists of (values ...) or (tuple ...) terms.
func xanVcProveValEqList(st any, ids1 any, ks1 any, ids2 any, ks2 any, gEq any, smap any, dmap any, nm any, lamDepth any) any {
	if ((ids1 == nil) && (ids2 == nil)) {
		return alCons(true, st)
	} else if ((ids1 == nil) || (ids2 == nil) || (ks1 == nil) || (ks2 == nil)) {
		return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": compound value arity mismatch"))
	} else {
		return xanLetOk(
			s1(
				xanVcProveValEq(
					st,
					alHead(ids1),
					alHead(ks1),
					alHead(ids2),
					alHead(ks2),
					gEq,
					smap,
					dmap,
					nm,
					nil,
					lamDepth,
				),
			)(),
			xanVcProveValEqList(
				s1,
				alTail(ids1),
				alTail(ks1),
				alTail(ids2),
				alTail(ks2),
				gEq,
				smap,
				dmap,
				nm,
				lamDepth,
			),
		)
	}
}

// Prove certified semantic equality between two symbolic values (ints via LIA/poly, values/tuples componentwise, pure lambdas extensionally, decidable kinds via CC).
func xanVcProveValEq(st any, id1 any, k1 any, id2 any, k2 any, gEq any, smap any, dmap any, nm any, polyOk any, lamDepth any) any {
	sk1 := xanUnwrapSingleVal(xanStripUtd(k1))
	sk2 := xanUnwrapSingleVal(xanStripUtd(k2))
	if (alEq(sk1, alSym("int")) && alEq(sk2, alSym("int"))) {
		eqr := xanVcProveIntEq(st, id1, id2, alCat("opt equivalence in ", alStr(nm)))
		if alTruthy(alHead(eqr)) {
			return eqr
		} else if alTruthy(polyOk) {
			return alCons(true, xanStBumpVc(st, 1, 1))
		} else {
			return eqr
		}
	} else if (id1 == id2) {
		return alCons(true, xanStBumpVc(st, 1, 1))
	} else if ((alTruthy(xanValuesKindP(sk1)) && alTruthy(xanValuesKindP(sk2))) ||
		(alTruthy(xanTupleKindP(sk1)) && alTruthy(xanTupleKindP(sk2)))) {
		tag := func() any { if alTruthy(xanValuesKindP(sk1)) { return alSym("values") }; return alSym("tuple") }()
		d1 := alGet(alAt(st, 1), id1)
		d2 := alGet(alAt(st, 1), id2)
		if (alEq(alAt(d1, 0), alSym("app")) &&
			alEq(alAt(d1, 1), tag) &&
			alEq(alAt(d2, 0), alSym("app")) &&
			alEq(alAt(d2, 1), tag) &&
			(xanProperListLen(alAt(d1, 2)) == xanProperListLen(alAt(d2, 2)))) {
			return xanVcProveValEqList(
				st,
				alAt(d1, 2),
				alTail(sk1),
				alAt(d2, 2),
				alTail(sk2),
				gEq,
				smap,
				dmap,
				nm,
				lamDepth,
			)
		} else if alTruthy(xanKindDecidableEqP(sk1, smap, dmap, map[any]any{})) {
			dr := xanStCheckDead(xanStAddTne(st, id1, id2))
			if alEq(alHead(dr), alSym("dead")) {
				return alCons(true, xanStBumpVc(st, 1, 1))
			} else if alEq(alHead(dr), alSym("kernel-err")) {
				return alCons(nil, alTail(dr))
			} else {
				return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": could not prove optimized value equals original"))
			}
		} else {
			return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": unmodeled float/opaque equivalence"))
		}
	} else if (pairp(sk1) &&
		alEq(alHead(sk1), alSym("fn")) &&
		pairp(sk2) &&
		alEq(alHead(sk2), alSym("fn")) &&
		(lamDepth < 4)) {
		d1 := alGet(alAt(st, 1), id1)
		d2 := alGet(alAt(st, 1), id2)
		if (!(alEq(alAt(d1, 0), alSym("var")) &&
			(alLen(d1) >= 4) &&
			alEq(alAt(d2, 0), alSym("var")) &&
			(alLen(d2) >= 4))) {
			return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": unmodeled opaque function equivalence"))
		} else {
			l1 := alAt(d1, 3)
			l2 := alAt(d2, 3)
			pnames1 := alAt(l1, 0)
			pkinds1 := alAt(l1, 1)
			pguards1 := alAt(l1, 2)
			hasRet1 := alAt(l1, 3)
			finalRk1 := alAt(l1, 4)
			body1 := alAt(l1, 5)
			env1 := alAt(l1, 6)
			pnames2 := alAt(l2, 0)
			pkinds2 := alAt(l2, 1)
			pguards2 := alAt(l2, 2)
			hasRet2 := alAt(l2, 3)
			finalRk2 := alAt(l2, 4)
			body2 := alAt(l2, 5)
			env2 := alAt(l2, 6)
			if (!((xanProperListLen(pnames1) == xanProperListLen(pnames2)) &&
				alEqual(pkinds1, pkinds2) &&
				alEqual(pguards1, pguards2) &&
				alEq(hasRet1, hasRet2) &&
				alEqual(finalRk1, finalRk2))) {
				return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": lambda signature or guard mismatch"))
			} else {
				stIn := xanStWithEvs(xanStWithCounts(st, 0, 0), xanStEvs(st), nil)
				pv := xanVcAllocParamsG(pnames1, pkinds1, pguards1, 0, stIn, env1, nil, nil, true)
				stL := alAt(pv, 0)
				lamEnv1 := alAt(pv, 1)
				lamEnv2 := xanVcBindAlphaParams(pnames1, pnames2, lamEnv1, env2)
				gLam := xanGeForLambda(gEq)
				lnm := alCat("lambda in ", alStr(nm))
				return xanLetOk(
					(brs1(xanVcEvalProgn(body1, lamEnv1, stL, gLam, finalRk1)))(
						er(
							xanVcCheckEquivBrs1(
								brs1,
								body2,
								lamEnv2,
								gLam,
								finalRk1,
								hasRet1,
								smap,
								dmap,
								lnm,
								nil,
								alWrap((lamDepth + 1)),
								0,
								0,
							),
						),
						tr(xanVcEquivTrapFrom(body2, lamEnv2, body1, lamEnv1, stL, gLam, finalRk1, hasRet1, lnm)),
					),
					alCons(true, xanStBumpVc(
						st,
						alWrap((alWrap((alHead(er) + alHead(tr))) + 1)),
						alWrap((alWrap((alTail(er) + alTail(tr))) + 1)),
					)),
				)
			}
		}
	} else if alTruthy(xanKindDecidableEqP(sk1, smap, dmap, map[any]any{})) {
		dr := xanStCheckDead(xanStAddTne(st, id1, id2))
		if alEq(alHead(dr), alSym("dead")) {
			return alCons(true, xanStBumpVc(st, 1, 1))
		} else if alEq(alHead(dr), alSym("kernel-err")) {
			return alCons(nil, alTail(dr))
		} else {
			return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": could not prove optimized value equals original"))
		}
	} else {
		return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": unmodeled float/opaque equivalence"))
	}
}

// Verify each optimized exit branch matches an original exit branch's type, fix61 range, and certified value equality.
func xanVcCheckEquivBrs2(id1 any, k1 any, brs2 any, gEq any, retK any, retGuardedP any, smap any, dmap any, nm any, polyOk any, lamDepth any, vcAcc any, certAcc any) any {
	if (brs2 == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		b2 := alHead(brs2)
		id2 := alAt(b2, 0)
		k2 := alAt(b2, 1)
		st2 := alAt(b2, 2)
		if (!(alTruthy(xanKindGuardCompatP(k2, retK, nil)) &&
			(alTruthy(xanKindCompatP(xanStripUtd(k1), xanStripUtd(k2))) ||
				alTruthy(xanKindCompatP(xanStripUtd(k2), xanStripUtd(k1)))))) {
			return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": optimized branch type mismatch"))
		} else {
			return xanLetOk(
				(st2b(xanVcCheckRetValue(id2, k2, retK, retGuardedP, st2, alCat("opt ", alStr(nm)))))(sf(xanVcProveValEq(st2b, id1, k1, id2, k2, gEq, smap, dmap, nm, polyOk, lamDepth))),
				xanVcCheckEquivBrs2(
					id1,
					k1,
					alTail(brs2),
					gEq,
					retK,
					retGuardedP,
					smap,
					dmap,
					nm,
					polyOk,
					lamDepth,
					alWrap((vcAcc + alAt(sf, 6))),
					alWrap((certAcc + alAt(sf, 7))),
				),
			)
		}
	}
}

// For each original exit branch, symbolically run the optimized body in the same path state and prove value equality.
func xanVcCheckEquivBrs1(brs1 any, body2 any, env0 any, gEq any, retK any, retGuardedP any, smap any, dmap any, nm any, polyOk any, lamDepth any, vcAcc any, certAcc any) any {
	if (brs1 == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		b1 := alHead(brs1)
		id1 := alAt(b1, 0)
		k1 := alAt(b1, 1)
		st1 := alAt(b1, 2)
		return xanLetOk(
			(rrng(xanVcCheckRetValue(id1, k1, retK, retGuardedP, st1, alCat("orig ", alStr(nm)))))(
				br2(xanVcEvalProgn(body2, env0, xanStWithEvs(rrng, xanStEvs(rrng), true), gEq, retK)),
				er(
					xanVcCheckEquivBrs2(
						id1,
						k1,
						br2,
						gEq,
						retK,
						retGuardedP,
						smap,
						dmap,
						nm,
						polyOk,
						lamDepth,
						0,
						0,
					),
				),
			),
			xanVcCheckEquivBrs1(
				alTail(brs1),
				body2,
				env0,
				gEq,
				retK,
				retGuardedP,
				smap,
				dmap,
				nm,
				polyOk,
				lamDepth,
				alWrap((vcAcc + alHead(er))),
				alWrap((certAcc + alTail(er))),
			),
		)
	}
}

// Prove behavioral equivalence between original and optimized function bodies across every narrowed requires entry pair.
func xanVcProveEquivOnSts(body1 any, body2 any, reqEsts any, gEq any, retK any, retGuardedP any, smap any, dmap any, nm any, polyOk any, vcAcc any, certAcc any) any {
	if (reqEsts == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		es := alHead(reqEsts)
		env1 := alHead(es)
		st1 := alTail(es)
		return xanLetOk(
			(br1(xanVcEvalProgn(body1, env1, st1, gEq, retK)))(er(xanVcCheckEquivBrs1(br1, body2, env1, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, 0, 0, 0))),
			xanVcProveEquivOnSts(
				body1,
				body2,
				alTail(reqEsts),
				gEq,
				retK,
				retGuardedP,
				smap,
				dmap,
				nm,
				polyOk,
				alWrap((vcAcc + alHead(er))),
				alWrap((certAcc + alTail(er))),
			),
		)
	}
}

// Trap-equivalence reverse pass: run body-a in normal mode and re-run body-b in check mode from every exit, so every
// runtime check body-b performs is justified by body-a (body-b never traps on an input where body-a returns).
func xanVcEquivTrapPass(bodyA any, bodyB any, reqEsts any, gEq any, retK any, retGuardedP any, nm any, vcAcc any, certAcc any) any {
	if (reqEsts == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		es := alHead(reqEsts)
		env1 := alHead(es)
		st1 := alTail(es)
		return xanLetOk(
			(er(xanVcEquivTrapFrom(bodyA, env1, bodyB, env1, st1, gEq, retK, retGuardedP, nm)))(),
			xanVcEquivTrapPass(
				bodyA,
				bodyB,
				alTail(reqEsts),
				gEq,
				retK,
				retGuardedP,
				nm,
				alWrap((vcAcc + alHead(er))),
				alWrap((certAcc + alTail(er))),
			),
		)
	}
}

// One reverse trap pass from one entry state: body-a runs in normal mode under env-a, then body-b re-runs in check mode
// under env-b from each of its exits (top-level bodies share one env; alpha-renamed lambda bodies keep their own).
func xanVcEquivTrapFrom(bodyA any, envA any, bodyB any, envB any, st any, gEq any, retK any, retGuardedP any, nm any) any {
	return xanLetOk(
		(bra(xanVcEvalProgn(bodyA, envA, st, gEq, retK)))(),
		xanVcEquivTrapBrs(bra, bodyB, envB, gEq, retK, retGuardedP, nm, 0, 0),
	)
}

// Log body-a's return guard on each exit branch, then re-run body-b from it in check mode (its return guards included);
// `ret-guarded-p` says whether that return guard exists at all (never for `def -> (values ...)` or unannotated lambdas).
func xanVcEquivTrapBrs(bra any, bodyB any, env0 any, gEq any, retK any, retGuardedP any, nm any, vcAcc any, certAcc any) any {
	if (bra == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		b := alHead(bra)
		return xanLetOk(
			(rr(
				xanVcCheckRetValue(
					alAt(b, 0),
					alAt(b, 1),
					retK,
					retGuardedP,
					alAt(b, 2),
					alCat("trap pass ", alStr(nm)),
				),
			))(
				brb(xanVcEvalProgn(bodyB, env0, xanStWithEvs(rr, xanStEvs(rr), true), gEq, retK)),
				cr(xanVcEquivTrapRets(brb, retK, retGuardedP, nm, 0, 0)),
			),
			xanVcEquivTrapBrs(
				alTail(bra),
				bodyB,
				env0,
				gEq,
				retK,
				retGuardedP,
				nm,
				alWrap((vcAcc + alHead(cr))),
				alWrap((certAcc + alTail(cr))),
			),
		)
	}
}

// Justify the return-guard trap events of every check-mode exit branch of the re-run body.
func xanVcEquivTrapRets(brs any, retK any, retGuardedP any, nm any, vcAcc any, certAcc any) any {
	if (brs == nil) {
		return alCons(true, alCons(vcAcc, certAcc))
	} else {
		b := alHead(brs)
		return xanLetOk(
			(sr(
				xanVcCheckRetValue(
					alAt(b, 0),
					alAt(b, 1),
					retK,
					retGuardedP,
					alAt(b, 2),
					alCat("trap pass ", alStr(nm)),
				),
			))(),
			xanVcEquivTrapRets(
				alTail(brs),
				retK,
				retGuardedP,
				nm,
				alWrap((vcAcc + alAt(sr, 6))),
				alWrap((certAcc + alAt(sr, 7))),
			),
		)
	}
}

// Set up shared symbolic parameters and deterministic uninterpreted callees to prove one rewritten defun equivalent.
func xanVcProveDefunEquiv(d1 any, d2 any, sig any, smap any, dmap any, vmap any, fnmap any, tsigs any, cg any, sopmap any, tmap any, normAmap any) any {
	nm := alAt(d1, 0)
	pnames := alAt(sig, 0)
	pkinds := alAt(sig, 1)
	retK := alAt(sig, 2)
	retGuardedP := (!alTruthy(xanValuesKindP(retK)))
	reqs := alAt(sig, 3)
	body1 := alAt(d1, 9)
	body2 := alAt(d2, 9)
	fnTps := alAt(d1, 10)
	fnEps := alAt(d1, 11)
	polyOk := alAnd(
		alEq(retK, alSym("int")),
		func() any {
			return alAnd(
				pairp(body1),
				func() any {
					return alAnd(
						(alTail(body1) == nil),
						func() any {
							return alAnd(
								pairp(body2),
								func() any {
									return alAnd(
										(alTail(body2) == nil),
										func() any {
											return xanKCheckPolyLaw(pnames, xanStripFxPoly(alHead(body1)), xanStripFxPoly(alHead(body2)))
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
	st0 := xanStInit()
	pv := xanVcAllocParams(pnames, pkinds, 0, st0, map[any]any{}, nil, nil, true)
	st1 := alAt(pv, 0)
	env0 := alAt(pv, 1)
	pids := alAt(pv, 2)
	adtPs := alAt(pv, 3)
	tpBind := func() any { if (fnTps == nil) { return nil }; return xanBindFnTparams(fnTps, map[any]any{}) }()
	tctx := []any{
		tmap,
		normAmap,
		tpBind,
		xanModBindSyms(fnTps, map[any]any{}),
		xanModBindSyms(fnEps, map[any]any{}),
	}
	gCt := []any{smap, dmap, vmap, fnmap, tsigs, cg, nil, pids, nil, adtPs, 0, sopmap, tctx}
	gEq := []any{smap, dmap, vmap, fnmap, tsigs, cg, nil, pids, nil, adtPs, 4, sopmap, tctx}
	return xanLetOk(
		(reqEsts(xanVcAssumeRequiresEsts(reqs, env0, st1, gCt)))(),
		func() any {
			if (reqEsts == nil) {
				return alCons(nil, alCat("Equivalence error in ", alStr(nm), ": requires precondition is unsatisfiable"))
			} else {
				return xanLetOk(
					p1(
						xanEquivErrIn(
							nm,
							xanVcProveEquivOnSts(
								body1,
								body2,
								reqEsts,
								gEq,
								retK,
								retGuardedP,
								smap,
								dmap,
								nm,
								polyOk,
								0,
								0,
							),
						),
					)(p2(xanEquivErrIn(nm, xanVcEquivTrapPass(body2, body1, reqEsts, gEq, retK, retGuardedP, nm, 0, 0)))),
					alCons(true, alCons(alWrap((alHead(p1) + alHead(p2))), alWrap((alTail(p1) + alTail(p2))))),
				)
			}
		}(),
	)
}

// Name the function in a trap-model equivalence failure ("runtime check ..." becomes "Equivalence failed in f: ...").
func xanEquivErrIn(nm any, r any) any {
	if ((alHead(r) == nil) &&
		stringp(alTail(r)) &&
		(alLen(alTail(r)) >= 14) &&
		alEqual(alSub(alTail(r), 0, 14), "runtime check ")) {
		return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": ", alTail(r)))
	} else {
		return r
	}
}

// Verify and prove equivalence for a modified effect-polymorphic (!e) function whose original and optimized bodies are both pure.
func xanVcProvePureEffPolyEquiv(d1 any, d2 any, p1 any, p2 any) any {
	nm := alAt(d1, 0)
	smap := alAt(p1, 0)
	dmap := alAt(p1, 1)
	vmap := alAt(p1, 2)
	fnmap1 := alAt(p1, 4)
	tsigs1 := alAt(p1, 6)
	cg1 := alAt(p1, 7)
	sopmap := alAt(p1, 8)
	rec1 := alAt(p1, 9)
	tmap := alAt(p1, 10)
	normAmap := alAt(p1, 11)
	allowed1 := alAt(p1, 12)
	effects1 := alAt(p1, 13)
	fnmap2 := alAt(p2, 4)
	tsigs2 := alAt(p2, 6)
	cg2 := alAt(p2, 7)
	tmap2 := alAt(p2, 10)
	normAmap2 := alAt(p2, 11)
	allowed2 := alAt(p2, 12)
	effects2 := alAt(p2, 13)
	bnd := xanModBindSyms(alAt(d1, 1), map[any]any{})
	tpSet := xanModBindSyms(alAt(d1, 10), map[any]any{})
	epSet := xanModBindSyms(alAt(d1, 11), map[any]any{})
	tctx := []any{tmap, normAmap, tpSet, epSet}
	tctx2 := []any{tmap2, normAmap2, tpSet, epSet}
	name := alStr(nm)
	if ((alAt(d1, 11) == nil) || alTruthy(alAt(d1, 12))) {
		return alCons(nil, alCat("Equivalence failed in ", name, ": cannot prove equivalence of modified effectful or variadic function"))
	} else {
		return xanLetOk(
			(sig(xanTryBuildTsigCore(d1, smap, dmap, rec1, true)))(),
			func() any {
				if (sig == nil) {
					return alCons(nil, alCat("Equivalence failed in ", name, ": cannot prove equivalence of modified untyped effectful function"))
				} else {
					return xanLetOk(
						(_a1r(
							func() any {
								if (alAt(d1, 6) == nil) {
									return alCons(true, nil)
								} else {
									return xanAuditExprList(
										alAt(d1, 6),
										bnd,
										alCat("requires of ", name),
										allowed1,
										effects1,
										dmap,
										smap,
										vmap,
										tctx,
									)
								}
							}(),
						))(
							_a1e(
								func() any {
									if (alAt(d1, 7) == nil) {
										return alCons(true, nil)
									} else {
										return xanAuditExprList(
											alAt(d1, 7),
											alPut(bnd, alSym("result"), true),
											alCat("ensures of ", name),
											allowed1,
											effects1,
											dmap,
											smap,
											vmap,
											tctx,
										)
									}
								}(),
							),
							_a1d(
								func() any {
									if (alAt(d1, 8) == nil) {
										return alCons(true, nil)
									} else {
										return xanAuditExprList(
											alAt(d1, 8),
											bnd,
											alCat("decreases of ", name),
											allowed1,
											effects1,
											dmap,
											smap,
											vmap,
											tctx,
										)
									}
								}(),
							),
							_a1b(xanAuditExprList(alAt(d1, 9), bnd, name, allowed1, effects1, dmap, smap, vmap, tctx)),
							_a2b(
								xanAuditExprList(
									alAt(d2, 9),
									bnd,
									alCat("opt ", name),
									allowed2,
									effects2,
									dmap,
									smap,
									vmap,
									tctx2,
								),
							),
							_v1(xanVcVerifyTypedDefun(d1, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, normAmap)),
							_v2(xanVcVerifyTypedDefun(d2, sig, smap, dmap, vmap, fnmap2, tsigs2, cg2, sopmap, tmap2, normAmap2)),
						),
						xanVcProveDefunEquiv(d1, d2, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, normAmap),
					)
				}
			}(),
		)
	}
}

// Verify that a function's name, parameters, types, capabilities, and contracts are unchanged by optimization.
func xanDefunSigEqualP(d1 any, d2 any) any {
	return (alEq(alAt(d1, 0), alAt(d2, 0)) &&
		alEqual(alAt(d1, 1), alAt(d2, 1)) &&
		alEqual(alAt(d1, 2), alAt(d2, 2)) &&
		alEqual(alAt(d1, 3), alAt(d2, 3)) &&
		alEq(alAt(d1, 4), alAt(d2, 4)) &&
		alEqual(alAt(d1, 5), alAt(d2, 5)) &&
		alEqual(alAt(d1, 6), alAt(d2, 6)) &&
		alEqual(alAt(d1, 7), alAt(d2, 7)) &&
		alEqual(alAt(d1, 8), alAt(d2, 8)) &&
		alEqual(alAt(d1, 10), alAt(d2, 10)) &&
		alEqual(alAt(d1, 11), alAt(d2, 11)) &&
		alEq(alAt(d1, 12), alAt(d2, 12)))
}

// Check signature invariance on every defun and prove semantic equivalence for every defun whose body changed.
func xanVerifyOptEquivDefuns(ds1 any, ds2 any, p1 any, p2 any, rwCnt any, vcAcc any, certAcc any) any {
	if (ds1 == nil) {
		return alCons(true, []any{rwCnt, vcAcc, certAcc})
	} else {
		d1 := alHead(ds1)
		d2 := alHead(ds2)
		nm := alAt(d1, 0)
		if (!(alTruthy(xanDefunSigEqualP(d1, d2)))) {
			return xanErrCat("Equivalence failed: signature or contract changed for ", alStr(nm))
		} else if alEqual(alAt(d1, 9), alAt(d2, 9)) {
			return xanVerifyOptEquivDefuns(alTail(ds1), alTail(ds2), p1, p2, rwCnt, vcAcc, certAcc)
		} else {
			tsigs1 := alAt(p1, 6)
			tsigs2 := alAt(p2, 6)
			if alEq(alAt(d1, 4), alSym("effect")) {
				return xanLetOk(
					(eqr(xanVcProvePureEffPolyEquiv(d1, d2, p1, p2)))(),
					xanVerifyOptEquivDefuns(
						alTail(ds1),
						alTail(ds2),
						p1,
						p2,
						alWrap((rwCnt + 1)),
						alWrap((vcAcc + alHead(eqr))),
						alWrap((certAcc + alTail(eqr))),
					),
				)
			} else if (!(alHas(tsigs1, nm) && alHas(tsigs2, nm))) {
				return alCons(nil, alCat("Equivalence failed in ", alStr(nm), ": cannot prove equivalence of modified untyped function"))
			} else {
				return xanLetOk(
					(eqr(
						xanVcProveDefunEquiv(
							d1,
							d2,
							alGet(tsigs1, nm),
							alAt(p1, 0),
							alAt(p1, 1),
							alAt(p1, 2),
							alAt(p1, 4),
							tsigs1,
							alAt(p1, 7),
							alAt(p1, 8),
							alAt(p1, 10),
							alAt(p1, 11),
						),
					))(),
					xanVerifyOptEquivDefuns(
						alTail(ds1),
						alTail(ds2),
						p1,
						p2,
						alWrap((rwCnt + 1)),
						alWrap((vcAcc + alHead(eqr))),
						alWrap((certAcc + alTail(eqr))),
					),
				)
			}
		}
	}
}

// Verify all defuns and laws in a prepared program AST so all callees are proven total and contract-sound.
func xanVerifyPreparedProg(p any) any {
	smap := alAt(p, 0)
	dmap := alAt(p, 1)
	vmap := alAt(p, 2)
	defuns := alAt(p, 3)
	fnmap := alAt(p, 4)
	laws := alAt(p, 5)
	tsigs := alAt(p, 6)
	cg := alAt(p, 7)
	sopmap := alAt(p, 8)
	tmap := alAt(p, 10)
	normAmap := alAt(p, 11)
	return xanLetOk(
		(vdr(
			xanVerifyAllDefuns(
				defuns,
				smap,
				dmap,
				vmap,
				fnmap,
				tsigs,
				cg,
				sopmap,
				alAt(p, 9),
				tmap,
				normAmap,
				0,
				0,
				0,
			),
		))(),
		xanVerifyAllLaws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, 0, 0, 0),
	)
}

// Master --equiv-orig driver: verify both original and optimized programs and certify equivalence of every rewrite.
func xanVerifyOptEquiv(origSrc string, optSrc string) XanResPair {
	return xanLetOk(
		pr1(xanParseLisp(origSrc))(
			pr2(xanParseLisp(optSrc)),
			p1r(xanPrepareForms(pr1)),
			p2r(xanPrepareForms(pr2)),
		),
		func() any {
			p1 := p1r
			p2 := p2r
			ds1 := alAt(p1, 3)
			ds2 := alAt(p2, 3)
			if (!(alEqual(alAt(p1, 0), alAt(p2, 0)))) {
				return alCons(nil, "Equivalence failed: struct definitions differ between original and optimized")
			} else if (!(alEqual(alAt(p1, 1), alAt(p2, 1)))) {
				return alCons(nil, "Equivalence failed: data definitions differ between original and optimized")
			} else if (!(alEqual(alAt(p1, 5), alAt(p2, 5)))) {
				return alCons(nil, "Equivalence failed: law definitions differ between original and optimized")
			} else if (!(alEqual(alAt(p1, 10), alAt(p2, 10)) && alEqual(alAt(p1, 11), alAt(p2, 11)))) {
				return alCons(nil, "Equivalence failed: type alias definitions differ between original and optimized")
			} else if (!(xanProperListLen(ds1) == xanProperListLen(ds2))) {
				return alCons(nil, "Equivalence failed: defun count differs between original and optimized")
			} else {
				return xanLetOk(
					vp1(xanVerifyPreparedProg(p1))(
						vp2(xanVerifyPreparedProg(p2)),
						v(xanVerifyOptEquivDefuns(ds1, ds2, p1, p2, 0, 0, 0)),
					),
					alCons(true, []any{xanProperListLen(ds1), alAt(v, 0), alAt(v, 1), alAt(v, 2)}),
				)
			}
		}(),
	)
}

// Print a [PASS]/[FAIL] self-test result line and return its boolean outcome.
// !caps: !io
func xanStReport(name any, pass any, detail any) any {
	print(alCat(func() any { if alTruthy(pass) { return "[PASS] " }; return "[FAIL] " }(), name, " -- ", detail))
	return pass
}

// Assert that every adversarial source program in a list is rejected by xan-verify-source.
func xanStAllRejected(srcs XanStrList, idx int64) XanResPair {
	if (srcs == nil) {
		return alCons(true, idx)
	} else {
		r := xanVerifySource(alHead(srcs))
		if (alHead(r) == nil) {
			return xanStAllRejected(alTail(srcs), alWrap((idx + 1)))
		} else {
			return alCons(nil, alCat("case #", alStr(idx), " unexpectedly PASSED: ", alHead(srcs)))
		}
	}
}

// Assert that the direct CG candidate shares the kernel's exact arithmetic and indexing.
// local
func xanStDirectCg() bool {
	big := 1152921504606846976
	h1 := alCons(big, []any{alCons(0, 1), alCons(1, -2)})
	h2 := alCons((1 - big), []any{alCons(0, -1), alCons(1, 2)})
	zeroSum := alCons((0 - big), alTail(h2))
	hyps := []any{h1, xanLinConst(0), h2}
	cert := xanSQuickCg(hyps)
	return alAnd(
		(!(cert == nil)),
		func() any {
			return alAnd(
				xanKCheckRefutation(hyps, nil, nil, map[any]any{}, cert, 0),
				func() any {
					return alAnd(
						(xanSQuickCg([]any{h1, zeroSum}) == nil),
						func() any {
							return alAnd(
								(!(alTruthy(xanKCheckRefutation([]any{h1, xanLinConst(0), zeroSum}, nil, nil, map[any]any{}, cert, 0)))),
								func() any {
									return xanKCheckRefutation(
										[]any{xanLinConst(big)},
										nil,
										nil,
										map[any]any{},
										xanSQuickCg([]any{xanLinConst(big)}),
										0,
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

// Exercise the solver's compact keys, exact fallback, and first-contradiction bank indexing.
// local
func xanStSolverKeys() bool {
	vmax := xanFxMax()
	unit := alTail(xanLinVar(vmax))
	nonunit := []any{alCons(0, 1152921504606846976)}
	mixed := []any{alCons(0, -1), alCons(1, 1)}
	same := []any{alCons(0, -1), alCons(1, -1)}
	edge := []any{alCons(134217726, 1), alCons(134217727, -1)}
	wide := []any{alCons(134217727, 1), alCons(134217728, -1)}
	hyps := []any{xanLinVar(0), xanLinConst(7), xanLinConst(8)}
	first := xanSLoadHyps(hyps, 0, map[any]any{}, nil)
	return alAnd(
		alEqual(xanSCsKey(unit), unit),
		func() any {
			return alAnd(
				alEqual(xanSCsOppositeKey(xanSCsKey(unit)), []any{alCons(vmax, -1)}),
				func() any {
					return alAnd(
						alEq(xanSCsKey(alTail(xanLinVar(0))), 0),
						func() any {
							return alAnd(
								alEq(xanSCsKey(alTail(xanLinVarC(0, -1))), -1),
								func() any {
									return alAnd(
										alEqual(xanSCsOppositeKey(xanSCsKey(nonunit)), []any{alCons(0, -1152921504606846976)}),
										func() any {
											return alAnd(
												alEq(xanSCsOppositeKey(xanSCsKey(mixed)), xanSCsKey([]any{alCons(0, 1), alCons(1, -1)})),
												func() any {
													return alAnd(
														alEq(xanSCsOppositeKey(xanSCsKey(same)), xanSCsKey([]any{alCons(0, 1), alCons(1, 1)})),
														func() any {
															return alAnd(
																(!(alEq(xanSCsKey(same), xanSCsKey(mixed)))),
																func() any {
																	return alAnd(
																		numberp(xanSCsKey(edge)),
																		func() any {
																			return alAnd(
																				alEqual(xanSCsKey(wide), wide),
																				func() any {
																					return alAnd(
																						alEqual(xanSCsKey([]any{alCons(36028797018963968, 1)}), []any{alCons(36028797018963968, 1)}),
																						func() any {
																							return alAnd(
																								alEq(alHead(first), 1),
																								func() any {
																									return alAnd(
																										xanKCheckRefutation(hyps, nil, nil, map[any]any{}, []any{alSym("cg"), nil, alHead(first)}, 0),
																										func() any {
																											return xanStDirectCg()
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

// Test 1: Independent Kernel Forgery Rejection (direct attacks on xan-k-check-*)
// !caps: !io
func xanStKernelForgeries() any {
	terms0 := alPut(alPut(alPut(map[any]any{}, 0, []any{alSym("var"), "x", alSym("int")}), 1, []any{alSym("var"), "y", alSym("int")}), 2, []any{alSym("mul"), 0, 1})
	terms1 := alPut(alPut(alPut(alPut(terms0, 3, []any{alSym("var"), "v", alSym("i64vec")}), 4, []any{alSym("app"), alSym("vlen"), []any{3}, alSym("int")}), 5, []any{alSym("app"), alCons(alSym("vset"), alSym("i64vec")), []any{3, 0, 1}, alSym("i64vec")}), 6, []any{alSym("app"), alCons(alSym("vref"), alSym("i64vec")), []any{5, 0}, alSym("int")})
	h0 := xanLinVarC(0, -1)
	h1 := xanLinVarC(1, -1)
	h2 := xanLinAdd(xanLinVar(0), xanLinConst(-10))
	hyps := []any{h0, h1, h2}
	a1 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("comb"), []any{alCons(0, -1), alCons(2, -1)}}}, 3},
		0,
	)
	a2 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("comb"), []any{alCons(0, 0)}}}, 3},
		0,
	)
	a3 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("comb"), []any{alCons(99, 1)}}}, 3},
		0,
	)
	a4 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("div"), 0, 2}}, 3},
		0,
	)
	a5 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("div"), 0, 0}}, 3},
		0,
	)
	a6 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("div"), 0, -1}}, 3},
		0,
	)
	a7 := xanKCheckRefutation(hyps, nil, nil, terms1, []any{alSym("cg"), nil, 0}, 0)
	a8 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("mccormick"), 0, 0, 1}}, 3},
		0,
	)
	a9 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), []any{[]any{alSym("mul-sq"), 2}}, 3},
		0,
	)
	a10 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("split"), xanLinVar(3), 0, []any{alSym("cg"), nil, 0}, []any{alSym("cg"), nil, 0}},
		0,
	)
	a11 := xanKCheckRefutation(
		hyps,
		[]any{alCons(0, 1)},
		nil,
		terms1,
		[]any{alSym("teq-contra"), 0, 1, []any{alSym("hyp")}},
		0,
	)
	a12 := xanKCheckTeq(
		hyps,
		nil,
		terms1,
		[]any{
			alSym("vec-ref-set-same"),
			[]any{alSym("refl"), 0},
			4,
			[]any{alSym("cg"), nil, 0},
			[]any{alSym("cg"), nil, 0},
		},
		6,
		1,
		0,
	)
	a13 := xanKCheckPolyLaw(
		[]any{alSym("x"), alSym("y")},
		[]any{alSym("+"), []any{alSym("*"), alSym("x"), alSym("y")}, 1},
		[]any{alSym("+"), []any{alSym("*"), alSym("x"), alSym("y")}, 2},
	)
	a14 := xanKCheckPolyLaw([]any{true}, true, true)
	a15 := xanKCheckPolyLaw([]any{alSym("x"), alSym("x")}, alSym("x"), alSym("x"))
	a16 := xanKCheckPolyLaw(
		[]any{alSym("x")},
		[]any{alSym("let"), []any{[]any{alSym("+"), 99}}, []any{alSym("+"), 1, 2}},
		3,
	)
	a17 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), nil, alBigInt("100000000000000000000")},
		0,
	)
	a18 := xanKCheckRefutation(
		hyps,
		nil,
		nil,
		terms1,
		[]any{alSym("cg"), alCons([]any{alSym("div"), 0, 2}, 99), 0},
		0,
	)
	terms2 := alPut(alPut(alPut(alPut(terms1, 7, []any{alSym("var"), "f", alSym("float")}), 8, []any{alSym("var"), "fv", alSym("f32vec")}), 9, []any{alSym("app"), alCons(alSym("vset"), alSym("f32vec")), []any{8, 0, 7}, alSym("f32vec")}), 10, []any{alSym("app"), alCons(alSym("vref"), alSym("f32vec")), []any{9, 0}, alSym("float")})
	a19 := xanKCheckTeq(
		hyps,
		nil,
		terms2,
		[]any{alSym("eq-from-lin"), []any{alSym("cg"), nil, 0}, []any{alSym("cg"), nil, 0}},
		0,
		7,
		0,
	)
	a20 := xanKCheckTeq(
		hyps,
		nil,
		terms2,
		[]any{
			alSym("vec-ref-set-same"),
			[]any{alSym("refl"), 0},
			4,
			[]any{alSym("cg"), []any{[]any{alSym("comb"), []any{alCons(0, 1)}}}, 3},
			[]any{alSym("cg"), []any{[]any{alSym("comb"), []any{alCons(0, 1)}}}, 3},
		},
		10,
		7,
		0,
	)
	a21 := xanKCheckRefutation(
		nil,
		nil,
		[]any{alCons(0, 1)},
		terms1,
		[]any{alSym("teq-contra"), alBigInt("100000000000000000000"), 1, []any{alSym("refl"), 1}},
		0,
	)
	a22 := (!(xanLinCoeff([]any{alCons(0, 1)}, alBigInt("100000000000000000000")) == 0))
	a23 := (xanLinMergeCoeffs([]any{alCons(0, 1)}, []any{alCons(alBigInt("100000000000000000000"), 1)}, nil) == nil)
	hOdd1 := xanLinAdd(xanLinVarC(0, 2), xanLinConst(-1))
	hOdd2 := xanLinAdd(xanLinVarC(0, -2), xanLinConst(1))
	validCg := xanKCheckRefutation(
		[]any{hOdd1, hOdd2},
		nil,
		nil,
		terms1,
		[]any{
			alSym("cg"),
			[]any{
				[]any{alSym("div"), 0, 2},
				[]any{alSym("div"), 1, 2},
				[]any{alSym("comb"), []any{alCons(2, 1), alCons(3, 1)}},
			},
			4,
		},
		0,
	)
	validD3 := xanKCheckPolyLaw(
		[]any{alSym("x"), alSym("y")},
		[]any{
			alSym("*"),
			alSym("y"),
			[]any{alSym("+"), alSym("x"), []any{alSym("*"), alSym("x"), alSym("x")}},
		},
		[]any{
			alSym("*"),
			[]any{alSym("+"), alSym("x"), []any{alSym("*"), alSym("x"), alSym("x")}},
			alSym("y"),
		},
	)
	allRej := alAnd(
		(a1 == nil),
		func() any {
			return alAnd(
				(a2 == nil),
				func() any {
					return alAnd(
						(a3 == nil),
						func() any {
							return alAnd(
								(a4 == nil),
								func() any {
									return alAnd(
										(a5 == nil),
										func() any {
											return alAnd(
												(a6 == nil),
												func() any {
													return alAnd(
														(a7 == nil),
														func() any {
															return alAnd(
																(a8 == nil),
																func() any {
																	return alAnd(
																		(a9 == nil),
																		func() any {
																			return alAnd(
																				(a10 == nil),
																				func() any {
																					return alAnd(
																						(a11 == nil),
																						func() any {
																							return alAnd(
																								(a12 == nil),
																								func() any {
																									return alAnd(
																										(a13 == nil),
																										func() any {
																											return alAnd(
																												(a14 == nil),
																												func() any {
																													return alAnd(
																														(a15 == nil),
																														func() any {
																															return alAnd(
																																(a16 == nil),
																																func() any {
																																	return alAnd(
																																		(a17 == nil),
																																		func() any {
																																			return alAnd(
																																				(a18 == nil),
																																				func() any {
																																					return alAnd(
																																						(a19 == nil),
																																						func() any {
																																							return alAnd(
																																								(a20 == nil),
																																								func() any {
																																									return alAnd(
																																										(a21 == nil),
																																										func() any {
																																											return alAnd(
																																												(a22 == nil),
																																												func() any {
																																													return alAnd(
																																														(a23 == nil),
																																														func() any {
																																															return alAnd(validCg, func() any { return alAnd(validD3, func() any { return xanStSolverKeys() }) })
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
	return xanStReport(
		"kernel-forgeries-rejected",
		allRej,
		func() any { if alTruthy(allRej) { return "rejected=23/23 valid_cg=t valid_deg3=t" }; return "a forged certificate was accepted or valid proof failed" }(),
	)
}

// Test 2: Contracts (clamp, abs, max2, half-nonneg, plet, vectors, lists, fdiv-neg, fxshl)
// !caps: !io
func xanStContracts() any {
	src := alCat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def abs-val ((x i64)) -> i64\n", "  (requires (> x -1152921504606846976))\n", "  (ensures (>= result 0))\n", "  (if (< x 0) (- 0 x) x))\n", "(def max2 ((a i64) (b i64)) -> i64\n", "  (ensures (and (>= result a) (>= result b)))\n", "  (if (>= a b) a b))\n", "(def half-nonneg ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 0))\n", "  (/ n 2))\n", "(def div-neg-const () -> i64\n", "  (ensures (and (= result -4) (= (mod 7 -2) -1)))\n", "  (/ 7 -2))\n", "(def plet-contract ((x i64)) -> i64\n", "  (requires (< x 1152921504606846975))\n", "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n", "  (let ((x 1) (y x)) (+ x y)))\n", "(def sum-empty ((v i64-vec)) -> i64\n", "  (requires (= (i64-vec-len v) 0))\n", "  (ensures (= result 0))\n", "  (i64-vec-sum v))\n", "(def u8-sum-ok ((v u8-vec)) -> i64\n", "  (ensures (>= result 0))\n", "  (u8-vec-sum v))\n", "(def fxshl-ok ((x i64)) -> i64\n", "  (requires (and (>= x -1000) (<= x 1000)))\n", "  (ensures (= result (* x 4)))\n", "  (fxshl x 2))\n", "(def make-len ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 33554432)))\n", "  (ensures (= result n))\n", "  (i64-vec-len (i64-vec-make n 7)))\n", "(def wide-vec-len () -> i64\n", "  (ensures (= result 1))\n", "  (i64-vec-len (i64-vec-set (i64-vec-make 1 9223372036854775807) 0 -9223372036854775808)))\n", "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n", "  (requires (and (>= i 0) (< i (i64-vec-len v)) (>= x -1000) (<= x 1000)))\n", "  (ensures (= result (i64-vec-len v)))\n", "  (i64-vec-len (i64-vec-set v i x)))\n", "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n", "  (requires (and (> (i64-vec-len v) 0) (>= x -1000) (<= x 1000)))\n", "  (ensures (= result x))\n", "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n", "(def list-nonneg ((xs (list i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (length xs))\n", "(def list-empty-len ((xs (list i64))) -> i64\n", "  (requires (null xs))\n", "  (ensures (= result 0))\n", "  (len xs))\n", "(def safe-div-mod ((a i64) (d i64)) -> i64\n", "  (requires (> d 0))\n", "  (ensures (and (>= result 0) (< result d)))\n", "  (mod a d))\n", "(def thread-arith ((x i64)) -> i64\n", "  (requires (and (>= x 0) (<= x 1000)))\n", "  (ensures (= result (+ (* x 2) 2)))\n", "  (->> x (+ 1) (* 2)))\n", "(def thread-hygiene ((__th_1 i64)) -> i64\n", "  (requires (and (>= __th_1 0) (<= __th_1 1000)))\n", "  (ensures (= result (+ __th_1 3)))\n", "  (->> __th_1 (+ 1) (+ 2)))\n", "(def thread-inline-ref ((x i64 (and (->> x (<= 0)) (<= x 1000)))) -> (i64 (->> result (<= 2)))\n", "  (->> x (+ 2)))\n", "(def vec-lit-let () -> i64 (ensures (= result 1)) (let ((v #(1 2))) 1))\n", "(def vec-lit-len () -> i64 (ensures (= result 2)) (len #(1 2)))\n", "(def vec-lit-form-len () -> i64 (ensures (= result 2)) (len (__xa_vec_lit 1 \"a\")))\n", "(def vec-lit-empty-len () -> i64 (ensures (= result 0)) (length #()))\n")
	r := xanVerifySource(src)
	return xanStReport(
		"contracts-lia-vec-div",
		alHead(r),
		func() any {
			if alTruthy(alHead(r)) {
				v := alTail(r)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " vcs=", alStr(alAt(v, 3)), " kernel_certs=", alStr(alAt(v, 4)))
			} else {
				return alTail(r)
			}
		}(),
	)
}

// Test 3: ADTs, Structural Induction, Recursive Decreases, Non-Linear McCormick & Lex Decreases
// !caps: !io
func xanStRecAdt() any {
	src := alCat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (ensures (and (>= result -1000000) (<= result 1000000)))\n", "  (match e\n", "    ((Lit n) (if (< n -1000000) -1000000 (if (> n 1000000) 1000000 n)))\n", "    ((Add a b) (let ((s (+ (eval-expr a) (eval-expr b))))\n", "                 (if (< s -1000000) -1000000 (if (> s 1000000) 1000000 s))))))\n", "(def size-expr ((e Expr)) -> i64\n", "  (ensures (and (>= result 1) (<= result 1000000)))\n", "  (match e\n", "    ((Lit _) 1)\n", "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b)))))\n", "                 (if (> s 1000000) 1000000 s)))))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e ((Lit _) 1) (t 0)))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e ((Add _ _) 1) (else 0)))\n", "(def sum-to ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 1000000)))\n", "  (decreases n)\n", "  (ensures (and (>= result 0) (<= result (* n 1000000))))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def double-down ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 1000000000)))\n", "  (decreases n)\n", "  (ensures (= result (* 2 n)))\n", "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n", "(def fact ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 20)))\n", "  (decreases n)\n", "  (ensures (and (>= result 1) (<= result 1000000000)))\n", "  (if (<= n 0) 1 (let ((p (* n (fact (- n 1))))) (if (> p 1000000000) 1000000000 p))))\n", "(def lex-down ((m i64) (n i64)) -> i64\n", "  (requires (and (>= m 0) (>= n 0)))\n", "  (decreases m n)\n", "  (ensures (>= result 0))\n", "  (if (= m 0)\n", "    (if (= n 0) 0 (lex-down 0 (- n 1)))\n", "    (if (= n 0) (lex-down (- m 1) 5) (lex-down m (- n 1)))))\n", "(def sq-nonneg ((x i64)) -> i64\n", "  (requires (and (>= x -100000000) (<= x 100000000)))\n", "  (ensures (>= result 0))\n", "  (* x x))\n", "(data Nat (Z) (S (n Nat)))\n", "(def nat-lex ((a Nat) (b Nat)) -> i64\n", "  (ensures (and (>= result 0) (<= result 1000000)))\n", "  (match a\n", "    (Z (match b (Z 0) ((S b1) (let ((r (+ 1 (nat-lex (Z) b1)))) (if (> r 1000000) 1000000 r)))))\n", "    ((S a1) (let ((r (+ 1 (nat-lex a1 (S b))))) (if (> r 1000000) 1000000 r)))))\n", "(def nl-rsum14 ((v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64)\n", "                (v8 i64) (v9 i64) (v10 i64) (v11 i64) (v12 i64) (v13 i64) (v14 i64)) -> i64\n", "  (requires (and (>= v1 0) (>= v2 0) (>= v3 0) (>= v4 0) (>= v5 0) (>= v6 0) (>= v7 0)\n", "                 (>= v8 0) (>= v9 0) (>= v10 0) (>= v11 0) (>= v12 0) (>= v13 0) (>= v14 0)\n", "                 (<= (+ v1 (+ v2 (+ v3 (+ v4 (+ v5 (+ v6 (+ v7 (+ v8 (+ v9 (+ v10 (+ v11 (+ v12 (+ v13 v14))))))))))))) 5)))\n", "  (ensures (<= (* v1 v2) 25))\n", "  (* v1 v2))\n")
	r := xanVerifySource(src)
	badRecs := []any{
		"(def buggy-rec ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))",
		"(def no-dec ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (no-dec (- n 1))))",
		"(def bad-lex ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (>= result 0)) (if (= m 0) 0 (bad-lex m (+ n 1))))",
		"(def mut-a ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-b (- n 1)))) (def mut-b ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-a (- n 1))))",
		"(def mut-nc-a ((n i64)) -> i64 (mut-nc-b n)) (def mut-nc-b ((n i64)) -> i64 (mut-nc-a n))",
		"(data PN (PZ) (PS (n PN))) (def ping-pong ((a PN) (b PN)) -> i64 (ensures (= result 0)) (match a ((PS a1) (ping-pong a1 (PS b))) (PZ (match b ((PS b1) (ping-pong (PS a) b1)) (PZ 0)))))",
		"(def lex-leak ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (= result 999)) (if (= m 0) 999 (progn (lex-leak (- m 1) 5) 0)))",
		"(def self-req ((n i64)) -> i64 (requires (= (self-req n) 999)) (decreases n) (ensures (= result 999)) (if (= n 0) 0 (self-req (- n 1))))",
		"(def self-ens ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (and (>= result 0) (= (self-ens n) result))) (if (= n 0) 0 (self-ens (- n 1))))",
		"(def recf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (recf (- n 1)))) (law recf (n) (recf n) 0)",
	}
	br := xanStAllRejected(badRecs, 0)
	ok := alAnd(alHead(r), func() any { return alHead(br) })
	return xanStReport(
		"adt-rec-decreases-nonlinear",
		ok,
		func() any {
			if alTruthy(ok) {
				v := alTail(r)
				return alCat("specs=", alStr(alAt(v, 1)), " vcs=", alStr(alAt(v, 3)), " kernel_certs=", alStr(alAt(v, 4)), " bad_rec_rejected=", alStr(alTail(br)))
			} else if (alHead(r) == nil) {
				return alTail(r)
			} else {
				return alTail(br)
			}
		}(),
	)
}

// A diamond into a singleton recursive component must keep its callers
// acyclic. A cycle closed through a contract must still be rejected.
// !caps: !io
func xanStCallGraph() any {
	diamond := xanVerifySource(alCat("(def entry ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (if (= n 0) (left n) (right n)))\n", "(def right ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n", "(def left ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n", "(def leaf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (= result 0)) (if (= n 0) 0 (leaf (- n 1))))"))
	mutual := xanVerifySource(alCat("(def entry ((n i64)) -> i64 (requires (= (middle n) n)) n)\n", "(def leaf ((n i64)) -> i64 (entry n))\n", "(def middle ((n i64)) -> i64 (leaf n))"))
	self := xanVerifySource("(def entry ((n i64)) -> i64 (decreases n) (ensures (= (entry n) result)) n)")
	untyped := xanVerifySource("(def first (n) (second n)) (def second (n) (first n))")
	direct := xanVerifySource("(def direct (n) (progn (next n) (direct n))) (def next (n) (leaf n)) (def leaf (n) n)")
	ok := alAnd(
		alHead(diamond),
		func() any {
			return alAnd(
				alEqual(alTail(diamond), []any{4, 4, 0, 45, 32}),
				func() any {
					return alAnd(
						(!alTruthy(alHead(mutual))),
						func() any {
							return alAnd(
								xanStrContainsP(alTail(mutual), "in entry: mutually recursive typed function"),
								func() any {
									return alAnd(
										(!alTruthy(alHead(self))),
										func() any {
											return alAnd(
												xanStrContainsP(alTail(self), "inside requires/ensures/decreases"),
												func() any {
													return alAnd(
														(!alTruthy(alHead(untyped))),
														func() any {
															return alAnd(
																xanStrContainsP(alTail(untyped), "in first: recursive untyped pure function"),
																func() any {
																	return alAnd(
																		(!alTruthy(alHead(direct))),
																		func() any {
																			return xanStrContainsP(alTail(direct), "in direct: recursive untyped pure function")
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
	return xanStReport(
		"call-graph-recursion",
		ok,
		func() any { if alTruthy(ok) { return "diamond certified and typed contract cycles and untyped cycles rejected" }; return alCat("diamond=", alStr(diamond), " mutual=", alStr(mutual), " self=", alStr(self), " untyped=", alStr(untyped), " direct=", alStr(direct)) }(),
	)
}

// Test 4: Modules, Generics, Inline Refinements, Laws, Guards, Or-Pats, Hygiene
// !caps: !io
func xanStModulesLawsParity() any {
	src := alCat("(module math\n", "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n", "  (struct (Box a) (val a))\n", "  (def add-pos ((a i64 (and (> a 0) (< a 1000000000))) (b i64 (and (> b 0) (< b 1000000000)))) -> (i64 (> result 0))\n", "    (+ a b))\n", "  (def box-id ((b (Box i64))) -> (Box i64)\n", "    (make-Box (Box-val b)))\n", "  (law add-zero (x) (+ x 0) x)\n", "  (law factor-dist (a b c) (+ (* a b) (* a c)) (* a (+ b c)))\n", "  (law sq-expand (x) (* (+ x 1) (+ x 1)) (+ (* x x) (+ (* 2 x) 1)))\n", "  (law deg3-comm (x y) (* y (+ x (* x x))) (* (+ x (* x x)) y))\n", "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n", "(module other (verify-theorem add-zero (x) (+ x 0) x))\n", "(module a__b\n", "  (export SBox make-SBox SBox-x mk-sbox OptD NoneD SomeD optd-or Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v)\n", "  (struct SBox (x i64))\n", "  (struct Sdu__t (v i64))\n", "  (data OptD (NoneD) (SomeD (v i64)))\n", "  (data Ddu (x__y (v i64)) (zdu))\n", "  (def mk-sbox ((v i64 (> v 0))) -> (SBox (> (SBox-x result) 0)) (make-SBox v))\n", "  (def optd-or ((o OptD) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "    (match o (NoneD d) ((SomeD n) (if (> n 0) n 0)))))\n", "(import a__b :only (OptD NoneD SomeD Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v))\n", "(def use-optd ((o OptD)) -> (i64 (>= result 0))\n", "  (match o (NoneD 0) ((SomeD n) (if (> n -1152921504606846976) (if (>= n 0) n (- 0 n)) 0))))\n", "(def use-dunder-var ((d Ddu)) -> i64\n", "  (ensures (>= result 0))\n", "  (match d ((x__y v) (if (>= v 0) v 0)) (zdu 0)))\n", "(def use-dunder-st ((v i64 (> v 0))) -> (Sdu__t (> (Sdu__t-v result) 0)) (make-Sdu__t v))\n", "(module m_\n", "  (export Ts make-Ts Ts-x)\n", "  (struct Ts (x i64)))\n", "(import m_ :only (Ts make-Ts Ts-x))\n", "(def use-m-us ((v i64 (> v 0))) -> (Ts (> (Ts-x result) 0)) (make-Ts v))\n", "(def list-cons-ok () -> (list i64)\n", "  (ensures (= (len result) 2))\n", "  (cons 1 (cons 2 nil)))\n", "(module app\n", "  (import math :as m :only (add-pos))\n", "  (export bumped bumped-th)\n", "  (def inc1 ((x i64 (and (>= x 0) (< x 999999999)))) -> (i64 (>= result 1)) (+ x 1))\n", "  (def bumped ((x i64 (and (> x 0) (< x 999999999)))) -> (i64 (>= result 2))\n", "    (m/add-pos x 1))\n", "  (def bumped-th ((x i64 (and (> x 0) (< x 999999998)))) -> (i64 (>= result 3))\n", "    (->> x inc1 (m/add-pos 1))))\n", "(law thread-law (x) (->> x (+ 1) (* 2)) (+ (* 2 x) 2))\n", "(import math)\n", "(import app :only (bumped))\n", "(def io-logger ((msg str)) -> i64 (!io !fs-ro) (print msg) 0)\n", "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "  (match o (None d) ((Some n) :when (> n 0) n) ((Some _) 0)))\n", "(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))\n", "  (match opt\n", "    (None 0)\n", "    ((Some (Ok n)) :when (and (> n 10) (< n 1000000)) (* n 2))\n", "    ((Some (Ok n)) :when (> n 0) n)\n", "    ((Some (Ok _)) 0)\n", "    ((Some (Err _msg)) 0)))\n", "(def nested-res ((flag bool) (x i64)) -> (Option (Result i64 str))\n", "  (if flag (Some (Ok x)) (None)))\n", "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n", "  (match x (v :when (and (> v 10) (< v 1000000)) (* v 2)) (v :when (> v 0) v) (_ 0)))\n", "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n", "  (match x ((or 1 2) :when (> x 0) (+ x 10)) (_ 1)))\n", "(def caller-bumped ((n i64 (and (> n 0) (< n 999999999)))) -> (i64 (>= result 2)) (bumped n))\n", "(struct Point (x i64) (y i64))\n", "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0)) (make-Point x 0))\n", "(def raw-i64-ok () -> Point (make-Point (+ 1152921504606846975 10) 0))\n", "(def req-only ((x i64 (> x 0))) -> i64 x)\n", "(def list-ne ((xs list)) -> (list (not (null result))) (requires (not (null xs))) xs)\n", "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n", "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n", "  (ensures (= result (i32-vec-len a)))\n", "  (i32-vec-len (i32-vec-add a b)))\n", "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n", "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n", "  (ensures (and (>= result -1) (< result (u8-vec-len v))))\n", "  (u8-vec-find v 65 s))\n", "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n", "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n", "  (ensures (= result (f32-vec-len a)))\n", "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n", "(def req-pos ((x i64)) -> i64 (requires (and (> x 0) (< x 1000000000))) (ensures (>= result 2)) (+ x 1))\n", "(def use-req-let ((a i64) (b i64)) -> i64\n", "  (requires (and (> a 0) (< a 1000000000) (> b 0) (< b 1000000000))) (ensures (>= result 4))\n", "  (let ((p (req-pos a)) (q (req-pos b))) (+ p q)))\n", "(def use-req-contract ((a i64)) -> i64\n", "  (ensures (= result (if (and (> a 0) (< a 1000000000)) (req-pos a) 1)))\n", "  (if (and (> a 0) (< a 1000000000)) (req-pos a) 1))\n", "(def res-inc ((result i64)) -> i64 (requires (and (>= result 0) (< result 1000000000))) (ensures (>= result 1)) (+ result 1))\n", "(def cond-else ((else bool)) -> i64 (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n", "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n", "(def hy-local ((x-y i64)) -> i64 (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n", "(def hy-contract ((a-b i64)) -> i64 (ensures (let ((a_b 16)) (= result a-b))) a-b)\n", "(def match-or ((x i64)) -> i64 (ensures (or (= result 10) (= result 0))) (match x ((or 1 2) 10) (_ 0)))\n", "(def mb ((x i64)) -> i64 (ensures (>= result 0)) (match (< x 1) (nil 0) (t 1)))\n", "(def bool-truthy-ok ((b bool)) -> i64 (ensures (or (= result 0) (= result 1))) (if b 1 0))\n", "(def bool-ret-ok ((x i64)) -> bool (ensures (or (eq result t) (eq result nil))) (< x 1))\n")
	r := xanVerifySource(src)
	return xanStReport(
		"modules-generics-laws-parity",
		alHead(r),
		func() any {
			if alTruthy(alHead(r)) {
				v := alTail(r)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " laws=", alStr(alAt(v, 2)), " vcs=", alStr(alAt(v, 3)), " kernel_certs=", alStr(alAt(v, 4)))
			} else {
				return alTail(r)
			}
		}(),
	)
}

// Test 5: Pure Integer Gaps (CG cuts + Branch-and-Bound) & SAT Non-False-Pass
// !caps: !io
func xanStIntGaps() any {
	okSrc := alCat("(def odd-eq-even ((x i64)) -> i64\n", "  (ensures (= result 0))\n", "  (if (= (* 2 x) 1) (/ 1 0) 0))\n", "(def diamond-gap ((x i64) (y i64)) -> i64\n", "  (ensures (= result 0))\n", "  (if (and (= (+ x y) 1) (= (- x y) 0)) 999 0))\n", "(def squeeze-int ((x i64)) -> i64\n", "  (requires (and (>= (* 2 x) 3) (<= (* 2 x) 4)))\n", "  (ensures (= result 2))\n", "  x)\n")
	badSat := []any{
		"(def sat-bad ((x i64) (y i64)) -> i64 (requires (and (= (+ (* 2 x) (* 3 y)) 5) (>= x 1) (>= y 1))) (ensures (= result 999)) 0)",
		"(def false-clamp ((x i64) (lo i64) (hi i64)) -> i64 (ensures (and (>= result lo) (<= result hi))) (if (< x lo) lo (if (> x hi) hi x)))",
		"(def false-law-test ((x i64)) -> i64 x) (law bad-add (x) (+ x 1) (+ x 2))",
		"(law bad-dist (a b c) (* a (+ b c)) (+ (* a b) c))",
		"(def vacuous-req ((x i64)) -> i64 (requires (and (> x 0) (< x 0))) (ensures (= result 999)) (/ 1 0))",
		"(def vacuous-gap ((x i64)) -> i64 (requires (= (* 2 x) 1)) (ensures (= result 999)) 0)",
	}
	r1 := xanVerifySource(okSrc)
	r2 := xanStAllRejected(badSat, 0)
	pass := alAnd(alHead(r1), func() any { return alHead(r2) })
	return xanStReport(
		"integer-cg-bnb-and-sat",
		pass,
		func() any {
			if alTruthy(pass) {
				return alCat("int_gap_specs=", alStr(alAt(alTail(r1), 1)), " sat_rejected=", alStr(alTail(r2)))
			} else if (alHead(r1) == nil) {
				return alTail(r1)
			} else {
				return alTail(r2)
			}
		}(),
	)
}

// Test 6: Hardening Fail-Closed Suite (60+ adversarial rejection cases matching xa_lean)
// !caps: !io
func xanStHardening() any {
	rejectSrcs := []any{
		"(defun bad-ens (x) (ensures (= result x)) x)",
		"(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
		"(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
		"(def bad-req-untyped (x) (requires (> x 0)) x)",
		"(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
		"(def mod0 ((x i64)) -> i64 (mod x 0))",
		"(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
		"(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
		"(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
		"(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
		"(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
		"(def bad-order ((s str)) -> str (requires (<= s s)) s)",
		"(def bad-measure ((s str)) -> str (decreases s) s)",
		"(data bad-data (cons (a i64) (b i64)))",
		"(def bad-truth (t) t)",
		"(def bad-default () (cond (else 0)))",
		"(def + ((x i64) (y i64)) -> i64 x)",
		"(def local-call (+ x) (+ x 1))",
		"(def local-let (x) (let ((+ x)) (+ x 1)))",
		"(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
		"(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
		"(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
		"(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
		"(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
		"(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
		"(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
		"(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
		"(def fx-overflow ((x i64)) -> i64 (requires (= x 1152921504606846975)) (ensures (> result 0)) (fx+ x 1))",
		"(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
		"(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
		"(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
		"(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
		"(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
		"(def bad-iv-ret ((v i64-vec)) -> i64 (requires (> (i64-vec-len v) 0)) (i64-vec-ref v 0))",
		"(def bad-iv-sum ((v i64-vec)) -> i64 (requires (= (i64-vec-len v) 1)) (i64-vec-sum v))",
		"(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
		"(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
		"(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
		"(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
		"(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
		"(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
		"(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
		"(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
		"(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
		"(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
		"(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
		"(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
		"(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
		"(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
		"(def bad-bool-eq-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
		"(def bad-bool-eq-t ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
		"(def bad-bool-eq-t2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-eq-g ((x bool)) -> i64 (bad-bool-eq-t2 x))",
		"(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
		"(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
		"(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
		"(def bad-bool-and-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
		"(def bad-bool-or-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
		"(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
		"(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
		"(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
		"(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
		"(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
		"(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
		"(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
		"(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
		"(data Opt4 (None4) (Some4 (v i64))) (def bad-or-else ((x Opt4)) -> i64 (match x ((or None4 else) 1)))",
		"(data (NOpt a) (NNone) (NSome (v a))) (data (NRes o e) (NOk (v o)) (NErr (m e))) (def bad-nested-adt ((x (NOpt (NRes i64 str)))) -> i64 (match x (NNone 0) ((NSome (NOk n)) n)))",
		"(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
		"(def bad-io-ens ((x i64)) -> i64 !io (ensures (> result 0)) 1)",
		"(def bad-pure ((x i64)) -> i64 !pure x)",
		"(def bad-cap ((x i64)) -> i64 !bogus x)",
		"(def bad-bang-ty ((x !i64)) -> i64 x)",
		"(def bad-unknown-ty ((x BogusTy)) -> i64 0)",
		"(def bad-dup-let ((x i64)) -> i64 (let ((a 1) (a 2)) a))",
		"(def bad-dup-parlet ((x i64)) -> i64 (par-let ((a 1) (a 2)) a))",
		"(def bad-bare-special () if)",
		"(def eff (x) !io (print x)) (def leak-fn () eff)",
		"(def leak-bi () sys-exec)",
		"(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
		"(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
		"(struct CycA (b CycB)) (struct CycB (a CycA))",
		"(module ../evil (defun f (x) x))",
		"(module a (export ghost) (defun x () 1))",
		"(module a (import a) (defun x () 1))",
		"(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
		"(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
		"(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
		"(module a (export f) (defun f () 1)) (def g () (a/f))",
		"(def flt-eq ((x f64)) -> bool (ensures result) (equal x x))",
		"(def flt-disj () -> i64 (ensures (= result 0)) (if (equal 1.0 1.00) 999 0))",
		"(def flt-neg0 () -> i64 (ensures (= result 0)) (if (equal -0.0 0.0) 999 0))",
		"(struct FBox (x f64)) (def fbox-eq ((b FBox)) -> bool (ensures result) (equal b b))",
		"(def f32-round () -> i64 (ensures (= result 0)) (if (equal (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777216) 0) (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777217) 0)) 0 1))",
		"(def f32-bridge ((x i64)) -> i64 (requires (= x 16777217)) (ensures (= result 0)) (let ((v (f32-vec-set (f32-vec-make 1 0.0) 0 x))) (if (equal (f32-vec-ref v 0) 16777217.0) 0 1)))",
		"(def helper ((x i64)) -> i64 (ensures (= result 42)) 42) (def evil ((helper i64)) -> i64 (ensures (= result 42)) (helper 0))",
		"(def helper ((x i64)) -> i64 (+ x 1)) (law bad-shadow (helper) (helper 0) 1)",
		"(def sdiv ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (/ x y)) (def evil-div () (sdiv 10 0))",
		"(def need-b ((b bool)) -> i64 (ensures (or (= result 1) (= result 2))) (match b (nil 1) (t 2))) (def evil-b () (need-b 42))",
		"(data NatT (ZT) (ST (n NatT))) (def bad-nt ((x NatT)) -> i64 (match x ((ST t) 1) (ZT 0)))",
		"(def need-il ((xs (list i64))) -> i64 (len xs)) (def pass-raw ((xs list)) -> i64 (need-il xs))",
		"(def trick-shadow (x) (let ((v (i64-vec-make 5 0))) (match x (v (i64-vec-ref v 0)))))",
		"(def trick-kind () (let ((v (u8-vec-make 5 0))) (i64-vec-ref v 0)))",
		"(def trick-fx (x) (fx* x x))",
		"(def trick-f64v () (f64-vec-axpy nil nil nil))",
		"(def trick-bind (x) (let ((v (i64-vec-make 5 0))) (bind (v) (values x) (i64-vec-ref v 0))))",
		"(def bad-vlen-arity ((v i64-vec)) -> i64 (i64-vec-len v 1))",
		"(def evil-nan ((fv f32-vec) (xs (list i64))) -> i64 (requires (> (len fv) 0)) (ensures (= result 0)) (let ((l1 (cons (f32-vec-ref fv 0) xs)) (l2 (cons (f32-vec-ref fv 0) xs))) (if (equal l1 l2) 0 1)))",
		"(def pass-raw-cons ((xs list)) -> (list i64) (cons 1 xs))",
		"(def evil-length ((v i64-vec)) -> i64 (requires (= (len v) 5)) (ensures (= result 5)) (length v))",
		"(def evil-len-oob ((v i64-vec)) -> i64 (requires (= (len v) 5)) (i64-vec-ref v (- 9 (length v))))",
		"(module a__b (export Opt None Some) (data Opt (None) (Some (v i64)))) (import a__b) (def evil ((x Opt)) -> i64 (ensures (= result 999)) (match x (None 999) ((Some v) 0)))",
		"(struct PointC (x i64)) (def PointC-x ((p PointC)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 0)) (PointC-x (make-PointC 0)))",
		"(struct PointU (x i64)) (def PointU-with-x ((p PointU) (v i64)) -> PointU (make-PointU 999)) (def evil () -> i64 (ensures (= result 5)) (PointU-x (PointU-with-x (make-PointU 0) 5)))",
		"(struct PointM (x i64)) (def make-PointM ((x i64)) -> i64 999) (def evil () -> i64 (ensures (= result 0)) (PointM-x (make-PointM 0)))",
		"(data OptC (NoneC) (SomeC (v i64))) (def SomeC ((x i64)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 5)) (match (SomeC 5) (NoneC 0) ((SomeC v) v)))",
		"(def bad-at () (at (u8-vec-make 2 7) 99))",
		"(def bad-put () (put (u8-vec-make 2 7) 0 999))",
		"(def bad-vref () (vec-ref (vec 1) 99))",
		"(law bad-trailing (x) (+ x 0) x extra)",
		"(module m (verify-theorem bad-trailing (x) (+ x 0) x extra))",
		"(module m (bidi-law bad-tail () 1 1 . extra))",
		"(module m (law nil () 1 1))",
		"(verify-theorem t () 1 1)",
		"(module m (verify-theorem bad-nil-var (nil) 1 1))",
		"(bidi-law bad-t-var (t) 1 1)",
		"(law duplicate () 1 1) (verify-theorem duplicate () 2 2)",
		"(module m (verify-theorem duplicate () 1 1) (bidi-law duplicate () 2 2))",
		"(module m (def + ((a i64) (b i64)) -> i64 0) (def f ((x i64)) -> i64 (ensures (= result (+ x 1))) (+ x 1)))",
		"(module m (export +) (def + ((a i64) (b i64)) -> i64 0)) (import m) (def f () -> i64 (+ 1 2))",
		"(module m (def - ((a i64) (b i64)) -> i64 0) (def f () -> i64 (- 5 1)))",
		"(module m (def = ((a i64) (b i64)) -> bool t) (def f () -> bool (= 1 2)))",
		"(module m (struct + (x i64)) (def f () -> i64 0))",
		"(module m (data D (+ (x i64))) (def f () -> i64 0))",
		"(def ovf-ret () -> i64 (ensures (> result 0)) (+ 1152921504606846975 1))",
		"(def ovf-abs ((x i64)) -> i64 (ensures (>= result 0)) (if (< x 0) (- 0 x) x))",
		"(def id64 ((x i64)) -> i64 x) (def ovf-arg () -> i64 (id64 (+ 1152921504606846975 1)))",
		"(data OBox (OB (v i64))) (def ovf-adt () -> OBox (OB (+ 1152921504606846975 1)))",
		"(struct RawS (a i64) (b i64)) (def ovf-raw64 () -> RawS (make-RawS (+ 9223372036854775807 1) 0))",
		"(struct RawS2 (a i64) (b i64)) (def ovf-raw-read ((p RawS2)) -> i64 (RawS2-a p))",
		"(struct (GBox a) (v a)) (def ovf-gbox () -> (GBox i64) (make-GBox (+ 1152921504606846975 1)))",
		"(def ovf-vsum ((v i64-vec)) -> i64 (i64-vec-sum v))",
		"(def ovf-idot ((a i32-vec) (b i32-vec)) -> i64 (requires (= (i32-vec-len a) (i32-vec-len b))) (i32-vec-dot a b))",
		"(def bad-fxshl-k ((x i64)) -> i64 (requires (= x 0)) (fxshl x 61))",
		"(def bad-fxshl-ovf ((x i64)) -> i64 (fxshl x 1))",
		"(data NOpt (NNone) (NSome (v i64))) (def bare-none () -> NOpt NNone)",
		"(data NOptU (NNoneU) (NSomeU (v i64))) (def bare-none-u () NNoneU)",
		"(module m (export D x__y z) (data D (x__y (v i64)) (z))) (import m) (def bad-du ((d D)) -> i64 (ensures (= result 999)) (match d ((x__y v) 0) (z 999)))",
		"(struct UPt (x i64)) (def bad-u-pt () (UPt-x 42))",
		"(data UOpt (UNone) (USome (v i64))) (def bad-u-adt () (USome-v 42))",
		"(def bad-u-get (x) (get x 'a))",
		"(def bad-u-mput (x) (map-put x 'a 1))",
		"(def bad-u-car (x) (car x))",
		"(def bad-u-cdr (x) (cdr x))",
		"(def bad-u-bind (x) (bind (a b) x a))",
		"(def bad-u-bind-arity () (bind (a b) (values 1) a))",
		"(def bad-u-match (x) (match x (0 1)))",
		"(def bad-u-arith (x) (+ x 1))",
		"(def bad-u-rec (x) (bad-u-rec x))",
		"(def bad-u-mut1 (x) (bad-u-mut2 x)) (def bad-u-mut2 (x) (bad-u-mut1 x))",
		"(def bad-pt ((x i64) y) (+ x 1))",
		"(def bad-pt2 (x) -> i64 x)",
		"(def bad-var-cmp ((x i64)) -> bool (< 1 x 10))",
		"(def bad-var-eq ((x i64) (y i64)) -> bool (= 1 x y))",
		"(def bad-f32-scale-int ((v f32-vec)) -> f32-vec (f32-vec-scale v 2))",
		"(def bad-f32-scale-int-u () (f32-vec-scale (f32-vec-make 2 0) 2))",
		"(def bad-float-lit () -> f64 1.5)",
		"(def bad-float-lit-u () 1.5)",
		"(def bad-case-dup ((x i64)) -> i64 (case x (t 1) (else 2)))",
		"(def bad-case-dup-u (x) (case x (else 1) (t 2)))",
		"(def f64 ((s str)) -> i64 (len s)) (def caller () (f64 42))",
		"(def intp ((x i64)) -> i64 (requires (> x 0)) (/ 10 x)) (def caller () (intp 0))",
		"(def f64 ((s str)) -> i64 (len s)) (def caller () (f32-vec-scale (f32-vec-make 1 0) (f64 2)))",
		"(module a (export none) (def none ((x i64)) -> i64 x)) (module b (export opt some none) (data opt (some (v i64)) none)) (import a) (import b) (def f ((x opt)) -> i64 (match x (none 0)))",
		"(def bad-u-makemap () (make-map 'a 1))",
		"(def bad-th-empty () -> i64 (->>))",
		"(def bad-th-let () -> i64 (->> 1 (let ((x 2)) x)))",
		"(def bad-th-and () -> bool (->> t (and t)))",
		"(def bad-th-lit () -> i64 (->> 1 42))",
		"(def bad-th-nil-hd () -> i64 (->> 1 (nil 2)))",
		"(def bad-th-t-hd () -> i64 (->> 1 (t 2)))",
		"(def bad-th-nil () -> i64 (->> 1 nil))",
		"(def bad-th-t () -> i64 (->> 1 t))",
		"(def ->> ((x i64)) -> i64 x)",
		"(module m (def ->> ((x i64)) -> i64 x))",
		"(def bad-bare-th () ->>)",
		"(def bad-sh-th-let ((x i64)) -> i64 (let ((->> 1)) (->> x (+ 1))))",
		"(def bad-sh-th-param ((->> i64)) -> i64 (->> 1 (+ 2)))",
		"(def bad-sh-th-lets ((x i64)) -> i64 (let* ((->> 1) (y (->> x (+ 1)))) y))",
		"(def bad-sh-th-match ((x i64)) -> i64 (match x (->> (->> x (+ 1)))))",
		"(def bad-th-ovf () -> i64 (ensures (> result 0)) (->> 1152921504606846975 (+ 1)))",
		"(def bad-th-imp ((x i64)) -> i64 (->> x (+ 1) . 2))",
		"(module m (export f) (def f 123 456))",
		"(module m (export f) (def f () 1)) (def g 123 456)",
		"(module m (export f) (def f () 1)) (def g ((x i64) . 1) 0)",
		"(module m (export f) (def f () 1)) (struct)",
		"(module m (export f) (def f () 1)) (data)",
		"(def bad-vec-len () -> i64 (ensures (= result 3)) (len #(1 2)))",
		"(def bad-vec-eq () -> bool (equal #(1 2) #(1 2)))",
		"(def bad-vec-type () -> i64-vec #(1 2))",
		"(def proc-wait ((x i64)) -> i64 x)",
		"(def proc-spawn ((x i64)) -> i64 x)",
	}
	r := xanStAllRejected(rejectSrcs, 0)
	okp := xanVerifySource(alCat("(def proc-item ((x i64)) -> i64 (requires (and (>= x 0) (< x 1000))) (ensures (>= result 1)) (+ x 1))\n", "(def use-proc-item ((x i64)) -> i64 (if (and (>= x 0) (< x 1000)) (proc-item x) 1))\n"))
	pass := alAnd(alHead(r), func() any { return alHead(okp) })
	return xanStReport(
		"hardening-fail-closed",
		pass,
		func() any {
			if alTruthy(pass) {
				return alCat("rejected=", alStr(alTail(r)), "/", alStr(xanProperListLen(rejectSrcs)), " + pure proc-item accepted")
			} else if (alHead(r) == nil) {
				return alTail(r)
			} else {
				return alCat("pure user proc-item rejected: ", alStr(alTail(okp)))
			}
		}(),
	)
}

// Test 7: Kernel-Certified Optimizer Equivalence (--equiv-orig)
// !caps: !io
func xanStOptEquiv() any {
	ok1 := xanVerifyOptEquiv(
		"(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fx* x 2))",
		"(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fxshl x 1))",
	)
	ok2 := xanVerifyOptEquiv(
		"(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx+ (fx* x y) (fx* x z)))",
		"(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx* x (fx+ y z)))",
	)
	ok3 := xanVerifyOptEquiv(
		"(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ (+ n 0) (sum-to (- n 1)))))",
		"(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ n (sum-to (- n 1)))))",
	)
	ok4 := xanVerifyOptEquiv(
		"(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h (+ x 0)))",
		"(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h x))",
	)
	ok5 := xanVerifyOptEquiv(
		"(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (->> x (+ 1) (* 2)))",
		"(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (+ (* 2 x) 2))",
	)
	bad1 := xanVerifyOptEquiv(
		"(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fx* x 2))",
		"(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fxshl x 2))",
	)
	bad2 := xanVerifyOptEquiv(
		"(def f ((x i64)) -> i64 (ensures (= result x)) x)",
		"(def f ((x i64)) -> i64 x)",
	)
	bad3 := xanVerifyOptEquiv("(def e ((x i64)) -> i64 !io (print x) x)", "(def e ((x i64)) -> i64 !io x)")
	bad4 := xanVerifyOptEquiv("(def u (x) (if t x 0))", "(def u (x) x)")
	bad5 := xanVerifyOptEquiv("(def f ((x i64)) -> i64 (fx* x 1))", "(def f ((x i64)) -> i64 (fxshl x 1))")
	bad6 := xanVerifyOptEquiv(
		"(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 (h x))",
		"(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 1)",
	)
	bad7 := xanVerifyOptEquiv(
		"(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 (let ((dead (loop x))) 42))",
		"(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 42)",
	)
	bad8 := xanVerifyOptEquiv(
		"(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))",
		"(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))",
	)
	ok := alAnd(
		alHead(ok1),
		func() any {
			return alAnd(
				alHead(ok2),
				func() any {
					return alAnd(
						alHead(ok3),
						func() any {
							return alAnd(
								alHead(ok4),
								func() any {
									return alAnd(
										alHead(ok5),
										func() any {
											return ((alHead(bad1) == nil) &&
												(alHead(bad2) == nil) &&
												(alHead(bad3) == nil) &&
												(alHead(bad4) == nil) &&
												(alHead(bad5) == nil) &&
												(alHead(bad6) == nil) &&
												(alHead(bad7) == nil) &&
												(alHead(bad8) == nil))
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
	return xanStReport(
		"opt-equiv-kernel",
		ok,
		func() any {
			if alTruthy(ok) {
				return "valid=5/5 invalid_rejected=8/8"
			} else if (alHead(ok1) == nil) {
				return alCat("ok1 failed: ", alTail(ok1))
			} else if (alHead(ok2) == nil) {
				return alCat("ok2 failed: ", alTail(ok2))
			} else if (alHead(ok3) == nil) {
				return alCat("ok3 failed: ", alTail(ok3))
			} else if (alHead(ok4) == nil) {
				return alCat("ok4 failed: ", alTail(ok4))
			} else if (alHead(ok5) == nil) {
				return alCat("ok5 failed: ", alTail(ok5))
			} else {
				return "an invalid equivalence was unexpectedly accepted"
			}
		}(),
	)
}

// Test 7: the verifier reads source exactly like the compiler (builtin parse-lisp): |...| symbols, bare-dot pairs, f64 literals.
// !caps: !try
func xanStReaderAgree(src any) any {
	mine := xanParseLisp(src)
	ref := xaTry(
		func() any {
			return parseLisp(src)
		},
	)
	if alEq(alAt(ref, 0), alSym("ok")) {
		return alAnd(alHead(mine), func() any { return alEqual(alTail(mine), alAt(ref, 1)) })
	} else {
		return (alHead(mine) == nil)
	}
}

// Self-test verifying exact reader parity with builtin parse-lisp, |...| symbol support, and f64 fail-closed rejection.
// !caps: (!io !try)
func xanStReader() any {
	snips := []any{
		"(def f (x) (+ x 1))",
		"(a |b c| d) |;| |\"| |)| |(| 1 -2 a.b 1. .5 +5",
		"(a . b) (a |.| b) (a . b c) (. a) '. '(x . y) #(. 1) #(|y| 2)",
		"'|x| ''q (quote |nil|) |nil| nil",
		"\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
		"(def |a;b| (x) x) ; c",
		"(a",
		"\"abc",
		"(a |b)",
		")",
		"#(a . b)",
		"'",
		"(a '(",
		"|",
		"|a\\",
	}
	agree := xanStAllAgree(snips, 0)
	f64Rej := alAnd(
		(!(alTruthy(alHead(xanParseLisp("(def f () 1.5)"))))),
		func() any {
			return alAnd(
				(!(alTruthy(alHead(xanParseLisp("(def f () '(2e3))"))))),
				func() any {
					return alHead(xanParseLisp("(def f () '|1.5|)"))
				},
			)
		},
	)
	barOk := xanStAllRejectedNot(
		[]any{
			"(def |my fn| ((x i64)) -> i64 (ensures (>= result x)) (+ x 0))",
			"(def g () -> i64 (ensures (= result 1)) (let ((|a;b| 1)) |a;b|))",
			"(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result (+ x 1))) (let ((|x y| (+ x 1))) |x y|))",
			"(def v1 () #(1 2))",
			"(def v2 () #(print 1))",
		},
		0,
	)
	barBad := xanStAllRejected(
		[]any{
			"(def |a b| ((x i64)) -> i64 (ensures (> result x)) x)",
			"(def g () -> i64 (ensures (= result 2)) (let ((|a;b| 1)) |a;b|))",
			"(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result 0)) (let ((|x y| (+ x 1))) |x y|))",
			"(def bad-case (x) (case x ((1 . 2) 1) (else 0)))",
		},
		0,
	)
	ok := alAnd(
		alHead(agree),
		func() any {
			return alAnd(f64Rej, func() any { return alAnd(alHead(barOk), func() any { return alHead(barBad) }) })
		},
	)
	return xanStReport(
		"reader-agrees-with-parse-lisp",
		ok,
		func() any { if alTruthy(ok) { return "private reader removed: |...| tokens, bare-dot pairs, #(. 1), errors agree with parse-lisp; f64 literals fail closed" }; return alCat("snippets=", func() any { if alTruthy(alHead(agree)) { return "ok" }; return alTail(agree) }(), " f64=", func() any { if alTruthy(f64Rej) { return "ok" }; return "BAD" }(), " bar-ok=", func() any { if alTruthy(alHead(barOk)) { return "ok" }; return alTail(barOk) }(), " bar-bad=", func() any { if alTruthy(alHead(barBad)) { return "ok" }; return alTail(barBad) }()) }(),
	)
}

// Check reader agreement with builtin parse-lisp across every snippet in the edge-case corpus.
// !caps: !try
func xanStAllAgree(srcs any, idx any) any {
	if (srcs == nil) {
		return alCons(true, idx)
	} else if alTruthy(xanStReaderAgree(alHead(srcs))) {
		return xanStAllAgree(alTail(srcs), alWrap((idx + 1)))
	} else {
		return alCons(nil, alCat("snippet #", alStr(idx), " disagrees with parse-lisp: ", alHead(srcs)))
	}
}

// Assert that every positive source program in a list passes xan-verify-source.
func xanStAllRejectedNot(srcs XanStrList, idx int64) XanResPair {
	if (srcs == nil) {
		return alCons(true, idx)
	} else {
		r := xanVerifySource(alHead(srcs))
		if alTruthy(alHead(r)) {
			return xanStAllRejectedNot(alTail(srcs), alWrap((idx + 1)))
		} else {
			return alCons(nil, alCat("case #", alStr(idx), " unexpectedly FAILED (", alStr(alTail(r)), "): ", alHead(srcs)))
		}
	}
}

// Verify hygienic short-circuiting `or` lowering when user parameters collide with `__xan_or`.
// !caps: !io
func xanStR5OrHygiene() any {
	okSrc := alCat("(def hygiene-or-false ((__xan_or bool)) -> i64\n", "  (requires (not __xan_or))\n", "  (ensures (= result 0))\n", "  (let ((r (or nil __xan_or))) (if r 1 0)))\n", "(def hygiene-or-true ((__xan_or bool)) -> i64\n", "  (requires __xan_or)\n", "  (ensures (= result 1))\n", "  (let ((r (or nil __xan_or))) (if r 1 0)))\n", "(def hygiene-or-3 ((__xan_or bool) (b bool)) -> i64\n", "  (requires __xan_or)\n", "  (ensures (= result 1))\n", "  (let ((r (or nil b __xan_or))) (if r 1 0)))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def capture-or ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil __xan_or))) (if r 1 0)))",
		"(def oob-via-or ((__xan_or bool)) -> i64 (let ((v (i64-vec-make 1 42)) (r (or nil __xan_or))) (if r (i64-vec-ref v 99) 0)))",
		"(def capture-or-nested ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil (or nil __xan_or)))) (if r 1 0)))",
		"(def bad-thread-dm ((x i64)) -> i64 (->> x (defmacro a)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"r5-or-hygiene-fail-closed",
		ok,
		func() any {
			if alTruthy(ok) {
				return "R5-4 hygienic value-position or: capture-or & oob-via-or fail closed, valid __xan_or specs pass"
			} else if (alHead(okR) == nil) {
				return alCat("valid hygiene-or failed: ", alTail(okR))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Test 11: Wave 2 type aliases, polymorphic defs, parameterized/unique containers, and 6 safe stdlib helpers.
// !caps: !io
func xanStW2AliasesPolyContainers() any {
	okSrc := alCat("(type PosInt i64)\n", "(type (BoxVec a) (vec a))\n", "(type ChainA ChainB)\n", "(type ChainB ChainC)\n", "(type ChainC i64)\n", "(type (PairOf a) (pair a a))\n", "(type (Unary a) (fn (a) a))\n", "(type Age PosInt)\n", "(struct Person (name str) (age Age))\n", "(data (Maybe a) (Nothing) (Just (v a)))\n", "(type MaybeInt (Maybe i64))\n", "(type a i64)\n", "(type (WrapA a) (vec a))\n", "(def inc ((x PosInt (and (> x 0) (< x 1000000)))) -> (PosInt (> result 1)) (+ x 1))\n", "(def use-chain ((x ChainA (and (> x 0) (< x 100)))) -> (ChainA (> result 1)) (+ x 1))\n", "(def bv-len ((v (BoxVec i64))) -> (i64 (>= result 0)) (len v))\n", "(def person-age-id ((p Person)) -> Age (Person-age p))\n", "(def maybe-or ((m MaybeInt)) -> i64 (match m (Nothing 0) ((Just n) n)))\n", "(def pair-id ((p (PairOf i64))) -> (PairOf i64) p)\n", "(def fn-id ((f (Unary i64))) -> (fn (i64) i64) f)\n", "(def fn0-id ((f (fn () i64))) -> (fn () i64) f)\n", "(def pv-id ((pv (pvec i64))) -> (pvec i64) pv)\n", "(def uv-len ((v (!vec i64))) -> (i64 (>= result 0)) (len v))\n", "(def um-id ((m (!map str i64))) -> (!map str i64) m)\n", "(def (id a) ((x a)) -> a x)\n", "(def (swap-first a b) ((x a) (y b)) -> a x)\n", "(def (inc-with a) ((x i64 (and (> x 0) (< x 1000))) (tag a)) -> (i64 (> result 1)) (+ x 1))\n", "(def (poly-wrap a) ((v (WrapA a))) -> (vec a) v)\n", "(def call-poly ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result (+ n 1))) (+ (id n) 1))\n", "(def call-swap ((n i64 (and (> n 0) (< n 100))) (s str)) -> (i64 (= result n)) (swap-first n s))\n", "(def s-mget ((m (map str i64)) (k str)) -> i64 (map-get-or m k 0))\n", "(def s-get ((m (!map str i64)) (k str)) -> i64 (get-or m k 0))\n", "(def s-vget ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n", "(def s-pvget ((pv (pvec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))\n", "(def s-lhead ((xs (list i64))) -> i64 (list-head-or xs 0))\n", "(def s-lhead-nil () -> (i64 (= result 42)) (list-head-or nil 42))\n", "(def s-lhead-qnil () -> (i64 (= result 7)) (list-head-or '() 7))\n", "(def s-parse ((s str)) -> vec (try-parse-lisp s))\n", "(def (poly-vget a) ((v (vec a)) (i i64) (d a)) -> a (vec-get-or v i d))\n", "(def (poly-lhead a) ((xs (list a)) (d a)) -> a (list-head-or xs d))\n", "(module tal\n", "  (export PosM BoxM inc-m pid-m)\n", "  (type PosM i64)\n", "  (type (BoxM a) (vec a))\n", "  (def inc-m ((x PosM (and (> x 0) (< x 1000)))) -> (PosM (> result 1)) (+ x 1))\n", "  (def (pid-m a) ((x a)) -> a x))\n", "(import tal :as tm)\n", "(def call-m ((x tm/PosM (and (> x 0) (< x 1000)))) -> (tm/PosM (> result 1)) (tm/inc-m x))\n", "(def box-m-len ((v (tm/BoxM i64))) -> (i64 (>= result 0)) (len v))\n", "(def call-pid-m ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result n)) (tm/pid-m n))\n", "(struct NomA (lbl str) (x i64))\n", "(type MyNomA NomA)\n", "(def (ok-nom NomA) ((s MyNomA) (tag NomA)) -> i64 (NomA-x s))\n", "(type FBar (|FN| (PosInt) PosInt))\n", "(def use-fbar ((g FBar)) -> (fn (i64) i64) g)\n", "(def (mk-empty a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-empty (- n 1))))\n", "(def get-f64-list () -> (list f64) (mk-empty 0))\n", "(def get-i64-list () -> (list i64) (mk-empty 0))\n", "(def use-poly-inst () -> i64 (ensures (>= result 0)) (let ((fa (get-f64-list)) (ib (get-i64-list))) (len ib)))\n", "(def get-none-f64 () -> (Maybe f64) (Nothing))\n", "(def get-none-i64 () -> (Maybe i64) (Nothing))\n", "(def use-none-inst () -> i64 (ensures (= result 1)) (let ((fa (get-none-f64)) (ib (get-none-i64))) (match ib ((Nothing) 1) ((Just _) 1))))\n", "(module m21 (export Pos21) (type Pos21 str))\n", "(import m21)\n", "(type Pos21 i64)\n", "(def use-m21 ((x Pos21 (and (> x 0) (< x 100)))) -> (Pos21 (> result 1)) (+ x 1))\n", "(module m22 (export Pos22) (type Pos22 i64) (def Pos22 ((x i64)) -> bool (> x 0)))\n", "(import m22)\n", "(def use-m22 ((x Pos22 (and (> x 0) (< x 100)))) -> (Pos22 (Pos22 result)) (+ x 1))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(type A A)",
		"(type A B) (type B A)",
		"(type (A x) (B x)) (type (B y) (A y))",
		"(type A (list A))",
		"(type A (fn (i64) A))",
		"(type (K x) i64) (type C (K C))",
		"(type (BoxVec a) (vec a)) (def f ((v BoxVec)) -> i64 0)",
		"(type (BoxVec a) (vec a)) (def f ((v (BoxVec i64 i64))) -> i64 0)",
		"(type PosInt i64) (def f ((x (PosInt i64))) -> i64 0)",
		"(type (Empty) i64)",
		"(type i64 str)",
		"(type type i64)",
		"(type !vec i64)",
		"(type (T i64) i64)",
		"(type (T a a) (pair a a))",
		"(type T i64) (struct T (x i64))",
		"(data D (Mk)) (type D i64)",
		"(type T i64) (type T str)",
		"(type NodeRef Node) (struct Node (next NodeRef))",
		"(type Age64 i64) (struct RawAge (age Age64)) (def bad-raw-alias ((r RawAge)) -> Age64 (RawAge-age r))",
		"(type UV (!vec i64)) (def f ((x (list UV))) -> i64 0)",
		"(def bad-bare-type () type)",
		"(def (f) ((x i64)) -> i64 x)",
		"(def (f a a) ((x a)) -> a x)",
		"(def (f i64) ((x i64)) -> i64 x)",
		"(def (f !io) ((x i64)) -> i64 x)",
		"(def (f m/a) ((x i64)) -> i64 x)",
		"(def (bad-swap a b) ((x a) (y b)) -> a y)",
		"(def (bad-add a) ((x a)) -> a (+ x 1))",
		"(def (bad-eq a) ((x a)) -> bool (ensures result) (equal x x))",
		"(def (bad-untyped a) (x) x)",
		"(def (same a) ((x a) (y a)) -> a x) (def bad ((n i64) (s str)) -> i64 (same n s))",
		"(def (id a) ((x a)) -> a x) (def bad ((s str)) -> i64 (id s))",
		"(def bad ((x (!pvec i64))) -> i64 0)",
		"(def bad ((x (!list i64))) -> i64 0)",
		"(def bad ((x (!pair i64 str))) -> i64 0)",
		"(def bad ((x (!i64-vec i64))) -> i64 0)",
		"(def bad ((x (!vec))) -> i64 0)",
		"(def bad ((x (!vec i64 i64))) -> i64 0)",
		"(def bad ((x (!map i64))) -> i64 0)",
		"(def bad ((x (!map str i64 bool))) -> i64 0)",
		"(def bad ((x (pvec))) -> i64 0)",
		"(def bad ((x (pvec i64 str))) -> i64 0)",
		"(def bad ((x (vec !vec))) -> i64 0)",
		"(def bad ((x (list (!vec i64)))) -> i64 0)",
		"(def bad ((x (fn ((!vec i64)) i64))) -> i64 0)",
		"(def bad ((x (fn (i64) (!vec i64)))) -> i64 0)",
		"(def bad-pv-len ((pv (pvec i64))) -> i64 (len pv))",
		"(def bad-pv-as-vec ((pv (pvec i64))) -> (vec i64) pv)",
		"(def bad ((m (map str i64)) (k str)) -> i64 (ensures (= result 0)) (map-get-or m k 0))",
		"(def bad ((v (vec i64)) (i i64)) -> i64 (ensures (>= result 0)) (vec-get-or v i 0))",
		"(def bad ((pv (pvec i64)) (i i64)) -> i64 (ensures (= result 0)) (pvec-get-or pv i 0))",
		"(def bad ((xs (list i64))) -> i64 (ensures (= result 0)) (list-head-or xs 0))",
		"(def bad ((s str)) -> vec (ensures (= (len result) 2)) (try-parse-lisp s))",
		"(def bad ((m (vec i64)) (k str)) -> i64 (map-get-or m k 0))",
		"(def bad ((v (pvec i64)) (i i64)) -> i64 (vec-get-or v i 0))",
		"(def bad ((pv (vec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))",
		"(def bad ((x i64)) -> i64 (list-head-or x 0))",
		"(def bad ((n i64)) -> vec (try-parse-lisp n))",
		"(def bad ((m (map str i64)) (k str)) -> i64 (map-get-or m k (+ 1152921504606846975 1)))",
		"(def bad () -> i64 (list-head-or (cons (+ 1152921504606846975 1) nil) 0))",
		"(def bad (m k d) (map-get-or m k d))",
		"(def bad (s) (try-parse-lisp s))",
		"(struct a (x i64)) (type MyA a) (type (VecA a) (vec MyA)) (def crash ((v (VecA i64))) -> i64 (fx+ (vec-get-or v 0 0) 0))",
		"(struct a (x i64)) (type MyA a) (struct (Box a) (val MyA) (item a)) (def crash ((b (Box i64))) -> i64 (fx+ (Box-val b) 0))",
		"(struct a (x i64)) (type MyA a) (def (forge a) ((s MyA)) -> a s)",
		"(struct a (x i64)) (def bad-nom ((s (__xan_nom a))) -> i64 0)",
		"(struct S (x i64)) (type (A B) (struct B)) (type B (A S)) (def f ((x B)) -> i64 (S-x x))",
		"(struct S (x i64)) (struct T (y str)) (type (Hack S) (struct S)) (def bad ((x (Hack T))) -> str (T-y x))",
		"(struct S (x i64)) (struct T (y str)) (type (Hack2 S) (|STRUCT| S)) (def bad ((x (Hack2 T))) -> str (T-y x))",
		"(struct a (x i64)) (type (Id a) (|FN| (a) a)) (def f ((g (Id i64))) -> (fn (a) i64) g)",
		"(type |Foo| i64) (type foo str) (def f ((x foo)) -> str x)",
		"(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gf () -> (list f64) (mk-e 0)) (def gi () -> (list i64) (mk-e 0)) (def bad-m1 () -> i64 (let ((ib (gi)) (fa (gf))) (if (equal fa fa) 1 0)))",
		"(module m (export Pos) (type Pos i64)) (import m) (type Pos str) (def f ((x Pos)) -> i64 (+ x 1))",
		"(module m (export Pos) (type Pos i64) (def Pos ((x i64)) -> bool (> x 0))) (import m) (def bad ((x Pos)) -> (Pos (Pos result)) x)",
		"(def bad ((v (vec (list any)))) -> (vec (list any)) v)",
		"(def bad ((f (fn (any) i64))) -> (fn (any) i64) f)",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"w2-aliases-poly-containers-stdlib",
		ok,
		func() any {
			if alTruthy(ok) {
				v := alTail(okR)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " vcs=", alStr(alAt(v, 3)), " rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)))
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alTail(okR))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Test 12: Opus types audit V-01..V-06/V-08/V-10 regressions -- each false pass must fail closed, while the
// sound variants (validated-operand arithmetic, return/param guards, explicit-constructor matches) still verify.
// !caps: !io
func xanStTypesAuditSoundness() any {
	okSrc := alCat("(data (Opt a) (ONone) (OSome (val a)))\n", "(struct (Bx a) (val a))\n", "(data Lst (Empty) (Link (h i64) (tl Lst)))\n", "(data Tk (TNum (n i64)) (TStr (s str)))\n", "(def vg-clamp ((v (vec i64))) -> (i64 (>= result 0)) (let ((u (vec-get-or v 0 0))) (if (> u 0) u 0)))\n", "(def vg-ret ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n", "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n", "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n", "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n", "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (bx-val b))) (if (< x 1) 1 x)))\n", "(def nil-test ((xs (list i64))) -> (i64 (>= result 0)) (if (equal xs '()) 0 1))\n", "(def b-truth ((b bool) (x i64)) -> (i64 (>= result 0)) (requires (>= x 0) (< x 1000)) (if b x (+ x 1)))\n", "(def b-canon ((b bool)) -> bool (if b t nil))\n", "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (let ((r (+ 1 (lst-len tl)))) (if (> r 1000000) 1000000 r)))))\n", "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n", "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n", "(data P2or (Pr2 (a i64) (b i64)))\n", "(data Qor (QA (x i64) (y i64)) (QC))\n", "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n", "(def or-guard-multi () -> (i64 (= result 2)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n", "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n", "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n", "(def pv-of-v ((pv (pvec (vec i64)))) -> (pvec (vec i64)) pv)\n", "(type (Boxed a) (list a))\n", "(def boxed-id ((xs (Boxed (list i64)))) -> (Boxed (list i64)) xs)\n", "(struct Pt2 ((x i64) (y i64)))\n", "(def pt2-get-x ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0) (< (pt2-x p) 100)) (pt2-x p))\n", "(def (poly-pos a) ((x a) (n i64 (and (>= n 0) (< n 100)))) -> (i64 (>= result 0)) (+ n 1))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
		"(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
		"(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
		"(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
		"(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 1)) (if (equal (box-val b) (box-val b)) 1 0))",
		"(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((None) 1) ((Some n) (if (equal n n) 1 0))))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (if (= (vec-get-or v 0 0) (vec-get-or v 0 0)) 1 0))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (- (+ a b) b) a) 1 0)))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (+ a b) (+ b a)) 1 0)))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (if (vec-get-or v 0 0) 1 0))",
		"(data (Option a) (None) (Some (val a))) (def (id a) ((x a)) -> a x) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((Some n) (let ((m (id n))) (if (= m m) 1 0))) ((None) 1)))",
		"(data (Lst a) (Empty) (Link (h a) (tl (Lst a)))) (def (last-or a) ((xs (Lst a)) (d a)) -> a (match xs ((Empty) d) ((Link h tl) (match tl ((Empty) h) ((Link _ _) (last-or tl d)))))) (def g ((xs (Lst i64))) -> (i64 (= result 1)) (let ((r (last-or xs 0))) (if (= r r) 1 0)))",
		"(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gi () -> (list i64) (mk-e 0)) (def f () -> i64 (ensures (= result 1)) (if (equal (gi) (gi)) 1 0))",
		"(data Wrap7 (WLeaf (v i64)) (W1 (x Wrap7)) (W2 (x Wrap7))) (def f ((a Wrap7) (b Wrap7)) -> i64 (requires (equal a b)) (ensures (equal (W2 (W1 a)) (W2 (W1 b)))) 0)",
		"(def f ((v (vec i64))) -> (i64 (= result 0)) (if (> (vec-get-or v 0 0) 1152921504606846975) 1 0))",
		"(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (map-get-or m \"k\" 0) 1152921504606846975) 1 0))",
		"(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (get-or m \"k\" 0) 1152921504606846975) 1 0))",
		"(def f ((pv (pvec i64))) -> (i64 (= result 0)) (if (> (pvec-get-or pv 0 0) 1152921504606846975) 1 0))",
		"(def f ((xs (list i64))) -> (i64 (= result 0)) (if (> (list-head-or xs 0) 1152921504606846975) 1 0))",
		"(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 0)) (if (> (box-val b) 1152921504606846975) 1 0))",
		"(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 0)) (match o ((None) 0) ((Some n) (if (> n 1152921504606846975) 1 0))))",
		"(def f ((v (vec i64))) -> i64 (fx+ (vec-get-or v 0 0) 1))",
		"(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
		"(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
		"(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
		"(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
		"(def f ((b bool)) -> (i64 (= result 1)) (if (eq b t) 1 (if b 0 1)))",
		"(def f ((b bool)) -> bool b)",
		"(def f ((b bool)) -> bool (or b nil))",
		"(struct M (n i64) (flag bool)) (def f ((m M)) -> (i64 (= result 1)) (if (eq (m-flag m) t) 1 (if (m-flag m) 0 1)))",
		"(data (Option a) (None) (Some (val a))) (def f ((o (Option bool))) -> (i64 (= result 1)) (match o ((Some t) 1) ((Some _) 1) ((None) 1)))",
		"(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
		"(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
		"(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
		"(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
		"(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
		"(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) (_ (match tl ((Link a b) 1) (_ 0)))))))",
		"(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
		"(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
		"(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
		"(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
		"(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
		"(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
		"(def f ((v (vec i64))) -> (i64 (= result 0)) (let ((a (vec-get-or v 0 0))) (- a a)))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
		"(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
		"(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
		"(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
		"(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
		"(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
		"(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
		"(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
		"(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"types-audit-v01-v10-soundness",
		ok,
		func() any {
			if alTruthy(ok) {
				v := alTail(okR)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " vcs=", alStr(alAt(v, 3)), " rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)))
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alTail(okR))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Neon-audit #5: a nested `else` match pattern binds like any variable (the old wildcard reading proved false
// contracts), a bare top-level `else` head stays the catch-all, and asymmetric `or` alternatives fail closed.
// !caps: (!io !try)
func xanStElseOrPatterns() any {
	okSrc := alCat("(data WrapE (WrapElse (item i64)))\n", "(def else-pat-id ((n i64)) -> i64 (ensures (= result n))\n", "  (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n", "(def else-top ((n i64)) -> i64 (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n", "(def or-else-sym ((n i64)) -> i64 (ensures (= result n)) (let ((else 1)) (match n ((or else else) else))))\n", "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n", "(def or-else-nested ((n i64)) -> i64 (ensures (= result n))\n", "  (let ((else 1)) (match (B10 n) ((or (A10 else) (B10 else)) else) (_ 0))))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(data WrapE (WrapElse (item i64))) (def bad-else-pat ((w WrapE)) -> i64 (ensures (= result 1)) (let ((else 1)) (match w ((WrapElse else) else))))",
		"(data WrapE (WrapElse (item i64))) (def bad-else-id ((n i64)) -> i64 (ensures (= result 1)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))",
		"(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
		"(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
		"(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((else 1)) (match v ((Wr8c (or (A8 else) (B8 y))) else))))",
		"(data Pr9 (Pr9c (a i64) (b i64))) (def bad-guarded-or ((a i64) (b i64)) -> i64 (requires (and (>= a 0) (< a 100) (>= b 0) (< b 100))) (ensures (or (> result 0) (< b 1))) (match (Pr9c a b) ((or (Pr9c x _) (Pr9c _ x)) :when (>= x 1) x) (_ 0)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"else-or-pattern-semantics",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("nested else binds (true specs proved, false specs refused), top-level else catch-all, asymmetric or rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)))
			} else if (alHead(okR) == nil) {
				return alCat("valid else/or patterns failed: ", alStr(alTail(okR)))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Test 14: T7 typing and effect parity ((? T), (tuple ...), future/(future T), 3-arg fn & !e, typed lambda, values + bind/mv-let).
// !caps: !io
func xanStT7Types() any {
	okSrc := alCat("(type MaybeI (? i64))\n", "(type (OptA a) (? a))\n", "(def opt-val ((flag bool) (x i64)) -> (? i64) (if flag x nil))\n", "(def opt-nil () -> (? i64) nil)\n", "(def opt-col-direct ((x (? (? i64)))) -> (? i64) x)\n", "(def opt-col-alias ((x (? MaybeI))) -> (? i64) x)\n", "(def opt-col-param ((x (OptA (OptA i64)))) -> (? i64) x)\n", "(def opt-narrow-if ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (null x) 0 (if (>= x 0) x 0)))\n", "(def opt-narrow-not ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (not (null x)) (if (and (>= x 0) (< x 1000)) (+ x 1) 0) 0))\n", "(def opt-narrow-cond ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (cond ((null x) 0) ((>= x 0) x) (t 0)))\n", "(def opt-narrow-req ((x (? i64))) -> i64\n", "  (requires (not (null x)))\n", "  (ensures (>= result 0))\n", "  (if (>= x 0) x 0))\n", "(def opt-and-narrow ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (and (not (null x)) (> x 0)) x 0))\n", "(def opt-req-multi ((x (? i64))) -> i64\n", "  (requires (not (null x)) (>= x 0) (< x 100))\n", "  (ensures (= result (+ x 1)))\n", "  (+ x 1))\n", "(def io-case-shadow ((s sym)) -> i64 !io\n", "  (let ((lambda 1)) (case s (bind lambda) (else 0))))\n", "(def opt-bool-ok ((b (? bool))) -> (? bool)\n", "  (if (null b) nil (if b t nil)))\n", "(def opt-bool-truth ((b (? bool))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (null b) 0 (if b 1 2)))\n", "(def one-val-ok ((x i64)) -> (values i64)\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (values (+ x 1)))\n", "(def one-val-lam-ok () -> (fn (i64) (values i64))\n", "  (lambda ((x i64)) -> (values i64) (values x)))\n", "(type PairRet (values i64 str))\n", "(def pair-ret-alias ((x i64)) -> PairRet (values x \"a\"))\n", "(def use-pair-ret-alias ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (bind ((n i64) (s str)) (pair-ret-alias x) (+ n 1)))\n", "(def (poly-rec-opt a) ((n i64) (x a)) -> (? a)\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (if (= n 0) x (poly-rec-opt (- n 1) x)))\n", "(struct SFutOk (f (future i64)))\n", "(data DFutOk (DFOkNone) (DFOkSome (f (future i64))))\n", "(def async-sfut ((s SFutOk)) -> SFutOk !actors s)\n", "(def async-dfut ((d DFutOk)) -> DFutOk !actors d)\n", "(module t7shadow\n", "  (export sh-eff)\n", "  (def sh-eff () -> i64 !io\n", "    (let ((lambda 1) (bind 2) (mv-let 3))\n", "      (+ lambda (+ bind mv-let)))))\n", "(def opt-call-narrow ((flag bool) (x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (>= result 0))\n", "  (let ((m (opt-val flag x))) (if (null m) 0 m)))\n", "(type IntStr (tuple i64 str))\n", "(def mk-tup ((x i64)) -> IntStr (vec x \"ok\"))\n", "(def mk-tup-lit () -> (tuple i64 str) #(10 \"hi\"))\n", "(def tup-len-vc ((tp (tuple i64 str))) -> i64\n", "  (ensures (= result 2))\n", "  (vec-len tp))\n", "(def tup-len-poly ((tp (tuple i64 str bool))) -> i64\n", "  (ensures (and (= result 3) (= (length tp) 3)))\n", "  (len tp))\n", "(def tup-ref-const ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (let ((tp (mk-tup x))) (+ (vec-ref tp 0) 1)))\n", "(def tup-ref-param ((tp (tuple i64 str))) -> i64\n", "  (requires (and (>= (vec-ref tp 0) 0) (< (vec-ref tp 0) 100)))\n", "  (ensures (>= result 1))\n", "  (+ (vec-ref tp 0) 1))\n", "(def tup-ref-str ((tp (tuple i64 str))) -> str (vec-ref tp 1))\n", "(def tup-homog-dyn ((tp (tuple i64 i64)) (i i64)) -> i64\n", "  (requires (and (>= i 0) (< i 2)))\n", "  (vec-ref tp i))\n", "(def tup-nested () -> (tuple i64 (tuple i64 str)) (vec 1 (vec 2 \"z\")))\n", "(def tup-opt-slot ((flag bool)) -> (tuple (? i64) str) (vec (if flag 5 nil) \"a\"))\n", "(type FutI (future i64))\n", "(def async-bare ((f future)) -> future !actors f)\n", "(def async-typed ((f (future i64))) -> FutI !actors f)\n", "(def fn-empty-eff ((g (fn (i64) i64 ()))) -> (fn (i64) i64) g)\n", "(def fn-pure-eff ((g (fn (i64) i64 !pure))) -> (fn (i64) i64 ()) g)\n", "(def fn-io-eff ((g (fn (i64) i64 !io))) -> (fn (i64) i64 !io) g)\n", "(def fn-pure-to-io ((g (fn (i64) i64))) -> (fn (i64) i64 !io) g)\n", "(def (id-eff a !e) ((g (fn (a) a !e))) -> (fn (a) a !e) g)\n", "(def- (eff-order !e) ((g (fn (i64) i64 (!e !io)))) -> (fn (i64) i64 (!io !e)) g)\n", "(defun (run-eff a !e) ((g (fn (a) a !e)) (x a)) -> a !e x)\n", "(defun-local (run-io-eff a !e) ((g (fn (a) a (!io !e))) (x a)) -> a (!io !e) (print x) x)\n", "(def mk-adder () -> (fn (i64) i64)\n", "  (lambda ((x i64)) -> i64 (if (and (>= x -1000) (< x 1000)) (+ x 1) 0)))\n", "(def mk-id-lam () -> (fn (i64) i64) (lambda ((x i64)) x))\n", "(def mk-mixed-lam () -> (fn (i64 str) i64) (lambda ((x i64) y) -> i64 x))\n", "(def use-mixed-let () -> i64 (ensures (= result 1)) (let ((g (lambda ((x i64) y) -> i64 x))) 1))\n", "(def mk-thread-lam () -> (fn (i64) i64)\n", "  (lambda ((x i64)) -> i64 (if (and (>= x 0) (< x 100)) (->> x (+ 1)) 0)))\n", "(def pair-val ((x i64)) -> (values i64 str) (values x \"ok\"))\n", "(def use-bind-vc ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (bind ((n i64) (s str)) (pair-val x) (+ n 1)))\n", "(def use-mvlet-mixed ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 2)))\n", "  (mv-let (n (s str)) (pair-val x) (->> n (+ 2))))\n", "(def divmod-v ((a i64) (b i64)) -> (values i64 i64)\n", "  (requires (and (> b 0) (>= a 0) (< a 1000)))\n", "  (values (/ a b) (mod a b)))\n", "(def use-divmod ((a i64) (b i64)) -> i64\n", "  (requires (and (> b 0) (< b 100) (>= a 0) (< a 1000)))\n", "  (ensures (= result a))\n", "  (bind ((q i64) (r i64)) (divmod-v a b) (+ (* q b) r)))\n", "(def bind-opt-slot () -> i64\n", "  (ensures (= result 10))\n", "  (bind ((a i64) (b (? i64))) (values 10 nil) (if (null b) a (+ a b))))\n", "(def cond-opt-fall ((x i64)) -> ((? i64) (or (null result) (> result 0)))\n", "  (cond ((> x 0) x)))\n", "(module t7m\n", "  (export NumM wrap-m)\n", "  (type NumM i64)\n", "  (def (eff-m !e) ((g (fn (NumM) NumM !e)) (x NumM)) -> NumM !e x)\n", "  (def wrap-m ((x NumM)) -> (tuple (? NumM) str)\n", "    (bind ((a NumM) (s str)) (values x \"m\")\n", "      (let ((f (lambda ((z NumM)) -> NumM z))) (vec a s)))))\n", "(import t7m :as m7)\n", "(def use-m7 ((x m7/NumM)) -> i64\n", "  (ensures (= result 2))\n", "  (vec-len (m7/wrap-m x)))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def bad ((x ?)) -> i64 0)",
		"(def bad ((x (?))) -> i64 0)",
		"(def bad ((x (? i64 str))) -> i64 0)",
		"(def bad ((x (? !vec))) -> i64 0)",
		"(def bad ((x (? (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad ((x (? UV))) -> i64 0)",
		"(type ? i64)",
		"(def bad ((x (? i64))) -> i64 (+ x 1))",
		"(def bad ((x (? i64))) -> bool (< x 10))",
		"(def bad ((x (? i64))) -> i64 x)",
		"(def bad ((b bool)) -> (? i64) b)",
		"(def bad ((x (? i64))) -> i64 (if (null x) (+ x 1) 0))",
		"(def bad ((x (? i64))) -> i64 (cond ((null x) (+ x 1)) (t 0)))",
		"(def bad ((v i64-vec) (i (? i64))) -> i64 (i64-vec-ref v i))",
		"(def bad ((v (? i64-vec))) -> i64 (i64-vec-len v))",
		"(def bad ((tp (? (tuple i64 str)))) -> i64 (vec-ref tp 0))",
		"(def bad () -> (? i64) (+ 1152921504606846975 1))",
		"(def bad ((tp tuple)) -> i64 0)",
		"(def bad ((tp (tuple))) -> i64 0)",
		"(def bad ((tp (tuple i64 !vec))) -> i64 0)",
		"(def bad ((tp (tuple (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad ((tp (tuple i64 UV))) -> i64 0)",
		"(type tuple i64)",
		"(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp 2))",
		"(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp -1))",
		"(def bad ((tp (tuple i64 str)) (i i64)) -> i64 (requires (and (>= i 0) (< i 2))) (vec-ref tp i))",
		"(def bad ((tp (tuple i64 i64)) (i i64)) -> i64 (vec-ref tp i))",
		"(def bad () -> (tuple i64 str) (vec \"oops\" \"hi\"))",
		"(def bad () -> (tuple i64 str) #(\"oops\" \"hi\"))",
		"(def bad () -> (tuple i64 str) (vec 1))",
		"(def bad () -> (tuple i64 str) #(1 \"hi\" 3))",
		"(def bad ((tp (tuple i64 str))) -> i64 (ensures (= result 3)) (vec-len tp))",
		"(def bad () -> (tuple i64 str) (vec (+ 1152921504606846975 1) \"hi\"))",
		"(def bad-utd-tup ((v (vec i64))) -> (i64 (= result 0)) (bind ((tp (tuple i64 str))) (values (vec (vec-get-or v 0 0) \"hi\")) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
		"(def bad ((f future)) -> future f)",
		"(def bad ((f (future i64))) -> (future i64) f)",
		"(def bad ((f (? (future i64)))) -> i64 0)",
		"(def bad ((tp (tuple i64 (future str)))) -> i64 0)",
		"(def bad ((x i64)) -> i64 (force (future x)))",
		"(def bad ((x i64)) -> i64 (await (spawn-future x)))",
		"(def bad ((f (future))) -> i64 !actors 0)",
		"(def bad ((f (future i64 str))) -> i64 !actors 0)",
		"(def bad ((f (future !vec))) -> i64 !actors 0)",
		"(type UV (!vec i64)) (def bad ((f (future UV))) -> i64 !actors 0)",
		"(type future i64)",
		"(def bad ((g (fn (i64) i64 !e))) -> i64 0)",
		"(def bad ((g (fn (i64) i64 (!io !e)))) -> i64 0)",
		"(def bad ((x i64)) -> i64 !e x)",
		"(def (bad !e) ((g (fn (i64) i64 !other))) -> i64 0)",
		"(def (bad !e) ((x i64)) -> i64 !other x)",
		"(def bad ((g (fn (i64) i64 (!pure !io)))) -> i64 0)",
		"(def bad ((g (fn (i64) i64 (!pure)))) -> i64 0)",
		"(def bad ((g (fn (i64) i64 !vec))) -> i64 0)",
		"(def (bad !io) ((x i64)) -> i64 x)",
		"(def (bad !pure) ((x i64)) -> i64 x)",
		"(def (bad !vec) ((x i64)) -> i64 x)",
		"(def (bad !i64-vec) ((x i64)) -> i64 x)",
		"(def (bad !e !e) ((x i64)) -> i64 x)",
		"(def (bad !) ((x i64)) -> i64 x)",
		"(struct (S !io) (x i64))",
		"(data (D !vec) (Mk (x i64)))",
		"(type (Tz !e !e) (fn (i64) i64 !e))",
		"(def (bad !e) ((x !e)) -> !e x)",
		"(def bad ((g (fn (i64) i64 !io))) -> (fn (i64) i64) g)",
		"(def (bad !e) ((x i64)) -> i64 !e (ensures (= result x)) x)",
		"(def (ef !e) ((x i64)) -> i64 !e x) (def bad ((x i64)) -> i64 (ef x))",
		"(def bad () -> i64 (let ((g (lambda ((v !vec)) 0))) 0))",
		"(def bad () -> i64 (let ((g (lambda ((v (!vec i64))) -> i64 0))) 0))",
		"(type UV (!vec i64)) (def bad () -> i64 (let ((g (lambda ((v UV)) -> i64 0))) 0))",
		"(def bad () -> i64 !io (let ((g (lambda ((v !vec)) 0))) 0))",
		"(def bad () -> (fn (i64) str) (lambda ((x i64)) -> str x))",
		"(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (+ x 1)))",
		"(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (/ x 0)))",
		"(def bad () -> (fn (i64) i64) (lambda ((x i64) (x str)) -> i64 x))",
		"(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64))",
		"(def bad () -> i64 (let ((g (lambda ((f (future i64))) -> i64 0))) 0))",
		"(def bad () -> i64 (let ((g (lambda ((h (fn (i64) i64 !e))) -> i64 0))) 0))",
		"(def bad () -> (values) 0)",
		"(def bad () -> i64 (values))",
		"(def bad () -> (values i64 !vec) (values 1 nil))",
		"(def bad () -> i64 (bind ((v !vec)) (values nil) 0))",
		"(def bad () -> i64 (mv-let ((v (!vec i64))) (values nil) 0))",
		"(type UV (!vec i64)) (def bad () -> i64 (bind ((v UV)) (values 1) 0))",
		"(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a str) (b i64)) (pair-v 1) b))",
		"(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64)) (pair-v 1) a))",
		"(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (b str) (c i64)) (pair-v 1) a))",
		"(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (a str)) (pair-v 1) 0))",
		"(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (= result x)) (bind ((n i64) (s str)) (pair-v x) (+ n 1)))",
		"(def bad () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\"))",
		"(def bad ((x (values i64 i64))) -> i64 0)",
		"(struct SVal (x (values i64 i64)))",
		"(data DVal (MkV (x (values i64 i64))))",
		"(def bad ((x (? (values i64 i64)))) -> i64 0)",
		"(def bad ((x (tuple (values i64 i64)))) -> i64 0)",
		"(def bad ((x (vec (values i64 i64)))) -> i64 0)",
		"(def bad () -> i64 (bind ((a (values i64 i64))) (values 1) 0))",
		"(def bad () -> i64 (let ((g (lambda ((x (values i64 i64))) 0))) 0))",
		"(type PR (values i64 i64)) (def bad ((x PR)) -> i64 0)",
		"(type PR (values i64 i64)) (struct SPR (x PR))",
		"(def bad () -> i64 (let ((p (values 1 42))) 0))",
		"(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (let ((p (pair-ii x))) 0))",
		"(def (id a) ((x a)) -> a x) (def bad () -> i64 (bind (a b) (id (values 1 42)) a))",
		"(def (id a) ((x a)) -> a x) (def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind (a b) (id (pair-ii x)) a))",
		"(def bad () -> i64 (match (values 1 42) (_ 0)))",
		"(def bad () -> i64 (case (values 1 42) (else 0)))",
		"(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind ((a i64) (b i64)) (values (pair-ii x) 1) (+ a b)))",
		"(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> (values i64 i64) (values (pair-ii x)))",
		"(def bad ((x i64)) -> (values i64 i64) (ensures (= 1 1)) (values x 42))",
		"(def c2-f1 ((tp (tuple i64 str))) -> (i64 (= result 0)) (if (> (vec-ref tp 0) 1152921504606846975) 1 0))",
		"(def c2-f2 ((tp (tuple i64 str))) -> (i64 (= result 1)) (if (equal (vec-ref tp 0) (vec-ref tp 0)) 1 0))",
		"(def c2-f3 ((tp (tuple i64 str))) -> i64 (fx+ (vec-ref tp 0) 0))",
		"(def c2-f4 ((tp (tuple (tuple i64 i64) str))) -> i64 (vec-len (vec-ref tp 0)))",
		"(def c2-f5 ((tp (tuple i64 i64)) (i i64)) -> (i64 (= result 0)) (requires (and (>= i 0) (< i 2))) (if (> (vec-ref tp i) 1152921504606846975) 1 0))",
		"(def take-t ((tp (tuple i64 str))) -> i64 (vec-len tp)) (def c2-ex-call ((v (vec i64))) -> i64 (take-t (vec (vec-get-or v 0 0) \"hi\")))",
		"(def c2-ex-ret ((v (vec i64))) -> (tuple i64 str) (vec (vec-get-or v 0 0) \"hi\"))",
		"(def c2-ex-ens ((tp (tuple i64 str))) -> (tuple i64 str) (ensures (equal (vec-ref result 0) (vec-ref result 0))) tp)",
		"(struct STup (tp (tuple i64 str))) (def c2-ex-struct-mk ((v (vec i64))) -> STup (make-STup (vec (vec-get-or v 0 0) \"hi\")))",
		"(struct STup (tp (tuple i64 str))) (def c2-ex-struct-get ((s STup)) -> i64 (vec-len (STup-tp s)))",
		"(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-ovf () -> i64 (take-opt (+ 1152921504606846975 1)))",
		"(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-utd-arg ((v (vec i64))) -> i64 (take-opt (vec-get-or v 0 0)))",
		"(def c3-utd-ret ((v (vec i64))) -> (? i64) (vec-get-or v 0 0))",
		"(def c3-utd-lam ((v (vec i64))) -> (fn () (? i64)) (lambda () -> (? i64) (vec-get-or v 0 0)))",
		"(struct SOpt (x (? i64))) (def c3-struct-ovf () -> SOpt (make-SOpt (+ 1152921504606846975 1)))",
		"(def c4-def () -> (values i64) (+ 1152921504606846975 1))",
		"(def c4-def-v () -> (values i64) (values (+ 1152921504606846975 1)))",
		"(def c4-lam () -> (fn () (values i64)) (lambda () -> (values i64) (+ 1152921504606846975 1)))",
		"(def c4-opt () -> (values (? i64)) (+ 1152921504606846975 1))",
		"(def c5-lam-exp () -> (fn () (values i64 str)) (lambda () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\")))",
		"(def c5-lam-inf () -> i64 (let ((g (lambda () (values (+ 1152921504606846975 1) 0)))) 0))",
		"(def c5-lam-opt () -> (fn () (values (? i64) str)) (lambda () -> (values (? i64) str) (values (+ 1152921504606846975 1) \"a\")))",
		"(def (id-mv a) ((x a)) -> (values a i64) (values x 0)) (def c6-mv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (id-mv (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
		"(def (rmv a) ((n i64) (x a)) -> (values a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values x 0) (rmv (- n 1) x))) (def c6-rmv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (rmv 1 (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
		"(def (id-opt a) ((x a)) -> (? a) x) (def c6-opt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (id-opt (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
		"(def (ropt a) ((n i64) (x a)) -> (? a) (requires (>= n 0)) (decreases n) (if (= n 0) x (ropt (- n 1) x))) (def c6-ropt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (ropt 1 (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
		"(def (id-tup a) ((x a)) -> (tuple a i64) (vec x 0)) (def c6-tup ((v (vec i64))) -> (i64 (= result 0)) (let ((tp (id-tup (vec-get-or v 0 0)))) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
		"(def (rtup a) ((n i64) (x a)) -> (tuple a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (vec x 0) (rtup (- n 1) x))) (def c6-rtup ((v (vec i64))) -> (i64 (= result 2)) (vec-len (rtup 1 (vec-get-or v 0 0))))",
		"(def h1-bool () -> i64 (let ((g (lambda ((b bool)) b))) 0))",
		"(def h1-int () -> i64 (let ((g (lambda ((v (vec i64))) (vec-get-or v 0 0)))) 0))",
		"(def h1-mv () -> i64 (let ((g (lambda ((v (vec i64))) (values (vec-get-or v 0 0) 0)))) 0))",
		"(def h2-ret ((b (? bool))) -> (? bool) b)",
		"(def h2-eq ((b (? bool))) -> (i64 (= result 1)) (if (null b) 1 (if (eq b t) 1 (if b 0 1))))",
		"(struct SB (flag (? bool))) (def h2-st-ret ((s SB)) -> (? bool) (SB-flag s))",
		"(struct SB (flag (? bool))) (def h2-st-eq ((s SB)) -> (i64 (= result 1)) (let ((f (SB-flag s))) (if (null f) 1 (if (eq f t) 1 (if f 0 1)))))",
		"(struct SFut (f (future i64))) (def h3-s ((s SFut)) -> SFut s)",
		"(struct SFut (f (future i64))) (struct OuterF (s SFut)) (def h3-nested ((o OuterF)) -> OuterF o)",
		"(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-d ((d DFut)) -> DFut d)",
		"(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-ctor () -> i64 (let ((d (DFNone))) 0))",
		"(module m2sh (def bad () -> i64 (let ((lambda 1)) (lambda 2))))",
		"(module m2sh2 (def bad () -> i64 (let ((bind 1)) (bind 2))))",
		"(def m3-pure-bare () -> i64 (let ((g (lambda ((x i64)) -> !vec x))) 0))",
		"(def m3-pure-param () -> i64 (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
		"(type UV (!vec i64)) (def m3-pure-alias () -> i64 (let ((g (lambda ((x i64)) -> UV x))) 0))",
		"(def m3-eff-bare () -> i64 !io (let ((g (lambda ((x i64)) -> !vec x))) 0))",
		"(def m3-eff-param () -> i64 !io (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
		"(type UV (!vec i64)) (def m3-eff-alias () -> i64 !io (let ((g (lambda ((x i64)) -> UV x))) 0))",
		"(def launder-v1 ((v (vec i64))) -> (values i64) (vec-get-or v 0 0)) (def bad-v1 ((v (vec i64))) -> (i64 (= result 0)) (if (> (launder-v1 v) 1152921504606846975) 1 0))",
		"(def launder-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (launder-mv (- n 1) v))) (def bad-mv ((v (vec i64))) -> (i64 (= result 0)) (bind ((x i64) (y i64)) (launder-mv 0 v) (if (> x 1152921504606846975) 1 0)))",
		"(def bad-lam-unann-param () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))",
		"(def bad-lam-unann-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	eqM1 := xanVerifyOptEquiv(
		"(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fx* x 2))",
		"(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fxshl x 1))",
	)
	ok := alAnd(
		alHead(okR),
		func() any {
			return alAnd(alHead(badR), func() any { return alHead(eqM1) })
		},
	)
	return xanStReport(
		"t7-types-values-nullable-tuple-lambda-eff",
		ok,
		func() any {
			if alTruthy(ok) {
				v := alTail(okR)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " vcs=", alStr(alAt(v, 3)), " rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)), " equiv_m1=ok")
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alTail(okR))
			} else if (alHead(eqM1) == nil) {
				return alCat("M1 equiv failed: ", alTail(eqM1))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Round-6 soundness & regression suite: intra-clause `(or ...)` V-05 bypass rejection, exact impure op names
// (`Node` ADT variant), n-ary subtraction, `(pair A B)` cons, bidirectional `if` ADT inference, empty `case` keys,
// `cond`/`case` list fallthrough, and multi-field nested `(or ...)` ADT exhaustiveness.
// !caps: (!io !try)
func xanStR6SoundnessAndRegressions() any {
	okSrc := alCat("(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(def tree-leaf-p ((t0 (Tree i64))) -> i64 (ensures (or (= result 0) (= result 1))) (match t0 ((Leaf _) 1) ((Node _ _) 0)))\n", "(type IntOp (fn (i64) i64))\n", "(type BinOp (fn (i64 i64) i64))\n", "(def keep-pair-fn ((f IntOp) (g BinOp)) -> (pair IntOp BinOp) (cons f g))\n", "(def cond-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (cond ((> x 0) (list x))))\n", "(def case-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (case x (1 (list x)) (() (list 9))))\n", "(data (OptR6 a) (NoneR6) (SomeR6 (v a)))\n", "(def phantom-let ((x i64)) -> (OptR6 i64) (let ((o (if (> x 0) (NoneR6) (SomeR6 x)))) o))\n", "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n", "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n", "(def wrap-score ((w WrapR6)) -> i64 (ensures (and (>= result 0) (<= result 2)))\n", "  (match w ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2) ((WrR6 (or RedR6 GreenR6) _) 1) ((WrR6 BlueR6 _) 0)))\n", "(def sub3 ((a i64) (b i64) (c i64)) -> i64\n", "  (requires (and (>= a 0) (<= a 100) (>= b 0) (<= b 100) (>= c 0) (<= c 100)))\n", "  (ensures (= result (- (- a b) c))) (- a b c))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
		"(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
		"(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
		"(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
		"(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"r6-soundness-and-regressions",
		ok,
		func() any {
			if alTruthy(ok) {
				v := alTail(okR)
				return alCat("defuns=", alStr(alAt(v, 0)), " specs=", alStr(alAt(v, 1)), " rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)))
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alStr(alTail(okR)))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Verify typed let/let*/par-let bindings (plain, !unique, with-arena, aliased, and module-qualified) and reject invalid let types.
// !caps: (!io !try)
func xanStTypedLets() any {
	okSrc := alCat("(type Pos i64)\n", "(def (typed-id a) ((x a)) -> a (let (((y a) x)) y))\n", "(def typed-let-any () -> i64 (let (((unused any) (typed-id 1))) 0))\n", "(module tm\n", "  (export wrap-id Box)\n", "  (struct Box (v i64))\n", "  (def wrap-id ((n i64 (>= n 0))) -> (i64 (>= result 0))\n", "    (let (((a i64) n)) a)))\n", "(module tm2\n", "  (import tm)\n", "  (export gid gid-imp)\n", "  (struct a (x i64))\n", "  (def (gid a) ((v a)) -> a\n", "    (let (((y a) v)) y))\n", "  (def (gid-imp Box) ((v Box)) -> Box\n", "    (if t (let* (((y Box) v)) y) v)))\n", "(import tm)\n", "(import tm2)\n", "(def typed-let-mod-gen ((n i64)) -> (i64 (= result n))\n", "  (gid-imp (gid n)))\n", "(def typed-let-i64 ((n i64 (and (>= n 0) (<= n 1000)))) -> (i64 (>= result 1))\n", "  (let (((a Pos) (+ n 1)))\n", "    (let* (((b i64) (+ a 1)))\n", "      (par-let (((c i64) a) ((d i64) b))\n", "        (+ (wrap-id c) (- d b))))))\n", "(def arena-typed-let ((n i64 (and (>= n 1) (<= n 1024)))) -> (i64 (= result n))\n", "  (with-arena\n", "    (let* (((v0 !i64-vec) (i64-vec-make n 0))\n", "           ((v1 !i64-vec) (i64-vec-set v0 0 42)))\n", "      (i64-vec-len v1))))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def f () (let (((x i64) \"bad\")) 0))",
		"(def f () -> i64 (let (((x i64) \"bad\")) 0))",
		"(def f () -> i64 (let* (((x i64) 1) ((x str) x)) 0))",
		"(def f () -> i64 (par-let (((x i64) 1) ((y str) 2)) x))",
		"(def f ((n i64)) -> i64 (let (((x NoSuchType) n)) x))",
		"(def f ((v (vec i64))) -> i64 (let (((x (!vec !vec)) v)) 0))",
		"(def f ((n i64)) -> i64 (let (((x i64 extra) n)) x))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	ok := alAnd(alHead(okR), func() any { return alHead(badR) })
	return xanStReport(
		"typed-let-bindings",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("typed let/let*/par-let/!unique/with-arena proved, invalid let types and RHS mismatches rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)))
			} else if (alHead(okR) == nil) {
				return alCat("valid typed-let suite failed: ", alStr(alTail(okR)))
			} else {
				return alTail(badR)
			}
		}(),
	)
}

// Verify Wave-8 verifier bug fixes: unguarded def (values ...), bare lambda params, unannotated lambda returns,
// effectful typed-let auditing, T7 --equiv-orig (values/tuple/fn/!e), and (? T) cond/and/or narrowing.
// !caps: (!io !try)
func xanStW8BugFixes() any {
	okSrc := alCat("(def good-1v ((x i64)) -> (values i64) (requires (< x 100)) (values (+ x 1)))\n", "(def good-mv ((x i64)) -> (values i64 str) (values x \"ok\"))\n", "(def good-lam-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))\n", "(def mk-typed () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))\n", "(def mk-valid-unann () -> (fn (i64) i64) (lambda ((x i64)) (fx+ x 0)))\n", "(def eff-shadow () -> i64 !io (let (((lambda (fn (i64) i64)) (lambda ((z i64)) -> i64 z))) (lambda 2)))\n", "(def f-cond-opt ((x i64)) -> (? i64) (cond ((> x 0) x)))\n", "(def f-and-val ((x (? i64))) -> bool (and (not (null x)) (> x 0)))\n", "(def f-or-val ((x (? i64))) -> bool (or (null x) (> x 0)))\n", "(def f-or-cond ((x (? i64))) -> i64 (if (or (null x) (> x 0)) 1 0))\n", "(def f-or-else ((x (? i64)) (y (? i64))) -> i64 (if (or (null x) (null y)) 0 (if (and (< x 100) (< y 100) (> x -100) (> y -100)) (+ x y) 0)))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def prove-false-1v ((v (vec i64))) -> (values i64) (ensures (<= result 1152921504606846975)) (values (vec-get-or v 0 0)))",
		"(def rec-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (rec-mv (- n 1) v)))",
		"(def bad-def-mv ((v (vec i64))) -> (values i64 str) (values (vec-get-or v 0 0) \"ok\"))",
		"(def mk-bad () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))",
		"(def mk-bad-fx () -> (fn (i64) i64) (lambda (x) -> i64 (fx+ x 0)))",
		"(def mk-bad-tup () -> (fn ((tuple i64 str)) i64) (lambda (tp) -> i64 (if (= (vec-len tp) 2) 0 (/ 1 0))))",
		"(def mk-bad-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))",
		"(def mk-bad-ret-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () (values (vec-get-or v 0 0) 0)))",
		"(def eff-bad () -> i64 !io (let (((x i64) (lambda ((v !vec)) -> !vec v))) 0))",
		"(def eff-bad-star () -> i64 !io (let* (((x i64) 1) ((y i64) (lambda ((v !vec)) -> i64 0))) 0))",
		"(def bad-opt-bool ((b (? bool))) -> bool (and (not (null b)) (equal b t)))",
		"(def bad-shadow-null ((x (? i64))) -> bool (let ((null (lambda ((z (? i64))) -> bool nil))) (and (not (null x)) (> x 0))))",
		"(def bad-or-bool ((b (? bool))) -> bool (or (null b) (equal b t)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	eq1 := xanVerifyOptEquiv(
		"(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))",
		"(def f-val ((n i64)) -> (values i64 str) (values n \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"ok\"))",
	)
	eq2 := xanVerifyOptEquiv(
		"(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))",
		"(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 n))",
	)
	eq3 := xanVerifyOptEquiv(
		"(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))",
		"(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e n)",
	)
	eqBad1 := xanVerifyOptEquiv(
		"(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))",
		"(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 1) \"ok\"))",
	)
	eqBad2 := xanVerifyOptEquiv(
		"(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))",
		"(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"bad\"))",
	)
	eqBad3 := xanVerifyOptEquiv(
		"(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))",
		"(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 1)))",
	)
	eqBad4 := xanVerifyOptEquiv(
		"(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))",
		"(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 1))",
	)
	eqBad5 := xanVerifyOptEquiv(
		"(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g (fx+ n 0)))",
		"(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g n))",
	)
	eqBad6 := xanVerifyOptEquiv(
		"(type Foo i64)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 0))",
		"(type Foo any)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))",
	)
	eqOk := alAnd(
		alHead(eq1),
		func() any {
			return alAnd(
				alHead(eq2),
				func() any {
					return alAnd(
						alHead(eq3),
						func() any {
							return ((alHead(eqBad1) == nil) &&
								(alHead(eqBad2) == nil) &&
								(alHead(eqBad3) == nil) &&
								(alHead(eqBad4) == nil) &&
								(alHead(eqBad5) == nil) &&
								(alHead(eqBad6) == nil))
						},
					)
				},
			)
		},
	)
	ok := alAnd(alHead(okR), func() any { return alAnd(alHead(badR), func() any { return eqOk }) })
	return xanStReport(
		"w8-bug-fixes",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("positive=ok rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)), " equiv_valid=3/3 equiv_bad_rejected=6/6")
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alStr(alTail(okR)))
			} else if (alHead(badR) == nil) {
				return alTail(badR)
			} else if (alHead(eq1) == nil) {
				return alCat("eq1 failed: ", alStr(alTail(eq1)))
			} else if (alHead(eq2) == nil) {
				return alCat("eq2 failed: ", alStr(alTail(eq2)))
			} else if (alHead(eq3) == nil) {
				return alCat("eq3 failed: ", alStr(alTail(eq3)))
			} else {
				return "an invalid T7 equivalence was unexpectedly accepted"
			}
		}(),
	)
}

// Test 18: Wave-T9A (pid M), (or T1 T2 ...) unions + flow-sensitive narrowing, and &rest (xs (list T)) validation.
// !caps: (!io !try)
func xanStT9aUnionsPidRest() any {
	okSrc := alCat("(type IntPid (pid i64))\n", "(type (BoxPid m) (pid m))\n", "(struct Worker (w (pid i64)) (id i64))\n", "(data Target (TNone) (TWorker (wp (pid i64))))\n", "(def pid-id ((p (pid i64))) -> IntPid p)\n", "(def pid-opt ((p (? (pid i64)))) -> (? (pid i64)) (if (null p) nil p))\n", "(def pid-union-msg ((p (pid (or i64 str)))) -> (pid (or str i64)) p)\n", "(def pid-list-msg ((p (pid (list i64)))) -> (pid (list i64)) p)\n", "(def (pid-poly m) ((p (pid m))) -> (BoxPid m) p)\n", "(def pid-let-bind ((p (pid i64))) -> (pid i64)\n", "  (let (((q (pid i64)) p))\n", "    (bind ((r (pid i64)) (n i64)) (values q 1) r)))\n", "(def pid-lam () -> (fn ((pid i64)) (pid i64))\n", "  (lambda ((p (pid i64))) -> (pid i64) p))\n", "(def pid-struct ((p (pid i64))) -> i64\n", "  (ensures (= result 7))\n", "  (let ((wk (make-worker p 7))) (worker-id wk)))\n", "(def pid-data ((tgt Target)) -> i64\n", "  (match tgt (TNone 0) ((TWorker p) 1)))\n", "(def pid-narrow ((x (or (pid i64) i64))) -> i64\n", "  (if (pidp x) 1 (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def pid-opt-narrow ((x (? (pid i64)))) -> i64\n", "  (if (pidp x) 1 (if (null x) 0 (/ 1 0))))\n", "(type Atom (or i64 str sym))\n", "(type (Either a b) (or a b))\n", "(type (Maybe a) (or a nil))\n", "(type FlatU (or i64 (or str sym)))\n", "(type CollI (or i64 i64))\n", "(type CollInt (or i64 int))\n", "(struct Cell (v (or i64 str)))\n", "(data UBox (UVal (v (or i64 str))))\n", "(def u-from-int ((n i64)) -> (or i64 str) n)\n", "(def u-from-str ((s str)) -> (or i64 str) s)\n", "(def u-reorder ((x (or i64 str))) -> (or str i64) x)\n", "(def u-flat ((x FlatU)) -> Atom x)\n", "(def u-widen ((x (or i64 str))) -> Atom x)\n", "(def u-collapse-i ((x CollI) (y CollInt)) -> i64\n", "  (requires (and (>= x 0) (< x 100) (>= y 0) (< y 100)))\n", "  (ensures (= result (+ x y)))\n", "  (+ x y))\n", "(def u-maybe-opt ((x (Maybe i64))) -> (? i64) x)\n", "(def u-opt-maybe ((x (? i64))) -> (or nil i64) x)\n", "(def u-opt-union ((x (or (? i64) str))) -> (? (or i64 str)) x)\n", "(def u-nil-union ((x (or i64 str nil))) -> (or (? i64) str) x)\n", "(def u-let-bind ((x (or i64 str))) -> (or i64 str)\n", "  (let (((y (or i64 str)) x))\n", "    (bind ((z (or i64 str)) (k i64)) (values y 1) z)))\n", "(def u-lam () -> (fn ((or i64 str)) i64)\n", "  (lambda ((x (or i64 str))) -> i64 (if (stringp x) (len x) 0)))\n", "(def u-struct-data ((x (or i64 str))) -> i64\n", "  (let ((c (make-cell x)) (b (UVal x)))\n", "    (match b ((UVal v) 1))))\n", "(def n-if-num ((x (or i64 str))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (numberp x)\n", "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)\n", "    (len x)))\n", "(def n-if-str ((x (or i64 str))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (stringp x)\n", "    (len x)\n", "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-if-not ((x (or i64 str))) -> i64\n", "  (if (not (numberp x)) (len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-if-sym ((x (or i64 sym))) -> i64\n", "  (if (symbolp x)\n", "    (if (eq x 'ok) 1 2)\n", "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-cond-tri ((x Atom)) -> i64\n", "  (ensures (>= result 0))\n", "  (cond\n", "    ((numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0))\n", "    ((stringp x) (len x))\n", "    ((symbolp x) (if (eq x 'a) 1 2))\n", "    (t (/ 1 0))))\n", "(def n-and-chain ((x Atom)) -> bool\n", "  (and (not (stringp x)) (not (symbolp x)) (> x 0)))\n", "(def n-or-demorgan ((x Atom)) -> bool\n", "  (or (stringp x) (symbolp x) (> x 0)))\n", "(def n-or-not ((x (or i64 str))) -> bool\n", "  (or (not (numberp x)) (> x 0)))\n", "(def n-opt-union-null ((x (or i64 str nil))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (null x)\n", "    0\n", "    (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x))))\n", "(def n-opt-union-direct ((x (or i64 str nil))) -> i64\n", "  (ensures (>= result 0))\n", "  (cond\n", "    ((numberp x) 1)\n", "    ((stringp x) (len x))\n", "    ((null x) 0)\n", "    (t (/ 1 0))))\n", "(def n-pair-int ((x (or (pair i64 str) i64))) -> i64\n", "  (if (pairp x) 1 (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-list-str ((x (or (list i64) str))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (pairp x) (len x) (if (stringp x) (len x) (len x))))\n", "(def n-vec-int ((x (or (vec i64) i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (vecp x) (vec-len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-i64vec-int ((x (or i64-vec i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (i64-vecp x) (i64-vec-len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n", "(def n-req-narrow ((x (or i64 str))) -> i64\n", "  (requires (and (numberp x) (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (+ x 1))\n", "(def n-either ((x (Either i64 str))) -> i64\n", "  (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x)))\n", "(type IntList (list i64))\n", "(def rest-typed ((tag str) &rest (xs (list i64))) -> i64 !io (print tag) 0)\n", "(def rest-only (&rest (xs (list str))) -> i64 !io 0)\n", "(def rest-alias ((a i64) &rest (xs IntList)) -> i64 !io a)\n", "(def rest-bare-list (&rest (xs list)) -> i64 !io 0)\n", "(def rest-untyped (a &rest xs) !io a)\n", "(def rest-lam-eff () -> i64 !io\n", "  (let ((f (lambda ((a i64) &rest (xs (list str))) -> i64 a))) 0))\n", "(def rest-syn-or (&rest (xs (or (list i64) (list int)))) -> i64 !io 0)\n", "(def (pid-eff-or !e) ((p (pid (or (fn (i64) i64 !e) i64)))) -> (pid (or (fn (i64) i64 !e) i64)) !e p)\n", "(def (list-eff-or !e) ((xs (list (or (fn (i64) i64 !e) i64)))) -> (list (or (fn (i64) i64 !e) i64)) xs)\n", "(module t9am\n", "  (export Msg MsgPid MBox handle-msg log-msgs box-or pid-ref-or)\n", "  (type Msg (or i64 str))\n", "  (type MsgPid (pid Msg))\n", "  (struct (MBox a) (v a))\n", "  (def m-ok () -> bool t)\n", "  (def box-or ((msg (MBox (or Msg str)))) -> (MBox (or Msg str)) msg)\n", "  (def pid-ref-or ((p pid)) -> (pid (or (m-ok) (= 1 1))) p)\n", "  (def handle-msg ((m Msg)) -> i64\n", "    (ensures (>= result 0))\n", "    (if (stringp m) (len m) (if (and (>= m 0) (< m 100)) (+ m 1) 0)))\n", "  (def log-msgs ((p MsgPid) &rest (ms (list Msg))) -> i64 !io 0))\n", "(import t9am :as m9)\n", "(def use-m9 ((m m9/Msg) (p m9/MsgPid)) -> i64\n", "  (ensures (>= result 0))\n", "  (m9/handle-msg m))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(def bad ((p (pid))) -> i64 0)",
		"(def bad ((p (pid i64 str))) -> i64 0)",
		"(def bad ((p (pid !vec))) -> i64 0)",
		"(def bad ((p (pid (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad ((p (pid UV))) -> i64 0)",
		"(def bad ((p (pid nil))) -> i64 0)",
		"(def bad ((p (pid (values i64 str)))) -> i64 0)",
		"(def bad ((p (pid i64))) -> (pid str) p)",
		"(def bad ((p (pid i64))) -> i64 (send p 1))",
		"(def bad () -> i64 (recv))",
		"(def bad () -> i64 (recv-timeout 10))",
		"(def bad () -> (pid i64) (self))",
		"(def bad () -> (pid i64) (make-pid 1 2))",
		"(def bad ((p (pid i64))) -> i64 (monitor p))",
		"(def bad () -> i64 (spawn (lambda () 0) nil))",
		"(def bad () -> i64 (recv-match (x x)))",
		"(def bad ((x (or))) -> i64 0)",
		"(def bad ((x (or i64))) -> i64 0)",
		"(def bad ((x (or nil))) -> i64 0)",
		"(def bad ((x (or nil nil))) -> i64 0)",
		"(def bad ((x (or i64 !vec))) -> i64 0)",
		"(def bad ((x (or i64 (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad ((x (or i64 UV))) -> i64 0)",
		"(type UV (!vec i64)) (def bad ((x (or UV UV))) -> i64 0)",
		"(type or i64)",
		"(def bad ((x (or i64 any))) -> (or i64 any) x)",
		"(def bad ((x (or i64 any))) -> i64 (if (numberp x) (fx+ x 0) 0))",
		"(def bad ((x (or i64 (values i64 str)))) -> i64 0)",
		"(def bad () -> (or i64 str) (+ 1152921504606846975 1))",
		"(def bad () -> (or i64 str) nil)",
		"(def bad ((x (or i64 str))) -> i64 (+ x 1))",
		"(def bad ((x (or i64 str))) -> i64 (len x))",
		"(def bad ((x (or i64 str))) -> bool (< x 10))",
		"(def bad ((x (or i64 str))) -> i64 x)",
		"(def bad ((x (or i64 str))) -> bool (if x t nil))",
		"(def bad ((x (or i64 str))) -> bool (equal x 1))",
		"(def bad ((x (or i64 str))) -> i64 (if (numberp x) (len x) 0))",
		"(def bad ((x (or i64 str))) -> i64 (if (stringp x) 0 (len x)))",
		"(def bad ((x (or i64 str sym))) -> i64 (if (stringp x) (len x) (+ x 1)))",
		"(def bad ((x (or (vec i64) (pvec i64)))) -> i64 (if (vecp x) (vec-len x) 0))",
		"(def bad ((x (or (list i64) str))) -> i64 (if (pairp x) 0 (len x)))",
		"(def bad ((x (or bool i64))) -> bool (and (not (numberp x)) (equal x t)))",
		"(def bad ((x (or bool i64))) -> i64 (if (numberp x) (fx+ x 0) 0))",
		"(def bad ((v (vec (or i64 str)))) -> i64 (requires (> (len v) 0)) (let ((x (vec-ref v 0))) (if (symbolp x) (/ 1 0) 0)))",
		"(def bad ((x (or i64 str))) -> bool (let ((numberp (lambda ((z (or i64 str))) -> bool t))) (and (numberp x) (> x 0))))",
		"(def bad ((a i64)) -> i64 (let ((x (= a 0))) (if (symbolp x) (/ 1 0) 0)))",
		"(def bad () -> i64 (if (symbolp t) (/ 1 0) 0))",
		"(def bad () -> bool (ensures (not (symbolp result))) t)",
		"(def bad ((a i64)) -> i64 (bind ((x (or bool i64)) (y i64)) (values (= a 0) 1) (if (symbolp x) (/ 1 0) 0)))",
		"(def bad ((x (or i64 str))) -> i64 (let ((r (or (numberp x) (len x)))) (if (symbolp r) (/ 1 0) 0)))",
		"(def bad ((m (map str (or i64 str)))) -> i64 (let ((v (map-get-or m \"k\" (+ 1152921504606846975 1)))) 0))",
		"(def __xa_recv_mbox_raw () -> i64 0)",
		"(def bad ((a i64) &rest (xs (list i64))) -> i64 a)",
		"(def bad (a &rest xs) a)",
		"(def bad () -> i64 (let ((f (lambda ((a i64) &rest (xs (list i64))) -> i64 a))) 0))",
		"(def bad (a &rest) !io a)",
		"(def bad (a &rest xs ys) !io a)",
		"(def bad (&rest &rest) !io 0)",
		"(def bad ((a i64) &rest (a (list i64))) -> i64 !io a)",
		"(def bad (&rest (xs i64)) -> i64 !io 0)",
		"(def bad (&rest (xs (vec i64))) -> i64 !io 0)",
		"(def bad (&rest (xs (? (list i64)))) -> i64 !io 0)",
		"(def bad (&rest (xs (list !vec))) -> i64 !io 0)",
		"(type UV (!vec i64)) (def bad (&rest (xs (list UV))) -> i64 !io 0)",
		"(def bad () -> i64 !io (let ((f (lambda (&rest (xs i64)) -> i64 0))) 0))",
		"(def bad () -> i64 (let ((&rest 1)) 0))",
		"(def bad () -> i64 (let (((&rest i64) 1)) 0))",
		"(def bad () -> i64 (let* ((&rest 1)) 0))",
		"(def bad () -> i64 (par-let (((&rest i64) 1)) 0))",
		"(module mrest (def bad () -> i64 (let ((&rest 1)) 0)))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	eq1 := xanVerifyOptEquiv(
		"(def f ((x (or i64 (or str sym)))) -> (or i64 str sym) x)",
		"(def f ((x (or i64 str sym))) -> (or (or i64 str) sym) x)",
	)
	eq2 := xanVerifyOptEquiv(
		"(def f ((x (or i64 nil))) -> (or nil i64) (if (null x) nil x))",
		"(def f ((x (? i64))) -> (? i64) (if (null x) nil x))",
	)
	eq3 := xanVerifyOptEquiv(
		"(def f ((x (or i64 i64))) -> i64 (requires (and (>= x 0) (< x 100))) (+ x 0))",
		"(def f ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) x)",
	)
	eq4 := xanVerifyOptEquiv(
		"(def f ((x (or i64 str))) -> i64 (if (numberp x) (fx+ x 0) (len x)))",
		"(def f ((x (or i64 str))) -> i64 (if (stringp x) (len x) x))",
	)
	eq5 := xanVerifyOptEquiv("(def f ((x (or i64 int))) -> i64 x)", "(def f ((x i64)) -> i64 x)")
	eqBad1 := xanVerifyOptEquiv(
		"(def f ((x (or i64 str))) -> (or i64 str) x)",
		"(def f ((x (or i64 sym))) -> (or i64 sym) x)",
	)
	eqBad2 := xanVerifyOptEquiv(
		"(def f ((x (or i64 str))) -> i64 (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 0) 0) (len x)))",
		"(def f ((x (or i64 str))) -> i64 (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x)))",
	)
	eqBad3 := xanVerifyOptEquiv(
		"(def f ((p (pid i64))) -> (pid i64) p)",
		"(def f ((p (pid str))) -> (pid str) p)",
	)
	eqBad4 := xanVerifyOptEquiv(
		"(def f ((xs (list i64))) -> i64 !io 0)",
		"(def f (&rest (xs (list i64))) -> i64 !io 0)",
	)
	eqBad5 := xanVerifyOptEquiv(
		"(def f ((a i64)) -> i64 (if (symbolp (= a 0)) 1 0))",
		"(def f ((a i64)) -> i64 0)",
	)
	eqOk := alAnd(
		alHead(eq1),
		func() any {
			return alAnd(
				alHead(eq2),
				func() any {
					return alAnd(
						alHead(eq3),
						func() any {
							return alAnd(
								alHead(eq4),
								func() any {
									return alAnd(
										alHead(eq5),
										func() any {
											return ((alHead(eqBad1) == nil) &&
												(alHead(eqBad2) == nil) &&
												(alHead(eqBad3) == nil) &&
												(alHead(eqBad4) == nil) &&
												(alHead(eqBad5) == nil))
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
	ok := alAnd(alHead(okR), func() any { return alAnd(alHead(badR), func() any { return eqOk }) })
	return xanStReport(
		"t9a-unions-pid-rest",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("positive=ok rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)), " equiv_valid=5/5 equiv_bad_rejected=5/5")
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alStr(alTail(okR)))
			} else if (alHead(badR) == nil) {
				return alTail(badR)
			} else if (alHead(eq1) == nil) {
				return alCat("eq1 failed: ", alStr(alTail(eq1)))
			} else if (alHead(eq2) == nil) {
				return alCat("eq2 failed: ", alStr(alTail(eq2)))
			} else if (alHead(eq3) == nil) {
				return alCat("eq3 failed: ", alStr(alTail(eq3)))
			} else if (alHead(eq4) == nil) {
				return alCat("eq4 failed: ", alStr(alTail(eq4)))
			} else if (alHead(eq5) == nil) {
				return alCat("eq5 failed: ", alStr(alTail(eq5)))
			} else {
				return "an invalid T9A equivalence was unexpectedly accepted"
			}
		}(),
	)
}

// Test 19: Wave-T9B effect-parameterized struct/data/type headers and length-indexed vectors, proving bounds
// obligations discharge from the injected length invariant alone and that every unmodelled form fails closed.
// !caps: (!io !try)
func xanStT9bEffDataAndLenVecs() any {
	okSrc := alCat("(type (Handler !e) (fn (i64) i64 !e))\n", "(type Vec4 (i64-vec 4))\n", "(struct (Router !e) (handler (fn (i64) i64 !e)) (tag i64))\n", "(struct (Slot a !e) (h (fn (a) a !e)) (n i64))\n", "(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !e))))\n", "(def (r-tag !e) ((r (Router !e))) -> i64 (ensures (= result (Router-tag r))) (Router-tag r))\n", "(def r-tag-io ((r (Router !io))) -> i64 (Router-tag r))\n", "(def r-tag-pure ((r (Router ()))) -> i64 (Router-tag r))\n", "(def (r-mk !e) ((h (Handler !e))) -> (Router !e) (make-Router h 7))\n", "(def (p-mk !e) () -> (Pipe i64 !e) (PNone))\n", "(def h-io ((h (Handler !io))) -> i64 1)\n", "(def (read-slot-n !e) ((p (Slot i64 !e))) -> i64 (Slot-n p))\n", "(def (pipe-tag !e) ((p (Pipe i64 !e))) -> i64\n", "  (ensures (>= result 0))\n", "  (match p ((PNone) 0) ((PStep f) 1)))\n", "(def len-i64 ((v (i64-vec 4))) -> i64 (ensures (= result 4)) (i64-vec-len v))\n", "(def get-u8 ((v (u8-vec 4))) -> i64\n", "  (ensures (and (>= result 0) (<= result 255)))\n", "  (u8-vec-ref v 3))\n", "(def sum-i32 ((v (i32-vec 2))) -> i64 (+ (i32-vec-ref v 0) (i32-vec-ref v 1)))\n", "(def third ((v (vec i64 3))) -> i64 (vec-ref v 2))\n", "(def uniq-len ((v (!i64-vec 8))) -> i64 (ensures (= result 8)) (i64-vec-len v))\n", "(def uniq-vec ((v (!vec i64 3))) -> i64 (ensures (= result 3)) (vec-len v))\n", "(def zero-len ((v (i64-vec 0))) -> i64 (ensures (= result 0)) (i64-vec-len v))\n", "(def big-ok ((v (u8-vec 1048576))) -> i64 (ensures (= result 1048576)) (u8-vec-len v))\n", "(def alias-len ((v Vec4)) -> i64 (ensures (= result 4)) (i64-vec-len v))\n", "(def eff-len ((v (i64-vec 4))) -> i64 !io (i64-vec-len v))\n", "(def mk4 () -> (i64-vec 4) (i64-vec-make 4 0))\n", "(def chain () -> i64 (ensures (= result 4)) (len-i64 (mk4)))\n", "(module t9bm\n", "  (export Gate Gate-tag gate-sum)\n", "  (struct (Gate !e) (h (fn (i64) i64 !e)) (tag i64))\n", "  (def gate-sum ((v (u8-vec 2))) -> i64\n", "    (ensures (>= result 0))\n", "    (+ (u8-vec-ref v 0) (u8-vec-ref v 1))))\n", "(import t9bm :as g9)\n", "(def use-g9 ((v (u8-vec 2))) -> i64 (ensures (>= result 0)) (g9/gate-sum v))\n", "(def use-gate ((r (g9/Gate !io))) -> i64 (g9/Gate-tag r))\n", "(struct (Two !a !b) (f (fn (i64) i64 !a)) (g (fn (i64) i64 !b)))\n", "(def (two-same !a !b) ((x (Two !a !b))) -> (fn (i64) i64 !a) (Two-f x))\n", "(def two-mk-io ((h (fn (i64) i64 !io))) -> (Router !io) (make-Router h 1))\n", "(def two-pure ((r (Router ()))) -> (fn (i64) i64) (Router-handler r))\n")
	okR := xanVerifySource(okSrc)
	badSrcs := []any{
		"(struct (S !io) (x i64))",
		"(struct (S !dyn) (x i64))",
		"(data (D !io) (Mk (x i64)))",
		"(type (Tz !io) (fn (i64) i64 !io))",
		"(struct (S !vec) (x i64))",
		"(struct (S !i64-vec) (x i64))",
		"(struct (S !pure) (x i64))",
		"(struct (S !e !e) (x i64))",
		"(struct (S !) (x i64))",
		"(struct (S !e2) (h (fn (i64) i64 !e)))",
		"(data (D !e2) (Mk (f (fn (i64) i64 !e))))",
		"(type (Tz !e2) (fn (i64) i64 !e))",
		"(struct (Router !e) (tag i64)) (def bad ((r (Router i64))) -> i64 (Router-tag r))",
		"(struct (Router !e) (tag i64)) (def bad ((r (Router !vec))) -> i64 (Router-tag r))",
		"(struct (Router !e) (tag i64)) (def bad ((r Router)) -> i64 (Router-tag r))",
		"(struct (Router !e) (tag i64)) (def bad ((r (Router !e !io))) -> i64 7)",
		"(struct (Router !e) (tag i64)) (def bad ((r (Router !e))) -> i64 7)",
		"(struct (Router a) (tag a)) (def bad ((r (Router !io))) -> i64 7)",
		"(struct (S !e) (x i64)) (def bad ((s (S i64))) -> i64 (S-x s))",
		"(type (Handler !e) (fn (i64) i64 !e)) (def bad ((h (Handler i64))) -> i64 7)",
		alCat("(struct (Two !a !b) (f (fn (i64) i64 !a)) (g (fn (i64) i64 !b)))", " (def (p !a !b) ((x (Two !b !a))) -> (fn (i64) i64 !a) (Two-f x))"),
		alCat("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))", " (def (f !e) ((r (Router !io))) -> (fn (i64) i64 !e) (Router-h r))"),
		alCat("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))", " (def bad ((r (Router !io))) -> (fn (i64) i64) (Router-h r))"),
		alCat("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))", " (def bad ((h (fn (i64) i64 !io))) -> (Router ()) (make-Router h 1))"),
		alCat("(struct (Router !e) (h (fn (i64) i64 !e)))", " (def (c !e) ((s (Router !e)) (x i64)) -> i64 (funcall (Router-h s) x))"),
		alCat("(struct (Router !e) (tag i64)) (def p ((r (Router ()))) -> i64 (Router-tag r))", " (def q ((r (Router !io))) -> i64 (p r))"),
		"(def bad ((v (i64-vec -1))) -> i64 0)",
		"(def bad ((v (i64-vec 1048577))) -> i64 0)",
		"(def bad ((v (i64-vec x))) -> i64 0)",
		"(def bad ((v (i64-vec))) -> i64 0)",
		"(def bad ((v (i64-vec 4 4))) -> i64 0)",
		"(def bad ((v (vec i64 -3))) -> i64 0)",
		"(def bad ((v (vec i64 4 4))) -> i64 0)",
		"(def bad ((v (!vec i64 -1))) -> i64 0)",
		"(def bad ((v (!i64-vec -1))) -> i64 0)",
		"(def bad ((v (u8-vec \"4\"))) -> i64 0)",
		"(def bad ((v (pvec i64 3))) -> i64 0)",
		"(def bad ((v (map i64 str 2))) -> i64 0)",
		"(struct S (v (i64-vec -2)))",
		"(def bad ((v (list (i64-vec -1)))) -> i64 0)",
		"(type Vec4 (i64-vec 4)) (def bad ((v (Vec4 3))) -> i64 0)",
		"(struct Holder (v (i64-vec 4)) (k i64))",
		"(data Dv (Mk (v (u8-vec 4))))",
		"(def bad () -> i64 (let (((w (u8-vec 4)) (u8-vec-make 1 0))) 7))",
		"(def bad () -> i64 (let ((g (lambda ((v (i64-vec 4))) -> i64 0))) 0))",
		"(def bad () -> i64 (let ((g (lambda ((v i64)) -> (i64-vec 4) (i64-vec-make 4 0)))) 0))",
		"(def bad ((v (list (i64-vec 4)))) -> i64 0)",
		"(def bad ((v (vec (i64-vec 2) 3))) -> i64 0)",
		"(def bad ((p (pair (i64-vec 4) i64))) -> i64 0)",
		"(def bad ((v (? (i64-vec 4)))) -> i64 0)",
		"(def bad ((v (or (i64-vec 4) str))) -> i64 0)",
		"(def bad (&rest (xs (list (i64-vec 4)))) -> i64 !io 0)",
		"(def bad () -> (values (i64-vec 4) i64) (values (i64-vec-make 4 0) 1))",
		"(type Vec4 (i64-vec 4)) (struct Holder (v Vec4))",
		"(def bad ((v (u8-vec 4))) -> i64 (u8-vec-ref v 4))",
		"(def bad ((v (i32-vec 2))) -> i64 (i32-vec-ref v 2))",
		"(def bad ((v (vec i64 3))) -> i64 (vec-ref v 3))",
		"(def bad ((v (u8-vec 4))) -> i64 (ensures (= result 5)) (u8-vec-len v))",
		"(def bad () -> (i64-vec 4) (i64-vec-make 5 0))",
		"(def g3 ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3)) (def bad ((w u8-vec)) -> i64 (g3 w))",
		"(def g3 ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3)) (def bad ((w (u8-vec 3))) -> i64 (g3 w))",
		"(def bad-f64 ((v (f64-vec 8))) -> (f64-vec 4) v)",
		"(def bad-f32 ((v (f32-vec 8))) -> (f32-vec 4) v)",
		"(def bad ((v (f64-vec 4))) -> (f64-vec 4) v)",
		"(def bad ((v (f32-vec 2))) -> (f32-vec 2) v)",
		"(def bad ((v (f64-vec 4))) -> i64 7)",
		"(def bad ((v (!f64-vec 4))) -> i64 7)",
		"(def bad ((v (!f32-vec 4))) -> i64 7)",
		"(def bad ((v f64-vec)) -> (f64-vec 4) v)",
		"(def bad ((v f32-vec)) -> (f32-vec 4) v)",
		"(type Cells (f64-vec 4)) (def bad ((v Cells)) -> i64 7)",
		"(struct Lanes (v (f64-vec 4)))",
		"(def bad ((v (list (f64-vec 4)))) -> i64 0)",
		"(def bad ((v (f32-vec 4))) -> i64 (ensures (= result 4)) (f32-vec-len v))",
		"(def bad ((v (f64-vec 4))) -> f64 (f64-vec-ref v 0))",
	}
	badR := xanStAllRejected(badSrcs, 0)
	eq1 := xanVerifyOptEquiv(
		"(def f ((v (i64-vec 4))) -> i64 (+ (i64-vec-len v) 0))",
		"(def f ((v (i64-vec 4))) -> i64 4)",
	)
	eq2 := xanVerifyOptEquiv(
		alCat("(struct (Router !e) (tag i64))", " (def (f !e) ((r (Router !e)) (x i64)) -> i64", " (requires (and (>= x 0) (< x 100))) (+ x 0))"),
		alCat("(struct (Router !e) (tag i64))", " (def (f !e) ((r (Router !e)) (x i64)) -> i64", " (requires (and (>= x 0) (< x 100))) x)"),
	)
	eq3 := xanVerifyOptEquiv(
		"(def f ((v (vec i64 3))) -> i64 (vec-len v))",
		"(def f ((v (vec i64 3))) -> i64 3)",
	)
	eqBad1 := xanVerifyOptEquiv(
		"(def f ((v (i64-vec 4))) -> i64 (i64-vec-len v))",
		"(def f ((v (i64-vec 4))) -> i64 5)",
	)
	eqBad2 := xanVerifyOptEquiv(
		"(def f ((v (i64-vec 4))) -> i64 (i64-vec-len v))",
		"(def f ((v (i64-vec 5))) -> i64 (i64-vec-len v))",
	)
	eqBad3 := xanVerifyOptEquiv(
		"(def f ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3))",
		"(def f ((v (u8-vec 4))) -> i64 (u8-vec-ref v 2))",
	)
	eqBad4 := xanVerifyOptEquiv(
		alCat("(struct (Router !e) (tag i64))", " (def f ((r (Router !io)) (x i64)) -> i64", " (requires (and (>= x 0) (< x 100))) x)"),
		alCat("(struct (Router !e) (tag i64))", " (def f ((r (Router ())) (x i64)) -> i64", " (requires (and (>= x 0) (< x 100))) x)"),
	)
	eqOk := alAnd(
		alHead(eq1),
		func() any {
			return alAnd(
				alHead(eq2),
				func() any {
					return alAnd(
						alHead(eq3),
						func() any {
							return ((alHead(eqBad1) == nil) &&
								(alHead(eqBad2) == nil) &&
								(alHead(eqBad3) == nil) &&
								(alHead(eqBad4) == nil))
						},
					)
				},
			)
		},
	)
	ok := alAnd(alHead(okR), func() any { return alAnd(alHead(badR), func() any { return eqOk }) })
	return xanStReport(
		"t9b-eff-data-and-len-vecs",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("positive=ok rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(badSrcs)), " equiv_valid=3/3 equiv_bad_rejected=4/4")
			} else if (alHead(okR) == nil) {
				return alCat("positive suite failed: ", alStr(alTail(okR)))
			} else if (alHead(badR) == nil) {
				return alTail(badR)
			} else if (alHead(eq1) == nil) {
				return alCat("eq1 failed: ", alStr(alTail(eq1)))
			} else if (alHead(eq2) == nil) {
				return alCat("eq2 failed: ", alStr(alTail(eq2)))
			} else if (alHead(eq3) == nil) {
				return alCat("eq3 failed: ", alStr(alTail(eq3)))
			} else {
				return "an invalid T9B equivalence was unexpectedly accepted"
			}
		}(),
	)
}

// Run --equiv-orig on each (orig-f . opt-f) pair over shared declarations and count the rejected pairs.
func xanStEqvRejected(decls any, pairs any, n any) any {
	if (pairs == nil) {
		return n
	} else {
		r := xanVerifyOptEquiv(
			alCat(decls, " ", alHead(alHead(pairs))),
			alCat(decls, " ", alTail(alHead(pairs))),
		)
		return xanStEqvRejected(
			decls,
			alTail(pairs),
			func() any { if alTruthy(alHead(r)) { return n }; return alWrap((n + 1)) }(),
		)
	}
}

// Return nil when every (orig-f . opt-f) pair is proved equivalent over shared declarations, else the first failure.
func xanStEqvFirstFail(decls any, pairs any) any {
	if (pairs == nil) {
		return nil
	} else {
		r := xanVerifyOptEquiv(
			alCat(decls, " ", alHead(alHead(pairs))),
			alCat(decls, " ", alTail(alHead(pairs))),
		)
		if alTruthy(alHead(r)) {
			return xanStEqvFirstFail(decls, alTail(pairs))
		} else {
			return alCat(alHead(alHead(pairs)), ": ", alTail(r))
		}
	}
}

// Test 19 (R17): --equiv-orig trap model. Most bad pairs have equal values on every returning path, yet on a guard-passing
// forged input (float or BigInt element, forged boxed field, payload-less ADT) exactly one side traps (live-verified at
// -O1/-O2/GC64K/alien-eval, see tests/regress/sol3_r17_equiv_trap_asym.aln); the last two fail closed by design.
// !caps: !io
func xanStEquivTrapModel() any {
	decls := alCat("(data Sm (S0) (S1 (v i64))) (data W (Wr (m Sm))) (struct bx (a i64) (s str)) (struct (G a) (v a) (n i64)) ", "(def id64 ((x i64)) -> i64 x) (def h ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))")
	bad := []any{
		alCons("(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))", "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) 1))"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (> e 1152921504606846975) 1 0)))", "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (let ((z (id64 e))) (if (> e 1152921504606846975) 1 0))))"),
		alCons("(def f ((p bx)) -> i64 (let ((d (bx-a p))) 0))", "(def f ((p bx)) -> i64 0)"),
		alCons("(def f ((m Sm)) -> i64 (match m ((S0) 0) ((S1 q) 0)))", "(def f ((m Sm)) -> i64 0)"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((d (h v))) 1))", "(def f ((v (vec i64))) -> i64 1)"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((z (+ (vec-get-or v 0 0) (vec-get-or v 1 0)))) 0))", "(def f ((v (vec i64))) -> i64 0)"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((w (S1 (vec-get-or v 0 0)))) 0))", "(def f ((v (vec i64))) -> i64 0)"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((w (make-bx (vec-get-or v 0 0) \"s\"))) 0))", "(def f ((v (vec i64))) -> i64 0)"),
		alCons("(def f ((p bx) (v (vec i64))) -> i64 (let ((q (bx-with-a p (vec-get-or v 0 0)))) 0))", "(def f ((p bx) (v (vec i64))) -> i64 0)"),
		alCons("(def f ((m Sm)) -> i64 (match m ((S0) 0) ((S1 q) 1)))", "(def f ((m Sm)) -> i64 (match m ((S0) 0) (_ 1)))"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (= e 0) e 0)))", "(def f ((v (vec i64))) -> i64 0)"),
		alCons("(def f ((m Sm)) -> i64 (match (Wr m) ((Wr (S1 q)) 1) ((Wr (S0)) 1)))", "(def f ((m Sm)) -> i64 1)"),
		alCons("(def f ((g (G i64)) (w (vec i64))) -> i64 (let ((q (G-with-v g (vec-get-or w 0 0)))) 0))", "(def f ((g (G i64)) (w (vec i64))) -> i64 (let ((q (G-with-n g (vec-get-or w 0 0)))) 0))"),
		alCons("(def f ((m Sm)) -> i64 (match m ((S1 q) :when (> q 0) 1) (_ 0)))", "(def f ((m Sm)) -> i64 (+ (match m ((S1 q) :when (> q 0) 1) (_ 0)) 0))"),
		alCons("(def f ((v (vec i64))) -> (list i64) (list (+ (vec-get-or v 0 0) (vec-get-or v 1 0))))", "(def f ((v (vec i64))) -> (list i64) (list (+ (vec-get-or v 1 0) (vec-get-or v 0 0))))"),
	}
	good := []any{
		alCons("(def f ((v (vec i64)) (p bx) (m Sm)) -> i64 (mod (+ (+ (vec-get-or v 0 0) 1) (+ (bx-a p) (match m ((S0) 0) ((S1 q) 1)))) 100))", "(def f ((v (vec i64)) (p bx) (m Sm)) -> i64 (mod (+ (+ 1 (vec-get-or v 0 0)) (+ (+ (bx-a p) 0) (match m ((S0) 0) ((S1 r) 1)))) 100))"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (< e 5) (> e 0)) (+ e 1) 0)))", "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) (+ 1 e) 0)))"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) e 0)))", "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) (+ e 0) 0)))"),
		alCons("(def f ((v (vec i64))) -> i64 (+ (h v) 0))", "(def f ((v (vec i64))) -> i64 (h v))"),
		alCons("(def f ((v (vec i64))) -> Sm (S1 (vec-get-or v 0 0)))", "(def f ((v (vec i64))) -> Sm (let ((e (vec-get-or v 0 0))) (S1 e)))"),
		alCons("(def f ((v (vec i64)) (p bx)) -> bx (bx-with-a p (vec-get-or v 0 0)))", "(def f ((v (vec i64)) (p bx)) -> bx (let ((e (vec-get-or v 0 0))) (bx-with-a p e)))"),
		alCons("(def f ((v (vec i64))) -> i64 (let ((z (+ (vec-get-or v 0 0) (vec-get-or v 1 0)))) 0))", "(def f ((v (vec i64))) -> i64 (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (let ((z (+ a b))) 0)))"),
		alCons("(def f ((v (vec i64))) -> i64 (* 2 (mod (+ (vec-get-or v 0 0) (vec-get-or v 1 0)) 9)))", "(def f ((v (vec i64))) -> i64 (let ((m (mod (+ (vec-get-or v 0 0) (vec-get-or v 1 0)) 9))) (+ m m)))"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 (+ x 1)) ((S1 q) (+ q 0)) ((S0) 0)))", "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (+ x 1) 0))"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G (+ x 1) 0)) 0))", "(def f ((x i64)) -> i64 (requires (< x 100)) (+ x 1))"),
	}
	rej := xanStEqvRejected(decls, bad, 0)
	gfail := xanStEqvFirstFail(decls, good)
	nbad := xanProperListLen(bad)
	dupSrcs := []any{
		"(def f ((s str)) -> i64 (case s (\"abc\" 1) ((\"\" \"abc\") 2) (else 3)))",
		"(def f ((x i64)) -> i64 (case x ((1 2) 7) ((3 2) 8) (else 0)))",
		"(def f ((x i64)) -> i64 (case x ((4 4) 7) (else 0)))",
		"(def f ((y sym)) -> i64 (case y (aa 1) (bb 2) (aa 3) (else 0)))",
		"(def f ((x i64)) -> i64 (if (> x 0) 1 (if (< x 1) 0 (case x ((1 2) 7) ((3 2) 8) (else 0)))))",
		"(def f ((s str)) -> i64 (ensures (or (= result 1) (= 0 (case s (\"k\" 1) ((\"k\") 2) (else 0))))) 1)",
	}
	dupR := xanStAllRejected(dupSrcs, 0)
	dupOk := alHead(xanVerifySource("(def f ((s str)) -> i64 (case s (\"abc\" 1) ((\"\" \"k\") 2) (nil 4) (else 3)))"))
	ok := alAnd(
		(rej == nbad),
		func() any {
			return alAnd((gfail == nil), func() any { return alAnd(alHead(dupR), func() any { return dupOk }) })
		},
	)
	return xanStReport(
		"equiv-trap-model",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("same runtime checks proved valid=", alStr(xanProperListLen(good)), "/", alStr(xanProperListLen(good)), " trap-asymmetric/fail-closed rejected=", alStr(rej), "/", alStr(nbad), " dup-case-keys rejected=", alStr(alTail(dupR)), "/", alStr(xanProperListLen(dupSrcs)))
			} else if (!(gfail == nil)) {
				return alCat("valid trap-equivalent pair failed: ", gfail)
			} else if (!alTruthy(alHead(dupR))) {
				return alTail(dupR)
			} else if (!alTruthy(dupOk)) {
				return "a case with distinct keys was rejected"
			} else {
				return alCat("a trap-asymmetric equivalence was accepted: rejected=", alStr(rej), "/", alStr(nbad))
			}
		}(),
	)
}

// Test 20 (R17): contracts never run, so a guarded call inside a requires/ensures/decreases predicate on an unvalidated
// value must not assume its guard. All four bad programs were accepted before, yet `g`/`k` return 0 at runtime despite
// `(ensures (= result 1))` (live-verified, see tests/regress/sol3_r17_contract_guard_leak.aln); validated uses verify.
// !caps: !io
func xanStContractGuards() any {
	kRec := alCat("(def id64 ((x i64)) -> i64 x) ", "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ")
	bad := []any{
		alCat(kRec, "(ensures (= (id64 (list-head-or xs 0)) (id64 (list-head-or xs 0)))) (if (= n 0) 0 (k xs (- n 1)))) ", "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) ", "(let ((d (k xs 0))) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0))))"),
		alCat("(def id64 ((x i64)) -> i64 x) ", "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (> (id64 (list-head-or xs 0)) 0))) ", "(decreases n) (ensures (= result 1)) ", "(if (= n 0) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0) (k xs (- n 1)))) ", "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) (if (> (+ (list-head-or xs 0) 0) 0) (k xs 0) 1))"),
		alCat("(def gethead ((xs (list i64))) -> i64 (list-head-or xs 0)) ", "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ", "(ensures (= (gethead xs) (gethead xs))) (if (= n 0) 0 (k xs (- n 1)))) ", "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) ", "(let ((d (k xs 0))) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0))))"),
		alCat("(def id64 ((x i64)) -> i64 x) ", "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (>= (+ (list-head-or xs 0) 0) 0))) ", "(decreases n (id64 (list-head-or xs 0))) (ensures (= result 1)) ", "(if (= n 0) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0) (k xs (- n 1))))"),
	}
	good := []any{
		alCat(kRec, "(ensures (= result (id64 n))) (if (= n 0) 0 (+ 1 (k xs (- n 1))))) ", "(def g ((xs (list i64)) (m i64)) -> i64 (requires (and (>= m 0) (<= m 1000))) (ensures (= result m)) (k xs m))"),
		alCat("(struct bx (a i64) (s str)) (def h ((p bx) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ", "(ensures (>= (bx-a p) (- result 1))) (if (= n 0) (bx-a p) (h p (- n 1)))) ", "(def f ((p bx)) -> i64 (+ (h p 0) 0))"),
	}
	badR := xanStAllRejected(bad, 0)
	goodR := xanStAllRejectedNot(good, 0)
	ok := alAnd(alHead(badR), func() any { return alHead(goodR) })
	return xanStReport(
		"contract-guards-never-run",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("guarded calls on unvalidated values in requires/ensures/decreases rejected=", alStr(alTail(badR)), "/", alStr(xanProperListLen(bad)), ", validated uses verified=", alStr(xanProperListLen(good)), "/", alStr(xanProperListLen(good)))
			} else if (!alTruthy(alHead(badR))) {
				return alTail(badR)
			} else {
				return alCat("valid contract suite failed: ", alStr(alTail(goodR)))
			}
		}(),
	)
}

// Return nil when every (src . needle) case is rejected with an error mentioning needle, else the first case that
// verified or failed for another reason (a fail-closed regression must fail for its intended reason).
func xanStRejectedWhy(cases any) any {
	if (cases == nil) {
		return nil
	} else {
		r := xanVerifySource(alHead(alHead(cases)))
		if alTruthy(alHead(r)) {
			return alCat("unexpectedly PASSED: ", alHead(alHead(cases)))
		} else if (!(alTruthy(xanStrContainsP(alStr(alTail(r)), alTail(alHead(cases)))))) {
			return alCat("rejected for another reason (", alStr(alTail(r)), "), expected '", alTail(alHead(cases)), "': ", alHead(alHead(cases)))
		} else {
			return xanStRejectedWhy(alTail(cases))
		}
	}
}

// Return nil when every (orig opt needle) --equiv-orig case over shared declarations is rejected with an error
// mentioning needle, else the first pair that was accepted or rejected for another reason.
func xanStEqvRejectedWhy(decls any, cases any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		r := xanVerifyOptEquiv(alCat(decls, " ", nth(0, c)), alCat(decls, " ", nth(1, c)))
		if alTruthy(alHead(r)) {
			return alCat("trap-asymmetric pair unexpectedly ACCEPTED: ", nth(0, c))
		} else if (!(alTruthy(xanStrContainsP(alStr(alTail(r)), nth(2, c))))) {
			return alCat("pair rejected for another reason (", alStr(alTail(r)), "), expected '", nth(2, c), "': ", nth(0, c))
		} else {
			return xanStEqvRejectedWhy(decls, alTail(cases))
		}
	}
}

// Test 21 (rev-1 R29): requires/ensures/decreases/law are never executed, so no runtime guard inside one may be assumed
// and no trap event logged there may justify a body check. Every bad case verified OK before, yet at runtime returns 0
// despite `(ensures (= result 1))` on a BigInt head, or has exactly one side trap on a forged input (live-verified at
// -O1/-O2/GC64K/alien-eval, see tests/regress/sol4_r19_contract_mode.aln); each now fails closed for its intended reason.
// !caps: !io
func xanStR29ContractMode() any {
	bigOk := "(if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0)"
	id64 := "(def id64 ((x i64)) -> i64 x) "
	gethead := "(def gethead ((xs (list i64))) -> i64 (list-head-or xs 0)) "
	bx := "(struct bx (a i64) (s str)) "
	kHd := "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) "
	gHd := alCat("(def g ((xs (list i64))) -> i64 (ensures (= result 1)) (let ((d (k xs 0))) ", bigOk, "))")
	cg := "Contract calls "
	bad := []any{
		alCons(alCat(id64, "(def g ((xs (list i64))) -> i64 (requires (= (id64 (list-head-or xs 0)) ", "(id64 (list-head-or xs 0)))) (ensures (= result 1)) ", bigOk, ")"), alCat(cg, "id64")),
		alCons(alCat(gethead, "(def g ((xs (list i64))) -> i64 (requires (= (gethead xs) (gethead xs))) ", "(ensures (= result 1)) ", bigOk, ")"), "requires int operands"),
		alCons(alCat(gethead, "(def g ((xs (list i64))) -> i64 (requires (>= (gethead xs) 0)) (ensures (= result 1)) ", bigOk, ")"), "could not prove ensures in g"),
		alCons(alCat(bx, kHd, "(ensures (= (bx-a (make-bx (list-head-or xs 0) \"s\")) (bx-a (make-bx (list-head-or xs 0) \"s\")))) ", "(if (= n 0) 0 (k xs (- n 1)))) ", gHd), alCat(cg, "make-bx")),
		alCons(alCat(bx, "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (>= (+ (list-head-or xs 0) 0) 0))) ", "(decreases n (bx-a (make-bx (list-head-or xs 0) \"s\"))) (ensures (= result 1)) ", "(if (= n 0) ", bigOk, " (k xs (- n 1))))"), alCat(cg, "make-bx")),
		alCons(alCat(bx, "(def k ((p bx) (xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ", "(ensures (= (bx-a (bx-with-a p (list-head-or xs 0))) (bx-a (bx-with-a p (list-head-or xs 0))))) ", "(if (= n 0) 0 (k p xs (- n 1)))) ", "(def g ((p bx) (xs (list i64))) -> i64 (ensures (= result 1)) (let ((d (k p xs 0))) ", bigOk, "))"), alCat(cg, "bx-with-a")),
		alCons(alCat(bx, "(def g ((xs (list i64))) -> i64 (requires (= (bx-a (make-bx (list-head-or xs 0) \"s\")) ", "(bx-a (make-bx (list-head-or xs 0) \"s\")))) (ensures (= result 1)) ", bigOk, ")"), alCat(cg, "make-bx")),
		alCons(alCat("(data Sm (S0) (S1 (v i64))) (def g ((xs (list i64))) -> i64 ", "(requires (let ((w (S1 (list-head-or xs 0)))) (= 1 1))) (ensures (= result 1)) ", bigOk, ")"), alCat(cg, "s1")),
		alCons(alCat(bx, "(def g ((xs (list i64))) -> i64 (requires (let ((w (make-bx (list-head-or xs 0) \"s\"))) (= 1 1))) ", "(ensures (= result 1)) ", bigOk, ")"), alCat(cg, "make-bx")),
		alCons(alCat("(def f ((v (vec i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ", "(ensures (= result (+ (vec-get-or v 0 0) 0))) (if (= n 0) (vec-get-or v 0 0) (f v (- n 1)))) ", "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) (= (f v 0) (+ (vec-get-or v 0 0) 0)))) ", "(decreases n) (ensures (= result 1)) ", "(if (= n 0) (if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0) (k v (- n 1)))) ", "(def g ((v (vec i64))) -> i64 (ensures (= result 1)) (k v 0))"), "could not prove ensures in k"),
	}
	good := []any{
		alCat(id64, "(def g ((x i64)) -> i64 (requires (> (id64 x) 0)) (ensures (> result 0)) x)"),
		alCat(bx, "(def h ((p bx)) -> i64 (requires (> (bx-a p) 0)) (ensures (> result 0)) (bx-a p)) ", "(def m ((x i64)) -> i64 (requires (and (> x 0) (< x 100))) (ensures (= result (bx-a (make-bx x \"s\")))) x)"),
		alCat("(def s ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (decreases n) ", "(ensures (and (>= result 0) (<= result n))) (if (= n 0) 0 (+ 1 (s (- n 1))))) ", "(def u ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (ensures (and (= result (s n)) (>= result 0))) (s n))"),
	}
	eqvDecls := "(struct bx (a i64) (s str))"
	eqvBad := []any{
		[]any{
			alCat("(def f ((v (vec i64))) -> i64 (requires (= (+ (vec-get-or v 0 0) 0) (+ (vec-get-or v 0 0) 0))) ", "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			"(def f ((v (vec i64))) -> i64 (requires (= (+ (vec-get-or v 0 0) 0) (+ (vec-get-or v 0 0) 0))) 1)",
			"runtime check (int)",
		},
		[]any{
			"(def f ((p bx)) -> i64 (requires (= (+ (bx-a p) 0) (+ (bx-a p) 0))) (let ((d (bx-a p))) 0))",
			"(def f ((p bx)) -> i64 (requires (= (+ (bx-a p) 0) (+ (bx-a p) 0))) 0)",
			"runtime check ((acc",
		},
		[]any{
			"(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e x) e))))",
			"(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 x))",
			"runtime check (int)",
		},
		[]any{
			"(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 x))",
			"(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e x) e))))",
			"runtime check (int)",
		},
		[]any{
			alCat("(def f ((v (vec i64))) -> (fn () (values i64 i64)) ", "(lambda () -> (values i64 i64) (let ((e (vec-get-or v 0 0))) (values (- (+ e 1) e) 0))))"),
			"(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values 1 0)))",
			"runtime check (int)",
		},
	}
	eqvGood := []any{
		alCons("(def f ((v (vec i64))) -> i64 (requires (> (+ (vec-get-or v 0 0) 0) 0)) (mod (+ (vec-get-or v 0 0) 1) 10))", "(def f ((v (vec i64))) -> i64 (requires (> (+ (vec-get-or v 0 0) 0) 0)) (mod (+ 1 (vec-get-or v 0 0)) 10))"),
		alCons("(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (mod (+ (vec-get-or v 0 0) x) 100)))", "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (mod (+ x (vec-get-or v 0 0)) 100)))"),
		alCons(alCat("(def f ((v (vec i64))) -> (fn (i64) i64) (let ((e (vec-get-or v 0 0))) (let ((z (+ e 0))) ", "(lambda ((x i64)) -> i64 (mod (+ e x) 100)))))"), alCat("(def f ((v (vec i64))) -> (fn (i64) i64) (let ((e (vec-get-or v 0 0))) (let ((z (+ e 0))) ", "(lambda ((x i64)) -> i64 (mod (+ x z) 100)))))")),
		alCons("(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))", "(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) (+ 0 0))))"),
	}
	bfail := xanStRejectedWhy(bad)
	gr := xanStAllRejectedNot(good, 0)
	efail := xanStEqvRejectedWhy(eqvDecls, eqvBad)
	egfail := xanStEqvFirstFail(eqvDecls, eqvGood)
	ok := alAnd(
		(bfail == nil),
		func() any {
			return alAnd(alHead(gr), func() any { return ((efail == nil) && (egfail == nil)) })
		},
	)
	return xanStReport(
		"r29-contract-mode",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("contract-mode leaks rejected=", alStr(xanProperListLen(bad)), "/", alStr(xanProperListLen(bad)), " requires/lambda trap asymmetries rejected=", alStr(xanProperListLen(eqvBad)), "/", alStr(xanProperListLen(eqvBad)), " valid contracts verified=", alStr(xanProperListLen(good)), "/", alStr(xanProperListLen(good)), " valid equivalences proved=", alStr(xanProperListLen(eqvGood)), "/", alStr(xanProperListLen(eqvGood)))
			} else if (!(bfail == nil)) {
				return bfail
			} else if (!alTruthy(alHead(gr))) {
				return alCat("valid contract suite failed: ", alStr(alTail(gr)))
			} else if (!(efail == nil)) {
				return efail
			} else {
				return alCat("valid equivalence failed: ", egfail)
			}
		}(),
	)
}

// MED-1 white-box check: a guarded lambda `(values ...)` slot holding an unvalidated non-int value is re-checked by the
// slot's return guard, so normal mode logs that trap event (none for a validated slot), check mode demands it from the
// log (failing closed on an empty one) and an unguarded `(values ...)` rejects the slot. Nil on success, else the failure.
func xanStValuesSlotEvents() any {
	a1 := xanStAllocFresh(xanStInit(), []any{alSym("var"), "s", alSym("str")})
	sid := alHead(a1)
	a2 := xanStAllocFresh(alTail(a1), []any{alSym("var"), "w", alSym("str")})
	wid := alHead(a2)
	st := alTail(a2)
	uk := xanUtdKind(alSym("str"))
	rn := xanVcCheckValuesRetRanges(
		[]any{sid, wid},
		[]any{uk, alSym("str")},
		[]any{alSym("str"), alSym("str")},
		true,
		st,
		"slot test",
	)
	evs := func() any { if alTruthy(alHead(rn)) { return xanStEvs(alTail(rn)) }; return nil }()
	rc := xanVcCheckValuesRetRanges(
		[]any{sid},
		[]any{uk},
		[]any{alSym("str")},
		true,
		xanStWithEvs(st, nil, true),
		"slot test",
	)
	ru := xanVcCheckValuesRetRanges([]any{sid}, []any{uk}, []any{alSym("str")}, nil, st, "slot test")
	if (!alTruthy(alHead(rn))) {
		return alCat("guarded (values str str) slot check failed: ", alStr(alTail(rn)))
	} else if (!((xanProperListLen(evs) == 1) &&
		alEqual(alAt(alHead(evs), 0), xanEvGuardKind(alSym("str"))) &&
		alEqual(alAt(alHead(evs), 1), []any{sid}))) {
		return alCat("expected exactly one (ret . \"str\") event on the unvalidated slot, got ", alStr(evs))
	} else if alTruthy(alHead(rc)) {
		return "check mode accepted an unjustified guarded (values ...) str slot re-check"
	} else if (!(alTruthy(xanStrContainsP(alStr(alTail(rc)), "runtime check")))) {
		return alCat("check mode rejected the slot for another reason: ", alStr(alTail(rc)))
	} else if alTruthy(alHead(ru)) {
		return "an unguarded (values ...) accepted an unvalidated slot"
	} else {
		return nil
	}
}

// Test 22 (rev-1 R32): four more contract-mode and trap-model gaps, each verified OK before although it is unsound or
// unguarded at runtime (live-verified at -O1/-O2/GC64K/alien-eval, see tests/regress/sol1_r21_contract_equiv.aln). An
// opaque multi-value call bound inside a requires leaked its slots' fix61 facts (CRIT-1); dropping a guarded read of a
// generic struct's concrete field or a (? T)/tuple field left no trap event (CRIT-2); generic struct/ADT constructors
// and updaters skipped the contract guard check on concrete fields (HIGH-1); a guarded lambda (values ...) slot's
// non-int re-check logged no trap event (MED-1). Each now fails closed for its intended reason.
// !caps: !io
func xanStR32ContractEquiv() any {
	bigOk := "(if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0)"
	mvF := alCat("(def id64 ((x i64)) -> i64 x) ", "(def f ((v (vec i64)) (n i64)) -> (values i64 i64) (requires (>= n 0)) (decreases n) ", "(if (= n 0) (values (id64 (vec-get-or v 0 0)) 0) (f v (- n 1)))) ", "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) ")
	kTl := alCat(")) (decreases n) (ensures (= result 1)) (if (= n 0) ", bigOk, " (k v (- n 1))))")
	kfail := "could not prove ensures in k"
	gdecl := "(struct (G a) (v a) (n i64)) (struct (Gs a) (v a) (s str)) (data (D a) (C (x a) (n i64)) (E)) "
	cg := "Contract calls "
	bad := []any{
		alCons(alCat(mvF, "(bind (a b) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))", kTl), kfail),
		alCons(alCat(mvF, "(bind (a b) (f v 0) (>= a (+ (vec-get-or v 0 0) 0)))", kTl), kfail),
		alCons(alCat(mvF, "(bind ((a i64) (b i64)) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))", kTl), kfail),
		alCons(alCat(mvF, "(mv-let (a b) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))", kTl), kfail),
		alCons(alCat(gdecl, "(def r ((xs (list i64))) -> i64 (requires (let ((q (make-G 1 (list-head-or xs 0)))) (= 1 1))) 0)"), alCat(cg, "make-g ")),
		alCons(alCat(gdecl, "(def r ((xs (list i64)) (q (G i64))) -> i64 ", "(requires (let ((q2 (G-with-n q (list-head-or xs 0)))) (= 1 1))) 0)"), alCat(cg, "g-with-n ")),
		alCons(alCat(gdecl, "(def r ((xs (list i64))) -> i64 (requires (let ((d (C 1 (list-head-or xs 0)))) (= 1 1))) 0)"), alCat(cg, "c ")),
		alCons(alCat(gdecl, "(def r ((ss (list str))) -> i64 (requires (let ((q (make-Gs 1 (list-head-or ss \"\")))) (= 1 1))) 0)"), alCat(cg, "make-gs ")),
		alCons(alCat(gdecl, "(def r ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ", "(ensures (let ((q (make-G 1 (list-head-or xs 0)))) (= 1 1))) (if (= n 0) 0 (r xs (- n 1))))"), alCat(cg, "make-g ")),
	}
	good := []any{
		alCat("(def f ((v (vec i64)) (n i64)) -> (values i64 i64) (requires (>= n 0)) (decreases n) ", "(if (= n 0) (values 1 2) (f v (- n 1)))) ", "(def k ((v (vec i64)) (m i64)) -> i64 (requires (bind (a b) (f v 0) (= a m))) (ensures (= result m)) ", "(bind (a b) (f v 0) a))"),
		alCat(gdecl, "(def r ((xs (list i64)) (m i64) (q (G i64))) -> i64 ", "(requires (let ((p (make-G (list-head-or xs 0) m)) (p2 (G-with-v q (list-head-or xs 0)))) (= 1 1))) 0)"),
		alCat(gdecl, "(def r ((x i64) (q (G i64))) -> i64 (requires (and (> x 0) (< x 100) ", "(let ((p (make-G 1 x)) (p2 (G-with-n q x)) (d (C 2 x))) (= 1 1)))) (ensures (= result (+ x 0))) x)"),
		alCat(gdecl, "(def r ((xs (list i64))) -> (G i64) (make-G 1 (list-head-or xs 0)))"),
	}
	eqvDecls := alCat("(struct (G a) (v a) (n i64)) (struct (Gs a) (v a) (s str)) (struct (Gl a) (xs (list a))) ", "(struct mb (o (? i64)) (tp (tuple i64 i64))) (struct (Go a) (o (? a)) (b bool) (w any) (u a))")
	acc := "runtime check ((acc"
	eqvBad := []any{
		[]any{
			"(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))",
			"(def f ((g (G i64))) -> i64 0)",
			acc,
		},
		[]any{
			"(def f ((g (Gs i64))) -> i64 (let ((d (Gs-s g))) 0))",
			"(def f ((g (Gs i64))) -> i64 0)",
			acc,
		},
		[]any{
			"(def f ((g (Gl i64))) -> i64 (let ((d (Gl-xs g))) 0))",
			"(def f ((g (Gl i64))) -> i64 0)",
			acc,
		},
		[]any{"(def f ((p mb)) -> i64 (let ((d (mb-o p))) 0))", "(def f ((p mb)) -> i64 0)", acc},
		[]any{"(def f ((p mb)) -> i64 (let ((d (mb-tp p))) 0))", "(def f ((p mb)) -> i64 0)", acc},
		[]any{
			"(def f ((g (G i64))) -> i64 0)",
			"(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))",
			acc,
		},
		[]any{
			"(def f ((g (G i64))) -> i64 (let ((d (G-v g))) 0))",
			"(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))",
			acc,
		},
	}
	eqvGood := []any{
		alCons("(def f ((g (Go i64))) -> i64 (let ((d (Go-o g)) (e (Go-b g)) (w (Go-w g)) (u (Go-u g))) 0))", "(def f ((g (Go i64))) -> i64 0)"),
		alCons("(def f ((g (G i64))) -> i64 (let ((d (G-n g))) (if (> d 0) 1 0)))", "(def f ((g (G i64))) -> i64 (let ((e (G-n g))) (if (> e 0) 1 0)))"),
		alCons("(def f ((x i64)) -> i64 (let ((g (make-G 1 x))) (G-n g)))", "(def f ((x i64)) -> i64 (G-n (make-G 1 x)))"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G (+ x 1) 0)) 0))", "(def f ((x i64)) -> i64 (requires (< x 100)) (+ x 1))"),
		alCons(alCat("(def f ((ss (list str))) -> (fn () (values i64 str)) ", "(lambda () -> (values i64 str) (values 1 (list-head-or ss \"\"))))"), alCat("(def f ((ss (list str))) -> (fn () (values i64 str)) ", "(lambda () -> (values i64 str) (values (+ 0 1) (list-head-or ss \"\"))))")),
	}
	bfail := xanStRejectedWhy(bad)
	gr := xanStAllRejectedNot(good, 0)
	efail := xanStEqvRejectedWhy(eqvDecls, eqvBad)
	egfail := xanStEqvFirstFail(eqvDecls, eqvGood)
	mfail := xanStValuesSlotEvents()
	ok := alAnd(
		(bfail == nil),
		func() any {
			return alAnd(alHead(gr), func() any { return ((efail == nil) && (egfail == nil) && (mfail == nil)) })
		},
	)
	return xanStReport(
		"r32-contract-equiv",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("contract-mode leaks rejected=", alStr(xanProperListLen(bad)), "/", alStr(xanProperListLen(bad)), " accessor trap asymmetries rejected=", alStr(xanProperListLen(eqvBad)), "/", alStr(xanProperListLen(eqvBad)), " values-slot guard events=ok valid contracts verified=", alStr(xanProperListLen(good)), "/", alStr(xanProperListLen(good)), " valid equivalences proved=", alStr(xanProperListLen(eqvGood)), "/", alStr(xanProperListLen(eqvGood)))
			} else if (!(bfail == nil)) {
				return bfail
			} else if (!alTruthy(alHead(gr))) {
				return alCat("valid contract suite failed: ", alStr(alTail(gr)))
			} else if (!(efail == nil)) {
				return efail
			} else if (!(egfail == nil)) {
				return alCat("valid equivalence failed: ", egfail)
			} else {
				return mfail
			}
		}(),
	)
}

// HIGH-2 white-box check: an int-ok fact justifies exactly the read-backs of its constructor argument (the argument term
// itself, an accessor applied directly to an smake of it, a derivation over such terms), never a term that a requires
// equality made provably equal to the argument, nor an accessor on a receiver that is not an smake; and a check on such
// a read-back, which can never trap, is not logged as a trap event. Nil on success, else the failure.
func xanStIntOkReadbacks() any {
	a1 := xanStAllocFresh(xanStInit(), []any{alSym("var"), "x", alSym("int")})
	xid := alHead(a1)
	a2 := xanStAllocFresh(alTail(a1), []any{alSym("var"), "e", alSym("int")})
	eid := alHead(a2)
	a3 := xanStAllocFresh(
		alTail(a2),
		[]any{alSym("var"), "p", []any{alSym("struct"), alSym("g"), alSym("int")}},
	)
	pid := alHead(a3)
	st0 := xanStAddEvFact(xanStAddTeq(alTail(a3), xid, eid), alSym("int-ok"), []any{xid})
	cr := xanStIntConst(st0, 0)
	sm := xanStApp(
		alTail(cr),
		"smake:g",
		alCons(alSym("smake"), alSym("g")),
		[]any{xid, alHead(cr)},
		[]any{alSym("struct"), alSym("g"), alSym("int")},
	)
	gv := xanStApp(
		alTail(sm),
		"sget:g:0",
		alCons(alSym("sget"), alCons(alSym("g"), 0)),
		[]any{alHead(sm)},
		alSym("int"),
	)
	pv := xanStApp(
		alTail(gv),
		"sget:g:0",
		alCons(alSym("sget"), alCons(alSym("g"), 0)),
		[]any{pid},
		alSym("int"),
	)
	ur := xanStAllocCached(alTail(pv), "utdarith:+:wb", []any{alSym("var"), "__utd_arith", alSym("int")})
	st := xanStAddEvFact(alTail(ur), alSym("deriv"), []any{alHead(ur), alHead(gv), xid})
	nv := xanStEvent(st, alSym("int"), []any{alHead(gv)})
	ne := xanStEvent(st, alSym("int"), []any{eid})
	n0 := xanProperListLen(xanStEvs(st))
	if (!(alTruthy(xanEvIntKnownP(st, xid)))) {
		return "the validated constructor argument itself is not integer-known"
	} else if (!(alTruthy(xanEvIntKnownP(st, alHead(gv))))) {
		return "an accessor read-back of a fresh smake argument is not integer-known"
	} else if (!(alTruthy(xanEvIntKnownP(st, alHead(ur))))) {
		return "a derivation over read-backs is not integer-known"
	} else if alTruthy(xanEvIntKnownP(st, eid)) {
		return "a term equal to the argument only through a requires equality is integer-known"
	} else if alTruthy(xanEvIntKnownP(st, alHead(pv))) {
		return "an accessor on a receiver that is not an smake is integer-known"
	} else if (!(alTruthy(alHead(nv)) && (xanProperListLen(xanStEvs(alTail(nv))) == n0))) {
		return "a vacuous integer check on a read-back was logged as a trap event"
	} else if (!(alTruthy(alHead(ne)) && (xanProperListLen(xanStEvs(alTail(ne))) == alWrap((n0 + 1))))) {
		return "a real integer check on an unvalidated term was not logged"
	} else {
		return nil
	}
}

// LOW-1 white-box check: a guarded lambda forwarding an opaque `(values str i64)` producer re-checks its slots like an
// explicit `(values ...)` of them: normal mode logs exactly one (ret . "str") event, on the producer's (val-slot 0) term
// (the term a bind of the producer binds), check mode demands it (failing closed on an empty log, passing on the bind
// form's log), and an unguarded return rejects the unvalidated slot. Nil on success, else the failure.
func xanStValuesForwardEvents() any {
	a1 := xanStAllocFresh(xanStInit(), []any{alSym("var"), "e", alSym("str")})
	pr := xanStApp(
		alTail(a1),
		"fn:mk",
		alCons(alSym("fn"), alSym("mk")),
		[]any{alHead(a1)},
		[]any{alSym("values"), alSym("str"), alSym("int")},
	)
	rid := alHead(pr)
	st := alTail(pr)
	rk := []any{alSym("values"), xanUtdKind(alSym("str")), alSym("int")}
	retK := []any{alSym("values"), alSym("str"), alSym("int")}
	bp := xanVcProjectValSlots(rid, alTail(rk), 0, st, nil, nil)
	slot0 := alHead(alAt(bp, 0))
	rn := xanVcCheckRetValue(rid, rk, retK, true, st, "forward test")
	evs := func() any { if alTruthy(alHead(rn)) { return xanStEvs(alTail(rn)) }; return nil }()
	rc := xanVcCheckRetValue(rid, rk, retK, true, xanStWithEvs(st, nil, true), "forward test")
	rb := xanVcCheckValuesRetRanges(
		alAt(bp, 0),
		alAt(bp, 1),
		alTail(retK),
		true,
		alAt(bp, 2),
		"bind test",
	)
	rj := func() any {
		if alTruthy(alHead(rb)) {
			return xanVcCheckRetValue(
				rid,
				rk,
				retK,
				true,
				xanStWithEvs(alTail(rb), xanStEvs(alTail(rb)), true),
				"forward test",
			)
		} else {
			return rb
		}
	}()
	ru := xanVcCheckRetValue(rid, rk, retK, nil, st, "forward test")
	if (!alTruthy(alHead(rn))) {
		return alCat("guarded forwarding of (values str i64) failed: ", alStr(alTail(rn)))
	} else if (!((xanProperListLen(evs) == 1) &&
		alEqual(alAt(alHead(evs), 0), xanEvGuardKind(alSym("str"))) &&
		alEqual(alAt(alHead(evs), 1), []any{slot0}))) {
		return alCat("expected exactly one (ret . \"str\") event on the producer's slot-0 term, got ", alStr(evs))
	} else if alTruthy(alHead(rc)) {
		return "check mode accepted an unjustified forwarded slot re-check"
	} else if (!(alTruthy(xanStrContainsP(alStr(alTail(rc)), "runtime check")))) {
		return alCat("check mode rejected the forwarded slot for another reason: ", alStr(alTail(rc)))
	} else if (!alTruthy(alHead(rj))) {
		return alCat("the bind form's slot event did not justify the forwarded re-check: ", alStr(alTail(rj)))
	} else if alTruthy(alHead(ru)) {
		return "an unguarded return accepted a forwarded unvalidated slot"
	} else {
		return nil
	}
}

// Test 23 (rev-1 R34): three more contract-mode and trap-model gaps, each verified OK before although it is unsound at
// runtime (live-verified at -O1/-O2/GC64K/alien-eval/a64, see tests/regress/sol4_r22_*.aln). A self-recursive, 5-deep or
// otherwise opaque call inside a contract kept a validated result kind, so a (? i64) narrowing assumed fix61, a tuple
// vec-len assumed the length and a guarded callee skipped the contract guard check (CRIT-1); a polymorphic parameter with
// a concrete outer type, guarded at runtime, skipped that check (HIGH-1); a constructor call on a validated x made every
// term a requires equality equated with x "integer-known" in --equiv-orig, and a check that merely re-reads x out of such a
// constructor (it can never trap) counted as a trap event that justified one on such a term (HIGH-2). A guarded lambda
// forwarding an opaque (values ...) now logs its slot guards like an explicit (values ...) (LOW-1). Each fails closed for
// its intended reason.
// !caps: !io
func xanStR34ContractEquiv() any {
	bigOk := "(if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0)"
	id64 := "(def id64 ((x i64)) -> i64 x) "
	frec := alCat(id64, "(def f ((v (vec i64)) (n i64)) -> (? i64) (requires (>= n 0)) (decreases n) ", "(if (= n 0) (id64 (vec-get-or v 0 0)) (f v (- n 1)))) ")
	deep := alCat(id64, "(def d5 ((v (vec i64))) -> (? i64) (id64 (vec-get-or v 0 0))) ", "(def d4 ((v (vec i64))) -> (? i64) (d5 v)) (def d3 ((v (vec i64))) -> (? i64) (d4 v)) ", "(def d2 ((v (vec i64))) -> (? i64) (d3 v)) (def d1 ((v (vec i64))) -> (? i64) (d2 v)) ")
	kHd := "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) "
	kTl := alCat(")) (decreases n) (ensures (= result 1)) (if (= n 0) ", bigOk, " (k v (- n 1))))")
	kfail := "could not prove ensures in k"
	cg := "Contract calls "
	pdecl := alCat("(struct (G a) (v a) (n i64)) (def (h-list a) ((xs (list a))) -> i64 0) ", "(def (h-g a) ((g (G a))) -> i64 0) (def (h-vec a) ((v (vec a))) -> i64 0) ", "(def (h-map k v) ((m (map k v))) -> i64 0) (def (h-pair a b) ((p (pair a b))) -> i64 0) ", "(def (h-fn a b) ((f (fn (a) b))) -> i64 0) (def (h-any a) ((x a)) -> i64 0) ")
	bad := []any{
		alCons(alCat(frec, kHd, "(let ((o (f v 0))) (and (not (null o)) (= o (+ (vec-get-or v 0 0) 0))))", kTl), kfail),
		alCons(alCat(deep, kHd, "(let ((o (d1 v))) (and (not (null o)) (= o (+ (vec-get-or v 0 0) 0))))", kTl), kfail),
		alCons(alCat(frec, "(def unwrap0 ((o (? i64))) -> i64 (if (null o) 0 o)) ", kHd, "(= (unwrap0 (f v 0)) (+ (vec-get-or v 0 0) 0))", kTl), "Type mismatch in call to unwrap0"),
		alCons(alCat(id64, "(def f ((v (vec i64)) (n i64)) -> (tuple i64 i64) (requires (>= n 0)) (decreases n) ", "(if (= n 0) (vec (id64 (vec-get-or v 0 0)) 0) (f v (- n 1)))) ", "(def k ((v (vec i64)) (w (vec i64)) (n i64)) -> i64 ", "(requires (and (>= n 0) (= (vec-len (f v 0)) (vec-len w)))) (decreases n) (ensures (= result 1)) ", "(if (= n 0) (if (= (vec-len w) 2) 1 0) (k v w (- n 1))))"), "vec-len unsupported on type (utd"),
		alCons(alCat("(struct bx (a i64) (s str)) ", id64, "(def f ((v (vec i64)) (n i64)) -> bx (requires (>= n 0)) (decreases n) ", "(if (= n 0) (make-bx (id64 (vec-get-or v 0 0)) \"s\") (f v (- n 1)))) ", "(def use-bx ((p bx)) -> i64 (bx-a p)) ", kHd, "(= (use-bx (f v 0)) (+ (vec-get-or v 0 0) 0))", kTl), alCat(cg, "use-bx ")),
		alCons(alCat(pdecl, "(def r ((v (vec (list i64)))) -> i64 (requires (= (h-list (vec-get-or v 0 nil)) 0)) 0)"), alCat(cg, "h-list ")),
		alCons(alCat(pdecl, "(def r ((v (vec (G i64)))) -> i64 (requires (= (h-g (vec-get-or v 0 (make-G 1 2))) 0)) 0)"), alCat(cg, "h-g ")),
		alCons(alCat(pdecl, "(def r ((xs (list (vec i64))) (d (vec i64))) -> i64 (requires (= (h-vec (list-head-or xs d)) 0)) 0)"), alCat(cg, "h-vec ")),
		alCons(alCat(pdecl, "(def r ((xs (list (map i64 i64))) (d (map i64 i64))) -> i64 ", "(requires (= (h-map (list-head-or xs d)) 0)) 0)"), alCat(cg, "h-map ")),
		alCons(alCat(pdecl, "(def r ((xs (list (pair i64 i64))) (d (pair i64 i64))) -> i64 ", "(requires (= (h-pair (list-head-or xs d)) 0)) 0)"), alCat(cg, "h-pair ")),
		alCons(alCat(pdecl, "(def r ((xs (list (fn (i64) i64))) (d (fn (i64) i64))) -> i64 ", "(requires (= (h-fn (list-head-or xs d)) 0)) 0)"), alCat(cg, "h-fn ")),
	}
	good := []any{
		alCat("(def s ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (decreases n) ", "(ensures (and (>= result 0) (<= result n))) (if (= n 0) 0 (+ 1 (s (- n 1))))) ", "(def u ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (ensures (and (= result (s n)) (>= result 0))) (s n))"),
		alCat("(def fo ((v (vec i64)) (n i64)) -> (? i64) (requires (>= n 0)) (decreases n) (if (= n 0) nil (fo v (- n 1)))) ", "(def w ((v (vec i64))) -> i64 (requires (null (fo v 0))) (ensures (= result 1)) 1) ", "(def even ((n i64)) -> bool (requires (>= n 0)) (decreases n) (if (= n 0) t (if (= n 1) nil (even (- n 2))))) ", "(def ev2 ((n i64)) -> i64 (requires (and (>= n 0) (even n))) (ensures (>= result 0)) n)"),
		alCat(pdecl, "(def r ((xs (list i64)) (vs (list (vec i64))) (d (vec i64))) -> i64 ", "(requires (and (= (h-any (list-head-or xs 0)) 0) (= (h-list xs) 0) (= (h-vec d) 0))) 0)"),
	}
	eqvDecls := "(data Sm (S0) (S1 (v i64))) (struct bx (a i64) (s str)) (struct (G a) (v a) (n i64))"
	rq := "(requires (= x (+ (vec-get-or v 0 0) 0))) "
	rqLe := "(requires (and (<= x (+ (vec-get-or v 0 0) 0)) (<= (+ (vec-get-or v 0 0) 0) x))) "
	rqM := "(requires (match m ((S1 q) (= q x)) ((S0) nil))) "
	fxv := "(def f ((x i64) (v (vec i64))) -> i64 "
	rci := "runtime check (int)"
	eqvBad := []any{
		[]any{
			alCat(fxv, rq, "(let ((w (S1 x)) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			alCat(fxv, rq, "(let ((w (S1 x))) 1))"),
			rci,
		},
		[]any{
			alCat(fxv, rq, "(let ((w (make-G 1 x))) (vec-get-or v 0 0)))"),
			alCat(fxv, rq, "(let ((w (make-G 1 x))) x))"),
			"runtime check (fix)",
		},
		[]any{
			alCat(fxv, rqLe, "(let ((w (S1 x)) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			alCat(fxv, rqLe, "(let ((w (S1 x))) 1))"),
			rci,
		},
		[]any{
			alCat(fxv, "(requires (= x (vec-get-or v 0 0))) (let ((w (make-bx x \"s\")) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			alCat(fxv, "(requires (= x (vec-get-or v 0 0))) (let ((w (make-bx x \"s\"))) 1))"),
			rci,
		},
		[]any{
			alCat("(def f ((x i64) (m Sm)) -> i64 ", rqM, "(let ((w (S1 x))) (match m ((S1 q) (- (+ q 1) q)) ((S0) 1))))"),
			alCat("(def f ((x i64) (m Sm)) -> i64 ", rqM, "(let ((w (S1 x))) (match m ((S1 q) 1) ((S0) 1))))"),
			rci,
		},
		[]any{
			alCat(fxv, rq, "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			alCat(fxv, rq, "(- (+ (G-v (make-G x 0)) 1) x))"),
			rci,
		},
		[]any{
			alCat(fxv, rq, "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
			alCat(fxv, rq, "(match (S1 x) ((S1 q) (- (+ q 1) x)) ((S0) 1)))"),
			rci,
		},
		[]any{
			alCat(fxv, rq, "(vec-get-or v 0 0))"),
			alCat(fxv, rq, "(G-v (make-G x 0)))"),
			"runtime check (fix)",
		},
	}
	eqvGood := []any{
		alCons(alCat(fxv, rq, "(match (S1 x) ((S1 q) (+ q 0)) ((S0) 0)))"), alCat(fxv, rq, "x)")),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G x 0)) 0))", "(def f ((x i64)) -> i64 (requires (< x 100)) x)"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (G-with-v (make-G 0 0) x)) 0))", "(def f ((x i64)) -> i64 (requires (< x 100)) (let ((w (S1 x))) x))"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 x) ((S1 q) (mod (+ q q) 9)) ((S0) 1)))", "(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 x) ((S1 r) (+ (mod (+ r r) 9) 0)) ((S0) 1)))"),
		alCons("(def f ((x i64)) -> i64 (requires (< x 100)) (G-v (make-G x 0)))", "(def f ((x i64)) -> i64 (requires (< x 100)) x)"),
	}
	bfail := xanStRejectedWhy(bad)
	gr := xanStAllRejectedNot(good, 0)
	efail := xanStEqvRejectedWhy(eqvDecls, eqvBad)
	egfail := xanStEqvFirstFail(eqvDecls, eqvGood)
	ifail := xanStIntOkReadbacks()
	vfail := xanStValuesForwardEvents()
	ok := alAnd(
		(bfail == nil),
		func() any {
			return alAnd(
				alHead(gr),
				func() any {
					return ((efail == nil) && (egfail == nil) && (ifail == nil) && (vfail == nil))
				},
			)
		},
	)
	return xanStReport(
		"r34-contract-equiv",
		ok,
		func() any {
			if alTruthy(ok) {
				return alCat("contract call/param leaks rejected=", alStr(xanProperListLen(bad)), "/", alStr(xanProperListLen(bad)), " int-ok requires-equality justifications rejected=", alStr(xanProperListLen(eqvBad)), "/", alStr(xanProperListLen(eqvBad)), " int-ok read-backs=ok values-forward slot events=ok", " valid contracts verified=", alStr(xanProperListLen(good)), "/", alStr(xanProperListLen(good)), " valid equivalences proved=", alStr(xanProperListLen(eqvGood)), "/", alStr(xanProperListLen(eqvGood)))
			} else if (!(bfail == nil)) {
				return bfail
			} else if (!alTruthy(alHead(gr))) {
				return alCat("valid contract suite failed: ", alStr(alTail(gr)))
			} else if (!(efail == nil)) {
				return efail
			} else if (!(egfail == nil)) {
				return alCat("valid equivalence failed: ", egfail)
			} else if (!(ifail == nil)) {
				return ifail
			} else {
				return vfail
			}
		}(),
	)
}

// Execute all 24 built-in self-test suites (kernel forgeries, contracts, ADTs, modules, gaps, hardening, equiv, reader, CG,
// or-hygiene, W2 aliases/poly containers, types-audit soundness, else/or patterns, T7 types/effects, R6, typed lets, W8
// fixes, T9A unions/pid/&rest, trap model, contract guards, R29 contract-mode exploits, R32 and R34 contract/trap-model gaps, T9B effects & length vecs).
// !caps: (!io !try)
func xanRunSelfTest() any {
	t0 := sysTimeNs()
	p1 := xanStKernelForgeries()
	p2 := xanStContracts()
	p3 := xanStRecAdt()
	p4 := xanStModulesLawsParity()
	p5 := xanStIntGaps()
	p6 := xanStHardening()
	p7 := xanStOptEquiv()
	p8 := xanStReader()
	p9 := xanStCallGraph()
	p10 := xanStR5OrHygiene()
	p11 := xanStW2AliasesPolyContainers()
	p12 := xanStTypesAuditSoundness()
	p13 := xanStElseOrPatterns()
	p14 := xanStT7Types()
	p15 := xanStR6SoundnessAndRegressions()
	p16 := xanStTypedLets()
	p17 := xanStW8BugFixes()
	p18 := xanStT9aUnionsPidRest()
	p19 := xanStEquivTrapModel()
	p20 := xanStContractGuards()
	p21 := xanStR29ContractMode()
	p22 := xanStR32ContractEquiv()
	p23 := xanStR34ContractEquiv()
	p24 := xanStT9bEffDataAndLenVecs()
	ok := alAnd(
		p1,
		func() any {
			return alAnd(
				p2,
				func() any {
					return alAnd(
						p3,
						func() any {
							return alAnd(
								p4,
								func() any {
									return alAnd(
										p5,
										func() any {
											return alAnd(
												p6,
												func() any {
													return alAnd(
														p7,
														func() any {
															return alAnd(
																p8,
																func() any {
																	return alAnd(
																		p9,
																		func() any {
																			return alAnd(
																				p10,
																				func() any {
																					return alAnd(
																						p11,
																						func() any {
																							return alAnd(
																								p12,
																								func() any {
																									return alAnd(
																										p13,
																										func() any {
																											return alAnd(
																												p14,
																												func() any {
																													return alAnd(
																														p15,
																														func() any {
																															return alAnd(
																																p16,
																																func() any {
																																	return alAnd(
																																		p17,
																																		func() any {
																																			return alAnd(
																																				p18,
																																				func() any {
																																					return alAnd(
																																						p19,
																																						func() any {
																																							return alAnd(
																																								p20,
																																								func() any {
																																									return alAnd(
																																										p21,
																																										func() any {
																																											return alAnd(p22, func() any { return alAnd(p23, func() any { return p24 }) })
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
	ms := xanFormatMs((sysTimeNs() - t0))
	print(alCat(func() any { if alTruthy(ok) { return "SELF-TEST ALL PASSED in " }; return "SELF-TEST FAILED in " }(), ms, " ms"))
	if alTruthy(ok) {
		return 0
	} else {
		return 1
	}
}

// CLI Argument Parsing & Exported Entrypoint
// Print CLI usage and summary for alien-verify.
// !caps: !io
func xanPrintHelp() any {
	print("Usage: alien-verify --file <path> [--equiv-orig <orig.aln>] [--json] [--stats] | --self-test | --help")
	print("  Pure-Alien certifying formal verifier (0 Lean, 0 Python, 0 libc).")
	print("  Checks purity, caps, types, match exhaustiveness, contracts, termination, laws &")
	print("  optimizer equivalence via an untrusted LIA/CC/poly solver gated by an independent kernel.")
	return 0
}

// Parse CLI flags (--file, --equiv-orig, --json, --stats, --self-test, --help) into an options map.
func xanParseArgs(args XanStrList, opts map[string]any) XanResPair {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xanParseArgs(rest, alPut(opts, "help", true))
		} else if alEqual(a, "--self-test") {
			return xanParseArgs(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--json") {
			return xanParseArgs(rest, alPut(opts, "json", true))
		} else if alEqual(a, "--stats") {
			return xanParseArgs(rest, alPut(opts, "stats", true))
		} else if alEqual(a, "--file") {
			if (rest == nil) {
				return alCons(nil, "--file requires a path")
			} else {
				return xanParseArgs(alTail(rest), alPut(opts, "file", alHead(rest)))
			}
		} else if alEqual(a, "--equiv-orig") {
			if (rest == nil) {
				return alCons(nil, "--equiv-orig requires a path")
			} else {
				return xanParseArgs(alTail(rest), alPut(opts, "equiv-orig", alHead(rest)))
			}
		} else {
			return xanErrCat("unknown argument: ", a)
		}
	}
}

// Exported CLI entrypoint dispatching help, self-test, single-file verification, and --equiv-orig equivalence modes.
// !caps: (!io !fs-ro !try)
func xaCliMain() any {
	t0 := sysTimeNs()
	argv := sysArgv()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xanPrintHelp()
	} else {
		pr := xanParseArgs(args, map[any]any{})
		if (alHead(pr) == nil) {
			return xanErr(alTail(pr))
		} else {
			opts := alTail(pr)
			if alTruthy(alMapGetOr(opts, "help", nil)) {
				return xanPrintHelp()
			} else if alTruthy(alMapGetOr(opts, "self-test", nil)) {
				return xanRunSelfTest()
			} else {
				fp := alMapGetOr(opts, "file", nil)
				origFp := alMapGetOr(opts, "equiv-orig", nil)
				if (fp == nil) {
					return xanErr("missing --file <path> (or --self-test)")
				} else if (!alTruthy(xanRegularFileP(fp))) {
					return xanErr(alCat("input file not found: ", fp))
				} else if ((!(origFp == nil)) && (!alTruthy(xanRegularFileP(origFp)))) {
					return xanErr(alCat("original file not found: ", origFp))
				} else if (!(origFp == nil)) {
					origSrc := readFile(origFp)
					optSrc := readFile(fp)
					er := xanVerifyOptEquiv(origSrc, optSrc)
					ms := xanFormatMs((sysTimeNs() - t0))
					if (alHead(er) == nil) {
						if alTruthy(alGet(opts, "json")) {
							print(alCat("{\"ok\":false,\"stage\":\"verify-native-equiv\",\"orig\":", xanJsonStr(origFp), ",\"file\":", xanJsonStr(fp), ",\"error\":", xanJsonStr(alTail(er)), ",\"ms\":", ms, "}"))
							return 1
						} else {
							return xanErr(alTail(er))
						}
					} else {
						v := alTail(er)
						dcnt := alAt(v, 0)
						rwcnt := alAt(v, 1)
						vcnt := alAt(v, 2)
						ccnt := alAt(v, 3)
						if alTruthy(alGet(opts, "json")) {
							print(alCat("{\"ok\":true,\"stage\":\"verify-native-equiv\",\"orig\":", xanJsonStr(origFp), ",\"file\":", xanJsonStr(fp), ",\"defuns\":", alStr(dcnt), ",\"rewritten\":", alStr(rwcnt), ",\"vcs\":", alStr(vcnt), ",\"kernel_certs\":", alStr(ccnt), ",\"ms\":", ms, "}"))
						} else {
							print(alCat("VERIFY-NATIVE-EQUIV OK defuns=", alStr(dcnt), " rewritten=", alStr(rwcnt), " vcs=", alStr(vcnt), " kernel_certs=", alStr(ccnt), " ms=", ms))
						}
						return 0
					}
				} else {
					src := readFile(fp)
					vr := xanVerifySource(src)
					ms := xanFormatMs((sysTimeNs() - t0))
					if (alHead(vr) == nil) {
						if alTruthy(alGet(opts, "json")) {
							print(alCat("{\"ok\":false,\"stage\":\"verify-native\",\"file\":", xanJsonStr(fp), ",\"error\":", xanJsonStr(alTail(vr)), ",\"ms\":", ms, "}"))
							return 1
						} else {
							return xanErr(alTail(vr))
						}
					} else {
						v := alTail(vr)
						dcnt := alAt(v, 0)
						scnt := alAt(v, 1)
						lcnt := alAt(v, 2)
						vcnt := alAt(v, 3)
						ccnt := alAt(v, 4)
						if alTruthy(alGet(opts, "json")) {
							print(alCat("{\"ok\":true,\"stage\":\"verify-native\",\"file\":", xanJsonStr(fp), ",\"backend\":\"native\",\"defuns\":", alStr(dcnt), ",\"specs\":", alStr(scnt), ",\"laws\":", alStr(lcnt), ",\"vcs\":", alStr(vcnt), ",\"kernel_certs\":", alStr(ccnt), ",\"ms\":", ms, "}"))
						} else {
							print(alCat("VERIFY-NATIVE OK defuns=", alStr(dcnt), " specs=", alStr(scnt), " laws=", alStr(lcnt), " vcs=", alStr(vcnt), " kernel_certs=", alStr(ccnt), " ms=", ms))
						}
						return 0
					}
				}
			}
		}
	}
}

