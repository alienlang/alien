// [Alien pure view (go) | 6 fns, 0 structs | 3 effectful]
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

// Positive Pillar C programs that alien-verify must prove cleanly with certifying kernel checks.
// local
func xanStT21cGood() any {
	port := "(type Port (i64 p (and (>= p 1) (<= p 65535))))"
	return []any{
		"(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))",
		"(def join-lit () -> (i64-vec 9) (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))",
		"(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N)) (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724)) (vec-append a b))",
		"(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N)) (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456)) (vec-append a b))",
		"(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N)) (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-append a b))",
		"(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
		"(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 9223372036854775807))",
		"(def (push-i64-min N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v -9223372036854775808))",
		"(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807))) (vec-push v x))",
		"(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647))) (vec-push v x))",
		"(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255))) (vec-push v x))",
		"(def push-f32 ((v f32-vec) (x i64)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1))) (vec-push v x))",
		alCat(port, " (def (push-port N) ((v (vec Port N)) (p Port)) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v p))"),
		"(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v)))) (ensures (= result (- hi lo))) (i64-vec-len (vec-sub v lo hi)))",
		"(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result k)) (i64-vec-len (vec-take v k)))",
		"(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result (- (i64-vec-len v) k))) (i64-vec-len (vec-drop v k)))",
		"(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v))",
		"(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N) (requires (< (i64-vec-len v) 33554432)) (vec-tail (vec-push v x)))",
		"(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N) (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v)))) (vec-append (vec-take v k) (vec-drop v k)))",
		"(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N) (vec-tail a))",
		"(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N) (requires (< (i64-vec-len a) 33554432)) (vec-push a 0))",
		"(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64 (ensures (= result (* 2 (i64-vec-len a)))) (i64-vec-len b))",
		"(def c5 ((a (i64-vec (+ 2 3)))) -> i64 (ensures (= result 5)) (i64-vec-len a))",
		"(def (lin2 M N) ((a (i64-vec M)) (b (i64-vec N)) (c (i64-vec (+ (* 2 M) N)))) -> i64 (ensures (= result (+ (* 2 (i64-vec-len a)) (i64-vec-len b)))) (i64-vec-len c))",
		"(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def use-tail ((v (i64-vec 4))) -> i64 (ensures (= result 3)) (i64-vec-len (my-tail v)))",
		alCat(port, " (def take0 ((v vec)) -> (vec Port) (vec-take v 0))"),
		alCat(port, " (def sub0 ((v vec)) -> (vec Port) (vec-sub v 0 0))"),
		alCat(port, " (def drop-all ((v vec)) -> (vec Port) (vec-drop v (vec-len v)))"),
		alCat(port, " (def tail1 ((v vec)) -> (vec Port) (requires (= (vec-len v) 1)) (vec-tail v))"),
		alCat(port, " (def push0 ((v vec)) -> (vec Port) (requires (= (vec-len v) 0)) (vec-push v 80))"),
	}
}

// Negative Pillar C cases asserting rejection on the EXACT intended definedness obligation.
// local
func xanStT21cBadDefinedness() any {
	port := "(type Port (i64 p (and (>= p 1) (<= p 65535))))"
	return []any{
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "vec-append result length <= max-len"),
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "vec-append result length <= max-len"),
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "vec-append family mismatch"),
		alCons("(struct Uid (val i64)) (struct Oid (val i64)) (def (bad M N) ((a (vec Uid M)) (b (vec Oid N))) -> i64 (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-len (vec-append a b)))", "vec-append element type mismatch"),
		alCons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "vec-push result length <= max-len"),
		alCons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "vec-push i64-vec element i64"),
		alCons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "vec-push i64-vec element i64"),
		alCons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v -9223372036854775809))", "vec-push i64-vec element i64"),
		alCons("(def bad ((v (i64-vec 4)) (x i64)) -> (i64-vec 5) (vec-push v (* 16 x)))", "vec-push i64-vec element i64"),
		alCons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "vec-push i32-vec element i32"),
		alCons("(def bad ((v (i32-vec 4))) -> (i32-vec 5) (vec-push v 2147483648))", "vec-push i32-vec element i32"),
		alCons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "vec-push u8-vec element u8"),
		alCons("(def bad ((v (u8-vec 4))) -> (u8-vec 5) (vec-push v 256))", "vec-push u8-vec element u8"),
		alCons("(def bad ((v f32-vec)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (vec-push v \"bad\"))", "vec-push f32-vec element"),
		alCons(alCat(port, " (def (bad N) ((v (vec Port N))) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v 0))"), "vec-push element"),
		alCons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (<= lo hi) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo >= 0"),
		alCons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo <= hi"),
		alCons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub hi <= len"),
		alCons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "vec-take k <= len"),
		alCons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "vec-drop k >= 0"),
		alCons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "vec-tail len >= 1"),
		alCons("(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (my-tail v)))", "requires"),
		alCons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "ensures"),
		alCons(alCat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-tail v))"), "cannot promote non-empty unparameterized vec"),
		alCons(alCat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 1)) (vec-take v 1))"), "cannot promote non-empty unparameterized vec"),
		alCons(alCat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-drop v 1))"), "cannot promote non-empty unparameterized vec"),
		alCons(alCat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-sub v 0 1))"), "cannot promote non-empty unparameterized vec"),
		alCons(alCat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (let ((w (vec-tail v))) w))"), "requires a modelled vector family"),
		alCons(alCat(port, " (def bad ((c bool) (v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (if c (vec-tail v) (vec 80)))"), "cannot promote non-empty unparameterized vec"),
		alCons(alCat(port, " (def bad ((v vec) (p (vec Port))) -> (vec Port) (requires (<= (+ (vec-len v) (vec-len p)) 100)) (vec-append v p))"), "cannot promote non-empty unparameterized vec"),
		alCons("(def bad ((v vec)) -> (vec i64) (requires (< (vec-len v) 10)) (vec-push v 1))", "cannot promote non-empty unparameterized vec"),
	}
}

