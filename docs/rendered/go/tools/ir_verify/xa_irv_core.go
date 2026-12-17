// [Alien pure view (go) | 186 fns, 0 structs | 13 effectful]
// effects: sys-exec=4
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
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
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }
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

// Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
type XaiStrList = []string

type XaiIntList = []int64

type XaiStrSet = map[string]bool

type XaiIntSet = map[int64]bool

type XaiStrIntMap = map[string]int64

type XaiBlkMetaMap = map[string]struct{ Head bool; Tail bool }

type XaiIntIntMap = map[int64]int64

type XaiIntListMap = map[int64]XaiIntList

type XaiJtblMap = map[string]XaiIntList

type XaiFpMap = map[int64]any

type XaiStrStrMap = map[string]string

type XaiStrPair = struct{ Head string; Tail string }

type XaiStrPairList = []XaiStrPair

type XaiIntPair = struct{ Head int64; Tail int64 }

type XaiIntPairList = []XaiIntPair

type XaiRslotsMap = any

type XaiRslotsOv = map[int64]any

type XaiBlkVec = []XaiIntPair

type XaiInstMap = map[int64][]any

type XaiInstVec = []any

type XaiAmirSt = []any

type XaiStateMap = map[int64]XaiAmirSt

type XaiCfgMap = map[string]any

type XaiSymCache = map[string]AlSym

type XaiP1State = []XaiStrSet

type XaiP1StateMap = map[int64]XaiP1State

type XaiRpoFrame = struct{ Head int64; Tail XaiIntList }

type XaiEdge = struct{ Head int64; Tail XaiAmirSt }

type XaiEdgeList = []XaiEdge

type XaiPred[A any] = func(A) bool

type XaiNegChecker = func(any) struct{ Head bool; Tail string }

type XaiNegCaseList = []struct{ Head string; Tail any }

// Inline operand extractors for short IR instruction lists (avoid out-of-line rt_b_nth calls on hot paths).
// macro
func xavI1(x any) any {
	return alQuasiquote(alList(alSym("car"), alList(alSym("cdr"), alUnquote(x))))
}

// Extract 3rd element (index 2) of a proper instruction list via inline car/cdr loads.
// macro
func xavI2(x any) any {
	return alQuasiquote(alList(alSym("car"), alList(alSym("cdr"), alList(alSym("cdr"), alUnquote(x)))))
}

// Extract 4th element (index 3) of a proper instruction list via inline car/cdr loads.
// macro
func xavI3(x any) any {
	return alQuasiquote(alList(alSym("car"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alUnquote(x))))))
}

// Extract 5th element (index 4) of a proper instruction list via inline car/cdr loads.
// macro
func xavI4(x any) any {
	return alQuasiquote(alList(alSym("car"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alUnquote(x)))))))
}

// Extract 6th element (index 5) of a proper instruction list via inline car/cdr loads.
// macro
func xavI5(x any) any {
	return alQuasiquote(alList(alSym("car"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alList(alSym("cdr"), alUnquote(x))))))))
}

// Inline single-bit register mask (1 << r) for hot MIR dataflow loops.
// macro
func xavBitm(r any) any {
	return alQuasiquote(alList(alSym("fxshl"), 1, alUnquote(r)))
}

// Inline bit-test predicate on an abstract-state flags word.
// macro
func xavFlagPm(flags any, bit any) any {
	return alQuasiquote(alList(alSym("not"), alList(alSym("fx="), alList(alSym("fxand"), alUnquote(flags), alUnquote(bit)), 0)))
}

// Hygienic multi-value error-chain binder.
// Each step is:
//   ((ok-var ... err-var) expr [custom-err-expr])
//   (let ((var expr) ...))
//   (guard pred-expr err-expr)
// macro
func xavBindOk(failFn any, steps any, body ...any) any {
	if (steps == nil) {
		if (body == nil) {
			return nil
		} else if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		st := alHead(steps)
		if alEq(alHead(st), alSym("let")) {
			return alQuasiquote(alList(alSym("let*"), alUnquote(alHead(alTail(st))), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body))))
		} else if alEq(alHead(st), alSym("guard")) {
			return alQuasiquote(alList(alSym("if"), alList(alSym("not"), alUnquote(alHead(alTail(st)))), alList(alUnquote(failFn), alUnquote(nth(2, st))), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body))))
		} else {
			vars := alHead(st)
			expr := alHead(alTail(st))
			okv := alHead(vars)
			errExpr := func() any { if pairp(alTail(alTail(st))) { return nth(2, st) }; return alHead(reverse(vars)) }()
			return alQuasiquote(alList(alSym("bind"), alUnquote(vars), alUnquote(expr), alList(alSym("if"), alList(alSym("null"), alUnquote(okv)), alList(alUnquote(failFn), alUnquote(errExpr)), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body)))))
		}
	}
}

// Prepend multiple (list ...) instruction specs onto acc in order.
// macro
func xavPushInsts(acc any, specs ...any) any {
	if (specs == nil) {
		return acc
	} else {
		return alQuasiquote(alList(alSym("cons"), alList(alSym("list"), alUnquoteSplice(alHead(specs))), alList(alSym("xav-push-insts"), alUnquote(acc), alUnquoteSplice(alTail(specs)))))
	}
}

// Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
// macro
func xavNegCase(name any, noalloc any, insts ...any) any {
	return alQuasiquote(alList(alSym("cons"), alUnquote(name), alList(alSym("list"), alList(alSym("list"), alList(alSym("quote"), alSym("xa-ir-dump")), alUnquote(noalloc), nil, alList(alSym("list"), alUnquoteSplice(insts))))))
}

// Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
// macro
func xavNegFramed(name any, noalloc any, fnName any, nslots any, body ...any) any {
	return alQuasiquote(alList(alSym("xav-neg-case"), alUnquote(name), alUnquote(noalloc), alList(alSym("list"), 0, alUnquote(fnName)), alList(alSym("list"), 18, 5), alList(alSym("list"), 1, 5, 4), alList(alSym("list"), 20, alUnquote(nslots)), alList(alSym("list"), 18, 3), alList(alSym("list"), 18, 14), alList(alSym("list"), 18, 15), alUnquoteSplice(body), alList(alSym("list"), 2, 15, 5, -32), alList(alSym("list"), 2, 14, 5, -24), alList(alSym("list"), 2, 3, 5, -16), alList(alSym("list"), 1, 4, 5), alList(alSym("list"), 19, 5), alList(alSym("list"), 21)))
}

// Return a 3-value failure tuple for xav-bind-ok error-chaining.
func xavFail3(msg string) (bool, any, string) {
	return nil, nil, msg
}

// Write text to stdout without duplicating a trailing newline.
// !caps: !io
func xavWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, alWrap((n - 1))) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Write text to stderr (falling back to stdout when /dev/stderr is absent).
// !caps: (!io !fs-ro)
func xavWriteStderr(s string) any {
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
		return xavWriteStdout(s)
	}
}

// Print a formatted CLI error to stderr and return failure exit code 1.
// !caps: (!io !fs-ro)
func xavErr(msg string) int64 {
	xavWriteStderr(alCat("alien-ir-verify: error: ", msg, "\n"))
	return 1
}

// Tail-recursively prepend reversed list elements onto a tail without stack growth.
func xavRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xavRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
func xavAppendFast[A any](xs []A, ys []A) []A {
	return xavRevAppend(reverse(xs), ys)
}

// Return true if every element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
func xavListAllP[A any](pred func(A) bool, xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xavListAllP(pred, alTail(xs))
	} else {
		return nil
	}
}

// Return true if any element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
func xavListAnyP[A any](pred func(A) bool, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(pred(alHead(xs))) {
		return true
	} else {
		return xavListAnyP(pred, alTail(xs))
	}
}

// Left-fold a list using an effect-polymorphic accumulator step function.
// !caps: !e
func xavListFold[A any, B any](f func(B, A) B, acc B, xs []A) B {
	if (xs == nil) {
		return acc
	} else {
		return xavListFold(f, f(acc, alHead(xs)), alTail(xs))
	}
}

// Tail-recursive proper-list length counter returning -1 on improper/dotted lists (4x unrolled).
func xavListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if (!pairp(xs)) {
		return -1
	} else {
		t1 := alTail(xs)
		if (t1 == nil) {
			return alWrap((acc + 1))
		} else if (!pairp(t1)) {
			return -1
		} else {
			t2 := alTail(t1)
			if (t2 == nil) {
				return alWrap((acc + 2))
			} else if (!pairp(t2)) {
				return -1
			} else {
				t3 := alTail(t2)
				if (t3 == nil) {
					return alWrap((acc + 3))
				} else if (!pairp(t3)) {
					return -1
				} else {
					return xavListLenLoop(alTail(t3), alWrap((acc + 4)))
				}
			}
		}
	}
}

// Return proper list length or -1 for dotted lists during strict instruction arity checks.
// Unrolls lengths 0..6 inline to avoid recursive calls on 1..6-element IR instructions.
func xavListLen(xs any) int64 {
	if (xs == nil) {
		return 0
	} else if (!pairp(xs)) {
		return -1
	} else {
		t1 := alTail(xs)
		if (t1 == nil) {
			return 1
		} else if (!pairp(t1)) {
			return -1
		} else {
			t2 := alTail(t1)
			if (t2 == nil) {
				return 2
			} else if (!pairp(t2)) {
				return -1
			} else {
				t3 := alTail(t2)
				if (t3 == nil) {
					return 3
				} else if (!pairp(t3)) {
					return -1
				} else {
					t4 := alTail(t3)
					if (t4 == nil) {
						return 4
					} else if (!pairp(t4)) {
						return -1
					} else {
						t5 := alTail(t4)
						if (t5 == nil) {
							return 5
						} else if (!pairp(t5)) {
							return -1
						} else {
							t6 := alTail(t5)
							if (t6 == nil) {
								return 6
							} else if (!pairp(t6)) {
								return -1
							} else {
								return xavListLenLoop(t6, 6)
							}
						}
					}
				}
			}
		}
	}
}

// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// !caps: !io
func xavMsSince(t0 any) int64 {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Return true if a byte is ASCII space, tab, LF, or CR.
func xavIsWs(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Scan forward past leading ASCII whitespace and return the first non-whitespace index.
func xavTrimLeft(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if alTruthy(xavIsWs(alAt(s, i))) {
		return xavTrimLeft(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Scan backward past trailing ASCII whitespace and return the trimmed end index.
func xavTrimRight(s string, end int64, lo int64) int64 {
	if (end <= lo) {
		return lo
	} else if alTruthy(xavIsWs(alAt(s, alWrap((end - 1))))) {
		return xavTrimRight(s, alWrap((end - 1)), lo)
	} else {
		return end
	}
}

// Strip leading and trailing ASCII whitespace from a string.
func xavTrim(s string) string {
	n := alLen(s)
	lo := xavTrimLeft(s, 0, n)
	hi := xavTrimRight(s, n, lo)
	if (lo >= hi) {
		return ""
	} else {
		return alSub(s, lo, hi)
	}
}

// Tail-recursively trim trailing CR/LF bytes from command output.
func xavRstripNlLoop(s string, end int64) string {
	if (end <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((end - 1)))
		if ((cc == 10) || (cc == 13)) {
			return xavRstripNlLoop(s, alWrap((end - 1)))
		} else {
			return alSub(s, 0, end)
		}
	}
}

// Strip trailing CR/LF characters from a string.
func xavRstripNl(s string) string {
	return xavRstripNlLoop(s, alLen(s))
}

// Cap diagnostic stdout/stderr snippets to a maximum byte length.
func xavTrunc(s string, maxn int64) string {
	if (alLen(s) <= maxn) {
		return s
	} else {
		return alSub(s, 0, maxn)
	}
}

// Match a literal prefix without an interpreted per-byte loop.
func xavStrStartsWithP(s string, pfx string) bool {
	return stringEqAt(s, 0, pfx)
}

// Match a literal suffix, rejecting shorter strings before computing the offset.
func xavStrEndsWithP(s string, sfx string) bool {
	start := alWrap((alLen(s) - alLen(sfx)))
	return ((start >= 0) && alTruthy(stringEqAt(s, start, sfx)))
}

// Return true if haystack contains the literal substring.
func xavStrContainsP(hay string, needle string) bool {
	return (stringFind(hay, needle, 0) >= 0)
}

// Verify that every byte in a string slice is an ASCII decimal digit (0-9).
func xavAllDigitsP(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else {
		cc := alAt(s, i)
		if ((cc >= 48) && (cc <= 57)) {
			return xavAllDigitsP(s, alWrap((i + 1)), end)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Return true if a byte is an ASCII hexadecimal digit.
func xavIsHexCharP(cc int64) bool {
	return (((cc >= 48) && (cc <= 57)) || ((cc >= 97) && (cc <= 102)) || ((cc >= 65) && (cc <= 70)))
}

// Tail-recursive hex-character check over a string range.
func xavAllHexLoop(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else if alTruthy(xavIsHexCharP(alAt(s, i))) {
		return xavAllHexLoop(s, alWrap((i + 1)), end)
	} else {
		return nil
	}
}

// Return true if a non-empty string consists solely of hexadecimal digits.
func xavAllHexP(s string) bool {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xavAllHexLoop(s, 0, n)
	}
}

// Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
func xavHexVal(cc int64) int64 {
	if ((cc >= 48) && (cc <= 57)) {
		return alWrap((cc - 48))
	} else if ((cc >= 97) && (cc <= 102)) {
		return alWrap((cc - 87))
	} else if ((cc >= 65) && (cc <= 70)) {
		return alWrap((cc - 55))
	} else {
		return -1
	}
}

// Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
func xavParseHexLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		d := xavHexVal(alAt(s, i))
		if (d < 0) {
			return nil
		} else {
			return xavParseHexLoop(s, alWrap((i + 1)), n, ((acc * 16) + d))
		}
	}
}

// Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
func xavParseHex(s string) any {
	s1 := func() any { if alTruthy(xavStrStartsWithP(s, "0x")) { return alSub(s, 2, alLen(s)) }; return s }()
	n := alLen(s1)
	if (n == 0) {
		return nil
	} else {
		return xavParseHexLoop(s1, 0, n, 0)
	}
}

// Join a directory path and filename with a single slash separator.
func xavPathJoin(dir string, name string) string {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, alWrap((n - 1))) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Return true if path exists and is a regular file (S_IFREG) under guarded sys-stat (failing closed on EACCES/ELOOP/FIFO).
// !caps: (!fs-ro !try)
func xavFileExistsP(path string) bool {
	sr := xaTry(
		func() any {
			return sysStat(path)
		},
	)
	st := func() any { if (vecp(sr) && alEq(alAt(sr, 0), alSym("ok"))) { return alAt(sr, 1) }; return nil }()
	return ((!(st == nil)) && ((nth(2, st) & 61440) == 32768))
}

// Return true if path is an existing regular file (S_IFREG) with any execute bit set, failing closed on stat errors.
// !caps: (!fs-ro !try)
func xavExecutableP(path string) bool {
	sr := xaTry(
		func() any {
			return sysStat(path)
		},
	)
	st := func() any { if (vecp(sr) && alEq(alAt(sr, 0), alSym("ok"))) { return alAt(sr, 1) }; return nil }()
	return ((!(st == nil)) && ((nth(2, st) & 61440) == 32768) && (!((nth(2, st) & 73) == 0)))
}

// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// !caps: (!fs-ro !exec !try)
func xavResolveTool(name string) *string {
	if alTruthy(xavExecutableP(alCat("/usr/bin/", name))) {
		return alCat("/usr/bin/", name)
	} else if alTruthy(xavExecutableP(alCat("/bin/", name))) {
		return alCat("/bin/", name)
	} else if alTruthy(xavExecutableP(alCat("/usr/local/bin/", name))) {
		return alCat("/usr/local/bin/", name)
	} else {
		shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac"
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
		found := func() any { if (nth(0, ex) == 0) { return xavTrim(nth(1, ex)) }; return "" }()
		if ((alLen(found) > 0) && alTruthy(xavExecutableP(found))) {
			return found
		} else {
			panic("non-exhaustive")
		}
	}
}

// Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
// !caps: !exec
func xavMktempDir() struct{ Head bool; Tail string } {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; umask 077; base=\"${TMPDIR:-/tmp}\"; case \"$base\" in /*) ;; *) base=/tmp ;; esac; d=$(mktemp -d -- \"$base/xa_irv.XXXXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"",
		},
		"",
	)
	rc := nth(0, ex)
	td := xavRstripNl(nth(1, ex))
	if ((rc == 0) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return struct{ Head bool; Tail string }{Head: true, Tail: td}
	} else {
		return struct{ Head bool; Tail string }{Head: nil, Tail: "failed to create private temporary directory"}
	}
}

// Recursively delete an absolute scratch directory after verification completes.
// !caps: !exec
func xavRmRf(td *string) any {
	if ((!(td == nil)) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	} else {
		return nil
	}
}

// Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
// !caps: !exec
func xavRunCmd(argv XaiStrList, label string) (bool, string) {
	res := sysExec(argv, "")
	rc := nth(0, res)
	out := nth(1, res)
	err := nth(2, res)
	if ((rc < 0) || (rc >= 128)) {
		return nil, alCat(label, " SIGNAL CRASH rc=", alStr(rc), " out=", xavTrunc(out, 180), " err=", xavTrunc(err, 180))
	} else if (!(rc == 0)) {
		return nil, alCat(label, " failed rc=", alStr(rc), " out=", xavTrunc(out, 180), " err=", xavTrunc(err, 180))
	} else {
		return true, out
	}
}

// Tail-recursively split a buffer on LF bytes using bytes-find-byte.
func xavSplitLinesLoop(s string, i int64, n int64, acc XaiStrList) XaiStrList {
	if (i >= n) {
		return reverse(acc)
	} else {
		nl := bytesFindByte(s, i, 10)
		if (nl < 0) {
			return reverse(alCons(alSub(s, i, n), acc))
		} else {
			return xavSplitLinesLoop(s, alWrap((nl + 1)), n, alCons(alSub(s, i, nl), acc))
		}
	}
}

// Split subprocess output into a list of newline-delimited lines.
func xavSplitLines(s string) XaiStrList {
	return xavSplitLinesLoop(s, 0, alLen(s), nil)
}

// Insert the entries of set `src` missing from set `dst` into `dst` (an unordered zero-allocation map-fold: the
// union does not depend on the visiting order, so no sorted key list is built).
// local
func xavMapUnionInto(src XaiStrSet, dst XaiStrSet) XaiStrSet {
	return alMapFold(func(acc XaiStrSet, k any, v any) XaiStrSet {
		if alHas(acc, k) {
			return acc
		} else {
			return alNarrow[XaiStrSet](alPut(acc, k, v))
		}
	}, dst, src)
}

// Union the P1 sets, retaining either input unchanged when they already agree.
func xavMapUnion(a XaiStrSet, b XaiStrSet) XaiStrSet {
	if alEq(a, b) {
		return a
	} else if (alLen(a) == 0) {
		return b
	} else if (alLen(b) == 0) {
		return a
	} else if (alLen(a) < alLen(b)) {
		return xavMapUnionInto(a, b)
	} else {
		return xavMapUnionInto(b, a)
	}
}

// Compare boolean sets without materializing and sorting their keys.
func xavSetEqP[K any](a map[K]bool, b map[K]bool) bool {
	return alEqual(a, b)
}

// Encode a live rslots tag (`nil`, `'fx`, `'nfx`, `'nfx-nil`, `'uninit`, `t`, `'clob`, `'adr`) into a 3-bit code
// `0..7`, or `-1` for any other tag (such as legacy `'alloc`, which routes to the overflow HAMT map losslessly).
// `'clob` (code 6) marks a frame spill of a call-clobbered dead register (top of the join lattice); `'adr` (code 7)
// marks an R2-03 address spill right below `'clob`.
// local
func xavRsEnc(v any) int64 {
	if (v == nil) {
		return 0
	} else if alEq(v, alSym("fx")) {
		return 1
	} else if alEq(v, alSym("nfx")) {
		return 2
	} else if alEq(v, alSym("nfx-nil")) {
		return 3
	} else if alEq(v, alSym("uninit")) {
		return 4
	} else if alEq(v, true) {
		return 5
	} else if alEq(v, alSym("clob")) {
		return 6
	} else if alEq(v, alSym("adr")) {
		return 7
	} else {
		return -1
	}
}

// Decode a 3-bit rslots code `0..7` back to its symbolic/boolean tag.
// local
func xavRsDec(c int64) any {
	__xar_case_k := c
	switch __xar_case_k {
	case 0:
		return nil
	case 1:
		return alSym("fx")
	case 2:
		return alSym("nfx")
	case 3:
		return alSym("nfx-nil")
	case 4:
		return alSym("uninit")
	case 6:
		return alSym("clob")
	case 7:
		return alSym("adr")
	default:
		return true
	}
}

// Replace 3-bit lane `slot` (`0..18`, bits `0..56`, leaving bits `57..60` always zero) in word `w` with code `c` (`0..7`).
// local
func xavRsSetLane(w int64, slot int64, c int64) int64 {
	sh := alWrap((slot * 3))
	return ((w & (alWrap(alShl(7, sh)) ^ -1)) | alWrap(alShl(c, sh)))
}

// Read slot tag at rbp-relative offset `off` from compact bit-packed `rs` (`i64` for slots 0..18, or `(w0 w1 . ov)`).
func xavRsGet(rs XaiRslotsMap, off int64) any {
	if alEq(rs, 0) {
		return nil
	} else if (((off & 7) == 0) && (off <= -16)) {
		slot := alShr(alWrap((-16 - off)), 3)
		if (slot < 19) {
			w0 := func() any { if numberp(rs) { return rs }; return alHead(rs) }()
			c := (alShr(w0, alWrap((slot * 3))) & 7)
			if (!(c == 0)) {
				return xavRsDec(c)
			} else if numberp(rs) {
				return nil
			} else {
				ov := alTail(alTail(rs))
				if (alLen(ov) == 0) {
					return nil
				} else {
					return alGet(ov, off)
				}
			}
		} else if numberp(rs) {
			return nil
		} else if (slot < 38) {
			c := (alShr(alHead(alTail(rs)), alWrap((alWrap((slot - 19)) * 3))) & 7)
			if (!(c == 0)) {
				return xavRsDec(c)
			} else {
				ov := alTail(alTail(rs))
				if (alLen(ov) == 0) {
					return nil
				} else {
					return alGet(ov, off)
				}
			}
		} else {
			ov := alTail(alTail(rs))
			if (alLen(ov) == 0) {
				return nil
			} else {
				return alGet(ov, off)
			}
		}
	} else if numberp(rs) {
		return nil
	} else {
		ov := alTail(alTail(rs))
		if (alLen(ov) == 0) {
			return nil
		} else {
			return alGet(ov, off)
		}
	}
}

// Update slot tag at rbp-relative offset `off` in compact bit-packed `rs`, preserving eq when unchanged,
// keeping slots `0..18` (`-16..-160`) as an unboxed 57-bit fixnum, slots `19..37` (`-168..-312`) in `w1`,
// and routing deeper slots or unknown tags to the overflow HAMT map `ov`.
func xavRsPut(rs XaiRslotsMap, off int64, val any) XaiRslotsMap {
	c := xavRsEnc(val)
	if ((c >= 0) && ((off & 7) == 0) && (off <= -16) && (off >= -160)) {
		slot := alShr(alWrap((-16 - off)), 3)
		w0 := func() any { if numberp(rs) { return rs }; return alHead(rs) }()
		nw0 := xavRsSetLane(w0, slot, c)
		if numberp(rs) {
			if (nw0 == w0) {
				return rs
			} else {
				return nw0
			}
		} else {
			w1 := alHead(alTail(rs))
			ov := alTail(alTail(rs))
			nov := func() any { if ((alLen(ov) > 0) && alHas(ov, off)) { return alDel(ov, off) }; return ov }()
			if ((nw0 == w0) && alEq(nov, ov)) {
				return rs
			} else if ((w1 == 0) && (alLen(nov) == 0)) {
				return nw0
			} else {
				return alCons(nw0, alCons(w1, nov))
			}
		}
	} else if ((c >= 0) && ((off & 7) == 0) && (off <= -168) && (off >= -312)) {
		slot := alWrap((alShr(alWrap((-16 - off)), 3) - 19))
		w0 := func() any { if numberp(rs) { return rs }; return alHead(rs) }()
		w1 := func() any { if numberp(rs) { return 0 }; return alHead(alTail(rs)) }()
		ov := func() any { if numberp(rs) { return map[any]any{} }; return alTail(alTail(rs)) }()
		nw1 := xavRsSetLane(w1, slot, c)
		nov := func() any { if ((alLen(ov) > 0) && alHas(ov, off)) { return alDel(ov, off) }; return ov }()
		if ((nw1 == w1) && alEq(nov, ov)) {
			return rs
		} else if ((nw1 == 0) && (alLen(nov) == 0)) {
			return w0
		} else {
			return alCons(w0, alCons(nw1, nov))
		}
	} else {
		w0a := func() any { if numberp(rs) { return rs }; return alHead(rs) }()
		w1a := func() any { if numberp(rs) { return 0 }; return alHead(alTail(rs)) }()
		ov := func() any { if numberp(rs) { return map[any]any{} }; return alTail(alTail(rs)) }()
		w0 := func() any { if (((off & 7) == 0) && (off <= -16) && (off >= -160)) { return xavRsSetLane(w0a, alShr(alWrap((-16 - off)), 3), 0) }; return w0a }()
		w1 := func() any { if (((off & 7) == 0) && (off <= -168) && (off >= -312)) { return xavRsSetLane(w1a, alWrap((alShr(alWrap((-16 - off)), 3) - 19)), 0) }; return w1a }()
		oldv := func() any { if (alLen(ov) == 0) { return nil }; return alGet(ov, off) }()
		if ((w0 == w0a) && (w1 == w1a) && alEq(oldv, val)) {
			return rs
		} else {
			nov := func() any { if (val == nil) { return alDel(ov, off) }; return alPut(ov, off, val) }()
			if ((w1 == 0) && (alLen(nov) == 0)) {
				return w0
			} else {
				return alCons(w0, alCons(w1, nov))
			}
		}
	}
}

// Delete slot tag at rbp-relative offset `off` from compact bit-packed `rs`.
func xavRsDel(rs XaiRslotsMap, off int64) XaiRslotsMap {
	if alEq(rs, 0) {
		return rs
	} else {
		return xavRsPut(rs, off, nil)
	}
}

// Join two 3-bit slot codes `ca`, `cb` using the exact `xav-rslots-merge-val` lattice.
// local
func xavRsMergeCode(ca int64, cb int64) int64 {
	if ((ca == 6) || (cb == 6)) {
		return 6
	} else if ((ca == 7) || (cb == 7)) {
		return 7
	} else if ((ca == 5) || (cb == 5)) {
		return 5
	} else if ((ca == 4) || (cb == 4)) {
		return 4
	} else if ((ca == 2) || (cb == 2)) {
		return 2
	} else if ((ca == 3) || (cb == 3)) {
		return 3
	} else if ((ca == 1) && (cb == 1)) {
		return 1
	} else {
		return 0
	}
}

// Merge differing 3-bit lanes of two 57-bit fixnum slot words `wa`, `wb` (19 lanes, bounded by `sh < 57`).
// local
func xavRsMergeWord(wa int64, wb int64, diff int64, sh int64) int64 {
	if ((diff == 0) || (sh >= 57)) {
		return wa
	} else if ((diff & 7) == 0) {
		return xavRsMergeWord(wa, wb, alShr(diff, 3), alWrap((sh + 3)))
	} else {
		ca := (alShr(wa, sh) & 7)
		cb := (alShr(wb, sh) & 7)
		cm := xavRsMergeCode(ca, cb)
		wa1 := func() any { if (cm == ca) { return wa }; return ((wa & (alWrap(alShl(7, sh)) ^ -1)) | alWrap(alShl(cm, sh))) }()
		return xavRsMergeWord(wa1, wb, alShr(diff, 3), alWrap((sh + 3)))
	}
}

// Join stack-slot taints. A call-clobbered dead spill (`'clob`) dominates `'adr`, which dominates plain raw taint;
// an allocation pointer survives only when both paths agree.
func xavRslotsMergeVal(va any, vb any) any {
	if (alEq(va, alSym("clob")) || alEq(vb, alSym("clob"))) {
		return alSym("clob")
	} else if (alEq(va, alSym("adr")) || alEq(vb, alSym("adr"))) {
		return alSym("adr")
	} else if (alEq(va, true) || alEq(vb, true)) {
		return true
	} else if (alEq(va, alSym("alloc")) && alEq(vb, alSym("alloc"))) {
		return alSym("alloc")
	} else if (alEq(va, alSym("alloc")) || alEq(vb, alSym("alloc"))) {
		return true
	} else if (alEq(va, alSym("uninit")) || alEq(vb, alSym("uninit"))) {
		return alSym("uninit")
	} else if (alEq(va, alSym("nfx")) || alEq(vb, alSym("nfx"))) {
		return alSym("nfx")
	} else if (alEq(va, alSym("nfx-nil")) || alEq(vb, alSym("nfx-nil"))) {
		return alSym("nfx-nil")
	} else if (alEq(va, alSym("fx")) && alEq(vb, alSym("fx"))) {
		return alSym("fx")
	} else {
		return nil
	}
}

// Update only left-hand overflow slots whose taint changes in the join.
func xavRslotsMergeLeft(ks XaiIntList, a XaiRslotsOv, b XaiRslotsOv) XaiRslotsOv {
	if (ks == nil) {
		return a
	} else {
		k := alHead(ks)
		old := alGet(a, k)
		v := xavRslotsMergeVal(old, alGet(b, k))
		return xavRslotsMergeLeft(
			alTail(ks),
			func() any {
				if alEq(v, old) {
					return a
				} else if (v == nil) {
					return alDel(a, k)
				} else {
					return alPut(a, k, v)
				}
			}(),
			b,
		)
	}
}

// Add right-only overflow slots not in `orig-a`, demoting allocation pointers that lack left-hand proof.
func xavRslotsMergeRight(ks XaiIntList, origA XaiRslotsOv, acc XaiRslotsOv, b XaiRslotsOv) XaiRslotsOv {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v := func() any { if alHas(origA, k) { return nil }; return xavRslotsMergeVal(nil, alGet(b, k)) }()
		return xavRslotsMergeRight(
			alTail(ks),
			origA,
			func() any { if (v == nil) { return acc }; return alPut(acc, k, v) }(),
			b,
		)
	}
}

// Fast pointer-first equality for overflow HAMT rslots maps (zero `map-keys` sort).
// local
func xavRslotsOvEqP(a XaiRslotsOv, b XaiRslotsOv) bool {
	if alEq(a, b) {
		return true
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else if (alLen(a) == 0) {
		return true
	} else {
		return alMapFold(func(ok bool, k int64, va any) bool {
			return (alTruthy(ok) && alHas(b, k) && alEq(va, alGet(b, k)))
		}, true, a)
	}
}

// Fast O(1) equality for compact bit-packed `rslots` (1 instruction for <= 19-slot frames).
func xavRslotsEqP(a XaiRslotsMap, b XaiRslotsMap) bool {
	if alEq(a, b) {
		return true
	} else if (numberp(a) || numberp(b)) {
		return nil
	} else {
		return ((alHead(a) == alHead(b)) &&
			(alHead(alTail(a)) == alHead(alTail(b))) &&
			alTruthy(xavRslotsOvEqP(alTail(alTail(a)), alTail(alTail(b)))))
	}
}

// Fold overflow keys `ks` into `acc` using full `(xav-rs-get a k)` / `(xav-rs-get b k)` so mixed packed+overflow slots stay canonical.
// local
func xavRslotsMergeOvKeys(ks XaiIntList, a XaiRslotsMap, b XaiRslotsMap, acc XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v := xavRslotsMergeVal(xavRsGet(a, k), xavRsGet(b, k))
		return xavRslotsMergeOvKeys(alTail(ks), a, b, xavRsPut(acc, k, v))
	}
}

// True when any overflow key in `ks` falls in the 38-slot packed range (`-312..-16`, 8-aligned; only synthetic legacy `'alloc` slots).
// local
func xavRsOvHasPackedP(ks XaiIntList) bool {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		k := alHead(ks)
		return ((k <= -16) && (k >= -312) && ((k & 7) == 0))
	}()) {
		return true
	} else {
		return xavRsOvHasPackedP(alTail(ks))
	}
}

