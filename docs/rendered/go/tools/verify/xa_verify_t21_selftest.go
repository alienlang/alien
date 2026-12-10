// [Alien pure view (go) | 5 fns, 0 structs | 4 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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

// alien-verify only: a measured cycle through a dispatcher is still a call-graph cycle, so the Gabow SCC (which
// sees the dispatcher's edges to every packed impl) classifies it as mutual recursion and fails closed.
// local
func xanStT21ExtraBad() any {
	return []any{
		[]any{
			"t21_dyn_rec_measured",
			alCat("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))", " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))", " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))", " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
			"Verification error in walk: mutually recursive typed function is not supported",
		},
		[]any{
			"t21_rf_result_param_kind_test",
			"(def f ((result int (funcall (lambda ((q i64)) (> q 0)) result))) -> (i64 (= result 1)) 1) (def g () -> i64 (f 4611686018427387904))",
			"could not prove requires of f",
		},
		[]any{
			"t21_rf_bad_cond_capture",
			"(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
			"Non-bool variable used as condition: x",
		},
		[]any{
			"t21_rf_bad_cond_let_capture",
			"(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
			"could not prove ensures in f",
		},
		[]any{
			"t21_rf_bad_alias_cond_capture",
			"(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
			"could not prove ensures in f",
		},
		[]any{
			"t21_rf_bad_callhead_not",
			"(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
			"Hygiene violation in requires of f: cannot call local variable 'x' in call-head position",
		},
		[]any{
			"t21_rf_bad_callhead_fn",
			"(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
			"Hygiene violation in requires of h: cannot call local variable 'x' in call-head position",
		},
		[]any{
			"t21_rf_bad_rp_callhead",
			"(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
			"Hygiene violation in requires of h: cannot call local variable '__xa_rf0' in call-head position",
		},
	}
}

// Run every positive; `(cons ok count-or-detail)`.
// local
// !caps: (!try)
func xanStT21AllGood(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		r := xanVerifySource(alAt(alHead(cases), 1))
		if alTruthy(alHead(r)) {
			return xanStT21AllGood(alTail(cases), alWrap((n + 1)))
		} else {
			return alCons(nil, alCat(alAt(alHead(cases), 0), ": ", alTail(r)))
		}
	}
}

// Run every kernel negative: each must be rejected by a failed proof obligation, never accepted.
// local
// !caps: (!try)
func xanStT21AllRefuted(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		r := xanVerifySource(alAt(alHead(cases), 1))
		if alTruthy(alHead(r)) {
			return alCons(nil, alCat("accepted false contract: ", alAt(alHead(cases), 0)))
		} else if (!(alTruthy(xanStrContainsP(alTail(r), "could not prove")))) {
			return alCons(nil, alCat(alAt(alHead(cases), 0), " not refuted: ", alTail(r)))
		} else {
			return xanStT21AllRefuted(alTail(cases), alWrap((n + 1)))
		}
	}
}

// Run every fail-closed negative and confirm its exact diagnostic.
// local
// !caps: (!try)
func xanStT21AllBad(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		c := alHead(cases)
		r := xanVerifySource(alAt(c, 1))
		if alTruthy(alHead(r)) {
			return alCons(nil, alCat("accepted: ", alAt(c, 0)))
		} else if (!(alTruthy(xanStrContainsP(alTail(r), alAt(c, 2))))) {
			return alCons(nil, alCat(alAt(c, 0), ": wrong reason (", alTail(r), ") expected (", alAt(c, 2), ")"))
		} else {
			return xanStT21AllBad(alTail(cases), alWrap((n + 1)))
		}
	}
}

// Wave-T21 self-test suite for alien-verify.
// !caps: (!io !try)
func xanStT21DynRefines() any {
	gr := xanStT21AllGood(xat21StGood(), 0)
	nr := xanStT21AllRefuted(xat21StRefuted(), 0)
	br := xanStT21AllBad(xanAppendFast(xat21StBad(), xanStT21ExtraBad()), 0)
	ok := alAnd(alHead(gr), func() any { return alAnd(alHead(nr), func() any { return alHead(br) }) })
	return xanStReport(
		"t21d-dyn-refines",
		ok,
		func() any {
			if (!alTruthy(alHead(gr))) {
				return alCat("positive suite failed: ", alStr(alTail(gr)))
			} else if (!alTruthy(alHead(nr))) {
				return alCat("kernel-negative suite failed: ", alStr(alTail(nr)))
			} else if (!alTruthy(alHead(br))) {
				return alCat("fail-closed suite failed: ", alStr(alTail(br)))
			} else {
				return alCat("positive=", alStr(alTail(gr)), " refuted=", alStr(alTail(nr)), "/", alStr(alTail(nr)), " rejected=", alStr(alTail(br)), "/", alStr(alTail(br)))
			}
		}(),
	)
}