// Negative Pillar C cases asserting fail-closed C10 and grammar/budget C1/C2/C7/C8 diagnostics.
// local
func xanStT21cBadC10AndGrammar() any {
	return []any{
		alCons("(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))", "Unmodelled length obligation"),
		alCons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
		alCons("(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "Unmodelled length obligation"),
		alCons("(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "float-lane anchor"),
		alCons("(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))", "Unmodelled length obligation"),
		alCons("(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))", "Unmodelled length obligation"),
		alCons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
		alCons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
		alCons("(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
		alCons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
		alCons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
		alCons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "Unchecked vector length index"),
		alCons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
		alCons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
		alCons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
		alCons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
		alCons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
	}
}

// Check every positive Pillar C source verifies cleanly.
// local
// !caps: (!try)
func xanStT21cAllGood(srcs any, n int64) any {
	if (srcs == nil) {
		return alCons(true, n)
	} else {
		r := xanVerifySource(alHead(srcs))
		if alTruthy(alHead(r)) {
			return xanStT21cAllGood(alTail(srcs), alWrap((n + 1)))
		} else {
			return alCons(nil, alCat(alStr(alTail(r)), " in: ", alHead(srcs)))
		}
	}
}

// Check every negative Pillar C pair fails AND its diagnostic contains the expected obligation substring.
// local
// !caps: (!try)
func xanStT21cAllBad(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		c := alHead(cases)
		r := xanVerifySource(alHead(c))
		if alTruthy(alHead(r)) {
			return alCons(nil, alCat("unexpectedly verified: ", alHead(c)))
		} else if (!(alTruthy(xanStrContainsP(alStr(alTail(r)), alTail(c))))) {
			return alCons(nil, alCat("wrong diagnostic '", alStr(alTail(r)), "' (expected '", alTail(c), "') in: ", alHead(c)))
		} else {
			return xanStT21cAllBad(alTail(cases), alWrap((n + 1)))
		}
	}
}

// Run the Wave-T21 Pillar C native verifier self-test suite.
// !caps: (!io !try)
func xanStT21cVecn() any {
	good := xanStT21cGood()
	bad := xanAppendFast(xanStT21cBadDefinedness(), xanStT21cBadC10AndGrammar())
	gr := xanStT21cAllGood(good, 0)
	br := xanStT21cAllBad(bad, 0)
	cnt := xanVerifySource("(def (join M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))")
	ok := alAnd(alHead(gr), func() any { return alAnd(alHead(br), func() any { return alHead(cnt) }) })
	return xanStReport(
		"t21c-linear-vecn",
		ok,
		func() any {
			if (!alTruthy(alHead(gr))) {
				return alCat("positive failed: ", alStr(alTail(gr)))
			} else if (!alTruthy(alHead(br))) {
				return alCat("negative failed: ", alStr(alTail(br)))
			} else if (!alTruthy(alHead(cnt))) {
				return alCat("counted proof failed: ", alStr(alTail(cnt)))
			} else {
				return alCat("positive=", alStr(alTail(gr)), " intended_neg=", alStr(alTail(br)), "/", alStr(alTail(br)), " vcs=", alStr(alAt(alTail(cnt), 3)), " kernel_certs=", alStr(alAt(alTail(cnt), 4)))
			}
		}(),
	)
}