// Merge two compact bit-packed `rslots` values with zero allocation for <= 19-slot frames and shared-HAMT fast paths.
func xavRslotsMerge(a XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if alEq(a, b) {
		return a
	} else if (numberp(a) && numberp(b)) {
		return xavRsMergeWord(a, b, (a ^ b), 0)
	} else {
		w0a := func() any { if numberp(a) { return a }; return alHead(a) }()
		w1a := func() any { if numberp(a) { return 0 }; return alHead(alTail(a)) }()
		ova := func() any { if numberp(a) { return map[any]any{} }; return alTail(alTail(a)) }()
		w0b := func() any { if numberp(b) { return b }; return alHead(b) }()
		w1b := func() any { if numberp(b) { return 0 }; return alHead(alTail(b)) }()
		ovb := func() any { if numberp(b) { return map[any]any{} }; return alTail(alTail(b)) }()
		nw0 := func() any { if (w0a == w0b) { return w0a }; return xavRsMergeWord(w0a, w0b, (w0a ^ w0b), 0) }()
		nw1 := func() any { if (w1a == w1b) { return w1a }; return xavRsMergeWord(w1a, w1b, (w1a ^ w1b), 0) }()
		if (alEq(ova, ovb) || ((alLen(ova) == 0) && (alLen(ovb) == 0))) {
			if ((nw1 == 0) && (alLen(ova) == 0)) {
				return nw0
			} else if ((!numberp(a)) && (nw0 == w0a) && (nw1 == w1a)) {
				return a
			} else {
				return alCons(nw0, alCons(nw1, ova))
			}
		} else {
			ka := func() any { if (alLen(ova) == 0) { return nil }; return mapKeys(ova) }()
			kb := func() any { if (alLen(ovb) == 0) { return nil }; return mapKeys(ovb) }()
			if (alTruthy(xavRsOvHasPackedP(ka)) || alTruthy(xavRsOvHasPackedP(kb))) {
				base := func() any { if (nw1 == 0) { return nw0 }; return alCons(nw0, alCons(nw1, map[any]any{})) }()
				r1 := func() any { if (ka == nil) { return base }; return xavRslotsMergeOvKeys(ka, a, b, base) }()
				r2 := func() any { if (kb == nil) { return r1 }; return xavRslotsMergeOvKeys(kb, a, b, r1) }()
				if alTruthy(xavRslotsEqP(a, r2)) {
					return a
				} else {
					return r2
				}
			} else {
				nov0 := func() any { if (ka == nil) { return ova }; return xavRslotsMergeLeft(ka, ova, ovb) }()
				nov := func() any { if (kb == nil) { return nov0 }; return xavRslotsMergeRight(kb, ova, nov0, ovb) }()
				if ((nw1 == 0) && (alLen(nov) == 0)) {
					return nw0
				} else if ((!numberp(a)) && (nw0 == w0a) && (nw1 == w1a) && alEq(nov, ova)) {
					return a
				} else {
					return alCons(nw0, alCons(nw1, nov))
				}
			}
		}
	}
}

// True when any slot in 57-bit word `w` (starting at `slot`, bounded to `rem` lanes) is raw (`5/6/7`) below `hi` or `'uninit` (`4`) below `lo`.
func xavRsWordBadP(w int64, slot int64, rem int64, lo int64, hi int64) bool {
	if ((w == 0) || (rem <= 0) || (slot >= hi)) {
		return nil
	} else {
		c := (w & 7)
		if ((c >= 5) || ((c == 4) && (slot < lo))) {
			return true
		} else {
			return xavRsWordBadP(alShr(w, 3), alWrap((slot + 1)), alWrap((rem - 1)), lo, hi)
		}
	}
}

// Clear every `'fx` (code 1) 3-bit lane in 57-bit word `w` to `0` (`nil`), bounded by `sh < 57`.
func xavRsWordDropFx(w int64, cur int64, sh int64) int64 {
	if ((cur == 0) || (sh >= 57)) {
		return w
	} else if ((cur & 7) == 1) {
		return xavRsWordDropFx((w & (alWrap(alShl(7, sh)) ^ -1)), alShr(cur, 3), alWrap((sh + 3)))
	} else {
		return xavRsWordDropFx(w, alShr(cur, 3), alWrap((sh + 3)))
	}
}

// Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
func xavNfxP(nfx int64, r int64) bool {
	return (!((nfx & xavBit(r)) == 0))
}

// Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
func xavNfxSet(nfx int64, r int64) int64 {
	return (nfx | xavBit(r))
}

// Clear GPR `r`'s non-fixnum bit in the low 16 bits of `nfx`, preserving packed MUST-nil bits 16..59.
func xavNfxClr(nfx int64, r int64) int64 {
	return (nfx & (xavBit(r) ^ -1))
}

// Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
func xavNfxPut(nfx int64, r int64, flag any) int64 {
	if alTruthy(flag) {
		return xavNfxSet(nfx, r)
	} else {
		return xavNfxClr(nfx, r)
	}
}

// Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
func xavRegName(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rcx"
	case 2:
		return "rdx"
	case 3:
		return "rbx"
	case 4:
		return "rsp"
	case 5:
		return "rbp"
	case 6:
		return "rsi"
	case 7:
		return "rdi"
	case 8:
		return "r8"
	case 9:
		return "r9"
	case 10:
		return "r10"
	case 11:
		return "r11"
	case 12:
		return "r12"
	case 13:
		return "r13"
	case 14:
		return "r14"
	case 15:
		return "r15"
	default:
		return alCat("r?", alStr(r))
	}
}

// Normalize numeric or string IR labels into a unified map key.
func xavLblKey(lbl any) any {
	if numberp(lbl) {
		return alCat(".L#", alStr(lbl))
	} else {
		return lbl
	}
}

// Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
func xavValidCcP(cc any) bool {
	if (!stringp(cc)) {
		return nil
	} else {
		return (alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "l") ||
			alEqual(cc, "le") ||
			alEqual(cc, "g") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "b") ||
			alEqual(cc, "be") ||
			alEqual(cc, "a") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "o") ||
			alEqual(cc, "no") ||
			alEqual(cc, "s") ||
			alEqual(cc, "ns"))
	}
}

// Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
// NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!).
// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) rejection of non-trap symbols.
func xavTrapLabelP(lbl any) bool {
	if (!(stringp(lbl) && (alLen(lbl) >= 6) && alTruthy(stringEqAt(lbl, 0, "rt_")))) {
		return nil
	} else {
		__xar_case_k := alAt(lbl, 3)
		switch __xar_case_k {
		case 98:
			return (alEqual(lbl, "rt_b_error") ||
				alEqual(lbl, "rt_b_error_str") ||
				alEqual(lbl, "rt_b_error_sb") ||
				alEqual(lbl, "rt_bytes_notstr") ||
				alEqual(lbl, "rt_bad_ret"))
		case 99:
			return (alEqual(lbl, "rt_cap_err") || alEqual(lbl, "rt_contract_err"))
		case 100:
			return alEqual(lbl, "rt_div_zero")
		case 101:
			return (alTruthy(stringEqAt(lbl, 0, "rt_err_")) && (!(alEqual(lbl, "rt_err_i64_msg"))))
		case 102:
			return (alEqual(lbl, "rt_fatal") || alEqual(lbl, "rt_fx_ovf"))
		case 103:
			return alEqual(lbl, "rt_gc_oom")
		case 105:
			return alEqual(lbl, "rt_io_err")
		case 111:
			return (alEqual(lbl, "rt_oom") || alEqual(lbl, "rt_oob_err"))
		case 112:
			return alEqual(lbl, "rt_prim_oob")
		case 115:
			return (alTruthy(stringEqAt(lbl, 0, "rt_sb_unwind")) ||
				alEqual(lbl, "rt_sandbox_fuel_err") ||
				alEqual(lbl, "rt_sandbox_mem_err") ||
				alEqual(lbl, "rt_sandbox_stack_err") ||
				alEqual(lbl, "rt_sb_stack_err") ||
				alEqual(lbl, "rt_sb_cap_err") ||
				alEqual(lbl, "rt_sb_bad_lim") ||
				alEqual(lbl, "rt_sb_bad_arity") ||
				alEqual(lbl, "rt_sb_fn_notstr") ||
				alEqual(lbl, "rt_sb_nested_err") ||
				alEqual(lbl, "rt_sb_nested_sb_err") ||
				alEqual(lbl, "rt_sb_nested_try_err") ||
				alEqual(lbl, "rt_sb_do_longjmp"))
		case 116:
			return alEqual(lbl, "rt_type_err")
		case 117:
			return alEqual(lbl, "rt_unwind_return")
		default:
			return nil
		}
	}
}

// O(1) byte-dispatched check for variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
func xavRtVariadicNameP(lbl string) bool {
	if (!((alLen(lbl) >= 8) && alTruthy(stringEqAt(lbl, 0, "rt_b_")))) {
		return nil
	} else {
		__xar_case_k := alAt(lbl, 5)
		switch __xar_case_k {
		case 97:
			return (alEqual(lbl, "rt_b_append") || alEqual(lbl, "rt_b_apply") || alEqual(lbl, "rt_b_add"))
		case 101:
			return alEqual(lbl, "rt_b_error")
		case 102:
			return (alEqual(lbl, "rt_b_funcall") || alEqual(lbl, "rt_b_fx_sub_v"))
		case 108:
			return alEqual(lbl, "rt_b_list")
		case 109:
			return (alEqual(lbl, "rt_b_mul") || alEqual(lbl, "rt_b_map_new"))
		case 112:
			return (alEqual(lbl, "rt_b_print") || alEqual(lbl, "rt_b_print_err"))
		case 115:
			return (alEqual(lbl, "rt_b_string_append") || alEqual(lbl, "rt_b_sub"))
		case 118:
			return alEqual(lbl, "rt_b_vec")
		case 120:
			return (alEqual(lbl, "rt_b_xa_jit_sandbox") ||
				alEqual(lbl, "rt_b_xa_jit_sandbox_stats") ||
				alEqual(lbl, "rt_b_xa_jit_sandbox_isolated"))
		default:
			return nil
		}
	}
}

// Populate a HAMT membership set from a list of keys via checked higher-order fold.
func xavBuildSetLoop[K any](xs []K, m map[K]bool) map[K]bool {
	return xavListFold(
		func(acc map[K]bool, x K) map[K]bool {
			return alNarrow[map[K]bool](alPut(acc, x, true))
		},
		m,
		xs,
	)
}

// Map a list of keys to a shared value via checked higher-order fold.
func xavBuildMaskMapLoop[K any, V any](xs []K, mask V, m map[K]V) map[K]V {
	return xavListFold(
		func(acc map[K]V, x K) map[K]V {
			return alNarrow[map[K]V](alPut(acc, x, mask))
		},
		m,
		xs,
	)
}

