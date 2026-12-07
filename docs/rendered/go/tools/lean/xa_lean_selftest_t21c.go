// [Alien pure view (go) | 9 fns, 0 structs | 2 effectful]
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

// Positive Pillar C program exercising linear lengths and all six builtins across modelled families.
// local
func xalStT21cPosSrc() string {
	return alCat("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def join-lit () -> (i64-vec 9)\n", "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n", "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n", "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n", "  (vec-append a b))\n", "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n", "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n", "  (vec-append a b))\n", "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v x))\n", "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v 9223372036854775807))\n", "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n", "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n", "  (vec-push v x))\n", "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n", "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n", "  (vec-push v x))\n", "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n", "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n", "  (vec-push v x))\n", "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n", "  (requires (< (f32-vec-len v) 134217724))\n", "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n", "  (vec-push v x))\n", "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n", "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n", "  (ensures (= result (- hi lo)))\n", "  (i64-vec-len (vec-sub v lo hi)))\n", "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result k))\n", "  (i64-vec-len (vec-take v k)))\n", "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result (- (i64-vec-len v) k)))\n", "  (i64-vec-len (vec-drop v k)))\n", "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n", "  (vec-tail v))\n", "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-tail (vec-push v x)))\n", "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n", "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n", "  (vec-append (vec-take v k) (vec-drop v k)))\n", "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n", "  (vec-tail a))\n", "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n", "  (requires (< (i64-vec-len a) 33554432))\n", "  (vec-push a 0))\n", "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n", "  (ensures (= result (* 2 (i64-vec-len a))))\n", "  (i64-vec-len b))\n", "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n", "  (ensures (= result 5))\n", "  (i64-vec-len a))\n", "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n", "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n", "  (let ((j (vec-push (vec-append a b) x)))\n", "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n")
}

// Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches).
// local
func xalStT21cExtractNegs() []struct{ Head string; Tail string } {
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
		alCons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
		alCons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
		alCons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
		alCons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
		alCons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
		alCons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
		alCons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
		alCons("(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))", "malformed or duplicate let bindings"),
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "family mismatch"),
		alCons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch"),
	}
}

// Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring).
// local
func xalStT21cKernelNegs() []struct{ Head string; Tail string } {
	return []any{
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "aVecAppendChecked 33554432"),
		alCons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "aVecAppendChecked 33554432"),
		alCons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "aVecPushChecked 33554432"),
		alCons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
		alCons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
		alCons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "aVecPushIntChecked 134217724 (-2147483648) 2147483647"),
		alCons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "aVecPushIntChecked 268435456 0 255"),
		alCons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))", "aVecSubChecked"),
		alCons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "aVecTakeChecked"),
		alCons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "aVecDropChecked"),
		alCons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
		alCons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "theorem bad_spec"),
	}
}

// Verify every extraction-time negative fails with its intended diagnostic substring.
// local
func xalStT21cChkNegs(cases []struct{ Head string; Tail string }, n int64) struct{ Head bool; Tail any } {
	if (cases == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: n}
	} else {
		c := alHead(cases)
		pr := xalParseLisp(alHead(c))
		if (alHead(pr) == nil) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("parse failed unexpectedly: ", alHead(c))}
		} else {
			ok, msg, _, _ := xalTranslateProgramOpts(alTail(pr), "T21cNeg", nil)
			if alTruthy(ok) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("unexpectedly extracted: ", alHead(c))}
			} else if (!(alTruthy(xalStrContainsP(msg, alTail(c))))) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("wrong diagnostic '", msg, "' (expected '", alTail(c), "') in: ", alHead(c))}
			} else {
				return xalStT21cChkNegs(alTail(cases), alWrap((n + 1)))
			}
		}
	}
}

// Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation.
// local
func xalStT21cChkKnegs(cases []struct{ Head string; Tail string }, usePre bool, n int64) struct{ Head bool; Tail any } {
	if (cases == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: n}
	} else {
		c := alHead(cases)
		pr := xalParseLisp(alHead(c))
		if (alHead(pr) == nil) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("kneg parse failed: ", alHead(c))}
		} else {
			ok, code, _, _ := xalTranslateProgramOpts(alTail(pr), "T21cKNeg", usePre)
			if (ok == nil) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("kneg failed to extract: ", code, " in: ", alHead(c))}
			} else if alTruthy(xalStrContainsP(code, "sorry")) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("kneg emitted sorry in: ", alHead(c))}
			} else if (!(alTruthy(xalStrContainsP(code, alTail(c))))) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("kneg missing intended obligation '", alTail(c), "' in: ", alHead(c))}
			} else {
				return xalStT21cChkKnegs(alTail(cases), usePre, alWrap((n + 1)))
			}
		}
	}
}

// Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry.
// local
func xalStT21cPosModelOkP(code string) bool {
	return ((!(alTruthy(xalStrContainsP(code, "sorry")))) &&
		alTruthy(xalStrContainsP(code, "theorem join_i64_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem join_i32_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem join_u8_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem join_vec_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_i64_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_i64_max_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_i64_int_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_i32_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_u8_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_f32_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem slice_v_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem take_v_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem drop_v_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem my_tail_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem push_tail_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem split_join_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem drop1_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem grow1_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem dbl_spec")) &&
		alTruthy(xalStrContainsP(code, "theorem c5_spec")) &&
		alTruthy(xalStrContainsP(code, "aVecAppendChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecPushChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecPushIntChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecSubChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecTakeChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecDropChecked")) &&
		alTruthy(xalStrContainsP(code, "aVecTailChecked")))
}

// Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching.
// local
func xalStT21cKnegSrcs(cases []struct{ Head string; Tail string }, acc []string) []string {
	if (cases == nil) {
		return reverse(acc)
	} else {
		return xalStT21cKnegSrcs(alTail(cases), alCons(alHead(alHead(cases)), acc))
	}
}

// Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed.
// !caps: !fs
func xalStPrepT21c(leanBin any, tmpDir any, usePre any) any {
	nr := xalStT21cChkNegs(xalStT21cExtractNegs(), 0)
	kn := xalStT21cKernelNegs()
	kr := func() any { if alTruthy(alHead(nr)) { return xalStT21cChkKnegs(kn, usePre, 0) }; return alCons(true, 0) }()
	pr := func() any { if (alTruthy(alHead(nr)) && alTruthy(alHead(kr))) { return xalParseLisp(xalStT21cPosSrc()) }; return alCons(nil, "") }()
	if (alHead(nr) == nil) {
		return []any{alSym("done"), nil, alCat("T21C negative extraction failed: ", alTail(nr))}
	} else if (alHead(kr) == nil) {
		return []any{alSym("done"), nil, alCat("T21C kernel-neg extraction failed: ", alTail(kr))}
	} else if (alHead(pr) == nil) {
		return []any{alSym("done"), nil, alCat("T21C positive parse failed: ", alTail(pr))}
	} else {
		ok, code, dc, _ := xalTranslateProgramOpts(alTail(pr), "T21cTest", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T21C positive extraction failed: ", code)}
		} else if (!alTruthy(xalStT21cPosModelOkP(code))) {
			return []any{
				alSym("done"),
				nil,
				"T21C positive extraction missing expected theorem or checked op (or emitted sorry)",
			}
		} else if (leanBin == nil) {
			return []any{alSym("skip")}
		} else {
			p := alCat(tmpDir, "/t21c_pos.lean")
			thms := xalStCountOcc(code, "\ntheorem ", 0, 0)
			nb := func() any {
				writeFile(p, code)
				return xalStPrepNegBatches(xalStT21cKnegSrcs(kn, nil), tmpDir, "T21cNeg", 0, nil, nil)
			}()
			return []any{
				alSym("run"),
				alCons([]any{"t21c_pos", p}, alHead(nb)),
				[]any{p, dc, thms, alTail(nr), alTail(kr), alTail(nb)},
			}
		}
	}
}

// Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted).
// !caps: (!io !exec)
func xalStFinishT21c(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t21c-linear-vecn-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t21c-linear-vecn-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t21c_pos", alAt(st, 0), usePre)
		okPos := alAnd(
			(nth(0, ex) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, ex), nth(2, ex)),
					func() any {
						return xalStNoWarnP(nth(1, ex), nth(2, ex))
					},
				)
			},
		)
		okNeg := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, alAt(st, 5), usePre)
		ok := alAnd(okPos, func() any { return okNeg })
		return xalStReport(
			"t21c-linear-vecn-lean4",
			ok,
			func() any { if alTruthy(ok) { return alCat("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=", alStr(alAt(st, 1)), " theorems=", alStr(alAt(st, 2)), " extract_rejected=", alStr(alAt(st, 3)), "/", alStr(alAt(st, 3)), " kernel_refuted=", alStr(alAt(st, 4)), "/", alStr(alAt(st, 4))) }; return alCat("exit=", alStr(nth(0, ex)), " ok_pos=", alStr(okPos), " ok_neg=", alStr(okNeg), " out=", nth(1, ex), " err=", nth(2, ex)) }(),
		)
	}
}