// Identifies runtime calls whose result in `rax` is raw/unboxed or undefined/clobbered (never a valid GC-traced
// Alien `val`): integer/u64/bool unboxers and probes, float/vector-scratch helpers returning in `xmm0` or frame
// scratch, void helpers, and raw/void-returning `rt_ffi_*` helpers.
func xavRtI64UnboxP(tgt any) any {
	return alOr(
		alEqual(tgt, "rt_val_to_i64"),
		func() any {
			return alOr(
				alEqual(tgt, "rt_val_to_raw_i64"),
				func() any {
					return alOr(
						alEqual(tgt, "rt_w1d_val_to_low_u64"),
						func() any {
							return alOr(
								alEqual(tgt, "rt_w1d_in_nursery"),
								func() any {
									return alOr(
										alEqual(tgt, "rt_w1d_strbuf_writable"),
										func() any {
											return alOr(
												alEqual(tgt, "rt_w1d_vec_writable"),
												func() any {
													return alOr(
														alEqual(tgt, "rt_w1f_u8_copy_fast"),
														func() any {
															return alOr(
																alEqual(tgt, "rt_x64_u8_copy_fast"),
																func() any {
																	return alOr(
																		alEqual(tgt, "rt_x64_u8_copy_avx512"),
																		func() any {
																			return alOr(
																				alEqual(tgt, "rt_w1d_hash_seed"),
																				func() any {
																					return alOr(
																						alEqual(tgt, "rt_b_i64_bit_raw"),
																						func() any {
																							return alOr(
																								alEqual(tgt, "rt_cmp"),
																								func() any {
																									return alOr(
																										alEqual(tgt, "rt_cmp_i"),
																										func() any {
																											return alOr(
																												alEqual(tgt, "rt_equal_bool"),
																												func() any {
																													return alOr(
																														alEqual(tgt, "rt_f32_to_f16"),
																														func() any {
																															return alOr(
																																alEqual(tgt, "rt_f64_unbox"),
																																func() any {
																																	return alOr(
																																		alEqual(tgt, "rt_f64_from_i64_u"),
																																		func() any {
																																			return alOr(
																																				alEqual(tgt, "rt_f64_both"),
																																				func() any {
																																					return alOr(
																																						alEqual(tgt, "rt_f16_to_f32"),
																																						func() any {
																																							return alOr(
																																								alEqual(tgt, "rt_b_f64_vec_sum_u"),
																																								func() any {
																																									return alOr(
																																										alEqual(tgt, "rt_b_f64_vec_dot_u"),
																																										func() any {
																																											return alOr(
																																												alEqual(tgt, "rt_ext_bytes_f32_dot_at_u"),
																																												func() any {
																																													return alOr(
																																														alEqual(tgt, "rt_ext_bytes_f32_l2_at_u"),
																																														func() any {
																																															return alOr(
																																																alEqual(tgt, "rt_fma_soft_f64"),
																																																func() any {
																																																	return alOr(
																																																		alEqual(tgt, "rt_fma_soft_f32"),
																																																		func() any {
																																																			return alOr(
																																																				alEqual(tgt, "rt_fmsub_soft_f64"),
																																																				func() any {
																																																					return alOr(
																																																						alEqual(tgt, "rt_fmsub_soft_f32"),
																																																						func() any {
																																																							return alOr(
																																																								alEqual(tgt, "rt_soft_f64_floor"),
																																																								func() any {
																																																									return alOr(
																																																										alEqual(tgt, "rt_soft_f64_ceil"),
																																																										func() any {
																																																											return alOr(
																																																												alEqual(tgt, "rt_soft_f64_trunc"),
																																																												func() any {
																																																													return alOr(
																																																														alEqual(tgt, "rt_soft_f64_round"),
																																																														func() any {
																																																															return alOr(
																																																																alEqual(tgt, "rt_rem_slot"),
																																																																func() any {
																																																																	return alOr(
																																																																		alEqual(tgt, "rt_arena_enter"),
																																																																		func() any {
																																																																			return alOr(
																																																																				alEqual(tgt, "rt_arena_unwind_to"),
																																																																				func() any {
																																																																					return alOr(
																																																																						alEqual(tgt, "rt_arena_unwind_to_depth"),
																																																																						func() any {
																																																																							return alOr(
																																																																								alEqual(tgt, "rt_arena_exit_mv"),
																																																																								func() any {
																																																																									return alOr(
																																																																										alEqual(tgt, "rt_sandbox_tick"),
																																																																										func() any {
																																																																											return alOr(
																																																																												alEqual(tgt, "rt_ffi_f64_dot_ptr_u"),
																																																																												func() any {
																																																																													return alOr(
																																																																														alEqual(tgt, "rt_ffi_read_f64_u"),
																																																																														func() any {
																																																																															return alOr(
																																																																																alEqual(tgt, "rt_ffi_read_f32_u"),
																																																																																func() any {
																																																																																	return alOr(
																																																																																		alEqual(tgt, "rt_ffi_cleanup_pop_one"),
																																																																																		func() any {
																																																																																			return alOr(
																																																																																				alEqual(tgt, "rt_ffi_cleanup_unwind"),
																																																																																				func() any {
																																																																																					return alOr(
																																																																																						alEqual(tgt, "rt_ffi_set_last_err"),
																																																																																						func() any {
																																																																																							return alOr(
																																																																																								alEqual(tgt, "rt_ffi_clear_last_err"),
																																																																																								func() any {
																																																																																									return alOr(
																																																																																										alEqual(tgt, "rt_ffi_set_last_err_val"),
																																																																																										func() any {
																																																																																											return alOr(
																																																																																												alEqual(tgt, "rt_ffi_set_last_err_val_h"),
																																																																																												func() any {
																																																																																													return alOr(
																																																																																														alAnd(stringp(tgt), func() any { return stringEqAt(tgt, 0, "rt_ffi_val_to_") }),
																																																																																														func() any {
																																																																																															return (xavAmirVecScratchSize(tgt) > 0)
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
		},
	)
}

// Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
func xavRtStrictNoallocSet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_cadr",
			"rt_b_cddr",
			"rt_b_caar",
			"rt_b_cdar",
			"rt_b_null",
			"rt_b_not",
			"rt_b_pairp",
			"rt_b_symbolp",
			"rt_b_stringp",
			"rt_b_numberp",
			"rt_b_vecp",
			"rt_b_mapp",
			"rt_b_slicep",
			"rt_b_pidp",
			"rt_b_f64p",
			"rt_b_i64_vecp",
			"rt_b_f64_vecp",
			"rt_b_f32_vecp",
			"rt_b_i32_vecp",
			"rt_b_u8_vecp",
			"rt_b_functionp",
			"rt_b_futurep",
			"rt_b_string_length",
			"rt_b_vec_len",
			"rt_b_map_len",
			"rt_b_slice_len",
			"rt_b_i64_vec_len",
			"rt_b_f64_vec_len",
			"rt_b_f32_vec_len",
			"rt_b_i32_vec_len",
			"rt_b_u8_vec_len",
			"rt_b_len",
			"rt_b_length",
			"rt_b_char_code",
			"rt_b_char_code_at",
			"rt_b_eq",
			"rt_b_equal",
			"rt_equal_bool",
			"rt_cmp",
			"rt_cmp_i",
			"rt_b_fx_add",
			"rt_b_fx_sub",
			"rt_b_fx_sub_v",
			"rt_b_fx_mul",
			"rt_b_fx_div",
			"rt_b_fx_mod",
			"rt_b_fx_lt",
			"rt_b_fx_gt",
			"rt_b_fx_le",
			"rt_b_fx_ge",
			"rt_b_fx_eq",
			"rt_b_lt",
			"rt_b_le",
			"rt_b_gt",
			"rt_b_ge",
			"rt_b_num_eq",
			"rt_b_fxand",
			"rt_b_fxor",
			"rt_b_fxxor",
			"rt_b_fxshl",
			"rt_b_fxshr",
			"rt_b_bytes_skip_ws",
			"rt_b_bytes_scan_atom",
			"rt_b_bytes_find_byte",
			"rt_b_bytes_u32_at",
			"rt_b_bytes_u16_at",
			"rt_b_bytes_u56_at",
			"rt_b_bytes_u16be_at",
			"rt_b_bytes_u32be_at",
			"rt_b_fxmulhi",
			"rt_w1d_val_to_low_u64",
			"rt_b_u64_add_carry",
			"rt_b_u64_sub_borrow",
			"rt_b_u64_eq",
			"rt_b_u64_lt",
			"rt_b_u64_le",
			"rt_b_u64_gt",
			"rt_b_u64_ge",
			"rt_b_i64_bit_raw",
			"rt_b_i64_popcnt",
			"rt_b_i64_ctz",
			"rt_b_i64_clz",
			"rt_b_bytes_byte",
			"rt_b_bytes_find_non_ascii",
			"rt_b_bytes_find_byte_in",
			"rt_b_crc32_ieee_str",
			"rt_b_crc32_ieee_u8_vec",
			"rt_b_adler32_update",
			"rt_b_adler32_combine",
			"rt_ext_bytes_len",
			"rt_ext_bytes_u8_at",
			"rt_ext_bytes_u16_at",
			"rt_ext_bytes_u32_at",
			"rt_ext_bytes_eq",
			"rt_ext_bytes_eq_str_at",
			"rt_ext_bytes_cmp_str_range",
			"rt_ext_bytes_crc32c",
			"rt_ext_bytes_f32_dot_at_u",
			"rt_ext_bytes_f32_l2_at_u",
			"rt_mut_bytes_len",
			"rt_mut_bytes_u8_at",
			"rt_mut_bytes_u16_at",
			"rt_mut_bytes_u32_at",
			"rt_mut_bytes_set_u8",
			"rt_mut_bytes_set_u16",
			"rt_mut_bytes_set_u32",
			"rt_mut_bytes_set_i64",
			"rt_mut_bytes_fill",
			"rt_mut_bytes_copy_from",
			"rt_mut_bytes_swizzle4",
			"rt_mut_bytes_color_conv",
			"rt_mut_bytes_png_unfilter",
			"rt_mut_bytes_yuv420_to_rgba",
			"rt_b_bytes_find_json_special",
			"rt_b_bytes_skip_json_ws",
			"rt_b_bytes_find_html_special",
			"rt_fma_soft_f64",
			"rt_fma_soft_f32",
			"rt_fmsub_soft_f64",
			"rt_fmsub_soft_f32",
			"rt_w1d_strbuf_writable",
			"rt_w1d_in_nursery",
			"rt_w1d_vec_writable",
			"rt_w1d_hash_seed",
			"rt_x64_wr_slow",
			"rt_w1f_u8_copy_fast",
			"rt_x64_u8_copy_fast",
			"rt_x64_u8_copy_avx512",
			"rt_b_i32_vec_ref",
			"rt_b_u8_vec_ref",
			"rt_b_u8_vec_u16_at",
			"rt_b_u8_vec_u32_at",
			"rt_b_u8_vec_u56_at",
			"rt_b_u8_vec_find",
			"rt_b_u8_vec_sum",
			"rt_b_nth",
			"rt_b_assoc",
			"rt_b_member",
			"rt_b_f64_vec_sum_u",
			"rt_b_f64_vec_dot_u",
			"rt_b_map_get",
			"rt_b_map_has",
			"rt_b_map_get_raw",
			"rt_b_map_has_raw",
			"rt_b_map_get_sym_raw",
			"rt_b_map_has_sym_raw",
			"rt_b_map_get_id_sub",
			"rt_b_map_get_str_sub",
			"rt_map_get_str_range",
			"rt_b_string_eq_at",
			"rt_b_string_find",
			"rt_b_slice_ref",
			"rt_b_slice_eq",
			"rt_str_range_eq",
			"rt_b_f64_eq",
			"rt_b_f64_lt",
			"rt_b_f64_gt",
			"rt_f64_unbox",
			"rt_f64_from_i64_u",
			"rt_f64_both",
			"rt_big_cmp_abs",
			"rt_crc32c_hw",
			"rt_el_core",
			"rt_ryu_ent_mv",
			"rt_slice_chk",
			"rt_sha256_blocks_shani",
			"rt_sha1_blocks_shani",
			"rt_ffi_find_json_special",
			"rt_ffi_skip_json_ws",
			"rt_ffi_span_eq",
			"rt_ffi_memeq",
			"rt_ffi_copy_at",
			"rt_ffi_memcpy",
			"rt_ffi_memset",
			"rt_ffi_read_u8",
			"rt_ffi_write_u8",
			"rt_ffi_read_i64_fx",
			"rt_ffi_read_i32",
			"rt_ffi_read_u32",
			"rt_ffi_write_i32",
			"rt_ffi_read_u16",
			"rt_ffi_write_u16",
			"rt_ffi_write_i64",
			"rt_ffi_write_f64",
			"rt_ffi_write_f32",
			"rt_ffi_read_f64_u",
			"rt_ffi_read_f32_u",
			"rt_ffi_write_f64_u",
			"rt_ffi_write_f32_u",
			"rt_ffi_err_int_ovf",
			"rt_ffi_read_u32_be",
			"rt_ffi_write_u32_be",
			"rt_ffi_write_u64_be",
			"rt_ffi_f64_dot_ptr_u",
			"rt_ffi_scan_copy_json_str",
			"rt_ffi_parse_i64_to",
			"rt_ffi_parse_f64_to",
			"rt_ffi_zc_aes128_gcm_seal",
			"rt_ffi_zc_aes128_gcm_open",
			"rt_ffi_zc_aes128_gcm_open_noclobb",
			"rt_ffi_zc_aes256_gcm_seal",
			"rt_ffi_zc_aes256_gcm_open",
			"rt_ffi_zc_aes256_gcm_open_noclobb",
			"rt_ffi_zc_chacha20_poly1305_seal",
			"rt_ffi_zc_chacha20_poly1305_open",
			"rt_ffi_zc_chacha20_poly1305_open_noclobb",
			"rt_ffi_zc_sha256",
			"rt_ffi_zc_hmac_sha256",
			"rt_ffi_zc_hmac_sha256_trunc",
			"rt_ffi_zc_aes128_ecb_block",
			"rt_ffi_zc_aes256_ecb_block",
			"rt_ffi_zc_chacha20_block",
			"rt_ffi_zc_chacha20_hp_mask",
			"rt_ffi_zc_chacha20_xor",
			"rt_ffi_zc_aes128_ecb_ctx_init",
			"rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
			"rt_ffi_zc_aes128_ecb_ctx_hp_mask",
			"rt_ffi_zc_aes128_ecb_ctx_wipe",
			"rt_ffi_zc_aes256_ecb_ctx_init",
			"rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
			"rt_ffi_zc_aes256_ecb_ctx_hp_mask",
			"rt_ffi_zc_aes256_ecb_ctx_wipe",
			"rt_ffi_zc_aes128_gcm_ctx_init",
			"rt_ffi_zc_aes128_gcm_ctx_seal",
			"rt_ffi_zc_aes128_gcm_ctx_open",
			"rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
			"rt_ffi_zc_aes128_gcm_ctx_wipe",
			"rt_ffi_zc_aes256_gcm_ctx_init",
			"rt_ffi_zc_aes256_gcm_ctx_seal",
			"rt_ffi_zc_aes256_gcm_ctx_open",
			"rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
			"rt_ffi_zc_aes256_gcm_ctx_wipe",
			"rt_ffi_zc_hkdf_sha256_extract",
			"rt_ffi_zc_hkdf_sha256_expand",
			"rt_ffi_zc_hkdf_sha256_expand_label",
			"rt_b_secret_slot_aes128_hp_mask5",
			"rt_ffi_read_leb128_to",
			"rt_ffi_read_zigzag_to",
			"rt_ffi_read_zigzag_array",
			"rt_ffi_write_i64_dec",
			"rt_ffi_write_leb128",
			"rt_ffi_write_zigzag",
			"rt_ffi_write_zigzag_from",
			"rt_ffi_write_zigzag_array",
			"rt_ffi_crc32",
			"rt_ffi_crc32c",
			"rt_ffi_find_byte",
			"rt_ffi_write_i32_vec",
			"rt_val_to_i64",
			"rt_val_to_raw_i64",
			"rt_rem_slot",
			"rt_cell_set",
			"rt_sandbox_tick",
			"rt_sb_chk_cap",
			"rt_tail_guard_chk",
			"rt_arena_unwind_to",
			"rt_arena_unwind_to_depth",
			"rt_fma_soft_f64",
			"rt_fma_soft_f32",
			"rt_fmsub_soft_f64",
			"rt_fmsub_soft_f32",
			"rt_fma_soft_v2f64",
			"rt_fma_soft_v4f32",
			"rt_f16_to_f32",
			"rt_f32_to_f16",
			"rt_f16_widen_v",
			"rt_f16_narrow_v",
			"rt_soft_f64_floor",
			"rt_soft_f64_ceil",
			"rt_soft_f64_trunc",
			"rt_soft_f64_round",
		},
		map[any]any{},
	)
}

// Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
// payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
func xavAmirNhrHdrMeta(imm int64) int64 {
	if (!(alShr(imm, 8) == 5921370)) {
		return 0
	} else {
		q12 := (alShr(imm, 4) & 15)
		q13 := (imm & 15)
		ok12 := ((q12 == 0) || ((q12 >= 2) && (q12 <= 6)))
		ok13 := ((q13 == 0) || ((q13 >= 2) && (q13 <= 6)))
		if (alTruthy(ok12) &&
			alTruthy(ok13) &&
			((q12 > 0) || (q13 > 0)) &&
			((q12 == 0) || (q13 == 0) || (!(q12 == q13)))) {
			return (imm & 255)
		} else {
			return 0
		}
	}
}

// Leaf rt_* helpers proven by x86-64 disassembly to ONLY write rax(0) on all returning paths (preserve all other GPRs and all XMM0..15).
func xavRtRaxOnlySet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_map_len",
			"rt_b_string_length",
			"rt_b_char_code",
			"rt_sb_chk_cap",
		},
		map[any]any{},
	)
}

// Leaf rt_* helpers proven by x86-64 disassembly to clobber only (rax, rcx, rdx, rsi) and preserve rdi, r8..r11, and XMM0..15.
func xavRtCcaPreserveSet() XaiStrSet {
	return xavBuildSetLoop([]any{"rt_b_char_code_at"}, map[any]any{})
}

// Audited allowlist of rt_* helpers proven XMM/YMM-clean (zero XMM/YMM writes, zero vzeroupper, zero GC or indirect calls
// across all returning paths in x86-64 templates). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map fails
// closed and clobbers ALL xmm0..15 (65535).
func xavRtXmmPreserveSet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_rem_slot",
			"rt_val_to_i64",
			"rt_val_to_raw_i64",
			"rt_slice_chk",
			"rt_sandbox_tick",
			"rt_sb_chk_cap",
			"rt_b_fx_add",
			"rt_b_fx_sub",
			"rt_b_fx_sub_v",
			"rt_b_fx_mul",
			"rt_b_fx_div",
			"rt_b_fx_mod",
			"rt_b_fx_lt",
			"rt_b_fx_gt",
			"rt_b_fx_le",
			"rt_b_fx_ge",
			"rt_b_fx_eq",
			"rt_b_fxand",
			"rt_b_fxor",
			"rt_b_fxxor",
			"rt_b_fxshl",
			"rt_b_fxshr",
			"rt_b_eq",
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_cadr",
			"rt_b_cddr",
			"rt_b_caar",
			"rt_b_cdar",
			"rt_b_nth",
			"rt_b_null",
			"rt_b_not",
			"rt_b_pairp",
			"rt_b_symbolp",
			"rt_b_stringp",
			"rt_b_numberp",
			"rt_b_vecp",
			"rt_b_mapp",
			"rt_b_slicep",
			"rt_b_pidp",
			"rt_b_f64p",
			"rt_b_i64_vecp",
			"rt_b_f64_vecp",
			"rt_b_f32_vecp",
			"rt_b_i32_vecp",
			"rt_b_u8_vecp",
			"rt_b_functionp",
			"rt_b_futurep",
			"rt_b_len",
			"rt_b_length",
			"rt_b_string_length",
			"rt_b_vec_len",
			"rt_b_map_len",
			"rt_b_slice_len",
			"rt_b_i64_vec_len",
			"rt_b_f64_vec_len",
			"rt_b_f32_vec_len",
			"rt_b_i32_vec_len",
			"rt_b_u8_vec_len",
			"rt_b_i32_vec_ref",
			"rt_b_u8_vec_ref",
			"rt_b_u8_vec_u16_at",
			"rt_b_u8_vec_u32_at",
			"rt_b_u8_vec_u56_at",
			"rt_b_u8_vec_sum",
			"rt_b_char_code",
			"rt_b_char_code_at",
			"rt_b_slice_ref",
			"rt_b_symbol_to_string",
			"rt_b_bytes_byte",
			"rt_b_bytes_u32_at",
			"rt_b_bytes_u16_at",
			"rt_b_bytes_u56_at",
			"rt_b_bytes_u16be_at",
			"rt_b_bytes_u32be_at",
			"rt_b_fxmulhi",
			"rt_w1d_val_to_low_u64",
			"rt_b_u64_add_carry",
			"rt_b_u64_sub_borrow",
			"rt_b_u64_eq",
			"rt_b_u64_lt",
			"rt_b_u64_le",
			"rt_b_u64_gt",
			"rt_b_u64_ge",
			"rt_b_i64_bit_raw",
			"rt_b_i64_popcnt",
			"rt_b_i64_ctz",
			"rt_b_i64_clz",
			"rt_w1d_strbuf_writable",
			"rt_b_bytes_write_file",
			"rt_b_make_map",
			"rt_b_map_get_id_sub",
			"rt_b_write_file",
			"rt_b_write_stdout",
			"rt_b_print_str",
			"rt_b_print_err_str",
			"rt_b_error_str",
			"rt_b_append_file",
			"rt_b_write_elf_raw",
			"rt_b_cli_args",
			"rt_b_sys_mkdir",
			"rt_b_sys_rename",
			"rt_b_sys_unlink",
			"rt_b_unix_accept",
			"rt_b_unix_close",
			"rt_b_unix_connect",
			"rt_b_unix_listen",
			"rt_b_unix_write",
			"rt_b_unix_write_bounded",
			"rt_b_proc_write",
			"rt_b_proc_wait",
		},
		map[any]any{},
	)
}

// Audited partial XMM clobber masks for non-vzeroupper rt_* helpers whose x86-64 disassembly touches a bounded
// subset of XMM registers. Any routine that executes vzeroupper (clobbering upper YMM0..15) is omitted so it
// fails closed to 65535.
func xavRtXmmPartialMap() XaiStrIntMap {
	__th_1 := map[any]any{}
	__th_2 := xavBuildMaskMapLoop([]any{"rt_b_string_ref"}, 1, __th_1)
	__th_3 := xavBuildMaskMapLoop(
		[]any{"rt_cmp", "rt_cmp_i", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq"},
		3,
		__th_2,
	)
	__th_4 := xavBuildMaskMapLoop(
		[]any{
			"rt_b_f64_i64",
			"rt_b_f64_sqrt",
			"rt_b_f64_to_int",
			"rt_b_f64_to_str",
			"rt_b_f64_vec_from_list",
			"rt_b_print",
			"rt_b_print_err",
			"rt_b_at",
			"rt_b_format_sexp",
		},
		15,
		__th_3,
	)
	__th_5 := xavBuildMaskMapLoop(
		[]any{
			"rt_b_f64",
			"rt_b_f64_add",
			"rt_b_f64_sub",
			"rt_b_f64_mul",
			"rt_b_f64_div",
			"rt_b_f64_floor",
			"rt_b_f64_ceil",
			"rt_b_f64_trunc",
			"rt_b_f64_eq",
			"rt_b_f64_lt",
			"rt_b_f64_gt",
			"rt_b_int",
			"rt_b_f64_vec_set",
			"rt_fbip_f64_vec_set",
		},
		32783,
		__th_4,
	)
	return xavBuildMaskMapLoop(
		[]any{"rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"},
		32767,
		__th_5,
	)
}

// Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
func xavMakeRtTables() []any {
	return []any{
		xavRtStrictNoallocSet(),
		xavRtRaxOnlySet(),
		xavRtCcaPreserveSet(),
		xavRtXmmPreserveSet(),
		xavRtXmmPartialMap(),
	}
}

// Fallback k-step walk for legacy list-shaped runtime tables.
// local
func xavRtTblList(rtTbls any, k int64, dflt any) any {
	if (!pairp(rtTbls)) {
		return dflt
	} else if (k <= 0) {
		return alHead(rtTbls)
	} else {
		return xavRtTblList(alTail(rtTbls), alWrap((k - 1)), dflt)
	}
}

// Slot `k` of the runtime tables record (O(1) on vec `tbls`, k-step walk on legacy list `rt-tbls`), or `dflt`.
func xavRtTbl(rtTbls any, k int64, dflt any) any {
	if vecp(rtTbls) {
		if ((k >= 0) && (k < alLen(rtTbls))) {
			return alAt(rtTbls, k)
		} else {
			return dflt
		}
	} else {
		return xavRtTblList(rtTbls, k, dflt)
	}
}

// Return true if `fn-name` is in `mir-nhr` (O(1) cached slot 18 on per-fn vec `rt-tbls`, else map lookup).
func xavRtInNhrP(rtTbls any, fnName string) bool {
	if (vecp(rtTbls) && (alLen(rtTbls) >= 22)) {
		return alAt(rtTbls, 18)
	} else {
		mnhr := xavRtTbl(rtTbls, 5, nil)
		return ((!(mnhr == nil)) && alHas(mnhr, fnName))
	}
}

// Return true if `fn-name` is a bound AIR-L `raw-mv` function (O(1) cached slot 19 on per-fn vec `rt-tbls`).
func xavRtInRawMvP(rtTbls any, fnName string) bool {
	if (vecp(rtTbls) && (alLen(rtTbls) >= 22)) {
		return alAt(rtTbls, 19)
	} else {
		rm := xavRtTbl(rtTbls, 16, nil)
		return ((!(rm == nil)) && alHas(rm, fnName))
	}
}

// Return true if `fn-name` is in `mir-ipra` (O(1) cached slot 21 on per-fn vec `rt-tbls`).
func xavRtInIpraP(rtTbls any, fnName string) bool {
	if (vecp(rtTbls) && (alLen(rtTbls) >= 22)) {
		return alAt(rtTbls, 21)
	} else {
		mp := xavRtTbl(rtTbls, 13, nil)
		return ((!(mp == nil)) && alHas(mp, fnName))
	}
}

// Convert a register index 0..15 into its single-bit 16-bit mask.
func xavBit(r int64) int64 {
	return alWrap(alShl(1, r))
}

// Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
func xavNormCalleeFn(lbl any) any {
	if (stringp(lbl) && alTruthy(xavStrEndsWithP(lbl, "$u"))) {
		return alSub(lbl, 0, alWrap((alLen(lbl) - 2)))
	} else {
		return lbl
	}
}

// True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
// forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
func xavMvUserCallP(lbl any) bool {
	return ((lbl == nil) ||
		alEqual(lbl, "rt_call_clo") ||
		alEqual(lbl, "rt_b_apply") ||
		alEqual(lbl, "rt_b_funcall") ||
		(!(alTruthy(xavStrStartsWithP(lbl, "rt_")))))
}

// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
func xavCallClobberMasks(lbl any, rtTbls any, fnMvMin XaiStrIntMap) (int64, int64, int64, int64) {
	raxOnly := func() any { if vecp(rtTbls) { return alAt(rtTbls, 1) }; return nth(1, rtTbls) }()
	ccaSet := func() any { if vecp(rtTbls) { return alAt(rtTbls, 2) }; return nth(2, rtTbls) }()
	xmmPres := func() any { if vecp(rtTbls) { return alAt(rtTbls, 3) }; return nth(3, rtTbls) }()
	xmmPart := func() any { if vecp(rtTbls) { return alAt(rtTbls, 4) }; return nth(4, rtTbls) }()
	if alTruthy(xavMvUserCallP(lbl)) {
		isF64abi := alAnd(stringp(lbl), func() any { return xavStrEndsWithP(lbl, "$f64") })
		mvn0 := func() any { if ((!(lbl == nil)) && (!(alTruthy(xavStrStartsWithP(lbl, "rt_"))))) { return alMapGetOr(fnMvMin, xavNormCalleeFn(lbl), 1) }; return 1 }()
		mvn := func() any { if (mvn0 > 4) { return 1 }; return mvn0 }()
		gclr := func() any {
			if (mvn >= 4) {
				return 263
			} else if (mvn == 3) {
				return 7
			} else if (mvn == 2) {
				return 5
			} else {
				return 1
			}
		}()
		gset := (4038 & (gclr ^ 65535))
		if alTruthy(isF64abi) {
			return 4039, 0, 65534, 1
		} else {
			return gset, gclr, 65535, 0
		}
	} else if alEqual(lbl, "rt_apply_tp") {
		return 3014, 1025, 65535, 0
	} else if alEqual(lbl, "rt_x64_wr_slow") {
		return 2048, 1024, 0, 0
	} else if alHas(raxOnly, lbl) {
		return 0, 1, 0, 0
	} else if alHas(ccaSet, lbl) {
		return 70, 1, 0, 0
	} else if alHas(xmmPres, lbl) {
		return 4038, 1, 0, 0
	} else if alHas(xmmPart, lbl) {
		return 4038, 1, alGet(xmmPart, lbl), 0
	} else if (xavAmirVecScratchSize(lbl) > 0) {
		return 4038, 65537, 65535, 0
	} else {
		return 4038, 1, 65535, 0
	}
}

// Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15 (an exact fixnum, never an f64).
func xavRegOkP(x any) bool {
	return (alTruthy(fixnump(x)) && (x >= 0) && (x <= 15))
}

// Check that a displacement or immediate is an exact integer (never an f64) fitting in a signed 32-bit integer.
func xavI32OkP(x any) bool {
	return (alTruthy(fixnump(x)) && (x >= -2147483648) && (x <= 2147483647))
}

// Check that a 64-bit immediate is an exact integer (never an f64) within signed/unsigned 64-bit bounds.
func xavI64OkP(x any) bool {
	return (numberp(x) &&
		(!f64p(x)) &&
		(x >= -9223372036854775808) &&
		(x <= alBigInt("18446744073709551615")))
}

// Check exact arity and register/immediate classes for the W13-D numeric MIR forms.
func xavCheckFpxInst(ins any, fnName string, idx int64, op int64, alen int64) *string {
	s := xavI2(ins)
	u := xavI3(ins)
	ok := alAnd(
		xavRegOkP(xavI1(ins)),
		func() any {
			return func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case 215, 216:
					return alAnd(
						(alen == 4),
						func() any {
							return alAnd(xavRegOkP(s), func() any { return xavRegOkP(u) })
						},
					)
				case 220:
					return alAnd(
						(alen == 3),
						func() any {
							return alAnd(fixnump(s), func() any { return ((s >= 0) && (s <= 255)) })
						},
					)
				case 221, 223:
					return alAnd(
						(alen == 4),
						func() any {
							return alAnd(
								xavRegOkP(s),
								func() any {
									return alAnd(fixnump(u), func() any { return ((u >= 0) && (u <= 255)) })
								},
							)
						},
					)
				case 226:
					return alAnd(
						(alen == 4),
						func() any {
							return alAnd(xavRegOkP(s), func() any { return alAnd(fixnump(u), func() any { return (u == 0) }) })
						},
					)
				default:
					return alAnd((alen == 3), func() any { return xavRegOkP(s) })
				}
			}()
		},
	)
	if alTruthy(ok) {
		return nil
	} else {
		return alCat(fnName, "@", alStr(idx), ": invalid numeric SIMD operand in op ", alStr(op))
	}
}

// Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
func xavLblOperandOkP(x any) bool {
	return ((stringp(x) && (alLen(x) > 0)) || numberp(x))
}

// Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
func xavCheckInstBounds[V any](ins any, fnName string, idx int64, localLbls map[string]V, fnEntries XaiStrSet) any {
	if (!pairp(ins)) {
		return alCat(fnName, "@", alStr(idx), ": instruction is not a list")
	} else {
		op := alHead(ins)
		alen := xavListLen(ins)
		if ((!numberp(op)) || (op < 0) || ((op > 139) && (!(op == 142)))) {
			return alCat(fnName, "@", alStr(idx), ": opcode out of range 0..139 (or 142): ", alStr(op))
		} else {
			__xar_case_k := op
			switch __xar_case_k {
			case 0:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": malformed label inst")
				} else {
					lbl := nth(1, ins)
					if (stringp(lbl) && alTruthy(xavStrStartsWithP(lbl, "rt_"))) {
						return alCat(fnName, "@", alStr(idx), ": forbidden rt_* label definition in user/std IR: ", lbl)
					} else if (stringp(lbl) &&
						(alTruthy(xavStrEndsWithP(lbl, "$u")) ||
							alTruthy(xavStrEndsWithP(lbl, "_body")) ||
							alTruthy(xavStrEndsWithP(lbl, "_ret")) ||
							alTruthy(xavIsTgSublabelP(lbl))) &&
						(!(alEqual(lbl, fnName) ||
							alEqual(lbl, alCat(fnName, "$u")) ||
							alEqual(lbl, alCat(fnName, "_body")) ||
							alEqual(lbl, alCat(fnName, "_ret")) ||
							alTruthy(xavStrStartsWithP(lbl, alCat(fnName, "_tg")))))) {
						return alCat(fnName, "@", alStr(idx), ": foreign sublabel inside ", fnName, ": ", lbl)
					} else {
						return nil
					}
				}
			case 1, 22, 23, 24, 25, 26, 27, 28, 263, 29, 30, 37, 56, 69, 78, 79, 80, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 99, 100, 101, 102, 116, 117, 118, 119, 132, 133, 139:
				if ((alen == 3) && alTruthy(xavRegOkP(xavI1(ins))) && alTruthy(xavRegOkP(xavI2(ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid reg-reg operand in op ", alStr(op))
				}
			case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135, 261:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(xavI1(ins))) &&
					alTruthy(xavRegOkP(xavI2(ins))) &&
					alTruthy(xavI32OkP(xavI3(ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid reg-mem operand/disp in op ", alStr(op))
				}
			case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 136:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(xavI1(ins))) &&
					alTruthy(xavI32OkP(xavI2(ins))) &&
					alTruthy(xavRegOkP(xavI3(ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mem-reg operand/disp in op ", alStr(op))
				}
			case 4:
				if ((alen == 3) && alTruthy(xavRegOkP(xavI1(ins))) && alTruthy(xavI64OkP(xavI2(ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mov-ri operand/imm64")
				}
			case 5, 6:
				if (!((alen == 3) && alTruthy(xavValidCcP(xavI1(ins))) && alTruthy(xavLblOperandOkP(xavI2(ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid jcc condition/label in op ", alStr(op))
				} else {
					tgt := xavI2(ins)
					k := xavLblKey(tgt)
					if (alHas(localLbls, k) || alTruthy(xavTrapLabelP(tgt))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": jcc target neither local nor known trap: ", alStr(tgt))
					}
				}
			case 7, 8:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(xavI1(ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid jmp label in op ", alStr(op))
				} else {
					tgt := xavI1(ins)
					k := xavLblKey(tgt)
					if (alHas(localLbls, k) ||
						alHas(fnEntries, k) ||
						(stringp(tgt) && alTruthy(stringEqAt(tgt, 0, "rt_")))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": jmp target neither local nor valid fn entry/rt_*: ", alStr(tgt))
					}
				}
			case 9:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(xavI1(ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid call label")
				} else {
					tgt := xavI1(ins)
					k := xavLblKey(tgt)
					if (alHas(fnEntries, k) || (stringp(tgt) && alTruthy(stringEqAt(tgt, 0, "rt_")))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": call target not a valid fn entry or rt_* helper: ", alStr(tgt))
					}
				}
			default:
				return xavCheckInstOperands(ins, fnName, idx, op, alen)
			}
		}
	}
}

// Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes.
// local
func xavCheckInstOperands(ins any, fnName string, idx int64, op any, alen int64) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 10, 11, 12, 13, 31, 32, 33, 70, 266:
		if ((alen == 3) && alTruthy(xavRegOkP(xavI1(ins))) && alTruthy(xavI32OkP(xavI2(ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid alu/gs imm32 operand in op ", alStr(op))
		}
	case 15, 16:
		if ((alen == 3) && alTruthy(xavRegOkP(xavI1(ins))) && alTruthy(xavLblOperandOkP(xavI2(ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid rip-load operand in op ", alStr(op))
		}
	case 17:
		if ((alen == 3) && alTruthy(xavLblOperandOkP(xavI1(ins))) && alTruthy(xavRegOkP(xavI2(ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid mov-ripr operand")
		}
	case 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 138, 207, 235, 236, 238:
		if ((alen == 2) && alTruthy(xavRegOkP(xavI1(ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid unary reg operand in op ", alStr(op))
		}
	case 20:
		if ((alen == 2) && alTruthy(xavI32OkP(xavI1(ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid push-i imm32")
		}
	case 21, 50, 51, 52, 53, 54, 55, 68, 75, 103, 104, 105, 227, 228, 229, 230, 231, 232, 233, 234, 237, 243, 244:
		if (alen == 1) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": unexpected operands on 0-arg op ", alStr(op))
		}
	case 34, 35, 36:
		if ((alen == 3) &&
			alTruthy(xavRegOkP(xavI1(ins))) &&
			numberp(xavI2(ins)) &&
			(xavI2(ins) >= 0) &&
			(xavI2(ins) <= 63)) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": shift immediate out of 0..63 in op ", alStr(op))
		}
	case 137:
		if ((alen == 3) &&
			alTruthy(xavRegOkP(xavI1(ins))) &&
			numberp(xavI2(ins)) &&
			(xavI2(ins) >= 0) &&
			(xavI2(ins) <= 31)) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": rotate immediate out of 0..31 in op 137")
		}
	case 40, 42, 44, 120:
		if (!((alen == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			alTruthy(xavRegOkP(nth(3, ins))))) {
			return alCat(fnName, "@", alStr(idx), ": invalid SIB load regs in op ", alStr(op))
		} else if (nth(3, ins) == 4) {
			return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
		} else {
			return nil
		}
	case 41, 43, 45:
		if (!((alen == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			alTruthy(xavRegOkP(nth(3, ins))))) {
			return alCat(fnName, "@", alStr(idx), ": invalid SIB store regs in op ", alStr(op))
		} else if (nth(2, ins) == 4) {
			return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
		} else {
			return nil
		}
	default:
		return xavCheckInstOperandsB(ins, fnName, idx, op, alen)
	}
}

// Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled.
// local
func xavCheckInstOperandsB(ins any, fnName string, idx int64, op any, alen int64) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 142:
		if ((alen == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavI32OkP(nth(2, ins))) &&
			alTruthy(xavI32OkP(nth(3, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid mov-mi64 operand")
		}
	case 46:
		if ((alen == 2) && numberp(nth(1, ins))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid quad-data")
		}
	case 47:
		if ((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid quad-label")
		}
	case 48:
		if ((alen == 2) && (stringp(nth(1, ins)) || (numberp(nth(1, ins)) && (nth(1, ins) >= 0)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid ascii pseudo")
		}
	case 49:
		if ((alen == 2) && numberp(nth(1, ins)) && (nth(1, ins) >= 0)) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid zero-bytes pseudo")
		}
	case 71:
		if ((alen == 3) && alTruthy(xavI32OkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid mov-gsr operand")
		}
	case 76:
		if ((alen == 4) &&
			alTruthy(xavValidCcP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			alTruthy(xavRegOkP(nth(3, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid cmovcc operand")
		}
	case 77:
		if ((alen == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			alTruthy(xavI32OkP(nth(3, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid imul-rri operand")
		}
	case 108, 109, 110, 113, 123, 124, 125, 129, 130, 131:
		if (((alen == 4) || ((alen == 5) && ((op == 110) || (op == 125)) && alEqual(nth(4, ins), 0))) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			alTruthy(xavRegOkP(nth(3, ins)))) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid VEX yyy operand in op ", alStr(op))
		}
	case 112:
		if ((alen == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavRegOkP(nth(2, ins))) &&
			numberp(nth(3, ins)) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 255)) {
			return nil
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid vextractf128 operand/imm8")
		}
	default:
		return alCat(fnName, "@", alStr(idx), ": unhandled opcode ", alStr(op))
	}
}

// Recognize param-type-guard sublabel "<fn>_tg<digits>"
func xavIsTgSublabelP(lbl string) bool {
	pos := stringFind(lbl, "_tg", 0)
	if (pos < 0) {
		return nil
	} else {
		after := alWrap((pos + 3))
		n := alLen(lbl)
		return ((after < n) && alTruthy(xavAllDigitsP(lbl, after, n)))
	}
}

// Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
// Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
func xavIsTermInstP(ins []any) bool {
	op := alHead(ins)
	return ((op == 5) ||
		(op == 6) ||
		(op == 7) ||
		(op == 8) ||
		(op == 21) ||
		(op == 60) ||
		((op == 9) && pairp(alTail(ins)) && alTruthy(xavTrapLabelP(xavI1(ins)))))
}

// True when MIR instruction `ins` (opcode `op`) can consume unsigned upper bounds: a jump-table dispatch or table
// address (`lea-rip` of an `xjtbl_*` label, whose loads are bounded), a staged-array call, or a multi-value count store.
// local
func xavInstNeedsUbndP(ins []any, op int64) bool {
	if (op == 60) {
		return true
	} else if (op == 15) {
		l := xavI2(ins)
		return (stringp(l) && alTruthy(xavStrContainsP(l, "xjtbl_")))
	} else if (op == 71) {
		return alEqual(xavI1(ins), 216)
	} else if (((op == 5) || (op == 6)) && pairp(alTail(ins)) && pairp(alTail(alTail(ins)))) {
		tgt := xavI2(ins)
		return (stringp(tgt) &&
			(alEqual(tgt, "rt_call_clo") ||
				alEqual(tgt, "rt_f16_widen_v") ||
				alTruthy(xavRtVariadicNameP(tgt))))
	} else if (((op == 7) || (op == 8) || (op == 9)) && pairp(alTail(ins))) {
		tgt := xavI1(ins)
		return (stringp(tgt) &&
			(alEqual(tgt, "rt_call_clo") ||
				alEqual(tgt, "rt_f16_widen_v") ||
				alTruthy(xavRtVariadicNameP(tgt))))
	} else {
		return nil
	}
}

// True when MIR instruction `ins` (opcode `op`) can read `cd.ptr60` or distinguish `'nfx` from `'nfx-nil`
// (`cmp-ri`, whose `r != 7` edge clears a nil-only `nfx` (xav-nonnil-guard-edge), `and-rr`, non-tag `and-ri`, lock RMW,
// GPR->XMM, XMM/YMM loads, `mov-ripr`, writable-TC `mov-gsr`, or `'tcb` base load `gs:[0]`).
// local
func xavInstNeedsPtr60P(ins []any, op int64) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case 10, 17, 26, 72, 73, 74, 79, 81, 92, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171, 259:
		return true
	case 31:
		return (pairp(alTail(ins)) &&
			(!(alEqual(xavI1(ins), 4))) &&
			pairp(alTail(alTail(ins))) &&
			alTruthy(func() any {
				imm := xavI2(ins)
				return (!(numberp(imm) && (imm >= 0) && (imm <= 7)))
			}()))
	case 70:
		return (pairp(alTail(ins)) && pairp(alTail(alTail(ins))) && alEqual(xavI2(ins), 0))
	case 71:
		return (pairp(alTail(ins)) &&
			alTruthy(func() any {
				off := xavI1(ins)
				return (numberp(off) &&
					(((off < 232) && (alWrap((off + 8)) > 216)) || ((off < 336) && (alWrap((off + 8)) > 328))))
			}()))
	default:
		return nil
	}
}

// True when MIR instruction `ins` (opcode `op`) reads the closure CFI or fuel state of Section 9d (a static CFI sink):
// an indirect call or jump, a sandbox fuel store, or a direct transfer to a closure-taking runtime routine
// (xav-amir-cfi-rt-kind). A function with no such sink and no direct transfer into an r10-reading closure body is
// verified with fail-closed constant CFI slots (xav-amir-verify-fn), so no CFI word is computed for it.
// local
func xavInstNeedsCfiP(ins []any, op int64) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case 59, 60:
		return true
	case 71:
		return (pairp(alTail(ins)) && alEqual(xavI1(ins), 328))
	case 5, 6:
		return (pairp(alTail(ins)) && pairp(alTail(alTail(ins))) && (xavAmirCfiRtKind(xavI2(ins)) > 0))
	case 7, 8, 9:
		return (pairp(alTail(ins)) && (xavAmirCfiRtKind(xavI1(ins)) > 0))
	default:
		return nil
	}
}

// Single-pass CFG builder: builds flat block-range vector `(cons start end)`, block count, `l2b`, label list, packed
// need bits (bit 0 = `need-ubnd`, bit 1 = `need-ptr60`, bit 2 = the static CFI sink flag `need-cfi`,
// xav-inst-needs-cfi-p), the user function entries whose exact address a lea-rip takes (`erefs`) and the
// `(idx . lbl)` static closure records it takes (`crefs`, xav-sclo-roots), without intermediate
// `bstarts`/`l2i`/`i2b` sorting.
func xavIndexFnLoop(insts []any, idx int64, curStart int64, nb int64, prevTerm bool, bacc []any, l2b XaiStrIntMap, llist []any, nfBits int64, erefs []any, crefs []any) []any {
	if (insts == nil) {
		hasTail := (curStart < idx)
		bacc2 := func() any { if alTruthy(hasTail) { return alCons(alCons(curStart, idx), bacc) }; return bacc }()
		nb2 := func() any { if alTruthy(hasTail) { return alWrap((nb + 1)) }; return nb }()
		return []any{
			idx,
			alApply(vec, reverse(bacc2)),
			nb2,
			l2b,
			reverse(llist),
			(!((nfBits & 1) == 0)),
			(!((nfBits & 2) == 0)),
			(!((nfBits & 4) == 0)),
			erefs,
			crefs,
		}
	} else {
		ins := alHead(insts)
		op := alHead(ins)
		isLbl := ((op == 0) && pairp(alTail(ins)))
		newBlk := alAnd((idx > curStart), func() any { return alOr(isLbl, func() any { return prevTerm }) })
		bacc1 := func() any { if alTruthy(newBlk) { return alCons(alCons(curStart, idx), bacc) }; return bacc }()
		nb1 := func() any { if alTruthy(newBlk) { return alWrap((nb + 1)) }; return nb }()
		cs1 := func() any { if alTruthy(newBlk) { return idx }; return curStart }()
		l2b1 := func() any { if alTruthy(isLbl) { return alPut(l2b, xavLblKey(xavI1(ins)), nb1) }; return l2b }()
		llist1 := func() any { if alTruthy(isLbl) { return alCons(xavI1(ins), llist) }; return llist }()
		termP := xavIsTermInstP(ins)
		nf1 := func() any { if (((nfBits & 1) == 0) && alTruthy(xavInstNeedsUbndP(ins, op))) { return (nfBits | 1) }; return nfBits }()
		nf2 := func() any { if (((nf1 & 2) == 0) && alTruthy(xavInstNeedsPtr60P(ins, op))) { return (nf1 | 2) }; return nf1 }()
		nf3 := func() any { if (((nf2 & 4) == 0) && alTruthy(xavInstNeedsCfiP(ins, op))) { return (nf2 | 4) }; return nf2 }()
		lrip := ((op == 15) && pairp(alTail(ins)) && pairp(alTail(alTail(ins))) && stringp(xavI2(ins)))
		er1 := func() any {
			if (alTruthy(lrip) &&
				(stringFind(xavI2(ins), "xfn", 0) >= 0) &&
				(alTruthy(xavAmirUserNsP(xavI2(ins), "xfn_")) || alTruthy(xavAmirUserNsP(xavI2(ins), "xfn:")))) {
				return alCons(xavI2(ins), erefs)
			} else {
				return erefs
			}
		}()
		cr1 := func() any {
			if (alTruthy(lrip) &&
				(stringFind(xavI2(ins), "xclo", 0) >= 0) &&
				alTruthy(xavScloLblP(xavI2(ins)))) {
				return alCons(alCons(idx, xavI2(ins)), crefs)
			} else {
				return crefs
			}
		}()
		return xavIndexFnLoop(
			alTail(insts),
			alWrap((idx + 1)),
			cs1,
			nb1,
			termP,
			bacc1,
			l2b1,
			llist1,
			nf3,
			er1,
			cr1,
		)
	}
}

// Build O(1) instruction vector, flat block vector, block count, `l2b` map, label list, `need-ubnd`, `need-ptr60`, the
// static CFI sink flag, the lea-rip user entry references and the lea-rip static closure records (xav-index-fn-loop)
// in one pass: (n imap bvec nb l2b llist need-ubnd need-ptr60 need-cfi erefs crefs).
func xavIndexFn(insts []any) []any {
	res := xavIndexFnLoop(insts, 0, 0, 0, nil, nil, map[any]any{}, nil, 0, nil, nil)
	return []any{
		nth(0, res),
		alApply(vec, insts),
		nth(1, res),
		nth(2, res),
		nth(3, res),
		nth(4, res),
		nth(5, res),
		nth(6, res),
		nth(7, res),
		nth(8, res),
		nth(9, res),
	}
}

// Check if jmp-r at last-idx is a case jump-table dispatch:
// Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
// Returns jump-table label string or nil
func xavJtblLabelAt(imap XaiInstVec, startIdx int64, lastIdx int64, dstReg int64) any {
	if (alWrap((lastIdx - startIdx)) < 2) {
		return nil
	} else {
		i1 := alAt(imap, alWrap((lastIdx - 1)))
		i2 := alAt(imap, alWrap((lastIdx - 2)))
		if ((alHead(i1) == 44) &&
			(xavI1(i1) == dstReg) &&
			(alHead(i2) == 15) &&
			(xavI1(i2) == xavI2(i1)) &&
			stringp(xavI2(i2)) &&
			alTruthy(xavStrContainsP(xavI2(i2), ".Lctbl_"))) {
			return xavI2(i2)
		} else {
			return nil
		}
	}
}

// Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
func xavCollectJtblSuccsLoop(llist []any, armPfx string, defLbl string, l2b XaiStrIntMap, acc XaiIntList) XaiIntList {
	if (llist == nil) {
		return acc
	} else {
		lbl := alHead(llist)
		if (stringp(lbl) && (alTruthy(xavStrStartsWithP(lbl, armPfx)) || alEqual(lbl, defLbl))) {
			b := alGet(l2b, xavLblKey(lbl))
			return xavCollectJtblSuccsLoop(alTail(llist), armPfx, defLbl, l2b, alCons(b, acc))
		} else {
			return xavCollectJtblSuccsLoop(alTail(llist), armPfx, defLbl, l2b, acc)
		}
	}
}

// Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
func xavJtblSuccs(tlbl string, llist []any, l2b XaiStrIntMap) XaiIntList {
	pos := stringFind(tlbl, ".Lctbl_", 0)
	pfx := alSub(tlbl, 0, pos)
	tid := alSub(tlbl, alWrap((pos + 7)), alLen(tlbl))
	armPfx := alCat(pfx, ".Lcta_", tid, "_")
	defLbl := alCat(pfx, ".Lctd_", tid)
	return xavCollectJtblSuccsLoop(llist, armPfx, defLbl, l2b, nil)
}

// Compute successors of block b: (values succs is-jtbl-p fall-err)
// Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
func xavBlockSuccs(b int64, nb int64, bmap XaiBlkVec, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string) any {
	br := alAt(bmap, b)
	s := alHead(br)
	e := alTail(br)
	lastIdx := alWrap((e - 1))
	ins := alAt(imap, lastIdx)
	op := alHead(ins)
	hasFall := (alWrap((b + 1)) < nb)
	fall := func() any { if alTruthy(hasFall) { return []any{alWrap((b + 1))} }; return nil }()
	if ((op == 7) || (op == 8)) {
		k := xavLblKey(xavI1(ins))
		if alHas(l2b, k) {
			return alValues([]any{alGet(l2b, k)}, nil, nil)
		} else {
			return alValues(nil, nil, nil)
		}
	} else if ((op == 5) || (op == 6)) {
		if (!alTruthy(hasFall)) {
			return alValues(nil, nil, alCat(fnName, "@", alStr(lastIdx), ": conditional branch falls off end of function without ret/jmp/trap"))
		} else {
			k := xavLblKey(xavI2(ins))
			if alHas(l2b, k) {
				return alValues(alCons(alGet(l2b, k), fall), nil, nil)
			} else {
				return alValues(fall, nil, nil)
			}
		}
	} else if (op == 21) {
		return alValues(nil, nil, nil)
	} else if (op == 60) {
		tlbl := xavJtblLabelAt(imap, s, lastIdx, xavI1(ins))
		if (tlbl == nil) {
			return alValues(nil, nil, nil)
		} else {
			js := xavJtblSuccs(tlbl, llist, l2b)
			if (js == nil) {
				return alValues(nil, nil, nil)
			} else {
				return alValues(js, true, nil)
			}
		}
	} else if ((op == 9) && alTruthy(xavTrapLabelP(xavI1(ins)))) {
		return alValues(nil, nil, nil)
	} else {
		if (!alTruthy(hasFall)) {
			return alValues(nil, nil, alCat(fnName, "@", alStr(lastIdx), ": control falls off end of function without ret/jmp/trap"))
		} else {
			return alValues(fall, nil, nil)
		}
	}
}

// Rows `(KEY PRED (add EDGE ...) (remove EDGE ...))`: KEY an AIR-L op or terminator, or `(fn KIND)` for a
// function-level emission owned by no occurrence; PRED names the backend predicate under which the row applies.
func xavX64LowerEdges() []any {
	return []any{
		[]any{
			"l.sdiv",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_div_zero"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.udiv",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_div_zero"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.srem",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_div_zero"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.urem",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_div_zero"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.alloc",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_alloc"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.alloc.fill",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_alloc"}, []any{alSym("call"), "rt_rem_slot"}},
			[]any{alSym("remove")},
		},
		[]any{
			"l.store.wb",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_rem_slot"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.clo.new",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_alloc_clo"}, []any{alSym("call"), "rt_rem_slot"}},
			[]any{alSym("remove")},
		},
		[]any{
			"call.clo",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_call_clo"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.mv.call",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_call_clo"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.arena.enter",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_arena_enter"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.arena.exit",
			alSym("one-value"),
			[]any{alSym("add"), []any{alSym("call"), "rt_arena_exit"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.arena.exit",
			alSym("multi-value"),
			[]any{alSym("add"), []any{alSym("call"), "rt_arena_exit_mv"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.catch.enter",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_catch_depth"}},
			[]any{alSym("remove")},
		},
		[]any{
			"call.rt",
			alSym("rt-in-nursery-1x1"),
			[]any{alSym("add")},
			[]any{alSym("remove"), []any{alSym("call"), "rt_w1d_in_nursery"}},
		},
		[]any{
			"call.rt",
			alSym("rt-vec-writable-1x1"),
			[]any{alSym("add"), []any{alSym("call"), "rt_x64_wr_slow"}},
			[]any{alSym("remove"), []any{alSym("call"), "rt_w1d_vec_writable"}},
		},
		[]any{
			"call.rt",
			alSym("rt-hash-seed-0x1"),
			[]any{alSym("add")},
			[]any{alSym("remove"), []any{alSym("call"), "rt_w1d_hash_seed"}},
		},
		[]any{
			"br",
			alSym("fused-writable-probe"),
			[]any{alSym("add"), []any{alSym("call"), "rt_x64_wr_slow"}},
			[]any{
				alSym("remove"),
				[]any{alSym("call"), "rt_w1d_in_nursery"},
				[]any{alSym("call"), "rt_w1d_vec_writable"},
			},
		},
		[]any{
			"tailcall.clo",
			alSym("unguarded"),
			[]any{alSym("add"), []any{alSym("call"), "rt_call_clo"}},
			[]any{alSym("remove")},
		},
		[]any{
			"tailcall.clo",
			alSym("guarded"),
			[]any{
				alSym("add"),
				[]any{alSym("call"), "rt_call_clo"},
				[]any{alSym("tail"), "rt_tail_guard"},
				[]any{alSym("call"), "rt_tail_guard_chk"},
			},
			[]any{alSym("remove")},
		},
		[]any{
			"tailcall",
			alSym("self-unguarded"),
			[]any{alSym("add")},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall",
			alSym("guarded"),
			[]any{alSym("add"), []any{alSym("addr"), "F"}, []any{alSym("tail"), "rt_tail_guard"}},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall.u",
			alSym("self-unguarded"),
			[]any{alSym("add")},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall.u",
			alSym("guarded"),
			[]any{alSym("add"), []any{alSym("addr"), "F"}, []any{alSym("tail"), "rt_tail_guard"}},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall.rt",
			alSym("self-unguarded"),
			[]any{alSym("add")},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall.rt",
			alSym("guarded"),
			[]any{alSym("add"), []any{alSym("addr"), "F"}, []any{alSym("tail"), "rt_tail_guard"}},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"tailcall.rt",
			alSym("variadic"),
			[]any{alSym("add"), []any{alSym("call"), "F"}, []any{alSym("call"), "rt_tail_guard_chk"}},
			[]any{alSym("remove"), []any{alSym("tail"), "F"}},
		},
		[]any{
			"trap",
			alSym("type"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_type"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("pair"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_pair"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("int"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_not_num"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("i64"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_i64_val"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("bounds"),
			[]any{alSym("add"), []any{alSym("call"), "rt_prim_oob"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("arity"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_arity"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("overflow"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_i64raw_ovf"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("cap"),
			[]any{alSym("add"), []any{alSym("call"), "rt_sb_cap_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("stack"),
			[]any{alSym("add"), []any{alSym("call"), "rt_sb_stack_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("fuel"),
			[]any{alSym("add"), []any{alSym("call"), "rt_sandbox_fuel_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("oom"),
			[]any{alSym("add"), []any{alSym("call"), "rt_gc_oom"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("match_arity"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_match_arity"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("match_fail"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_match_fail"}},
			[]any{alSym("remove")},
		},
		[]any{
			"trap",
			alSym("user"),
			[]any{alSym("add"), []any{alSym("call"), "rt_b_error"}, []any{alSym("call"), "rt_err_val"}},
			[]any{alSym("remove")},
		},
		[]any{
			"unreachable",
			alSym("always"),
			[]any{alSym("add"), []any{alSym("call"), "rt_err_type"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.catch-ret",
			alSym("values-0-1"),
			[]any{alSym("add"), []any{alSym("tail"), "rt_unwind_return"}},
			[]any{alSym("remove")},
		},
		[]any{
			"h.catch-ret",
			alSym("values-n"),
			[]any{
				alSym("add"),
				[]any{alSym("cjmp"), "rt_unwind_return"},
				[]any{alSym("call"), "rt_arena_unwind_to"},
			},
			[]any{alSym("remove")},
		},
		[]any{
			[]any{alSym("fn"), alSym("prologue")},
			alSym("stack-guard"),
			[]any{alSym("add"), []any{alSym("cjmp"), "rt_sb_stack_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			[]any{alSym("fn"), alSym("prologue")},
			alSym("frame-above-i32"),
			[]any{alSym("add"), []any{alSym("tail"), "rt_sb_stack_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			[]any{alSym("fn"), alSym("prologue")},
			alSym("sandbox-fuel"),
			[]any{alSym("add"), []any{alSym("cjmp"), "rt_sandbox_fuel_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			[]any{alSym("fn"), alSym("loop-header")},
			alSym("sandbox-fuel-frameless"),
			[]any{alSym("add"), []any{alSym("cjmp"), "rt_sandbox_fuel_err"}},
			[]any{alSym("remove")},
		},
		[]any{
			[]any{alSym("fn"), alSym("loop-header")},
			alSym("sandbox-fuel-framed"),
			[]any{alSym("add"), []any{alSym("call"), "rt_sandbox_fuel_err"}},
			[]any{alSym("remove")},
		},
	}
}

// Runtime names the x86-64 selectors only compare and never emit as an edge: the syscall name table, the `nogc` /
// `nhr` / `tco-rt-ok` whitelists, the noreturn-label predicate, the stack-guard matcher, name-prefix tests and the JIT-only init.
func xavX64LowerEdgeNonEdges() []any {
	return []any{
		"rt_sigaction",
		"rt_",
		"rt_err_",
		"rt_arena_",
		"rt_fatal_str",
		"rt_prim_oob_val",
		"rt_map_get_str_range",
		"rt_ffi_memset",
		"rt_equal_bool",
		"rt_b_recv_stash_put",
		"rt_b_map_has_sym_raw",
		"rt_b_map_has_raw",
		"rt_b_map_has",
		"rt_b_map_get_sym_raw",
		"rt_b_map_get_raw",
		"rt_b_map_get_id_sub",
		"rt_b_map_get_str_sub",
		"rt_b_map_get",
		"rt_b_fx_sub",
		"rt_b_fx_mul",
		"rt_b_fx_mod",
		"rt_b_fx_div",
		"rt_b_fx_add",
		"rt_b_equal",
		"rt_b_str_eq",
		"rt_w1d_strbuf_writable",
		"rt_w2s_jit_init_freeze",
		"rt_sha1_blocks_shani",
		"rt_alloc_slow",
		"rt_b_cons",
		"rt_b_vec2",
	}
}

// RW data words the lowering reads RIP-relative (CPU feature flags): data references, never code-item edges.
func xavX64LowerEdgeDataSyms() []any {
	return []any{
		"rt_has_fsgsbase",
		"rt_has_avx2_fma",
		"rt_has_f16c",
		"rt_has_sse41",
		"rt_has_avx512vl_dq",
		"rt_hash_seed",
	}
}

// True for a well-formed edge `(KIND CALLEE)` of the lowering edge table.
// local
func xavX64EdgeOkP(e any) bool {
	return (pairp(e) &&
		(xavListLen(e) == 2) &&
		stringp(nth(1, e)) &&
		(alEq(alHead(e), alSym("call")) ||
			alEq(alHead(e), alSym("tail")) ||
			alEq(alHead(e), alSym("cjmp")) ||
			alEq(alHead(e), alSym("addr"))))
}

// True when every element of `es` is a well-formed edge.
// local
func xavX64EdgesOkP(es any) bool {
	if (es == nil) {
		return true
	} else if alTruthy(xavX64EdgeOkP(alHead(es))) {
		return xavX64EdgesOkP(alTail(es))
	} else {
		return nil
	}
}

// First malformed row of the lowering edge table as a diagnostic, or "" when every row is well formed.
func xavX64LowerEdgesErr(rows []any) string {
	if (rows == nil) {
		return ""
	} else {
		r := alHead(rows)
		if (pairp(r) &&
			(xavListLen(r) == 4) &&
			(stringp(nth(0, r)) || pairp(nth(0, r))) &&
			symbolp(nth(1, r)) &&
			pairp(nth(2, r)) &&
			alEq(alHead(nth(2, r)), alSym("add")) &&
			alTruthy(xavX64EdgesOkP(alTail(nth(2, r)))) &&
			pairp(nth(3, r)) &&
			alEq(alHead(nth(3, r)), alSym("remove")) &&
			alTruthy(xavX64EdgesOkP(alTail(nth(3, r)))) &&
			(pairp(alTail(nth(2, r))) || pairp(alTail(nth(3, r))))) {
			return xavX64LowerEdgesErr(alTail(rows))
		} else {
			return alCat("malformed x86-64 lowering edge row: ", alStr(r))
		}
	}
}

// Callee names of every edge in `es` onto `acc`.
// local
func xavX64EdgeNames(es any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		return xavX64EdgeNames(alTail(es), alCons(nth(1, alHead(es)), acc))
	}
}

// Every runtime name the table accounts for (row add / remove callees, non-edges, data symbols), for the static scan.
func xavX64LowerEdgeNames(rows []any, acc any) []any {
	if (rows == nil) {
		return append(acc, xavX64LowerEdgeNonEdges(), xavX64LowerEdgeDataSyms())
	} else {
		return xavX64LowerEdgeNames(
			alTail(rows),
			xavX64EdgeNames(
				alTail(nth(2, alHead(rows))),
				xavX64EdgeNames(alTail(nth(3, alHead(rows))), acc),
			),
		)
	}
}

// Update `om[128]` (incoming `expfix`) and `om[133]` (outgoing TCB extra-arg `pfix` bits `0..51`) on a store to `[x28 + lo..hi)`.
func xavA64GcOmTcStore(ins []any, base int64, lo int64, hi int64, pfix int64, om XaiIntIntMap) XaiIntIntMap {
	if (!((base == 28) && (lo < 928) && (hi > 512))) {
		return om
	} else {
		op := alHead(ins)
		om0 := func() any { if alHas(om, 128) { return alDel(om, 128) }; return om }()
		cur := alMapGetOr(om0, 133, 0)
		if ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) &&
			(lo >= 512) &&
			(lo < 928) &&
			((lo & 7) == 0)) {
			ek := alShr(alWrap((lo - 512)), 3)
			rs := xavI1(ins)
			pf := alOr(
				alEqual(rs, 31),
				func() any {
					return alAnd(
						fixnump(rs),
						func() any {
							return ((rs >= 0) && (rs < 31) && (!((pfix & xavBit(rs)) == 0)))
						},
					)
				},
			)
			nv := func() any { if alTruthy(pf) { return (cur | xavBit(ek)) }; return (cur & (xavBit(ek) ^ -1)) }()
			if (nv == 0) {
				return alNarrow[XaiIntIntMap](alDel(om0, 133))
			} else {
				return alNarrow[XaiIntIntMap](alPut(om0, 133, nv))
			}
		} else if (alEq(op, alSym("stp-off")) && (lo >= 512) && (alWrap((lo + 8)) <= 920) && ((lo & 7) == 0)) {
			ek := alShr(alWrap((lo - 512)), 3)
			r0 := xavI1(ins)
			r1 := xavI2(ins)
			p0 := alOr(
				alEqual(r0, 31),
				func() any {
					return alAnd(
						fixnump(r0),
						func() any {
							return ((r0 >= 0) && (r0 < 31) && (!((pfix & xavBit(r0)) == 0)))
						},
					)
				},
			)
			p1 := alOr(
				alEqual(r1, 31),
				func() any {
					return alAnd(
						fixnump(r1),
						func() any {
							return ((r1 >= 0) && (r1 < 31) && (!((pfix & xavBit(r1)) == 0)))
						},
					)
				},
			)
			v0 := func() any { if alTruthy(p0) { return (cur | xavBit(ek)) }; return (cur & (xavBit(ek) ^ -1)) }()
			nv := func() any { if alTruthy(p1) { return (v0 | xavBit(alWrap((ek + 1)))) }; return (v0 & (xavBit(alWrap((ek + 1))) ^ -1)) }()
			if (nv == 0) {
				return alNarrow[XaiIntIntMap](alDel(om0, 133))
			} else {
				return alNarrow[XaiIntIntMap](alPut(om0, 133, nv))
			}
		} else {
			return alNarrow[XaiIntIntMap](alDel(om0, 133))
		}
	}
}

// Mark every label in `ls` into string set `s`.
// local
func xavA64GcPutStrs(ls []any, s XaiStrSet) XaiStrSet {
	if (ls == nil) {
		return s
	} else {
		return xavA64GcPutStrs(
			alTail(ls),
			func() any { if stringp(alHead(ls)) { return alPut(s, alHead(ls), true) }; return s }(),
		)
	}
}

// Scan `imap[i..n)` of function `fnm` for address-taken targets (`ataken`), direct call/tail-call edges (`cs`), and non-self callers (`nsc`).
// local
func xavA64GcScanDcoInsts(imap []any, i int64, n int64, fnm string, l2b XaiStrIntMap, known XaiStrSet, ataken XaiStrSet, cs []any, nsc XaiStrSet) (XaiStrSet, []any, XaiStrSet) {
	if (i >= n) {
		return ataken, cs, nsc
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adr-lbl-add"))) {
			lbl := xavI2(ins)
			at1 := func() any { if stringp(lbl) { return alPut(ataken, lbl, true) }; return ataken }()
			at2 := func() any { if alTruthy(xavScloLblP(lbl)) { return xavA64GcPutStrs(xavScloCodeLbls(lbl), at1) }; return at1 }()
			return xavA64GcScanDcoInsts(imap, alWrap((i + 1)), n, fnm, l2b, known, at2, cs, nsc)
		} else if alEq(op, alSym("bl")) {
			tgt := xavI1(ins)
			if (stringp(tgt) && alHas(known, tgt)) {
				return xavA64GcScanDcoInsts(
					imap,
					alWrap((i + 1)),
					n,
					fnm,
					l2b,
					known,
					ataken,
					alCons(tgt, cs),
					func() any { if alEqual(tgt, fnm) { return nsc }; return alPut(nsc, tgt, true) }(),
				)
			} else {
				return xavA64GcScanDcoInsts(imap, alWrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
			}
		} else if alEq(op, alSym("b")) {
			tgt := xavI1(ins)
			if (stringp(tgt) && (!(alHas(l2b, xavLblKey(tgt)))) && alHas(known, tgt)) {
				return xavA64GcScanDcoInsts(
					imap,
					alWrap((i + 1)),
					n,
					fnm,
					l2b,
					known,
					ataken,
					alCons(tgt, cs),
					func() any { if alEqual(tgt, fnm) { return nsc }; return alPut(nsc, tgt, true) }(),
				)
			} else {
				return xavA64GcScanDcoInsts(imap, alWrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
				return true
			default:
				return nil
			}
		}()) {
			tgt := func() any { if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) { return xavI3(ins) }; return xavI2(ins) }()
			extP := (stringp(tgt) && (!(alHas(l2b, xavLblKey(tgt)))) && (!alTruthy(xavA64TrapLblP(tgt))))
			if (alTruthy(extP) && alHas(known, tgt)) {
				return xavA64GcScanDcoInsts(
					imap,
					alWrap((i + 1)),
					n,
					fnm,
					l2b,
					known,
					ataken,
					alCons(tgt, cs),
					func() any { if alEqual(tgt, fnm) { return nsc }; return alPut(nsc, tgt, true) }(),
				)
			} else if alTruthy(extP) {
				return xavA64GcScanDcoInsts(
					imap,
					alWrap((i + 1)),
					n,
					fnm,
					l2b,
					known,
					alPut(ataken, tgt, true),
					cs,
					nsc,
				)
			} else {
				return xavA64GcScanDcoInsts(imap, alWrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
			}
		} else {
			return xavA64GcScanDcoInsts(imap, alWrap((i + 1)), n, fnm, l2b, known, ataken, cs, nsc)
		}
	}
}

// Collect `(values air-exp air-wp)` over `fents`: `air-exp` has AIR `export`/`isr`/`acr-preempt` functions; `air-wp`
// has zero-parameter `xa-cli-main`/`main` whole-program entrypoints.
// local
func xavA64GcAirEntrySets(fents []any, lmod any, aexp XaiStrSet, awp XaiStrSet) (XaiStrSet, XaiStrSet) {
	if ((fents == nil) || (!pairp(lmod))) {
		return aexp, awp
	} else {
		fe := alHead(fents)
		mnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return nil }()
		ev := func() any { if (pairp(fe) && (xavListLen(fe) >= 7)) { return nth(6, fe) }; return nil }()
		anm := func() any { if (pairp(ev) && alEq(alHead(ev), alSym("ev"))) { return xavT2FindAirFnTag(ev) }; return nil }()
		afn := func() any {
			if stringp(anm) {
				return xavT2FindAirFn(lmod, anm)
			} else if stringp(mnm) {
				return xavT2FindAirFn(lmod, mnm)
			} else {
				return nil
			}
		}()
		b0 := func() any { if (pairp(afn) && (xavListLen(afn) >= 6)) { return alTail(alTail(alTail(alTail(alTail(afn))))) }; return nil }()
		fa := func() any { if (pairp(b0) && pairp(alHead(b0)) && alEqual(xavAirId(alHead(alHead(b0))), "attrs")) { return alTail(alHead(b0)) }; return nil }()
		exp := alAnd(
			pairp(fa),
			func() any {
				return alOr(
					xavAirListHasIdP(fa, "export"),
					func() any {
						return alOr(xavAirListHasIdP(fa, "isr"), func() any { return xavAirListHasIdP(fa, "acr-preempt") })
					},
				)
			},
		)
		wp := alAnd(
			pairp(afn),
			func() any {
				return alAnd(
					(nth(2, afn) == nil),
					func() any {
						return func() any {
							fn1 := xavAirId(nth(1, afn))
							return (alEqual(fn1, "xa-cli-main") || alEqual(fn1, "main"))
						}()
					},
				)
			},
		)
		return xavA64GcAirEntrySets(
			alTail(fents),
			lmod,
			func() any { if (stringp(mnm) && alTruthy(exp)) { return alPut(aexp, mnm, true) }; return aexp }(),
			func() any { if (stringp(mnm) && alTruthy(wp)) { return alPut(awp, mnm, true) }; return awp }(),
		)
	}
}

// Forward BFS over direct call graph `edges` (`fn -> list of callees`) returning all functions reachable from `wl`.
// local
func xavA64GcDcoBfs(wl []any, edges map[any]any, vis XaiStrSet) XaiStrSet {
	if (wl == nil) {
		return vis
	} else if alHas(vis, alHead(wl)) {
		return xavA64GcDcoBfs(alTail(wl), edges, vis)
	} else {
		return xavA64GcDcoBfs(
			append(alMapGetOr(edges, alHead(wl), nil), alTail(wl)),
			edges,
			alPut(vis, alHead(wl), true),
		)
	}
}

// Scan all MIR functions in `fents`, building `(values ataken edges nsc)`.
// local
func xavA64GcDcoScanAll(fents []any, cfgm map[any]any, known XaiStrSet, ataken XaiStrSet, edges map[any]any, nsc XaiStrSet) (XaiStrSet, map[any]any, XaiStrSet) {
	if (fents == nil) {
		return ataken, edges, nsc
	} else {
		fe := alHead(fents)
		fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
		if alEqual(fnm, "") {
			return xavA64GcDcoScanAll(alTail(fents), cfgm, known, ataken, edges, nsc)
		} else {
			c := alMapGetOr(cfgm, fnm, nil)
			imap := func() any { if pairp(c) { return nth(0, c) }; return alApply(vec, nth(4, fe)) }()
			l2b := func() any { if pairp(c) { return nth(3, c) }; return nth(1, xavA64IndexLoop(nth(4, fe), 0, 0, 0, nil, nil, map[any]any{}, map[any]any{})) }()
			at1, cs1, nsc1 := xavA64GcScanDcoInsts(imap, 0, alLen(imap), fnm, l2b, known, ataken, nil, nsc)
			return xavA64GcDcoScanAll(
				alTail(fents),
				cfgm,
				known,
				at1,
				func() any { if pairp(cs1) { return alPut(edges, fnm, cs1) }; return edges }(),
				nsc1,
			)
		}
	}
}

// Collect every callee target appearing in `edges` (`fn -> list of targets`) into `acc`.
// local
func xavA64GcAllCalled(ks []any, edges map[any]any, acc XaiStrSet) XaiStrSet {
	if (ks == nil) {
		return acc
	} else {
		return xavA64GcAllCalled(alTail(ks), edges, xavA64GcPutStrs(alGet(edges, alHead(ks)), acc))
	}
}

// Forward BFS over direct call graph `edges` (`fn -> list of callees`) skipping nodes in `blocked`.
// local
func xavA64GcDcoBfsSkip(wl []any, edges map[any]any, blocked XaiStrSet, vis XaiStrSet) XaiStrSet {
	if (wl == nil) {
		return vis
	} else if (alHas(vis, alHead(wl)) || alHas(blocked, alHead(wl))) {
		return xavA64GcDcoBfsSkip(alTail(wl), edges, blocked, vis)
	} else {
		return xavA64GcDcoBfsSkip(
			append(alMapGetOr(edges, alHead(wl), nil), alTail(wl)),
			edges,
			blocked,
			alPut(vis, alHead(wl), true),
		)
	}
}

// Collect MIR names in `fents` having zero declared AIR `(fix)` formal parameters (safe `ap = 0` cycle breakers).
// local
func xavA64GcZeroPfixSet(fents []any, lmod any, acc XaiStrSet) XaiStrSet {
	if (fents == nil) {
		return acc
	} else {
		fe := alHead(fents)
		fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
		if alEqual(fnm, "") {
			return xavA64GcZeroPfixSet(alTail(fents), lmod, acc)
		} else {
			gm, em := xavA64GcEntryPfix(fe, lmod)
			return xavA64GcZeroPfixSet(
				alTail(fents),
				lmod,
				func() any { if ((gm == 0) && (em == 0)) { return alPut(acc, fnm, true) }; return acc }(),
			)
		}
	}
}

// Compute `(values roots edges dead0)` over `mir-fns`: `roots` contains every function that may be entered externally
// (`hard-r`), zero-`(fix)` unreached cycle breakers, and every node remaining on an unrooted cycle (preventing any
// self-bootstrapping cycle); `dead0` contains non-exported, non-address-taken helpers with zero external callers.
// local
func xavA64GcDcoRoots(mirFns []any, lmod any, cfgm map[any]any, known XaiStrSet) (XaiStrSet, map[any]any, XaiStrSet) {
	ataken, edges, nsc := xavA64GcDcoScanAll(mirFns, cfgm, known, map[any]any{}, map[any]any{}, map[any]any{})
	aexp, awp := xavA64GcAirEntrySets(mirFns, lmod, map[any]any{}, map[any]any{})
	hardR := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if (alTruthy(xavEnvExtEntryP(k)) ||
				alEqual(k, "main") ||
				alEqual(k, "xfn_main") ||
				alEqual(k, "_start") ||
				alHas(ataken, k) ||
				alHas(aexp, k) ||
				alHas(awp, k)) {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			} else {
				return m
			}
		},
		map[any]any{},
		mapKeys(known),
	)
	dead0 := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if ((!(alHas(hardR, k))) && (!(alHas(nsc, k)))) {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			} else {
				return m
			}
		},
		map[any]any{},
		mapKeys(known),
	)
	r0 := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if ((!(alHas(nsc, k))) && (!(alHas(dead0, k)))) {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			} else {
				return m
			}
		},
		hardR,
		mapKeys(known),
	)
	reach := xavA64GcDcoBfs(append(mapKeys(r0), mapKeys(dead0)), edges, map[any]any{})
	zpf := xavA64GcZeroPfixSet(mirFns, lmod, map[any]any{})
	r1 := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if ((!(alHas(reach, k))) && (!(alHas(dead0, k))) && alHas(zpf, k)) {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			} else {
				return m
			}
		},
		r0,
		mapKeys(known),
	)
	reach1 := xavA64GcDcoBfs(append(mapKeys(r1), mapKeys(dead0)), edges, map[any]any{})
	cycR := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if (alHas(reach1, k) || alHas(dead0, k) || alHas(r1, k)) {
				return m
			} else if alHas(xavA64GcDcoBfsSkip(alMapGetOr(edges, k, nil), edges, r1, map[any]any{}), k) {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			} else {
				return m
			}
		},
		r1,
		mapKeys(known),
	)
	reach2 := xavA64GcDcoBfs(append(mapKeys(cycR), mapKeys(dead0)), edges, map[any]any{})
	roots := xavListFold(
		func(m XaiStrSet, k string) XaiStrSet {
			if (alHas(reach2, k) || alHas(dead0, k)) {
				return m
			} else {
				return alNarrow[XaiStrSet](alPut(m, k, true))
			}
		},
		cycR,
		mapKeys(known),
	)
	return roots, edges, dead0
}

// Step block instructions `[i, lim)` starting from converged block in-state `st`, recording direct call sites `cs` and
// verified closure-init `(L . (k . pfix-p))` observations `co` for `(bl "rt_rem_slot")` indices in `init-m`.
// local
func xavA64GcIoStepBlk(imap []any, i int64, lim int64, st []any, metaNgc int64, sn XaiStrSet, ln XaiStrSet, lf XaiStrIntMap, known XaiStrSet, initM map[any]any, fnm string, cs []any, co []any) (bool, []any, bool, []any, []any) {
	if (i >= lim) {
		return true, st, nil, cs, co
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		nextBrk := ((alWrap((i + 1)) < lim) && alEq(alHead(alAt(imap, alWrap((i + 1)))), alSym("brk")))
		if alEq(op, alSym("brk")) {
			return true, st, true, cs, co
		} else if (alEq(op, alSym("bl")) &&
			stringp(xavI1(ins)) &&
			alTruthy(xavA64TrapLblP(xavI1(ins))) &&
			alTruthy(nextBrk)) {
			return true, st, true, cs, co
		} else {
			cs1 := func() any { if (alEq(op, alSym("bl")) && stringp(xavI1(ins)) && alHas(known, xavI1(ins))) { return alCons(alCons(xavI1(ins), alCons((alAt(st, 14) & 255), alMapGetOr(alAt(st, 15), 133, 0))), cs) }; return cs }()
			co1 := func() any {
				if (alEq(op, alSym("bl")) && alHas(initM, i)) {
					lk := alGet(initM, i)
					return alCons(alCons(alHead(lk), alCons(alTail(lk), xavA64GcRegPfixP(1, alAt(st, 14)))), co)
				} else {
					return co
				}
			}()
			ok, nst, _ := xavA64GcStepInst(ins, st, metaNgc, sn, ln, lf, fnm, i)
			if (!alTruthy(ok)) {
				return nil, nst, nil, cs1, co1
			} else if (alEq(op, alSym("bl")) &&
				stringp(xavI1(ins)) &&
				(!((alMapGetOr(lf, xavI1(ins), 0) & 2048) == 0))) {
				return true, nst, true, cs1, co1
			} else {
				return xavA64GcIoStepBlk(
					imap,
					alWrap((i + 1)),
					lim,
					nst,
					metaNgc,
					sn,
					ln,
					lf,
					known,
					initM,
					fnm,
					cs1,
					co1,
				)
			}
		}
	}
}

// True when `tgt` is a non-returning trap or unwind runtime label (`rt_unwind_return` never returns to the caller).
// local
func xavA64GcNoretLblP(tgt any, noret XaiStrSet) bool {
	return (stringp(tgt) &&
		(alTruthy(xavA64TrapLblP(tgt)) || alEqual(tgt, "rt_unwind_return") || alHas(noret, tgt)))
}

// True when block `bi` in `bmap`/`imap` has no normal return or non-`noret` external tail-exit (pure MIR check).
// local
func xavA64GcBlkNoretP(imap []any, s int64, e int64, bi int64, nb int64, l2b XaiStrIntMap, jtbls []any, noret XaiStrSet) bool {
	lastI := alWrap((e - 1))
	ins := func() any { if (lastI >= s) { return alAt(imap, lastI) }; return nil }()
	top := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	__xar_case_k := top
	switch __xar_case_k {
	case alSym("ret"):
		return nil
	case alSym("brk"):
		return true
	case alSym("br"):
		isJt, tlbl, _ := xavA64MatchJtblBr(imap, s, lastI, xavI1(ins))
		return (alTruthy(isJt) && stringp(tlbl) && pairp(xavA64GcFindJtbl(jtbls, tlbl)))
	case alSym("b"):
		tgt := xavI1(ins)
		return ((alMapGetOr(l2b, xavLblKey(tgt), -1) >= 0) || alTruthy(xavA64GcNoretLblP(tgt, noret)))
	case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
		tgt := func() any { if (alEq(top, alSym("tbz")) || alEq(top, alSym("tbnz"))) { return xavI3(ins) }; return xavI2(ins) }()
		return ((alMapGetOr(l2b, xavLblKey(tgt), -1) >= 0) || alTruthy(xavA64GcNoretLblP(tgt, noret)))
	default:
		return (alWrap((bi + 1)) < nb)
	}
}

// True when every block `[bi, nb)` of one MIR function satisfies `xav-a64-gc-blk-noret-p`.
// local
func xavA64GcFnNoretP(bmap []any, imap []any, bi int64, nb int64, l2b XaiStrIntMap, jtbls []any, noret XaiStrSet) bool {
	if (bi >= nb) {
		return true
	} else if alTruthy(xavA64GcBlkNoretP(
		imap,
		alHead(alAt(bmap, bi)),
		alTail(alAt(bmap, bi)),
		bi,
		nb,
		l2b,
		jtbls,
		noret,
	)) {
		return xavA64GcFnNoretP(bmap, imap, alWrap((bi + 1)), nb, l2b, jtbls, noret)
	} else {
		return nil
	}
}

// Compute MIR-proven non-returning function set `noret` over `mir-fns` (bounded 4-pass LFP: zero `ret`s, only traps/unwinds).
// local
func xavA64GcNoretSet(mirFns []any, cfgm map[any]any, noret XaiStrSet, rem int64) XaiStrSet {
	if (rem <= 0) {
		return noret
	} else {
		n1 := xavListFold(
			func(m XaiStrSet, fe []any) XaiStrSet {
				fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
				if (alEqual(fnm, "") || alHas(m, fnm)) {
					return m
				} else {
					c := alMapGetOr(cfgm, fnm, nil)
					imap := func() any { if pairp(c) { return nth(0, c) }; return alApply(vec, nth(4, fe)) }()
					ix := func() any { if pairp(c) { return nil }; return xavA64IndexLoop(nth(4, fe), 0, 0, 0, nil, nil, map[any]any{}, map[any]any{}) }()
					bmap := func() any { if pairp(c) { return nth(1, c) }; return alApply(vec, nth(0, ix)) }()
					l2b := func() any { if pairp(c) { return nth(3, c) }; return nth(1, ix) }()
					jtbls := func() any { if (xavListLen(fe) >= 6) { return nth(5, fe) }; return nil }()
					if alTruthy(xavA64GcFnNoretP(bmap, imap, 0, alLen(bmap), l2b, jtbls, m)) {
						return alNarrow[XaiStrSet](alPut(m, fnm, true))
					} else {
						return m
					}
				}
			},
			noret,
			mirFns,
		)
		if (alLen(n1) == alLen(noret)) {
			return n1
		} else {
			return xavA64GcNoretSet(mirFns, cfgm, n1, alWrap((rem - 1)))
		}
	}
}

// Refine `st` on the taken edge of a conditional tail-call (`cbz`/`cbnz`/`bcond`) before reading outgoing `pfix` args.
// local
func xavA64GcCondTakenSt(st []any, top AlSym, ins []any) []any {
	cfxm := alAt(st, 12)
	cinv := alAt(st, 13)
	cc := func() any { if alEq(top, alSym("bcond")) { return xavI1(ins) }; return "" }()
	eqP := (alEqual(cc, "eq") || alEqual(cc, "e"))
	neP := alEqual(cc, "ne")
	ccEv := func() any { if (alEq(top, alSym("bcond")) && (cinv <= -4) && (cinv >= -19) && (!(cfxm == 0))) { return xavA64NzcvCcEval(cc, alWrap((-4 - cinv))) }; return -1 }()
	if (alEq(top, alSym("bcond")) && alTruthy(eqP) && (cinv == -1) && (!(cfxm == 0))) {
		return xavA64GcRefineFx(st, cfxm)
	} else if (alEq(top, alSym("bcond")) && alTruthy(neP) && (cinv == -3) && (!(cfxm == 0))) {
		return xavA64GcRefineFx(st, cfxm)
	} else if (ccEv == 0) {
		return xavA64GcRefineFx(st, cfxm)
	} else if alEq(top, alSym("cbz")) {
		return xavA64GcRefineCbz(st, xavI1(ins), cfxm, cinv)
	} else if (alEq(top, alSym("cbnz")) &&
		alTruthy(fixnump(xavI1(ins))) &&
		(xavI1(ins) >= 0) &&
		(xavI1(ins) < 31) &&
		alHas(alAt(st, 15), alWrap((750 + xavI1(ins))))) {
		return xavA64GcRefineFx(st, alGet(alAt(st, 15), alWrap((750 + xavI1(ins)))))
	} else {
		return st
	}
}

// Scan all converged reachable blocks `bis` in `in-m` to compute `(values ok ret-mask call-sites clo-obs)` for one function.
// local
func xavA64GcCollectFnIo(bis []any, inM map[any]any, bmap []any, imap []any, l2b XaiStrIntMap, jtbls []any, metaNgc int64, sn XaiStrSet, ln XaiStrSet, lf XaiStrIntMap, rp XaiStrIntMap, known XaiStrSet, noret XaiStrSet, initM map[any]any, fnm string, rm int64, cs []any, co []any) (bool, int64, []any, []any) {
	if (bis == nil) {
		return true, rm, cs, co
	} else {
		bi := alHead(bis)
		st := alGet(inM, bi)
		br := alAt(bmap, bi)
		s := alHead(br)
		e := alTail(br)
		lastI := alWrap((e - 1))
		lastIns := func() any { if (lastI >= s) { return alAt(imap, lastI) }; return nil }()
		top := func() any { if pairp(lastIns) { return alHead(lastIns) }; return nil }()
		isTerm := func() any {
			__xar_case_k := top
			switch __xar_case_k {
			case alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()
		bodyEnd := func() any { if alTruthy(isTerm) { return lastI }; return e }()
		ok, st1, dead, cs1, co1 := xavA64GcIoStepBlk(imap, s, bodyEnd, st, metaNgc, sn, ln, lf, known, initM, fnm, cs, co)
		if (!alTruthy(ok)) {
			return nil, 0, cs1, co1
		} else if alTruthy(dead) {
			return xavA64GcCollectFnIo(
				alTail(bis),
				inM,
				bmap,
				imap,
				l2b,
				jtbls,
				metaNgc,
				sn,
				ln,
				lf,
				rp,
				known,
				noret,
				initM,
				fnm,
				rm,
				cs1,
				co1,
			)
		} else if (!alTruthy(isTerm)) {
			rm1 := func() any { if (alWrap((bi + 1)) < alLen(bmap)) { return rm }; return 0 }()
			return xavA64GcCollectFnIo(
				alTail(bis),
				inM,
				bmap,
				imap,
				l2b,
				jtbls,
				metaNgc,
				sn,
				ln,
				lf,
				rp,
				known,
				noret,
				initM,
				fnm,
				rm1,
				cs1,
				co1,
			)
		} else if alEq(top, alSym("ret")) {
			g := (alAt(st1, 14) & 255)
			x0Nil := (alMapGetOr(alAt(st1, 9), 0, -1) == 7)
			nf := func() any { if ((!((g & 1) == 0)) || alTruthy(x0Nil) || (alMapGetOr(alAt(st1, 15), 600, 0) == 5)) { return 512 }; return 0 }()
			pr := func() any {
				if ((alMapGetOr(alAt(st1, 15), 136, 0) == 1) ||
					(alMapGetOr(alAt(st1, 15), 137, 0) == 1) ||
					alTruthy(x0Nil)) {
					return 1024
				} else {
					return 0
				}
			}()
			mvc := func() any { if (alMapGetOr(alAt(st1, 15), 151, 0) == 1) { return alMapGetOr(alAt(st1, 15), 150, 0) }; return 0 }()
			mvd := func() any { if (mvc >= 2) { return alWrap(alShl((g & alWrap((xavBit(mvc) - 2))), 11)) }; return 0 }()
			return xavA64GcCollectFnIo(
				alTail(bis),
				inM,
				bmap,
				imap,
				l2b,
				jtbls,
				metaNgc,
				sn,
				ln,
				lf,
				rp,
				known,
				noret,
				initM,
				fnm,
				(rm & (g | (nf | (pr | mvd)))),
				cs1,
				co1,
			)
		} else if alEq(top, alSym("brk")) {
			return xavA64GcCollectFnIo(
				alTail(bis),
				inM,
				bmap,
				imap,
				l2b,
				jtbls,
				metaNgc,
				sn,
				ln,
				lf,
				rp,
				known,
				noret,
				initM,
				fnm,
				rm,
				cs1,
				co1,
			)
		} else if alEq(top, alSym("br")) {
			isJt, tlbl, _ := xavA64MatchJtblBr(imap, s, lastI, xavI1(lastIns))
			tgts := func() any { if (alTruthy(isJt) && stringp(tlbl)) { return xavA64GcFindJtbl(jtbls, tlbl) }; return nil }()
			rm1 := func() any { if (alTruthy(isJt) && pairp(tgts)) { return rm }; return 0 }()
			return xavA64GcCollectFnIo(
				alTail(bis),
				inM,
				bmap,
				imap,
				l2b,
				jtbls,
				metaNgc,
				sn,
				ln,
				lf,
				rp,
				known,
				noret,
				initM,
				fnm,
				rm1,
				cs1,
				co1,
			)
		} else if alEq(top, alSym("b")) {
			tgt := xavI1(lastIns)
			ti := alMapGetOr(l2b, xavLblKey(tgt), -1)
			prS := func() any { if (alMapGetOr(alAt(st1, 15), 136, 0) == 1) { return 1024 }; return 0 }()
			if (ti >= 0) {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					rm,
					cs1,
					co1,
				)
			} else if alTruthy(xavA64GcNoretLblP(tgt, noret)) {
				cs2 := func() any { if (stringp(tgt) && alHas(known, tgt)) { return alCons(alCons(tgt, alCons((alAt(st1, 14) & 255), alMapGetOr(alAt(st1, 15), 133, 0))), cs1) }; return cs1 }()
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					rm,
					cs2,
					co1,
				)
			} else if (stringp(tgt) && alTruthy(xavA64GcRtFixRetP(tgt))) {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					(rm & (513 | prS)),
					cs1,
					co1,
				)
			} else if (alEqual(tgt, "rt_tail_guard") && alHas(alAt(st1, 9), 11) && (alGet(alAt(st1, 9), 11) == 1)) {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					(rm & (513 | prS)),
					cs1,
					co1,
				)
			} else if (stringp(tgt) && alHas(known, tgt)) {
				cs2 := alCons(alCons(tgt, alCons((alAt(st1, 14) & 255), alMapGetOr(alAt(st1, 15), 133, 0))), cs1)
				trp := alMapGetOr(rp, tgt, 0)
				prT := func() any { if ((prS > 0) || ((!((trp & 1024) == 0)) && (!((alMapGetOr(alAt(st1, 15), 135, 0) & 1) == 0)))) { return 1024 }; return 0 }()
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					(rm & ((trp & 520959) | prT)),
					cs2,
					co1,
				)
			} else {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					0,
					cs1,
					co1,
				)
			}
		} else {
			tgt := func() any { if (alEq(top, alSym("tbz")) || alEq(top, alSym("tbnz"))) { return xavI3(lastIns) }; return xavI2(lastIns) }()
			ti := alMapGetOr(l2b, xavLblKey(tgt), -1)
			stT := func() any { if (ti >= 0) { return st1 }; return xavA64GcCondTakenSt(st1, top, lastIns) }()
			prS := func() any { if (alMapGetOr(alAt(stT, 15), 136, 0) == 1) { return 1024 }; return 0 }()
			if ((ti >= 0) || alTruthy(xavA64GcNoretLblP(tgt, noret))) {
				cs2 := func() any { if ((ti < 0) && stringp(tgt) && alHas(known, tgt)) { return alCons(alCons(tgt, alCons((alAt(stT, 14) & 255), alMapGetOr(alAt(stT, 15), 133, 0))), cs1) }; return cs1 }()
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					rm,
					cs2,
					co1,
				)
			} else if (stringp(tgt) && alTruthy(xavA64GcRtFixRetP(tgt))) {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					(rm & (513 | prS)),
					cs1,
					co1,
				)
			} else if (stringp(tgt) && alHas(known, tgt)) {
				cs2 := alCons(alCons(tgt, alCons((alAt(stT, 14) & 255), alMapGetOr(alAt(stT, 15), 133, 0))), cs1)
				trp := alMapGetOr(rp, tgt, 0)
				prT := func() any { if ((prS > 0) || ((!((trp & 1024) == 0)) && (!((alMapGetOr(alAt(stT, 15), 135, 0) & 1) == 0)))) { return 1024 }; return 0 }()
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					(rm & ((trp & 520959) | prT)),
					cs2,
					co1,
				)
			} else {
				return xavA64GcCollectFnIo(
					alTail(bis),
					inM,
					bmap,
					imap,
					l2b,
					jtbls,
					metaNgc,
					sn,
					ln,
					lf,
					rp,
					known,
					noret,
					initM,
					fnm,
					0,
					cs1,
					co1,
				)
			}
		}
	}
}

// Run MIR `pfix` worklist on one function `fe` under current `(ap, rp, cf, lf)`, returning `(values ok ret-mask eg ee cs co)`.
// local
func xavA64GcMirScanFn(fe []any, cfg any, known XaiStrSet, noret XaiStrSet, sn XaiStrSet, ln XaiStrSet, lf XaiStrIntMap, rp XaiStrIntMap, ap map[any]any, cf XaiStrIntMap, initM map[any]any) (bool, int64, int64, int64, []any, []any) {
	fnm := nth(0, fe)
	metaNgc := nth(1, fe)
	insts := nth(4, fe)
	jtbls := func() any { if (xavListLen(fe) >= 6) { return nth(5, fe) }; return nil }()
	imap := func() any { if pairp(cfg) { return nth(0, cfg) }; return alApply(vec, insts) }()
	ix := func() any { if pairp(cfg) { return nil }; return xavA64IndexLoop(insts, 0, 0, 0, nil, nil, map[any]any{}, map[any]any{}) }()
	bmap := func() any { if pairp(cfg) { return nth(1, cfg) }; return alApply(vec, nth(0, ix)) }()
	l2b := func() any { if pairp(cfg) { return nth(3, cfg) }; return nth(1, ix) }()
	nb := alLen(bmap)
	apE := alMapGetOr(ap, fnm, nil)
	epg := func() any { if pairp(apE) { return alHead(apE) }; return 0 }()
	epe := func() any { if pairp(apE) { return alTail(apE) }; return 0 }()
	clom := alMapGetOr(cf, fnm, 0)
	ok, _, inM := xavA64GcWl(
	[]any{0},
	alPut(map[any]any{}, 0, xavA64GcEntrySt(epg, epe, clom)),
	bmap,
	imap,
	l2b,
	jtbls,
	metaNgc,
	sn,
	ln,
	lf,
	fnm,
	0,
	alWrap((256 + alWrap((nb * 32)))),
)
	if (!alTruthy(ok)) {
		return nil, 0, 0, 0, nil, nil
	} else {
		st0 := alGet(inM, 0)
		eg := (alAt(st0, 14) & 255)
		ee := alMapGetOr(alAt(st0, 15), 128, 0)
		ok2, rm, cs, co := xavA64GcCollectFnIo(
	mapKeys(inM),
	inM,
	bmap,
	imap,
	l2b,
	jtbls,
	metaNgc,
	sn,
	ln,
	lf,
	rp,
	known,
	noret,
	initM,
	fnm,
	521983,
	nil,
	nil,
)
		return ok2, func() any { if alTruthy(ok2) { return rm }; return 0 }(), eg, ee, cs, co
	}
}

// Merge call-site `(tgt . (cg . ce))` list `cs` into `(values next-ap seen-call)` (narrowing `ap` via `fxand`).
// local
func xavA64GcApplyCs(cs []any, nap map[any]any, seen XaiStrSet) (map[any]any, XaiStrSet) {
	if (cs == nil) {
		return nap, seen
	} else {
		e := alHead(cs)
		tgt := alHead(e)
		cg := alHead(alTail(e))
		ce := alTail(alTail(e))
		if alHas(nap, tgt) {
			cur := alGet(nap, tgt)
			ng := (alHead(cur) & cg)
			ne := (alTail(cur) & ce)
			nap1 := func() any { if ((ng == 0) && (ne == 0)) { return alDel(nap, tgt) }; return alPut(nap, tgt, alCons(ng, ne)) }()
			return xavA64GcApplyCs(alTail(cs), nap1, alPut(seen, tgt, true))
		} else {
			return xavA64GcApplyCs(alTail(cs), nap, seen)
		}
	}
}

// Drop every callee in `tgts` from `nap` (used fail-closed when a caller fails MIR verification).
// local
func xavA64GcDropApTgts(tgts []any, nap map[any]any) map[any]any {
	if (tgts == nil) {
		return nap
	} else {
		return xavA64GcDropApTgts(
			alTail(tgts),
			func() any { if alHas(nap, alHead(tgts)) { return alDel(nap, alHead(tgts)) }; return nap }(),
		)
	}
}

// True when any callee in `tgts` currently has an entry in `ap`.
// local
func xavA64GcCallsApP(tgts []any, ap map[any]any) bool {
	if (tgts == nil) {
		return nil
	} else if alHas(ap, alHead(tgts)) {
		return true
	} else {
		return xavA64GcCallsApP(alTail(tgts), ap)
	}
}

// Merge fixvec flags (`fvx`, bit 8) with MIR-verified return-summary map `rp` (bits 0..7, 9, 10, 12..18) into combined `lf` map.
// local
func xavA64GcCombineLf(rp XaiStrIntMap, fvx XaiStrIntMap) XaiStrIntMap {
	return alMapFold(func(m XaiStrIntMap, k string, v int64) XaiStrIntMap {
		return alNarrow[XaiStrIntMap](alPut(m, k, (alMapGetOr(m, k, 0) | (v & 521983))))
	}, fvx, rp)
}

// Merge closure-init `(L . (k . pfix-p))` observations `co` into `(values next-cf cseen)`.
// local
func xavA64GcApplyCo(co []any, ncf XaiStrIntMap, cseen XaiStrIntMap) (XaiStrIntMap, XaiStrIntMap) {
	if (co == nil) {
		return ncf, cseen
	} else {
		e := alHead(co)
		tgt := alHead(e)
		k := alHead(alTail(e))
		pf := alTail(alTail(e))
		bit := xavBit(k)
		if (!(alHas(ncf, tgt))) {
			return xavA64GcApplyCo(alTail(co), ncf, cseen)
		} else if alTruthy(pf) {
			return xavA64GcApplyCo(alTail(co), ncf, alPut(cseen, tgt, (alMapGetOr(cseen, tgt, 0) | bit)))
		} else {
			nv := (alGet(ncf, tgt) & (bit ^ -1))
			return xavA64GcApplyCo(
				alTail(co),
				func() any { if (nv == 0) { return alDel(ncf, tgt) }; return alPut(ncf, tgt, nv) }(),
				cseen,
			)
		}
	}
}

// Drop every closure in `ls` from `ncf` (fail-closed when an allocating function fails MIR verification).
// local
func xavA64GcDropCf(ls []any, ncf XaiStrIntMap) XaiStrIntMap {
	if (ls == nil) {
		return ncf
	} else {
		return xavA64GcDropCf(
			alTail(ls),
			func() any { if alHas(ncf, alHead(ls)) { return alDel(ncf, alHead(ls)) }; return ncf }(),
		)
	}
}

// True when any name in `ls` currently has an entry in `xai-str-int-map` `m`.
// local
func xavA64GcAnyInImP(ls []any, m XaiStrIntMap) bool {
	if (ls == nil) {
		return nil
	} else if alHas(m, alHead(ls)) {
		return true
	} else {
		return xavA64GcAnyInImP(alTail(ls), m)
	}
}

// Scan backward up to `rem` straight-line instructions before `(bl "rt_alloc_clo")` at `i` for `(adr-lbl 0 L)` and `(movz 2 n 0)`.
// local
func xavA64GcCloPre(imap []any, i int64, rem int64, flbl *string, nc int64, w0 bool, w2 bool) (*string, int64, int64) {
	if ((i < 0) || (rem <= 0) || (stringp(flbl) && (nc > 0))) {
		return flbl, nc, -1
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return flbl, nc, -1
		} else {
			wm := xavA64GprWriteMask(ins)
			gotL := ((!alTruthy(w0)) &&
				(flbl == nil) &&
				alEq(op, alSym("adr-lbl")) &&
				alEqual(xavI1(ins), 0) &&
				stringp(xavI2(ins)))
			gotN := alAnd(
				(!alTruthy(w2)),
				func() any {
					return alAnd(
						(nc <= 0),
						func() any {
							return alAnd(
								alEq(op, alSym("movz")),
								func() any {
									return alAnd(
										alEqual(xavI1(ins), 2),
										func() any {
											return alAnd(
												alEqual(xavI3(ins), 0),
												func() any {
													return alAnd(fixnump(xavI2(ins)), func() any { return ((xavI2(ins) >= 1) && (xavI2(ins) <= 52)) })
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
			if alTruthy(gotL) {
				if (nc > 0) {
					return xavI2(ins), nc, i
				} else {
					fl2, nc2, _ := xavA64GcCloPre(
	imap,
	alWrap((i - 1)),
	alWrap((rem - 1)),
	xavI2(ins),
	nc,
	true,
	alOr(w2, func() any { return (!((wm & 4) == 0)) }),
)
					return fl2, nc2, i
				}
			} else {
				return xavA64GcCloPre(
					imap,
					alWrap((i - 1)),
					alWrap((rem - 1)),
					flbl,
					func() any { if alTruthy(gotN) { return xavI2(ins) }; return nc }(),
					alOr(w0, func() any { return (!((wm & 1) == 0)) }),
					alOr(w2, func() any { return (!((wm & 4) == 0)) }),
				)
			}
		}
	}
}

// Match `ncaps` straight-line `(bl "rt_rem_slot")` capture-init blocks for closure `flbl` starting at `p`, recording `cidx -> (flbl . k)`.
// local
func xavA64GcCloMatchSlots(imap []any, n int64, p int64, k int64, ncaps int64, flbl string, coff int64, im map[any]any) (bool, map[any]any, int64) {
	if (k >= ncaps) {
		return true, im, p
	} else if (p >= n) {
		return nil, im, p
	} else {
		want := alWrap((36 + alWrap((8 * k))))
		i0 := alAt(imap, p)
		p1 := func() any {
			if (alEq(alHead(i0), alSym("ldur-x")) &&
				alEqual(xavI1(i0), 0) &&
				alEqual(xavI2(i0), 29) &&
				alEqual(xavI3(i0), coff)) {
				return alWrap((p + 1))
			} else if ((alWrap((p + 1)) < n) &&
				alEq(alHead(i0), alSym("sub-i")) &&
				alTruthy(member(xavI1(i0), []any{0, 17})) &&
				alEqual(xavI2(i0), 29) &&
				alEqual(xavI3(i0), alWrap((0 - coff))) &&
				alEqual(alAt(imap, alWrap((p + 1))), []any{alSym("ldr-x"), 0, xavI1(i0), 0})) {
				return alWrap((p + 2))
			} else if (k == 0) {
				return p
			} else {
				return -1
			}
		}()
		p2 := func() any {
			if ((p1 < 0) || (p1 >= n)) {
				return -1
			} else if alEqual(alAt(imap, p1), []any{alSym("add-i"), 0, 0, want}) {
				return alWrap((p1 + 1))
			} else if ((alWrap((p1 + 1)) < n) &&
				alEqual(alAt(imap, p1), []any{alSym("movz"), 17, want, 0}) &&
				alEqual(alAt(imap, alWrap((p1 + 1))), []any{alSym("add-r"), 0, 0, 17})) {
				return alWrap((p1 + 2))
			} else {
				return -1
			}
		}()
		p3 := func() any {
			if ((p2 < 0) || (p2 >= n)) {
				return -1
			} else if alTruthy(func() any {
				ins2 := alAt(imap, p2)
				return alAnd(
					member(
						alHead(ins2),
						[]any{alSym("ldur-x"), alSym("ldr-x"), alSym("mov-rr"), alSym("movz"), alSym("movn")},
					),
					func() any {
						return alEqual(xavI1(ins2), 1)
					},
				)
			}()) {
				return alWrap((p2 + 1))
			} else if ((alWrap((p2 + 1)) < n) &&
				alEq(alHead(alAt(imap, p2)), alSym("sub-i")) &&
				alTruthy(member(xavI1(alAt(imap, p2)), []any{1, 17})) &&
				alEqual(xavI2(alAt(imap, p2)), 29) &&
				alEqual(alAt(imap, alWrap((p2 + 1))), []any{alSym("ldr-x"), 1, xavI1(alAt(imap, p2)), 0})) {
				return alWrap((p2 + 2))
			} else {
				return -1
			}
		}()
		if ((p3 >= 0) && (p3 < n) && alEqual(alAt(imap, p3), []any{alSym("bl"), "rt_rem_slot"})) {
			return xavA64GcCloMatchSlots(
				imap,
				n,
				alWrap((p3 + 1)),
				alWrap((k + 1)),
				ncaps,
				flbl,
				coff,
				alPut(im, p3, alCons(flbl, k)),
			)
		} else {
			return nil, im, p
		}
	}
}

// Match spill of fresh closure `x0` to `[x29 + coff]` right after `(bl "rt_alloc_clo")` at `i` and its `ncaps` init slots.
// local
func xavA64GcCloMatchAfter(imap []any, n int64, i int64, flbl string, ncaps int64, im map[any]any) (bool, map[any]any, int64) {
	p := alWrap((i + 1))
	if (p >= n) {
		return nil, im, p
	} else if alTruthy(func() any {
		ins := alAt(imap, p)
		return alAnd(
			(alEq(alHead(ins), alSym("stur-x")) || alEq(alHead(ins), alSym("str-x"))),
			func() any {
				return alAnd(
					alEqual(xavI1(ins), 0),
					func() any {
						return alAnd(
							alEqual(xavI2(ins), 29),
							func() any {
								return alAnd(fixnump(xavI3(ins)), func() any { return (xavI3(ins) < 0) })
							},
						)
					},
				)
			},
		)
	}()) {
		return xavA64GcCloMatchSlots(imap, n, alWrap((p + 1)), 0, ncaps, flbl, xavI3(alAt(imap, p)), im)
	} else if ((alWrap((p + 1)) < n) &&
		alEq(alHead(alAt(imap, p)), alSym("sub-i")) &&
		alEqual(xavI1(alAt(imap, p)), 17) &&
		alEqual(xavI2(alAt(imap, p)), 29) &&
		alTruthy(fixnump(xavI3(alAt(imap, p)))) &&
		(xavI3(alAt(imap, p)) > 0) &&
		alEqual(alAt(imap, alWrap((p + 1))), []any{alSym("str-x"), 0, 17, 0})) {
		return xavA64GcCloMatchSlots(
			imap,
			n,
			alWrap((p + 2)),
			0,
			ncaps,
			flbl,
			alWrap((0 - xavI3(alAt(imap, p)))),
			im,
		)
	} else {
		return nil, im, p
	}
}

// True when non-init `(bl "rt_rem_slot")` at `i` writes to a non-tag-4 slot (preceded within 4 straight-line insts by `add-i 0 _ off` with `(off & 7) != 4`).
// local
func xavA64GcRemNoncloP(imap []any, i int64, rem int64) bool {
	if ((i < 0) || (rem <= 0)) {
		return nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if (alEq(op, alSym("add-i")) && alEqual(xavI1(ins), 0) && alTruthy(fixnump(xavI3(ins)))) {
			return (!((xavI3(ins) & 7) == 4))
		} else if (!((xavA64GprWriteMask(ins) & 1) == 0)) {
			return nil
		} else {
			return xavA64GcRemNoncloP(imap, alWrap((i - 1)), alWrap((rem - 1)))
		}
	}
}

// Scan `imap[i..n)` of one MIR function for closure allocations, verified `rt_rem_slot` inits, and any potential closure mutation.
// local
func xavA64GcCloScanInsts(imap []any, i int64, n int64, known XaiStrSet, l2b XaiStrIntMap, okMut bool, cands XaiStrIntMap, bad XaiStrSet, im map[any]any, aok map[any]any, cl []any) (bool, XaiStrIntMap, XaiStrSet, map[any]any, []any) {
	if ((!alTruthy(okMut)) || (i >= n)) {
		return okMut, cands, bad, im, cl
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (alEq(op, alSym("bl")) && alEqual(xavI1(ins), "rt_alloc_clo")) {
			flbl, nc, lidx := xavA64GcCloPre(imap, alWrap((i - 1)), 5, nil, 0, nil, nil)
			if (stringp(flbl) && alHas(known, flbl) && (nc > 0) && (lidx >= 0)) {
				mok, im1, pnext := xavA64GcCloMatchAfter(imap, n, i, flbl, nc, im)
				prev := alMapGetOr(cands, flbl, -1)
				good := alAnd(mok, func() any { return ((prev < 0) || (prev == nc)) })
				return xavA64GcCloScanInsts(
					imap,
					func() any { if alTruthy(good) { return pnext }; return alWrap((i + 1)) }(),
					n,
					known,
					l2b,
					okMut,
					func() any { if alTruthy(good) { return alPut(cands, flbl, nc) }; return cands }(),
					func() any { if alTruthy(good) { return bad }; return alPut(bad, flbl, true) }(),
					func() any { if alTruthy(good) { return im1 }; return im }(),
					func() any { if alTruthy(good) { return alPut(aok, lidx, true) }; return aok }(),
					func() any { if alTruthy(good) { return alCons(flbl, cl) }; return cl }(),
				)
			} else {
				return xavA64GcCloScanInsts(
					imap,
					alWrap((i + 1)),
					n,
					known,
					l2b,
					okMut,
					cands,
					func() any { if stringp(flbl) { return alPut(bad, flbl, true) }; return bad }(),
					im,
					aok,
					cl,
				)
			}
		} else if (alEq(op, alSym("bl")) && alEqual(xavI1(ins), "rt_rem_slot") && (!(alHas(im, i)))) {
			return xavA64GcCloScanInsts(
				imap,
				alWrap((i + 1)),
				n,
				known,
				l2b,
				xavA64GcRemNoncloP(imap, alWrap((i - 1)), 4),
				cands,
				bad,
				im,
				aok,
				cl,
			)
		} else if (alEq(op, alSym("bl")) || alEq(op, alSym("b"))) {
			tgt := xavI1(ins)
			return xavA64GcCloScanInsts(
				imap,
				alWrap((i + 1)),
				n,
				known,
				l2b,
				okMut,
				cands,
				func() any {
					if (stringp(tgt) &&
						alHas(known, tgt) &&
						(alEq(op, alSym("bl")) || (!(alHas(l2b, xavLblKey(tgt)))))) {
						return alPut(bad, tgt, true)
					} else {
						return bad
					}
				}(),
				im,
				aok,
				cl,
			)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
				return true
			default:
				return nil
			}
		}()) {
			tgt := func() any { if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) { return xavI3(ins) }; return xavI2(ins) }()
			return xavA64GcCloScanInsts(
				imap,
				alWrap((i + 1)),
				n,
				known,
				l2b,
				okMut,
				cands,
				func() any { if (stringp(tgt) && alHas(known, tgt) && (!(alHas(l2b, xavLblKey(tgt))))) { return alPut(bad, tgt, true) }; return bad }(),
				im,
				aok,
				cl,
			)
		} else if (alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adr-lbl-add"))) {
			lbl := xavI2(ins)
			bad1 := func() any { if alTruthy(xavScloLblP(lbl)) { return xavA64GcPutStrs(xavScloCodeLbls(lbl), bad) }; return bad }()
			bad2 := func() any {
				if (stringp(lbl) &&
					alHas(known, lbl) &&
					(!(alHas(aok, i))) &&
					(!(alEq(op, alSym("adr-lbl")) &&
						alEqual(xavI1(ins), 0) &&
						alTruthy(xavA64GcCloAdrAheadP(imap, alWrap((i + 1)), n, 5))))) {
					return alPut(bad1, lbl, true)
				} else {
					return bad1
				}
			}()
			return xavA64GcCloScanInsts(imap, alWrap((i + 1)), n, known, l2b, okMut, cands, bad2, im, aok, cl)
		} else {
			isSt, base, lo, hi := xavA64StoreSpan(ins)
			stBad := alAnd(
				isSt,
				func() any {
					return alAnd(
						member(op, []any{alSym("stur-x"), alSym("str-x"), alSym("stp-off")}),
						func() any {
							return ((!(base == 28)) &&
								(!(base == 29)) &&
								(!(base == 31)) &&
								(lo >= 36) &&
								(((lo & 7) == 4) || ((alWrap((hi - lo)) > 8) && ((alWrap((lo + 8)) & 7) == 4))))
						},
					)
				},
			)
			return xavA64GcCloScanInsts(
				imap,
				alWrap((i + 1)),
				n,
				known,
				l2b,
				alAnd(okMut, func() any { return (!alTruthy(stBad)) }),
				cands,
				bad,
				im,
				aok,
				cl,
			)
		}
	}
}

// True when `(bl "rt_alloc_clo")` follows `(adr-lbl 0 L)` within `rem` straight-line instructions without overwriting `x0`.
// local
func xavA64GcCloAdrAheadP(imap []any, i int64, n int64, rem int64) bool {
	if ((i >= n) || (rem <= 0)) {
		return nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (alEq(op, alSym("bl")) && alEqual(xavI1(ins), "rt_alloc_clo")) {
			return true
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if (!((xavA64GprWriteMask(ins) & 1) == 0)) {
			return nil
		} else {
			return xavA64GcCloAdrAheadP(imap, alWrap((i + 1)), n, alWrap((rem - 1)))
		}
	}
}

// Scan all MIR functions for eligible immutable closures, returning `(values cf0 init-all clo-by)`.
// local
func xavA64GcCloScanAll(fents []any, cfgm map[any]any, known XaiStrSet, okMut bool, cands XaiStrIntMap, bad XaiStrSet, initAll map[any]any, cloBy map[any]any) (bool, XaiStrIntMap, XaiStrSet, map[any]any, map[any]any) {
	if ((!alTruthy(okMut)) || (fents == nil)) {
		return okMut, cands, bad, initAll, cloBy
	} else {
		fe := alHead(fents)
		fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
		if alEqual(fnm, "") {
			return xavA64GcCloScanAll(alTail(fents), cfgm, known, okMut, cands, bad, initAll, cloBy)
		} else {
			c := alMapGetOr(cfgm, fnm, nil)
			imap := func() any { if pairp(c) { return nth(0, c) }; return alApply(vec, nth(4, fe)) }()
			l2b := func() any { if pairp(c) { return nth(3, c) }; return nth(1, xavA64IndexLoop(nth(4, fe), 0, 0, 0, nil, nil, map[any]any{}, map[any]any{})) }()
			om1, c1, b1, im1, cl1 := xavA64GcCloScanInsts(
	imap,
	0,
	alLen(imap),
	known,
	l2b,
	okMut,
	cands,
	bad,
	map[any]any{},
	map[any]any{},
	nil,
)
			return xavA64GcCloScanAll(
				alTail(fents),
				cfgm,
				known,
				om1,
				c1,
				b1,
				func() any { if (alLen(im1) > 0) { return alPut(initAll, fnm, im1) }; return initAll }(),
				func() any { if pairp(cl1) { return alPut(cloBy, fnm, cl1) }; return cloBy }(),
			)
		}
	}
}

// Build `(values cf0 init-all clo-by)` over `mir-fns` (fail-closed empty maps if any potential closure mutation exists).
// local
func xavA64GcCloScanMod(mirFns []any, lmod any, cfgm map[any]any, known XaiStrSet) (XaiStrIntMap, map[any]any, map[any]any) {
	aexp, awp := xavA64GcAirEntrySets(mirFns, lmod, map[any]any{}, map[any]any{})
	okMut, cands, bad, initAll, cloBy := xavA64GcCloScanAll(
	mirFns,
	cfgm,
	known,
	true,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	if ((!alTruthy(okMut)) || (alLen(cands) == 0)) {
		return map[any]any{}, map[any]any{}, map[any]any{}
	} else {
		cf0 := alMapFold(func(m XaiStrIntMap, k string, nc int64) XaiStrIntMap {
			if (alHas(bad, k) ||
				alTruthy(xavEnvExtEntryP(k)) ||
				alEqual(k, "main") ||
				alEqual(k, "xfn_main") ||
				alEqual(k, "_start") ||
				alHas(aexp, k) ||
				alHas(awp, k)) {
				return m
			} else {
				return alNarrow[XaiStrIntMap](alPut(m, k, alWrap((xavBit(nc) - 1))))
			}
		}, map[any]any{}, cands)
		return cf0, initAll, cloBy
	}
}

// One MIR-GFP pass over `fents`, narrowing `ap` (formal params), `rp` (return bits), and `cf` (closure capture slots).
// local
func xavA64GcMirGfpPass(fents []any, cfgm map[any]any, edges map[any]any, known XaiStrSet, noret XaiStrSet, sn XaiStrSet, ln XaiStrSet, lf XaiStrIntMap, initAll map[any]any, cloBy map[any]any, ap map[any]any, rp XaiStrIntMap, cf XaiStrIntMap, nap map[any]any, nrp XaiStrIntMap, ncf XaiStrIntMap, seen XaiStrSet, cseen XaiStrIntMap) (map[any]any, XaiStrIntMap, XaiStrIntMap, XaiStrSet, XaiStrIntMap) {
	if (fents == nil) {
		return nap, nrp, ncf, seen, cseen
	} else {
		fe := alHead(fents)
		fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
		oldRp := alMapGetOr(rp, fnm, 0)
		tgts := alMapGetOr(edges, fnm, nil)
		clTgts := alMapGetOr(cloBy, fnm, nil)
		need := alOr(
			(oldRp > 0),
			func() any {
				return alOr(
					alHas(ap, fnm),
					func() any {
						return alOr(
							alHas(cf, fnm),
							func() any {
								return alOr(xavA64GcCallsApP(tgts, ap), func() any { return xavA64GcAnyInImP(clTgts, cf) })
							},
						)
					},
				)
			},
		)
		if (alEqual(fnm, "") || (!alTruthy(need))) {
			return xavA64GcMirGfpPass(
				alTail(fents),
				cfgm,
				edges,
				known,
				noret,
				sn,
				ln,
				lf,
				initAll,
				cloBy,
				ap,
				rp,
				cf,
				nap,
				nrp,
				ncf,
				seen,
				cseen,
			)
		} else {
			ok, rm, eg, ee, cs, co := xavA64GcMirScanFn(
	fe,
	alMapGetOr(cfgm, fnm, nil),
	known,
	noret,
	sn,
	ln,
	lf,
	rp,
	ap,
	cf,
	alMapGetOr(initAll, fnm, map[any]any{}),
)
			if (!alTruthy(ok)) {
				return xavA64GcMirGfpPass(
					alTail(fents),
					cfgm,
					edges,
					known,
					noret,
					sn,
					ln,
					lf,
					initAll,
					cloBy,
					ap,
					rp,
					cf,
					xavA64GcDropApTgts(
						tgts,
						func() any { if alHas(nap, fnm) { return alDel(nap, fnm) }; return nap }(),
					),
					nrp,
					xavA64GcDropCf(
						clTgts,
						func() any { if alHas(ncf, fnm) { return alDel(ncf, fnm) }; return ncf }(),
					),
					seen,
					cseen,
				)
			} else {
				nm := (oldRp & rm)
				nrp1 := func() any { if (nm > 0) { return alPut(nrp, fnm, nm) }; return nrp }()
				nap0 := func() any {
					if alHas(nap, fnm) {
						cur := alGet(nap, fnm)
						ng := (alHead(cur) & eg)
						ne := (alTail(cur) & ee)
						if ((ng == 0) && (ne == 0)) {
							return alDel(nap, fnm)
						} else {
							return alPut(nap, fnm, alCons(ng, ne))
						}
					} else {
						return nap
					}
				}()
				nap1, seen1 := xavA64GcApplyCs(cs, nap0, seen)
				ncf1, cseen1 := xavA64GcApplyCo(co, ncf, cseen)
				return xavA64GcMirGfpPass(
					alTail(fents),
					cfgm,
					edges,
					known,
					noret,
					sn,
					ln,
					lf,
					initAll,
					cloBy,
					ap,
					rp,
					cf,
					nap1,
					nrp1,
					ncf1,
					seen1,
					cseen1,
				)
			}
		}
	}
}

// True when two `(gpr . ex)` `ap` maps are identical (zero `map-keys` sort).
// local
func xavA64GcApEqP(a map[any]any, b map[any]any) bool {
	return ((alLen(a) == alLen(b)) &&
		alTruthy(alMapFold(func(ok bool, k string, va any) bool {
			return (alTruthy(ok) &&
				alHas(b, k) &&
				alTruthy(func() any {
					vb := alGet(b, k)
					return ((alHead(va) == alHead(vb)) && (alTail(va) == alTail(vb)))
				}()))
		}, true, a)))
}

// True when two `xai-str-int-map` return-mask maps are identical (zero `map-keys` sort).
// local
func xavA64GcRpEqP(a XaiStrIntMap, b XaiStrIntMap) bool {
	return ((alLen(a) == alLen(b)) &&
		alTruthy(alMapFold(func(ok bool, k string, va int64) bool {
			return (alTruthy(ok) && alHas(b, k) && (va == alGet(b, k)))
		}, true, a)))
}

// Push `k` onto worklist `wl` when not already queued in `inq`.
// local
func xavA64GcWlPush1(k string, wl []any, inq XaiStrSet) ([]any, XaiStrSet) {
	if (alEqual(k, "") || alHas(inq, k)) {
		return wl, inq
	} else {
		return alCons(k, wl), alPut(inq, k, true)
	}
}

// Push every name in `xs` onto worklist `wl` when not already queued in `inq`.
// local
func xavA64GcWlPush(xs []any, wl []any, inq XaiStrSet) ([]any, XaiStrSet) {
	if (xs == nil) {
		return wl, inq
	} else {
		w1, q1 := xavA64GcWlPush1(alHead(xs), wl, inq)
		return xavA64GcWlPush(alTail(xs), w1, q1)
	}
}

// Narrow `ap` by call-site list `cs`, enqueuing every callee whose `(gpr . ex)` mask shrank.
// local
func xavA64GcApplyCsWl(cs []any, ap map[any]any, wl []any, inq XaiStrSet) (map[any]any, []any, XaiStrSet) {
	if (cs == nil) {
		return ap, wl, inq
	} else {
		e := alHead(cs)
		tgt := alHead(e)
		cg := alHead(alTail(e))
		ce := alTail(alTail(e))
		if (!(alHas(ap, tgt))) {
			return xavA64GcApplyCsWl(alTail(cs), ap, wl, inq)
		} else {
			cur := alGet(ap, tgt)
			ng := (alHead(cur) & cg)
			ne := (alTail(cur) & ce)
			if ((ng == alHead(cur)) && (ne == alTail(cur))) {
				return xavA64GcApplyCsWl(alTail(cs), ap, wl, inq)
			} else {
				ap1 := func() any { if ((ng == 0) && (ne == 0)) { return alDel(ap, tgt) }; return alPut(ap, tgt, alCons(ng, ne)) }()
				w1, q1 := xavA64GcWlPush1(tgt, wl, inq)
				return xavA64GcApplyCsWl(alTail(cs), ap1, w1, q1)
			}
		}
	}
}

// Narrow `cf` by closure-init `(L . (k . pfix-p))` list `co`, enqueuing every closure whose capture mask shrank.
// local
func xavA64GcApplyCoWl(co []any, cf XaiStrIntMap, wl []any, inq XaiStrSet) (XaiStrIntMap, []any, XaiStrSet) {
	if (co == nil) {
		return cf, wl, inq
	} else {
		e := alHead(co)
		tgt := alHead(e)
		k := alHead(alTail(e))
		pf := alTail(alTail(e))
		if (alTruthy(pf) || (!(alHas(cf, tgt)))) {
			return xavA64GcApplyCoWl(alTail(co), cf, wl, inq)
		} else {
			cur := alGet(cf, tgt)
			nv := (cur & (xavBit(k) ^ -1))
			if (nv == cur) {
				return xavA64GcApplyCoWl(alTail(co), cf, wl, inq)
			} else {
				cf1 := func() any { if (nv == 0) { return alDel(cf, tgt) }; return alPut(cf, tgt, nv) }()
				w1, q1 := xavA64GcWlPush1(tgt, wl, inq)
				return xavA64GcApplyCoWl(alTail(co), cf1, w1, q1)
			}
		}
	}
}

// Fail-closed drop of `tgts` from `ap`, enqueuing every target that was actually removed.
// local
func xavA64GcDropApWl(tgts []any, ap map[any]any, wl []any, inq XaiStrSet) (map[any]any, []any, XaiStrSet) {
	if (tgts == nil) {
		return ap, wl, inq
	} else {
		t1 := alHead(tgts)
		if (!(alHas(ap, t1))) {
			return xavA64GcDropApWl(alTail(tgts), ap, wl, inq)
		} else {
			w1, q1 := xavA64GcWlPush1(t1, wl, inq)
			return xavA64GcDropApWl(alTail(tgts), alDel(ap, t1), w1, q1)
		}
	}
}

// Fail-closed drop of `tgts` from `cf`, enqueuing every closure that was actually removed.
// local
func xavA64GcDropCfWl(tgts []any, cf XaiStrIntMap, wl []any, inq XaiStrSet) (XaiStrIntMap, []any, XaiStrSet) {
	if (tgts == nil) {
		return cf, wl, inq
	} else {
		t1 := alHead(tgts)
		if (!(alHas(cf, t1))) {
			return xavA64GcDropCfWl(alTail(tgts), cf, wl, inq)
		} else {
			w1, q1 := xavA64GcWlPush1(t1, wl, inq)
			return xavA64GcDropCfWl(alTail(tgts), alDel(cf, t1), w1, q1)
		}
	}
}

// Seed worklist `(wl . inq)` with functions affected by round-0 shrinkage in `(ap, rp, cf)` via `rev` caller edges.
// local
func xavA64GcDiffWl(ap map[any]any, nap map[any]any, rp XaiStrIntMap, nrp XaiStrIntMap, cf XaiStrIntMap, ncf XaiStrIntMap, rev map[any]any) ([]any, XaiStrSet) {
	p1 := alMapFold(func(st AlPair, k string, va any) AlPair {
		vb := alMapGetOr(nap, k, nil)
		if (pairp(vb) && (alHead(va) == alHead(vb)) && (alTail(va) == alTail(vb))) {
			return st
		} else if alHas(alTail(st), k) {
			return st
		} else {
			return alCons(alCons(k, alHead(st)), alPut(alTail(st), k, true))
		}
	}, alCons(nil, map[any]any{}), ap)
	p2 := alMapFold(func(st AlPair, k string, va int64) AlPair {
		if (alHas(ncf, k) && (va == alGet(ncf, k))) {
			return st
		} else if alHas(alTail(st), k) {
			return st
		} else {
			return alCons(alCons(k, alHead(st)), alPut(alTail(st), k, true))
		}
	}, p1, cf)
	p3 := alMapFold(func(st AlPair, k string, va int64) AlPair {
		if (alHas(nrp, k) && (va == alGet(nrp, k))) {
			return st
		} else {
			return xavListFold(
				func(s AlPair, c string) AlPair {
					if alHas(alTail(s), c) {
						return s
					} else {
						return alCons(alCons(c, alHead(s)), alPut(alTail(s), c, true))
					}
				},
				st,
				alMapGetOr(rev, k, nil),
			)
		}
	}, p2, rp)
	return alHead(p3), alTail(p3)
}

// Worklist-driven MIR-verified GFP loop over `(ap, rp, cf)` using reverse call edges `rev` and incremental `lf` updates.
// local
func xavA64GcMirGfpWl(wl []any, inq XaiStrSet, fmap map[any]any, cfgm map[any]any, edges map[any]any, rev map[any]any, known XaiStrSet, noret XaiStrSet, sn XaiStrSet, ln XaiStrSet, fvx XaiStrIntMap, lf XaiStrIntMap, initAll map[any]any, cloBy map[any]any, ap map[any]any, rp XaiStrIntMap, cf XaiStrIntMap, rem int64) (map[any]any, XaiStrIntMap, XaiStrIntMap) {
	if ((wl == nil) || ((alLen(ap) == 0) && (alLen(rp) == 0) && (alLen(cf) == 0))) {
		return ap, rp, cf
	} else if (rem <= 0) {
		return map[any]any{}, map[any]any{}, map[any]any{}
	} else {
		fnm := alHead(wl)
		wl0 := alTail(wl)
		inq0 := alDel(inq, fnm)
		fe := alMapGetOr(fmap, fnm, nil)
		oldRp := alMapGetOr(rp, fnm, 0)
		tgts := alMapGetOr(edges, fnm, nil)
		clTgts := alMapGetOr(cloBy, fnm, nil)
		need := alAnd(
			pairp(fe),
			func() any {
				return alOr(
					(oldRp > 0),
					func() any {
						return alOr(
							alHas(ap, fnm),
							func() any {
								return alOr(
									alHas(cf, fnm),
									func() any {
										return alOr(xavA64GcCallsApP(tgts, ap), func() any { return xavA64GcAnyInImP(clTgts, cf) })
									},
								)
							},
						)
					},
				)
			},
		)
		if (!alTruthy(need)) {
			return xavA64GcMirGfpWl(
				wl0,
				inq0,
				fmap,
				cfgm,
				edges,
				rev,
				known,
				noret,
				sn,
				ln,
				fvx,
				lf,
				initAll,
				cloBy,
				ap,
				rp,
				cf,
				rem,
			)
		} else {
			ok, rm, eg, ee, cs, co := xavA64GcMirScanFn(
	fe,
	alMapGetOr(cfgm, fnm, nil),
	known,
	noret,
	sn,
	ln,
	lf,
	rp,
	ap,
	cf,
	alMapGetOr(initAll, fnm, map[any]any{}),
)
			if (!alTruthy(ok)) {
				rp1 := func() any { if (oldRp > 0) { return alDel(rp, fnm) }; return rp }()
				lf1 := func() any {
					if (oldRp > 0) {
						fv := alMapGetOr(fvx, fnm, 0)
						if (fv == 0) {
							return alDel(lf, fnm)
						} else {
							return alPut(lf, fnm, fv)
						}
					} else {
						return lf
					}
				}()
				ap1, w1, q1 := xavA64GcDropApWl(alCons(fnm, tgts), ap, wl0, inq0)
				cf1, w2, q2 := xavA64GcDropCfWl(alCons(fnm, clTgts), cf, w1, q1)
				w3, q3 := func() any { if (oldRp > 0) { return xavA64GcWlPush(alMapGetOr(rev, fnm, nil), w2, q2) }; return alValues(w2, q2) }()
				return xavA64GcMirGfpWl(
					w3,
					q3,
					fmap,
					cfgm,
					edges,
					rev,
					known,
					noret,
					sn,
					ln,
					fvx,
					lf1,
					initAll,
					cloBy,
					ap1,
					rp1,
					cf1,
					alWrap((rem - 1)),
				)
			} else {
				nm := (oldRp & rm)
				rpChg := (!(nm == oldRp))
				rp1 := func() any {
					if (!alTruthy(rpChg)) {
						return rp
					} else if (nm > 0) {
						return alPut(rp, fnm, nm)
					} else {
						return alDel(rp, fnm)
					}
				}()
				lf1 := func() any {
					if (!alTruthy(rpChg)) {
						return lf
					} else {
						nlv := (alMapGetOr(fvx, fnm, 0) | (nm & 521983))
						if (nlv == 0) {
							return alDel(lf, fnm)
						} else {
							return alPut(lf, fnm, nlv)
						}
					}
				}()
				apE := alMapGetOr(ap, fnm, nil)
				apChg := (pairp(apE) &&
					((!((alHead(apE) & eg) == alHead(apE))) || (!((alTail(apE) & ee) == alTail(apE)))))
				ap0 := func() any {
					if (!alTruthy(apChg)) {
						return ap
					} else {
						ng := (alHead(apE) & eg)
						ne := (alTail(apE) & ee)
						if ((ng == 0) && (ne == 0)) {
							return alDel(ap, fnm)
						} else {
							return alPut(ap, fnm, alCons(ng, ne))
						}
					}
				}()
				w1, q1 := func() any { if alTruthy(rpChg) { return xavA64GcWlPush(alMapGetOr(rev, fnm, nil), wl0, inq0) }; return alValues(wl0, inq0) }()
				w2, q2 := func() any { if alTruthy(apChg) { return xavA64GcWlPush1(fnm, w1, q1) }; return alValues(w1, q1) }()
				ap1, w3, q3 := xavA64GcApplyCsWl(cs, ap0, w2, q2)
				cf1, w4, q4 := xavA64GcApplyCoWl(co, cf, w3, q3)
				return xavA64GcMirGfpWl(
					w4,
					q4,
					fmap,
					cfgm,
					edges,
					rev,
					known,
					noret,
					sn,
					ln,
					fvx,
					lf1,
					initAll,
					cloBy,
					ap1,
					rp1,
					cf1,
					alWrap((rem - 1)),
				)
			}
		}
	}
}

// Run round 0 over `mir-fns` (pruning `seen`/`dead0`/`cseen`), then iterate the worklist GFP over `(ap, rp, cf)`.
// local
func xavA64GcMirGfpLoop(mirFns []any, cfgm map[any]any, edges map[any]any, rev map[any]any, known XaiStrSet, noret XaiStrSet, sn XaiStrSet, ln XaiStrSet, fvx XaiStrIntMap, dead0 XaiStrSet, initAll map[any]any, cloBy map[any]any, ap map[any]any, rp XaiStrIntMap, cf XaiStrIntMap, rem int64) (map[any]any, XaiStrIntMap, XaiStrIntMap) {
	if ((alLen(ap) == 0) && (alLen(rp) == 0) && (alLen(cf) == 0)) {
		return ap, rp, cf
	} else if (rem <= 0) {
		return map[any]any{}, map[any]any{}, map[any]any{}
	} else {
		lf0 := xavA64GcCombineLf(rp, fvx)
		nap0, nrp0, ncf0, seen, cseen := xavA64GcMirGfpPass(
	mirFns,
	cfgm,
	edges,
	known,
	noret,
	sn,
	ln,
	lf0,
	initAll,
	cloBy,
	ap,
	rp,
	cf,
	ap,
	map[any]any{},
	cf,
	map[any]any{},
	map[any]any{},
)
		nap := alMapFold(func(m map[any]any, k string, v any) map[any]any {
			if (alHas(seen, k) || alHas(dead0, k)) {
				return alNarrow[map[any]any](alPut(m, k, v))
			} else {
				return m
			}
		}, map[any]any{}, nap0)
		nrp := alMapFold(func(m XaiStrIntMap, k string, v int64) XaiStrIntMap {
			if alHas(dead0, k) {
				return m
			} else {
				return alNarrow[XaiStrIntMap](alPut(m, k, v))
			}
		}, map[any]any{}, nrp0)
		ncf := alMapFold(func(m XaiStrIntMap, k string, v int64) XaiStrIntMap {
			nv := (v & alMapGetOr(cseen, k, 0))
			if (nv == 0) {
				return m
			} else {
				return alNarrow[XaiStrIntMap](alPut(m, k, nv))
			}
		}, map[any]any{}, ncf0)
		same := alAnd(
			xavA64GcApEqP(ap, nap),
			func() any {
				return alAnd(xavA64GcRpEqP(rp, nrp), func() any { return xavA64GcRpEqP(cf, ncf) })
			},
		)
		if alTruthy(same) {
			return nap, nrp, ncf
		} else {
			fmap := xavListFold(
				func(m map[any]any, fe []any) map[any]any {
					if (pairp(fe) && stringp(nth(0, fe))) {
						return alNarrow[map[any]any](alPut(m, nth(0, fe), fe))
					} else {
						return m
					}
				},
				map[any]any{},
				mirFns,
			)
			lf1 := xavA64GcCombineLf(nrp, fvx)
			wl, inq := xavA64GcDiffWl(ap, nap, rp, nrp, cf, ncf, rev)
			return xavA64GcMirGfpWl(
				wl,
				inq,
				fmap,
				cfgm,
				edges,
				rev,
				known,
				noret,
				sn,
				ln,
				fvx,
				lf1,
				initAll,
				cloBy,
				nap,
				nrp,
				ncf,
				alWrap((rem * alWrap((alLen(fmap) + 1)))),
			)
		}
	}
}

// Build reverse call graph `callee -> list of callers` from `edges` (`caller -> list of callees`) via `map-fold`.
// local
func xavA64GcRevEdges(edges map[any]any) map[any]any {
	return alMapFold(func(acc map[any]any, c string, ts []any) map[any]any {
		return xavListFold(
			func(m map[any]any, t1 string) map[any]any {
				return alNarrow[map[any]any](alPut(m, t1, alCons(c, alMapGetOr(m, t1, nil))))
			},
			acc,
			ts,
		)
	}, map[any]any{}, edges)
}

// Seed initial optimistic `ap` map (`fn -> (gpr . ex)`) for direct-call-only functions: `dead0` gets only declared AIR
// `(fix)` params; called non-root functions feeding `(fix)`-param callees also get full optimistic `(255 . 52-bit)`
// masks narrowed purely by caller MIR call sites and entry back-edges.
// local
func xavA64GcSeedAp(fents []any, lmod any, roots XaiStrSet, dead0 XaiStrSet, rev map[any]any, acc map[any]any) map[any]any {
	a0 := xavListFold(
		func(m map[any]any, fe []any) map[any]any {
			fnm := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return "" }()
			if (alEqual(fnm, "") || alHas(roots, fnm)) {
				return m
			} else {
				gm, em := xavA64GcEntryPfix(fe, lmod)
				if ((gm > 0) || (em > 0)) {
					return alNarrow[map[any]any](alPut(m, fnm, alCons(gm, em)))
				} else {
					return m
				}
			}
		},
		acc,
		fents,
	)
	need := xavA64GcDcoBfs(
		alMapFold(func(ks []any, k string, _v any) []any {
			return alCons(k, ks)
		}, nil, a0),
		rev,
		map[any]any{},
	)
	return alMapFold(func(m map[any]any, k string, _v any) map[any]any {
		if (alHas(roots, k) || alHas(dead0, k)) {
			return m
		} else {
			return alNarrow[map[any]any](alPut(m, k, alCons(255, 4503599627370495)))
		}
	}, a0, need)
}

// Compute MIR-verified inter-procedural `(values apfix rpfix clofix)` over `mir-fns`: formal `(fix)` parameters are
// proven at every caller's MIR call site (and entry back-edges), fixnum return bits are proven at every `ret` and
// tail-call of the callee's own MIR, and closure capture slots are proven at every `rt_alloc_clo` init site.
func xavA64GcMirFixMod(mirFns []any, lmod any, cfgm map[any]any, sn XaiStrSet) (map[any]any, XaiStrIntMap, XaiStrIntMap) {
	if ((mirFns == nil) || (!pairp(lmod))) {
		return map[any]any{}, map[any]any{}, map[any]any{}
	} else {
		known := xavA64GcKnownSet(mirFns, map[any]any{})
		noret := xavA64GcNoretSet(mirFns, cfgm, map[any]any{}, 4)
		ln := xavA64GcLocalNogc(mirFns, cfgm, sn)
		fvx0 := xavA64GcAddFixvecs(mirFns, lmod, map[any]any{})
		fvx := alMapFold(func(m XaiStrIntMap, k string, _v any) XaiStrIntMap {
			return alNarrow[XaiStrIntMap](alPut(m, k, (alMapGetOr(m, k, 0) | 2048)))
		}, fvx0, noret)
		rp0 := xavA64GcSeedFixret(mirFns, lmod)
		roots, edges, dead0 := xavA64GcDcoRoots(mirFns, lmod, cfgm, known)
		cf0, initAll, cloBy := xavA64GcCloScanMod(mirFns, lmod, cfgm, known)
		rev := xavA64GcRevEdges(edges)
		ap0 := xavA64GcSeedAp(mirFns, lmod, roots, dead0, rev, map[any]any{})
		budget := alWrap((alWrap((alLen(ap0) * 16)) + alWrap((alWrap((alLen(rp0) * 8)) + alWrap((alWrap((alLen(cf0) * 16)) + 8))))))
		ap1, rp1, cf1 := xavA64GcMirGfpLoop(
	mirFns,
	cfgm,
	edges,
	rev,
	known,
	noret,
	sn,
	ln,
	fvx,
	dead0,
	initAll,
	cloBy,
	ap0,
	rp0,
	cf0,
	budget,
)
		rp2 := alMapFold(func(m XaiStrIntMap, k string, _v any) XaiStrIntMap {
			return alNarrow[XaiStrIntMap](alPut(m, k, (alMapGetOr(m, k, 0) | 2048)))
		}, rp1, noret)
		return ap1, rp2, cf1
	}
}

// Fixnum-proven register bitmask for `cmp-i`/`cmn-i` against a tag-0 immediate or `cmp-r` against a proven fixnum GPR, or 0.
func xavA64GcCmpFxm(op AlSym, ins []any, pf int64) int64 {
	a := xavI1(ins)
	b := xavI2(ins)
	if (!(alTruthy(fixnump(a)) && alTruthy(fixnump(b)))) {
		return 0
	} else if ((alEq(op, alSym("cmp-i")) || alEq(op, alSym("cmn-i"))) &&
		(a >= 0) &&
		(a < 26) &&
		((b & 7) == 0)) {
		return xavBit(a)
	} else if alEq(op, alSym("cmp-r")) {
		pa := xavA64GcRegPfixP(a, pf)
		pb := xavA64GcRegPfixP(b, pf)
		if (alTruthy(pa) && (!alTruthy(pb)) && (b >= 0) && (b < 26)) {
			return xavBit(b)
		} else if (alTruthy(pb) && (!alTruthy(pa)) && (a >= 0) && (a < 26)) {
			return xavBit(a)
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Propagate conditional tag-proof entries (`om[700..780]`) across `(csel rd r1 r2 cc)` when both arms are `pfix` under `om0[k]`.
func xavA64GcCselOm(om0 XaiIntIntMap, om1 XaiIntIntMap, rd int64, r1 int64, r2 int64, pfix int64) XaiIntIntMap {
	if ((alLen(om0) == 0) || (rd < 0) || (rd >= 31)) {
		return om1
	} else {
		return alMapFold(func(acc XaiIntIntMap, k int64, m int64) XaiIntIntMap {
			if (((k >= 700) && (k < 731)) || ((k >= 750) && (k < 781))) {
				rtag := func() any { if (k >= 750) { return alWrap((k - 750)) }; return alWrap((k - 700)) }()
				ok1 := ((r1 == 31) || ((r1 >= 0) && (r1 < 31) && (!(((pfix | m) & xavBit(r1)) == 0))))
				ok2 := ((r2 == 31) || ((r2 >= 0) && (r2 < 31) && (!(((pfix | m) & xavBit(r2)) == 0))))
				if ((!(rtag == rd)) && alTruthy(ok1) && alTruthy(ok2)) {
					return alNarrow[XaiIntIntMap](alPut(acc, k, (alMapGetOr(acc, k, 0) | xavBit(rd))))
				} else {
					return acc
				}
			} else {
				return acc
			}
		}, om1, om0)
	}
}

// Mark result GPR lanes `r..7` whose bit is set in `mask` as `'tag0` after a MIR-verified fixnum-returning call.
func xavA64CspMarkTag0Lanes(st []any, r int64, mask int64) []any {
	if (r >= 8) {
		return st
	} else if (!((mask & xavBit(r)) == 0)) {
		return xavA64CspMarkTag0Lanes(alPut(st, r, alSym("tag0")), alWrap((r + 1)), mask)
	} else {
		return xavA64CspMarkTag0Lanes(st, alWrap((r + 1)), mask)
	}
}

// Step `(csel rd r1 r2 cc)` in A-CSP: returns `'tag0` when both arms are `tag0` (or guarded by active NZCV `tmap[200]`),
// returns `'fxk` (GC-safe non-heap, NOT `'tag0`) for canonical MV-receive cascade `tmap[201]/tmap[203]` with `7`/`15`
// fallback, else records both operand tokens (depth 1).
func xavA64CspStepCsel(st []any, ins []any, d int64, cx []any) []any {
	r1 := xavI2(ins)
	r2 := xavI3(ins)
	cc := xavI4(ins)
	a := xavA64CspGtok(st, r1, nil)
	b := xavA64CspGtok(st, r2, nil)
	tm := alAt(st, 67)
	fxm := alMapGetOr(tm, 200, 0)
	mvBase := alAnd(
		alEqual(cc, "gt"),
		func() any {
			return alAnd(
				fixnump(d),
				func() any {
					return alAnd(
						(d >= 1),
						func() any {
							return alAnd(
								(d <= 7),
								func() any {
									return alAnd(
										alEqual(r1, d),
										func() any {
											return alAnd(
												(alMapGetOr(tm, 203, -1) == d),
												func() any {
													return alAnd(
														(!((alMapGetOr(tm, 201, 0) & xavBit(d)) == 0)),
														func() any {
															return xavA64CspTag0P(a, alAt(cx, 6))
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
	mvT0 := alAnd(mvBase, func() any { return xavA64CspTag0P(b, alAt(cx, 6)) })
	mvFxk := alAnd(
		mvBase,
		func() any {
			return (pairp(b) && alEq(alHead(b), alSym("k")) && ((alTail(b) == 7) || (alTail(b) == 15)))
		},
	)
	aT0 := alOr(
		xavA64CspTag0P(a, alAt(cx, 6)),
		func() any {
			return alAnd(
				(alEqual(cc, "eq") || alEqual(cc, "e")),
				func() any {
					return alAnd(
						fixnump(r1),
						func() any {
							return ((r1 >= 0) && (r1 < 31) && (!((fxm & xavBit(r1)) == 0)))
						},
					)
				},
			)
		},
	)
	bT0 := alOr(
		xavA64CspTag0P(b, alAt(cx, 6)),
		func() any {
			return alAnd(
				alEqual(cc, "ne"),
				func() any {
					return alAnd(
						fixnump(r2),
						func() any {
							return ((r2 >= 0) && (r2 < 31) && (!((fxm & xavBit(r2)) == 0)))
						},
					)
				},
			)
		},
	)
	tok := func() any {
		if (alTruthy(mvT0) || (alTruthy(aT0) && alTruthy(bT0))) {
			return alSym("tag0")
		} else if alTruthy(mvFxk) {
			return alSym("fxk")
		} else {
			return xavA64CspCselTok(a, b, alAt(cx, 6))
		}
	}()
	return xavA64CspGset(st, d, tok)
}

// Initial entry `tmap`: assigns each GPR `r` (`0..30`) its own entry copy-ID `300+r -> r` (pure MIR, zero SSA names).
func xavA64CspTmapEntry(r int64, m map[any]any) map[any]any {
	if (r >= 31) {
		return m
	} else {
		return xavA64CspTmapEntry(alWrap((r + 1)), alPut(m, alWrap((300 + r)), r))
	}
}

// Exact equivalence-class intersection of two pure-MIR `tmap` maps: `100..200` GPR masks intersect bitwise; copy-ID
// keys (`< 0`, `0..30`, `300..330`) present in both maps stay linked iff `(ta[k1], tb[k1]) == (ta[k2], tb[k2])`,
// using deterministic canonical ID `200000000 + min_k + 1000000` when `v1 != v2` and that ID is not already kept
// unchanged by any copy-ID key (preventing cross-join copy-ID collision).
func xavA64CspTmapJoin(ta map[any]any, tb map[any]any) map[any]any {
	if alEq(ta, tb) {
		return ta
	} else if ((alLen(ta) == 0) || (alLen(tb) == 0)) {
		return map[any]any{}
	} else {
		kept := alMapFold(func(km map[any]any, k int64, v1 int64) map[any]any {
			if (((k < 100) || (k >= 300)) && alHas(tb, k) && (v1 == alGet(tb, k))) {
				return alNarrow[map[any]any](alPut(km, v1, true))
			} else {
				return km
			}
		}, map[any]any{}, ta)
		grp := alMapFold(func(g map[any]any, k int64, v1 int64) map[any]any {
			if (((k < 100) || (k >= 300)) && alHas(tb, k)) {
				pk := alCons(v1, alGet(tb, k))
				cur := alMapGetOr(g, pk, nil)
				if pairp(cur) {
					return alNarrow[map[any]any](alPut(g, pk, alCons(func() any { if (k < alHead(cur)) { return k }; return alHead(cur) }(), alWrap((alTail(cur) + 1)))))
				} else {
					return alNarrow[map[any]any](alPut(g, pk, alCons(k, 1)))
				}
			} else {
				return g
			}
		}, map[any]any{}, ta)
		return alMapFold(func(m map[any]any, k int64, v1 int64) map[any]any {
			if (!(alHas(tb, k))) {
				return m
			} else {
				v2 := alGet(tb, k)
				if ((k >= 100) && (k <= 200)) {
					nv := (v1 & v2)
					if (nv == 0) {
						return m
					} else {
						return alNarrow[map[any]any](alPut(m, k, nv))
					}
				} else if ((k < 100) || (k >= 300)) {
					info := alMapGetOr(grp, alCons(v1, v2), nil)
					if (v1 == v2) {
						return alNarrow[map[any]any](alPut(m, k, v1))
					} else if (pairp(info) && (alTail(info) >= 2)) {
						cid := alWrap((200000000 + alWrap((alHead(info) + 1000000))))
						if alHas(kept, cid) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, cid))
						}
					} else {
						return m
					}
				} else if (v1 == v2) {
					return alNarrow[map[any]any](alPut(m, k, v1))
				} else {
					return m
				}
			}
		}, map[any]any{}, ta)
	}
}

// True when token `tok` must never be upgraded to a tag-000 fixnum (`frame`, `tc`, `dp`, `clob`, `stale`, `undef`).
// local
func xavA64CspNoTag0TokP(tok any) bool {
	return (alTruthy(xavA64CspFrameTokP(tok)) ||
		alTruthy(xavA64CspTcTokP(tok)) ||
		alTruthy(xavA64CspDpTokP(tok)) ||
		alEq(tok, alSym("clob")) ||
		alEq(tok, alSym("stale")) ||
		alEq(tok, alSym("undef")))
}

// Drop every copy-ID entry (`<0`, `0..30`, `300..330`) in `tm` currently equal to `vid` (prevents loop-redef aliasing).
// local
func xavA64CspTmapKillVid(tm map[any]any, vid int64) map[any]any {
	if (alLen(tm) == 0) {
		return tm
	} else {
		return alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
			if (((k < 100) || (k >= 300)) && (v == vid)) {
				return m
			} else {
				return alNarrow[map[any]any](alPut(m, k, v))
			}
		}, map[any]any{}, tm)
	}
}

// Bitmask of GPRs `0..30` (`!= skip-r`, non-pointer/frame/stale) in `tm` whose MIR copy-ID (`300+r`) equals `vid`.
// local
func xavA64CspTmapVidGmask(st []any, tm map[any]any, vid int64, skipR int64) int64 {
	return alMapFold(func(acc int64, k int64, v int64) int64 {
		if ((k >= 300) && (k < 331) && (v == vid)) {
			r := alWrap((k - 300))
			if ((r == skipR) || alTruthy(xavA64CspNoTag0TokP(alAt(st, r)))) {
				return acc
			} else {
				return (acc | xavBit(r))
			}
		} else {
			return acc
		}
	}, 0, tm)
}

// Fail-closed NZCV flag-clobber check: returns `nil` ONLY on explicitly verified non-flag-writing AArch64 opcodes;
// every flag-setting op (`adds-*`, `subs-*`, `adcs`, `cmn-*`, `cmp-*`, `tst-*`, `ccmp-*`, `fcmp-*`), call, label,
// and unknown op returns `t` (invalidating `tmap[200]` and `tmap[203]`).
func xavA64CspClobFlagsP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("movk"), alSym("movn"), alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("add-r"), alSym("sub-r"), alSym("add-ext"), alSym("sub-ext"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("crc32cb"), alSym("crc32ch"), alSym("crc32cw"), alSym("crc32cx"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("msub"), alSym("madd"), alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("ror-i32"), alSym("ror-i64"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("and-bm0"), alSym("orr-bm0"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("fcsel-d"), alSym("cset"), alSym("ldur-x"), alSym("stur-x"), alSym("ldur-w"), alSym("stur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("stur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("stur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("stur-d"), alSym("ldur-s"), alSym("stur-s"), alSym("ldur-q"), alSym("stur-q"), alSym("ldr-x"), alSym("str-x"), alSym("ldr-w"), alSym("str-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("str-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("str-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("str-d"), alSym("ldr-s"), alSym("str-s"), alSym("ldr-q"), alSym("str-q"), alSym("ldr-rx"), alSym("str-rx"), alSym("ldr-rw"), alSym("str-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("str-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("str-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("str-rd"), alSym("ldr-rs"), alSym("str-rs"), alSym("ldr-rq"), alSym("str-rq"), alSym("stp-pre"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("ldp-post"), alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("ldar-x"), alSym("stlr-x"), alSym("ldar-w"), alSym("stlr-w"), alSym("ldar-h"), alSym("stlr-h"), alSym("ldar-b"), alSym("stlr-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("adr-str-x"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("ret"), alSym("nop"), alSym("align32"), alSym("dmb-ish"), alSym("dmb-ishld"), alSym("dmb-oshld"), alSym("dmb-osh"), alSym("dsb-ish"), alSym("dsb-ishst"), alSym("dsb-sy"), alSym("isb"), alSym("yield"), alSym("clrex"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("frintm-d"), alSym("frintp-d"), alSym("frintz-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("fmov-xd"), alSym("fmov-di"), alSym("scvtf-dx"), alSym("fcvtzs-xd"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("fmov-xs"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fcvt-sh"), alSym("fcvt-hs"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-sha1c"), alSym("v-sha1p"), alSym("v-sha1m"), alSym("v-sha1su0"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su1"), alSym("v-smull-h8"), alSym("v-smull2-h8"), alSym("v-smull-s4"), alSym("v-smull2-s4"), alSym("v-addp-s4"), alSym("v-sdot-s4"), alSym("v-zip1-d"), alSym("v-add"), alSym("v-sub"), alSym("v-mul"), alSym("v-mla"), alSym("v-smin"), alSym("v-smax"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fsub"), alSym("v-fmul"), alSym("v-fdiv"), alSym("v-fmla"), alSym("v-fmls"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"), alSym("v-and"), alSym("v-bsl"), alSym("v-eor"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-fcvtl-h"), alSym("v-fcvtl2-h"), alSym("v-fcvtn-h"), alSym("v-fcvtn2-h"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-rev32"), alSym("v-sha1h"), alSym("v-sha1su1"), alSym("v-sha256su0"), alSym("v-saddlp-s4"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-gpr"), alSym("v-fsqrt"), alSym("v-ushr"), alSym("v-usra"), alSym("v-dup-elt"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("v-movi0"):
		return nil
	default:
		return true
	}
}

// Propagate `tmap[100..130]` tag-0 GPR masks across `(csel rd r1 r2 cc)` when both `r1` and `r2` are `tag0` or in `tm0[k]`.
// local
func xavA64CspTmapCsel(st []any, tm0 map[any]any, tm1 map[any]any, rd int64, r1 int64, r2 int64, gcs map[any]any) map[any]any {
	t1 := xavA64CspTag0P(xavA64CspGtok(st, r1, nil), gcs)
	t2 := xavA64CspTag0P(xavA64CspGtok(st, r2, nil), gcs)
	return alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
		if ((k >= 100) && (k < 131) && (!(alWrap((k - 100)) == rd))) {
			ok1 := alOr(t1, func() any { return ((r1 >= 0) && (r1 < 31) && (!((v & xavBit(r1)) == 0))) })
			ok2 := alOr(t2, func() any { return ((r2 >= 0) && (r2 < 31) && (!((v & xavBit(r2)) == 0))) })
			if (alTruthy(ok1) && alTruthy(ok2)) {
				return alNarrow[map[any]any](alPut(m, k, (alMapGetOr(m, k, 0) | xavBit(rd))))
			} else {
				return m
			}
		} else {
			return m
		}
	}, tm1, tm0)
}

// Drop all frame-slot copy-IDs (`k < 0`) in `tm` overlapping `[lo, hi)` (or all `< 0` when `all-p` is true).
// local
func xavA64CspTmapKillStk(tm map[any]any, allP bool, lo int64, hi int64) map[any]any {
	if (alLen(tm) == 0) {
		return tm
	} else {
		return alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
			if ((k < 0) && (alTruthy(allP) || ((k < hi) && (alWrap((k + 8)) > lo)))) {
				return m
			} else {
				return alNarrow[map[any]any](alPut(m, k, v))
			}
		}, map[any]any{}, tm)
	}
}

// Link register `rs` (`0..30`) and frame slot `off < 0` with a shared MIR copy-ID in `tm` (seeding fresh `fv` if absent).
// local
func xavA64CspTmapLinkStore(tm map[any]any, rs int64, off int64, j int64, slotK int64) map[any]any {
	if ((rs < 0) || (rs >= 31) || (off >= 0)) {
		return tm
	} else {
		rk := alWrap((300 + rs))
		if alHas(tm, rk) {
			return alNarrow[map[any]any](alPut(tm, off, alGet(tm, rk)))
		} else {
			fv := alWrap((100 + alWrap((alWrap((j * 64)) + slotK))))
			return alNarrow[map[any]any](alPut(alPut(xavA64CspTmapKillVid(tm, fv), rk, fv), off, fv))
		}
	}
}

// Update frame-slot MIR copy-IDs (`< 0`) in `tm1` for memory store `ins` at `j` using pre-instruction `st`.
// local
func xavA64CspTmapStore(st []any, tm1 map[any]any, ins []any, j int64) map[any]any {
	if (xavA64DynStoreBase(ins) >= 0) {
		return xavA64CspTmapKillStk(tm1, true, 0, 0)
	} else {
		isSt, base, lo, hi := xavA64StoreSpan(ins)
		if (!alTruthy(isSt)) {
			return tm1
		} else if ((base == 28) && alEqual(alAt(st, 28), alCons(alSym("tc"), 0))) {
			return tm1
		} else if ((base == 29) && alEqual(alAt(st, 29), alCons(alSym("f"), 0))) {
			tm2 := xavA64CspTmapKillStk(tm1, nil, lo, hi)
			op := alHead(ins)
			if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
				(lo < 0) &&
				((lo & 7) == 0) &&
				alTruthy(fixnump(xavI1(ins)))) {
				return xavA64CspTmapLinkStore(tm2, xavI1(ins), lo, j, xavI1(ins))
			} else if (alEq(op, alSym("stp-off")) && (lo < 0) && ((lo & 7) == 0)) {
				r0 := xavI1(ins)
				r1 := xavI2(ins)
				tm3 := func() any { if alTruthy(fixnump(r0)) { return xavA64CspTmapLinkStore(tm2, r0, lo, j, r0) }; return tm2 }()
				if alTruthy(fixnump(r1)) {
					return xavA64CspTmapLinkStore(tm3, r1, alWrap((lo + 8)), j, alWrap((32 + r1)))
				} else {
					return tm3
				}
			} else {
				return tm2
			}
		} else {
			return xavA64CspTmapKillStk(tm1, true, 0, 0)
		}
	}
}

// Assign fresh MIR copy-ID `100 + j*64 + r` to GPR `r`, first invalidating any existing entry with that same ID.
// local
func xavA64CspTmapSetFresh(tm map[any]any, j int64, r int64) map[any]any {
	if ((r < 0) || (r >= 31)) {
		return tm
	} else {
		fv := alWrap((100 + alWrap((alWrap((j * 64)) + r))))
		return alNarrow[map[any]any](alPut(xavA64CspTmapKillVid(tm, fv), alWrap((300 + r)), fv))
	}
}

// Assign fresh MIR copy-IDs for every GPR `r` in `[r, 31)` whose bit is set in `wm`.
// local
func xavA64CspTmapFreshWm(tm map[any]any, wm int64, j int64, r int64) map[any]any {
	if ((r >= 31) || (wm == 0)) {
		return tm
	} else if (!((wm & xavBit(r)) == 0)) {
		return xavA64CspTmapFreshWm(xavA64CspTmapSetFresh(tm, j, r), wm, j, alWrap((r + 1)))
	} else {
		return xavA64CspTmapFreshWm(tm, wm, j, alWrap((r + 1)))
	}
}

// Propagate `tm0` GPR tag-proof mask bits from `rs` to `rd` across `(mov-rr rd rs)` for keys `100..200`.
// local
func xavA64CspTmapMovMasks(tm map[any]any, rd int64, rs int64) map[any]any {
	bs := xavBit(rs)
	bd := xavBit(rd)
	return alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
		if ((k >= 100) && (k <= 200) && (!(k == alWrap((100 + rd)))) && (!((v & bs) == 0))) {
			return alNarrow[map[any]any](alPut(m, k, (v | bd)))
		} else {
			return m
		}
	}, tm, tm)
}

// Update MV-receive cascade keys `201..204` in `tm` across instruction `ins` (pure MIR, matched to A64-MIR-GC `mv-keep`).
// local
func xavA64CspTmapMv(st []any, tm0 map[any]any, tm map[any]any, ins []any) map[any]any {
	if (!(alHas(tm0, 201))) {
		return tm
	} else {
		op := alHead(ins)
		if (alEq(op, alSym("ldp-off")) &&
			alEqual(xavI3(ins), 28) &&
			alEqual(xavI4(ins), 27) &&
			alEqual(alAt(st, 28), alCons(alSym("tc"), 0)) &&
			alTruthy(fixnump(xavI1(ins))) &&
			alTruthy(fixnump(xavI2(ins)))) {
			return alNarrow[map[any]any](alPut(alPut(tm, 204, xavI1(ins)), 202, xavI2(ins)))
		} else if ((alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) &&
			alEqual(xavI2(ins), 28) &&
			alEqual(alAt(st, 28), alCons(alSym("tc"), 0)) &&
			alTruthy(fixnump(xavI1(ins)))) {
			if alEqual(xavI3(ins), 224) {
				return alNarrow[map[any]any](alPut(tm, 202, xavI1(ins)))
			} else if alEqual(xavI3(ins), 216) {
				return alNarrow[map[any]any](alPut(tm, 204, xavI1(ins)))
			} else {
				return tm
			}
		} else if (alEq(op, alSym("cmp-r")) &&
			alTruthy(fixnump(xavI1(ins))) &&
			alEqual(xavI2(ins), 29) &&
			alEqual(alAt(st, 29), alCons(alSym("f"), 0)) &&
			(alMapGetOr(tm0, 202, -1) == xavI1(ins))) {
			return alNarrow[map[any]any](alPut(tm, 203, 0))
		} else if (alEq(op, alSym("ccmp-i")) &&
			alTruthy(fixnump(xavI1(ins))) &&
			alTruthy(fixnump(xavI2(ins))) &&
			alEqual(xavI3(ins), 4) &&
			stringp(xavI4(ins)) &&
			alHas(tm0, 203) &&
			(alMapGetOr(tm0, 204, -1) == xavI1(ins)) &&
			alTruthy(func() any {
				prev := alGet(tm0, 203)
				k := xavI2(ins)
				cc := xavI4(ins)
				return ((k >= 1) &&
					(k <= 7) &&
					(((prev == 0) && (alEqual(cc, "eq") || alEqual(cc, "e"))) ||
						((prev > 0) && alEqual(cc, "gt") && (k > prev))))
			}())) {
			return alNarrow[map[any]any](alPut(tm, 203, xavI2(ins)))
		} else if ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) &&
			alEqual(xavI2(ins), 28) &&
			(alEqual(xavI3(ins), 216) || alEqual(xavI3(ins), 224))) {
			return alNarrow[map[any]any](alDel(alDel(alDel(alDel(tm, 201), 202), 203), 204))
		} else {
			return tm
		}
	}
}

// Pure-MIR step of `tmap` (slot 67) across instruction `ins` at `j` (clears everything on GC safepoint calls, seeding `201` for `rpfix` MV returns).
func xavA64CspStepTmap(st []any, ins []any, j int64, spP bool, gcs map[any]any, rpfix XaiStrIntMap) map[any]any {
	op := alHead(ins)
	mvRm := func() any { if (alEq(op, alSym("bl")) && stringp(xavI1(ins))) { return (alShr(alMapGetOr(rpfix, xavI1(ins), 0), 11) & 254) }; return 0 }()
	if (alTruthy(member(op, []any{alSym("bl"), alSym("blr")})) && alTruthy(spP)) {
		if (mvRm > 0) {
			return alNarrow[map[any]any](alPut(map[any]any{}, 201, mvRm))
		} else {
			return map[any]any{}
		}
	} else {
		tm0 := alAt(st, 67)
		wm := func() any {
			if alTruthy(member(op, []any{alSym("bl"), alSym("blr")})) {
				return 1074266111
			} else if alEq(op, alSym("lbl")) {
				return 196608
			} else {
				return xavA64GprWriteMask(ins)
			}
		}()
		fclob := xavA64CspClobFlagsP(op)
		kstk := (!((wm & xavBit(29)) == 0))
		kmv := alOr(
			member(op, []any{alSym("bl"), alSym("blr")}),
			func() any {
				return alOr(kstk, func() any { return (!((wm & xavBit(28)) == 0)) })
			},
		)
		tm1 := func() any {
			if ((alLen(tm0) == 0) || ((wm == 0) && (!alTruthy(fclob)) && (!alTruthy(kmv)))) {
				return tm0
			} else {
				return alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
					if (k < 0) {
						if alTruthy(kstk) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else if (k == 200) {
						if alTruthy(fclob) {
							return m
						} else {
							nv := (v & (wm ^ -1))
							if (nv == 0) {
								return m
							} else {
								return alNarrow[map[any]any](alPut(m, k, nv))
							}
						}
					} else if (k == 201) {
						if alTruthy(kmv) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else if ((k == 202) || (k == 204)) {
						if (alTruthy(kmv) || (!((wm & xavBit(v)) == 0))) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else if (k == 203) {
						if (alTruthy(kmv) || alTruthy(fclob)) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else if ((k >= 100) && (k < 131)) {
						if (!((wm & xavBit(alWrap((k - 100)))) == 0)) {
							return m
						} else {
							nv := (v & (wm ^ -1))
							if (nv == 0) {
								return m
							} else {
								return alNarrow[map[any]any](alPut(m, k, nv))
							}
						}
					} else if (k < 31) {
						if (!((wm & xavBit(k)) == 0)) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else if ((k >= 300) && (k < 331)) {
						if (!((wm & xavBit(alWrap((k - 300)))) == 0)) {
							return m
						} else {
							return alNarrow[map[any]any](alPut(m, k, v))
						}
					} else {
						return alNarrow[map[any]any](alPut(m, k, v))
					}
				}, map[any]any{}, tm0)
			}
		}()
		tm1a := xavA64CspTmapMv(st, tm0, xavA64CspTmapStore(st, tm1, ins, j), ins)
		d := xavI1(ins)
		if alTruthy(member(op, []any{alSym("bl"), alSym("blr")})) {
			if (mvRm > 0) {
				return alNarrow[map[any]any](alPut(tm1a, 201, mvRm))
			} else {
				return tm1a
			}
		} else if alEq(op, alSym("lbl")) {
			return tm1a
		} else if (alEq(op, alSym("tst-bm")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alEqual(xavI2(ins), 0) &&
			alEqual(xavI3(ins), 2)) {
			if alTruthy(xavA64CspNoTag0TokP(alAt(st, d))) {
				return tm1a
			} else {
				gm := func() any { if alHas(tm0, alWrap((300 + d))) { return (xavBit(d) | xavA64CspTmapVidGmask(st, tm0, alGet(tm0, alWrap((300 + d))), -1)) }; return xavBit(d) }()
				return alNarrow[map[any]any](alPut(tm1a, 200, gm))
			}
		} else if (alEq(op, alSym("cmp-i")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alEqual(xavI2(ins), 0) &&
			alHas(tm0, alWrap((100 + d)))) {
			return alNarrow[map[any]any](alPut(tm1a, 200, alGet(tm0, alWrap((100 + d)))))
		} else if (alEq(op, alSym("and-bm")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alTruthy(fixnump(xavI2(ins))) &&
			(xavI2(ins) >= 0) &&
			(xavI2(ins) < 31) &&
			alEqual(xavI3(ins), 0) &&
			alEqual(xavI4(ins), 2)) {
			rn := xavI2(ins)
			okRn := (!(alTruthy(xavA64CspNoTag0TokP(alAt(st, rn)))))
			vid := func() any { if (alTruthy(okRn) && alHas(tm0, alWrap((300 + rn)))) { return alGet(tm0, alWrap((300 + rn))) }; return -1 }()
			tm2 := xavA64CspTmapSetFresh(tm1a, j, d)
			tm3 := func() any { if (vid >= 0) { return alPut(tm2, d, vid) }; return tm2 }()
			gm := func() any { if alTruthy(okRn) { return (func() any { if (!(rn == d)) { return xavBit(rn) }; return 0 }() | func() any { if (vid >= 0) { return xavA64CspTmapVidGmask(st, tm0, vid, d) }; return 0 }()) }; return 0 }()
			if (gm > 0) {
				return alNarrow[map[any]any](alPut(tm3, alWrap((100 + d)), gm))
			} else {
				return tm3
			}
		} else if (alEq(op, alSym("orr-r")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alTruthy(fixnump(xavI2(ins))) &&
			alTruthy(fixnump(xavI3(ins))) &&
			(xavI2(ins) >= 0) &&
			(xavI2(ins) < 31) &&
			(xavI3(ins) >= 0) &&
			(xavI3(ins) < 31) &&
			alHas(tm0, alWrap((100 + xavI2(ins)))) &&
			alHas(tm0, alWrap((100 + xavI3(ins))))) {
			gm := ((alGet(tm0, alWrap((100 + xavI2(ins)))) | alGet(tm0, alWrap((100 + xavI3(ins))))) & (xavBit(d) ^ -1))
			tm2 := xavA64CspTmapSetFresh(tm1a, j, d)
			if (gm > 0) {
				return alNarrow[map[any]any](alPut(tm2, alWrap((100 + d)), gm))
			} else {
				return tm2
			}
		} else if (alEq(op, alSym("mov-rr")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alTruthy(fixnump(xavI2(ins))) &&
			(xavI2(ins) >= 0) &&
			(xavI2(ins) < 31)) {
			rs := xavI2(ins)
			tm2 := func() any {
				if alHas(tm0, alWrap((300 + rs))) {
					return alPut(tm1a, alWrap((300 + d)), alGet(tm0, alWrap((300 + rs))))
				} else if (!(d == rs)) {
					fv := alWrap((100 + alWrap((alWrap((j * 64)) + d))))
					return alPut(alPut(xavA64CspTmapKillVid(tm1a, fv), alWrap((300 + rs)), fv), alWrap((300 + d)), fv)
				} else {
					return xavA64CspTmapSetFresh(tm1a, j, d)
				}
			}()
			tm3 := func() any { if alHas(tm0, rs) { return alPut(tm2, d, alGet(tm0, rs)) }; return tm2 }()
			tm4 := func() any {
				if alHas(tm0, alWrap((100 + rs))) {
					mv := (alGet(tm0, alWrap((100 + rs))) & (xavBit(d) ^ -1))
					if (mv == 0) {
						return tm3
					} else {
						return alPut(tm3, alWrap((100 + d)), mv)
					}
				} else {
					return tm3
				}
			}()
			return xavA64CspTmapMovMasks(tm4, d, rs)
		} else if ((alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alEqual(xavI2(ins), 29) &&
			alEqual(alAt(st, 29), alCons(alSym("f"), 0)) &&
			alTruthy(fixnump(xavI3(ins))) &&
			(xavI3(ins) < 0)) {
			if alHas(tm0, xavI3(ins)) {
				return alNarrow[map[any]any](alPut(tm1a, alWrap((300 + d)), alGet(tm0, xavI3(ins))))
			} else {
				fv := alWrap((100 + alWrap((alWrap((j * 64)) + d))))
				return alNarrow[map[any]any](alPut(alPut(xavA64CspTmapKillVid(tm1a, fv), xavI3(ins), fv), alWrap((300 + d)), fv))
			}
		} else if (alEq(op, alSym("ldp-off")) &&
			alEqual(xavI3(ins), 29) &&
			alEqual(alAt(st, 29), alCons(alSym("f"), 0)) &&
			alTruthy(fixnump(xavI4(ins)))) {
			o1 := alWrap((8 * xavI4(ins)))
			o2 := alWrap((o1 + 8))
			d1 := xavI1(ins)
			d2 := xavI2(ins)
			tm2 := func() any {
				if (!(alTruthy(fixnump(d1)) && (d1 >= 0) && (d1 < 31))) {
					return tm1a
				} else if ((o1 < 0) && alHas(tm0, o1)) {
					return alPut(tm1a, alWrap((300 + d1)), alGet(tm0, o1))
				} else if (o1 < 0) {
					fv := alWrap((100 + alWrap((alWrap((j * 64)) + d1))))
					return alPut(alPut(xavA64CspTmapKillVid(tm1a, fv), o1, fv), alWrap((300 + d1)), fv)
				} else {
					return xavA64CspTmapSetFresh(tm1a, j, d1)
				}
			}()
			if (!(alTruthy(fixnump(d2)) && (d2 >= 0) && (d2 < 31))) {
				return tm2
			} else if ((o2 < 0) && alHas(tm0, o2)) {
				return alNarrow[map[any]any](alPut(tm2, alWrap((300 + d2)), alGet(tm0, o2)))
			} else if (o2 < 0) {
				fv := alWrap((100 + alWrap((alWrap((j * 64)) + alWrap((32 + d2))))))
				return alNarrow[map[any]any](alPut(alPut(xavA64CspTmapKillVid(tm2, fv), o2, fv), alWrap((300 + d2)), fv))
			} else {
				return xavA64CspTmapSetFresh(tm2, j, d2)
			}
		} else if (alEq(op, alSym("csel")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 31) &&
			alTruthy(fixnump(xavI2(ins))) &&
			alTruthy(fixnump(xavI3(ins)))) {
			r1 := xavI2(ins)
			r2 := xavI3(ins)
			tm2 := func() any {
				if ((r1 >= 0) &&
					(r1 < 31) &&
					(r2 >= 0) &&
					(r2 < 31) &&
					alHas(tm0, alWrap((300 + r1))) &&
					alHas(tm0, alWrap((300 + r2))) &&
					(alGet(tm0, alWrap((300 + r1))) == alGet(tm0, alWrap((300 + r2))))) {
					return alPut(tm1a, alWrap((300 + d)), alGet(tm0, alWrap((300 + r1))))
				} else {
					return xavA64CspTmapSetFresh(tm1a, j, d)
				}
			}()
			return xavA64CspTmapCsel(st, tm0, tm2, d, r1, r2, gcs)
		} else {
			return xavA64CspTmapFreshWm(tm1a, wm, j, 0)
		}
	}
}

// Upgrade one token `cur` to a proven tag-000 word (`(f0 . ns)` when named, `'tag0` otherwise), leaving pointer/frame/stale unchanged.
// local
func xavA64CspTokToF0(cur any, gcs map[any]any) any /* AlSym | AlPair */ {
	if alTruthy(xavA64CspNoTag0TokP(cur)) {
		return cur
	} else if pairp(xavA64CspTnames(cur)) {
		if alEq(alHead(cur), alSym("f0")) {
			return cur
		} else {
			return alCons(alSym("f0"), alTail(cur))
		}
	} else if alTruthy(xavA64CspTag0P(cur, gcs)) {
		return cur
	} else {
		return alSym("tag0")
	}
}

// Refine ONLY GPR `r` in `st` to a proven tag-000 word (never broadcasting to unrelated registers by SSA name).
func xavA64CspRefineRegOne(st []any, r int64, gcs map[any]any) []any {
	if ((r < 0) || (r >= 31)) {
		return st
	} else {
		cur := alAt(st, r)
		nw := xavA64CspTokToF0(cur, gcs)
		if alEq(nw, cur) {
			return st
		} else {
			return alNarrow[[]any](alPut(st, r, nw))
		}
	}
}

// Refine every GPR `r` (`[r, 31)`) whose bit is set in `gm` via `xav-a64-csp-refine-reg-one`.
// local
func xavA64CspRefineGmask(st []any, gm int64, r int64, gcs map[any]any) []any {
	if ((r >= 31) || (gm == 0)) {
		return st
	} else if (!((gm & xavBit(r)) == 0)) {
		return xavA64CspRefineGmask(xavA64CspRefineRegOne(st, r, gcs), gm, alWrap((r + 1)), gcs)
	} else {
		return xavA64CspRefineGmask(st, gm, alWrap((r + 1)), gcs)
	}
}

// Upgrade ONLY GPRs (`300..330`) and frame slots (`< 0`) in `st` whose MIR copy-ID in `tmap` equals `vid`.
func xavA64CspRefineVid(st []any, vid int64, gcs map[any]any) []any {
	if (vid < 0) {
		return st
	} else {
		tm := alAt(st, 67)
		s1 := alMapFold(func(s []any, k int64, v int64) []any {
			if ((k >= 300) && (k < 331) && (v == vid)) {
				return xavA64CspRefineRegOne(s, alWrap((k - 300)), gcs)
			} else {
				return s
			}
		}, st, tm)
		m0 := alAt(s1, 64)
		m1 := alMapFold(func(m map[any]any, k int64, v int64) map[any]any {
			if ((k < 0) && (v == vid) && alHas(m, k)) {
				cur := alGet(m, k)
				nw := xavA64CspTokToF0(cur, gcs)
				if alEq(nw, cur) {
					return m
				} else {
					return alNarrow[map[any]any](alPut(m, k, nw))
				}
			} else {
				return m
			}
		}, m0, tm)
		if alEq(m1, m0) {
			return s1
		} else {
			return alNarrow[[]any](alPut(s1, 64, m1))
		}
	}
}

// On a proven `r == 0` edge, upgrade ONLY MIR-verified copies of `r`'s `(and-bm r src 0 2)` source (`tmap[r]` and `tmap[100+r]`).
func xavA64CspRefineTmapZero(st []any, r int64, gcs map[any]any) []any {
	if ((r < 0) || (r >= 31)) {
		return st
	} else {
		tm := alAt(st, 67)
		vid := alMapGetOr(tm, r, -1)
		s1 := func() any { if (vid >= 0) { return xavA64CspRefineVid(st, vid, gcs) }; return st }()
		gm := alMapGetOr(tm, alWrap((100 + r)), 0)
		if (gm > 0) {
			return xavA64CspRefineGmask(s1, gm, 0, gcs)
		} else {
			return s1
		}
	}
}

