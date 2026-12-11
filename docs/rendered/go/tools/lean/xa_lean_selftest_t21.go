// [Alien pure view (go) | 26 fns, 0 structs | 6 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
// contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
// local
func xalStT21ExtraBad() any {
	return []any{
		[]any{
			"t21_dyn_rec_measured",
			alCat("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))", " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))", " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))", " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
			"cannot extract contract for walk",
		},
		[]any{
			"t21_rf_bad_cond_capture",
			"(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
			"cannot extract contract for f",
		},
		[]any{
			"t21_rf_bad_cond_let_capture",
			"(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
			"cannot extract contract for f",
		},
		[]any{
			"t21_rf_bad_alias_cond_capture",
			"(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
			"cannot extract contract for f",
		},
		[]any{
			"t21_rf_bad_callhead_not",
			"(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
			"purity violation in defun f: disallowed or unmodeled op (x ...)",
		},
		[]any{
			"t21_rf_bad_callhead_fn",
			"(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
			"purity violation in defun h: disallowed or unmodeled op (x ...)",
		},
		[]any{
			"t21_rf_bad_rp_callhead",
			"(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
			"purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)",
		},
	}
}

// Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`.
// local
func xalStT21Extract(src string, mod string, usePre any, roots any) any {
	p := xalParseLisp(src)
	if (alHead(p) == nil) {
		return []any{nil, alTail(p)}
	} else {
		ok, c, _, _ := xalTranslateProgramRoots(alTail(p), mod, usePre, roots)
		return []any{ok, c}
	}
}

// alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
// closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
// local
func xalStT21ExtraRefuted() any {
	return []any{
		[]any{
			"t21_neg_dyn_param_pred_pack_roots",
			alCat("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))", " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))", " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))", " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
			"run_spec",
			"¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
			[]any{"run"},
		},
	}
}

// Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`.
// local
func xalStT21ChkBad(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		c := alHead(cases)
		r := xalStT21Extract(alAt(c, 1), "T21Bad", nil, nil)
		if alTruthy(alAt(r, 0)) {
			return alCons(nil, alCat("accepted fail-closed case ", alAt(c, 0)))
		} else if (!(alTruthy(xalStrContainsP(alAt(r, 1), alAt(c, 2))))) {
			return alCons(nil, alCat(alAt(c, 0), ": wrong diagnostic (", alAt(r, 1), ") expected (", alAt(c, 2), ")"))
		} else {
			return xalStT21ChkBad(alTail(cases), alWrap((n + 1)))
		}
	}
}

// 1-based line number of a byte offset.
// local
func xalStT21LineOf(s string, off int64, i int64, n int64) int64 {
	if (i >= off) {
		return n
	} else if (alAt(s, i) == 10) {
		return xalStT21LineOf(s, off, alWrap((i + 1)), alWrap((n + 1)))
	} else {
		return xalStT21LineOf(s, off, alWrap((i + 1)), n)
	}
}

// Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
// the end of its `#print axioms` line; nil when absent.
// local
func xalStT21Block(s string, spec string) any {
	i := stringFind(s, alCat("theorem ", spec, " "), 0)
	pfx := "set_option linter.unusedSimpArgs false in\n"
	j := func() any { if (i < 0) { return -1 }; return stringFind(s, alCat("#print axioms ", spec, "\n"), i) }()
	if ((i < 0) || (j < 0)) {
		return nil
	} else if ((i >= alLen(pfx)) && alEqual(alSub(s, alWrap((i - alLen(pfx))), i), pfx)) {
		return alCons(alWrap((i - alLen(pfx))), alWrap((j + alLen(alCat("#print axioms ", spec, "\n")))))
	} else {
		return alCons(i, alWrap((j + alLen(alCat("#print axioms ", spec, "\n")))))
	}
}

// Offset of the last `\nend ` (the namespace close), or -1.
// local
func xalStT21LastEnd(s string, from int64, last int64) int64 {
	k := stringFind(s, "\nend ", from)
	if (k < 0) {
		return last
	} else {
		return xalStT21LastEnd(s, alWrap((k + 1)), k)
	}
}

// Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
// on a concrete packed value proved by `decide`, with its axiom audit.
// local
func xalStT21Witness(s string, spec string, wname string, prop string) any {
	b := xalStT21Block(s, spec)
	if (b == nil) {
		return nil
	} else {
		s2 := alCat(alSub(s, 0, alHead(b)), alSub(s, alTail(b), alLen(s)))
		k := xalStT21LastEnd(s2, 0, -1)
		if (k < 0) {
			return nil
		} else {
			return alCat(alSub(s2, 0, alWrap((k + 1))), "theorem ", wname, " : ", prop, " := by decide\n#print axioms ", wname, "\n\n", alSub(s2, alWrap((k + 1)), alLen(s2)))
		}
	}
}

// Lean error line numbers `<file>:<L>:<C>: error` in a combined output.
// local
func xalStT21ErrLines(out string, from int64, acc any) any {
	k := stringFind(out, ": error", from)
	if (k < 0) {
		return acc
	} else {
		return xalStT21ErrLines(out, alWrap((k + 7)), alCons(xalStT21ErrLine(out, k), acc))
	}
}

// Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1).
// local
func xalStT21ErrLine(out string, k int64) int64 {
	c1 := xalStT21BackColon(out, alWrap((k - 1)))
	c0 := func() any { if (c1 < 0) { return -1 }; return xalStT21BackColon(out, alWrap((c1 - 1))) }()
	if (c0 < 0) {
		return -1
	} else {
		return xalStT21Uint(out, alWrap((c0 + 1)), c1, 0)
	}
}

// Nearest `:` at or before `i` (stopping at a newline), or -1.
// local
func xalStT21BackColon(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 58) {
		return i
	} else if (alAt(s, i) == 10) {
		return -1
	} else {
		return xalStT21BackColon(s, alWrap((i - 1)))
	}
}

// Decimal value of `s[i..j)`, or -1 when it is not all digits.
// local
func xalStT21Uint(s string, i int64, j int64, acc int64) int64 {
	if (i >= j) {
		if (j > 0) {
			return acc
		} else {
			return -1
		}
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xalStT21Uint(s, alWrap((i + 1)), j, alWrap((alWrap((acc * 10)) + alWrap((alAt(s, i) - 48)))))
	} else {
		return -1
	}
}

// True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists.
// local
func xalStT21NamedFailP(text string, spec string, rc int64, out string) bool {
	b := xalStT21Block(text, spec)
	ls := xalStT21ErrLines(out, 0, nil)
	return ((!(rc == 0)) &&
		(!(b == nil)) &&
		(!(ls == nil)) &&
		alTruthy(xalStT21AllInP(ls, xalStT21LineOf(text, alHead(b), 0, 1), xalStT21LineOf(text, alTail(b), 0, 1))))
}

// Every line number lies in `[lo, hi]`.
// local
func xalStT21AllInP(ls any, lo int64, hi int64) bool {
	if (ls == nil) {
		return true
	} else if ((alHead(ls) >= lo) && (alHead(ls) <= hi)) {
		return xalStT21AllInP(alTail(ls), lo, hi)
	} else {
		return nil
	}
}

// Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports.
// local
func xalStT21StdAxiomsP(out string, from int64) bool {
	k := stringFind(out, "depends on axioms: [", from)
	if (k < 0) {
		return true
	} else {
		e := stringFind(out, "]", k)
		return ((e > k) &&
			alTruthy(xalStT21AxListOkP(alSub(out, alWrap((k + 20)), e), 0)) &&
			alTruthy(xalStT21StdAxiomsP(out, e)))
	}
}

// Each comma-separated axiom (whitespace ignored) is standard.
// local
func xalStT21AxListOkP(s string, i int64) bool {
	c := stringFind(s, ",", i)
	e := func() any { if (c < 0) { return alLen(s) }; return c }()
	nm := xalStT21Trim(alSub(s, i, e))
	return ((alEqual(nm, "propext") || alEqual(nm, "Classical.choice") || alEqual(nm, "Quot.sound")) &&
		((c < 0) || alTruthy(xalStT21AxListOkP(s, alWrap((c + 1))))))
}

// Strip spaces, tabs, CR and LF from both ends.
// local
func xalStT21Trim(s string) string {
	n := alLen(s)
	if (n == 0) {
		return s
	} else if alTruthy(xalStT21WsP(alAt(s, 0))) {
		return xalStT21Trim(alSub(s, 1, n))
	} else if alTruthy(xalStT21WsP(alAt(s, alWrap((n - 1))))) {
		return xalStT21Trim(alSub(s, 0, alWrap((n - 1))))
	} else {
		return s
	}
}

// Whitespace byte.
// local
func xalStT21WsP(c int64) bool {
	return ((c == 32) || (c == 9) || (c == 10) || (c == 13))
}

// Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`.
// local
// !caps: !fs
func xalStT21PrepPos(cases any, tmpDir any, usePre any, k int64, acc any) any {
	if (cases == nil) {
		return alCons(true, reverse(acc))
	} else {
		c := alHead(cases)
		r := xalStT21Extract(alAt(c, 1), alCat("T21Pos", alStr(k)), usePre, nil)
		if (!(alTruthy(alAt(r, 0)))) {
			return alCons(nil, alCat(alAt(c, 0), " failed to extract: ", alAt(r, 1)))
		} else {
			f := alCat(tmpDir, "/t21_pos_", alStr(k), ".lean")
			writeFile(f, alAt(r, 1))
			return xalStT21PrepPos(
				alTail(cases),
				tmpDir,
				usePre,
				alWrap((k + 1)),
				alCons([]any{alCat("t21_pos_", alStr(k)), f}, acc),
			)
		}
	}
}

// Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`.
// local
// !caps: !fs
func xalStT21PrepNeg(cases any, tmpDir any, usePre any, k int64, acc any) any {
	if (cases == nil) {
		return alCons(true, reverse(acc))
	} else {
		c := alHead(cases)
		r := xalStT21Extract(
			alAt(c, 1),
			alCat("T21Neg", alStr(k)),
			usePre,
			func() any { if (alLen(c) > 4) { return alAt(c, 4) }; return nil }(),
		)
		if (!(alTruthy(alAt(r, 0)))) {
			return alCons(nil, alCat(alAt(c, 0), " failed to extract: ", alAt(r, 1)))
		} else {
			key := alCat("t21_neg_", alStr(k))
			f := alCat(tmpDir, "/", key, ".lean")
			wtext := func() any { if (alAt(c, 3) == nil) { return nil }; return xalStT21Witness(alAt(r, 1), alAt(c, 2), alCat(alAt(c, 0), "_witness"), alAt(c, 3)) }()
			wf := alCat(tmpDir, "/", key, "_wit.lean")
			if ((!(alAt(c, 3) == nil)) && (wtext == nil)) {
				return alCons(nil, alCat(alAt(c, 0), ": theorem ", alAt(c, 2), " not found in the extraction"))
			} else {
				writeFile(f, alAt(r, 1))
				if (wtext == nil) {
					_ = nil
				} else {
					writeFile(wf, wtext)
				}
				return xalStT21PrepNeg(
					alTail(cases),
					tmpDir,
					usePre,
					alWrap((k + 1)),
					alCons([]any{
						key,
						f,
						alAt(r, 1),
						alAt(c, 2),
						func() any { if (wtext == nil) { return nil }; return alCat(key, "_wit") }(),
						wf,
						alAt(c, 0),
					}, acc),
				)
			}
		}
	}
}

// Lean jobs `(list key path)` of positives, negatives and witnesses.
// local
func xalStT21Jobs(pos any, neg any, acc any) any {
	if (!(pos == nil)) {
		return xalStT21Jobs(alTail(pos), neg, alCons([]any{alAt(alHead(pos), 0), alAt(alHead(pos), 1)}, acc))
	} else if (!(neg == nil)) {
		n := alHead(neg)
		return xalStT21Jobs(
			nil,
			alTail(neg),
			func() any {
				a1 := alCons([]any{alAt(n, 0), alAt(n, 1)}, acc)
				if (alAt(n, 4) == nil) {
					return a1
				} else {
					return alCons([]any{alAt(n, 4), alAt(n, 5)}, a1)
				}
			}(),
		)
	} else {
		return reverse(acc)
	}
}

// Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs.
// !caps: !fs
func xalStPrepT21(leanBin any, tmpDir any, usePre any) any {
	br := xalStT21ChkBad(xat21App(xat21StBad(), xalStT21ExtraBad()), 0)
	if (alHead(br) == nil) {
		return []any{alSym("done"), nil, alCat("T21 fail-closed extraction failed: ", alTail(br))}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		pr := xalStT21PrepPos(xat21StGood(), tmpDir, usePre, 0, nil)
		nr := xalStT21PrepNeg(xat21App(xat21StRefuted(), xalStT21ExtraRefuted()), tmpDir, usePre, 0, nil)
		if (alHead(pr) == nil) {
			return []any{alSym("done"), nil, alCat("T21 positive: ", alTail(pr))}
		} else if (alHead(nr) == nil) {
			return []any{alSym("done"), nil, alCat("T21 negative: ", alTail(nr))}
		} else {
			return []any{
				alSym("run"),
				xalStT21Jobs(alTail(pr), alTail(nr), nil),
				[]any{alTail(pr), alTail(nr), alTail(br)},
			}
		}
	}
}

// A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only.
// local
func xalStT21CleanP(e any) bool {
	return ((nth(0, e) == 0) &&
		alTruthy(xalStNoSorryAxP(nth(1, e), nth(2, e))) &&
		alTruthy(xalStNoWarnP(nth(1, e), nth(2, e))) &&
		alTruthy(xalStT21StdAxiomsP(alCat(nth(1, e), "\n", nth(2, e)), 0)))
}

// Check positives: the first failing key, or nil.
// local
// !caps: !exec
func xalStT21FinPos(pos any, leanBin any, tmpDir any, resMap any, usePre any) any {
	if (pos == nil) {
		return nil
	} else if alTruthy(xalStT21CleanP(xalStGetLeanRes(leanBin, tmpDir, resMap, alAt(alHead(pos), 0), alAt(alHead(pos), 1), usePre))) {
		return xalStT21FinPos(alTail(pos), leanBin, tmpDir, resMap, usePre)
	} else {
		return alAt(alHead(pos), 0)
	}
}

// Check negatives and witnesses: `(vec first-failure refuted witnesses)`.
// local
// !caps: !exec
func xalStT21FinNeg(neg any, leanBin any, tmpDir any, resMap any, usePre any, nr int64, nw int64) any {
	if (neg == nil) {
		return []any{nil, nr, nw}
	} else {
		n := alHead(neg)
		e := xalStGetLeanRes(leanBin, tmpDir, resMap, alAt(n, 0), alAt(n, 1), usePre)
		ok := xalStT21NamedFailP(alAt(n, 2), alAt(n, 3), nth(0, e), alCat(nth(1, e), "\n", nth(2, e)))
		w := func() any { if (alAt(n, 4) == nil) { return nil }; return xalStGetLeanRes(leanBin, tmpDir, resMap, alAt(n, 4), alAt(n, 5), usePre) }()
		wok := alOr((w == nil), func() any { return xalStT21CleanP(w) })
		if (!alTruthy(ok)) {
			return []any{
				alCat(alAt(n, 6), " was not refuted at ", alAt(n, 3), " (rc ", alStr(nth(0, e)), ")"),
				nr,
				nw,
			}
		} else if (!alTruthy(wok)) {
			return []any{alCat(alAt(n, 6), " witness failed: ", nth(2, w), nth(1, w)), nr, nw}
		} else {
			return xalStT21FinNeg(
				alTail(neg),
				leanBin,
				tmpDir,
				resMap,
				usePre,
				alWrap((nr + 1)),
				func() any { if (w == nil) { return nw }; return alWrap((nw + 1)) }(),
			)
		}
	}
}

// Report the Wave-T21 live Lean 4 suite.
// !caps: (!io !exec)
func xalStFinishT21(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t21d-dyn-refines-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t21d-dyn-refines-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		pf := xalStT21FinPos(alAt(st, 0), leanBin, tmpDir, resMap, usePre)
		nf := xalStT21FinNeg(alAt(st, 1), leanBin, tmpDir, resMap, usePre, 0, 0)
		pass := ((pf == nil) && (alAt(nf, 0) == nil))
		return xalStReport(
			"t21d-dyn-refines-lean4",
			pass,
			func() any {
				if alTruthy(pass) {
					return alCat("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=", alStr(xalProperListLen(alAt(st, 0))), " kernel_refuted=", alStr(alAt(nf, 1)), "/", alStr(xalProperListLen(alAt(st, 1))), " decide_witnesses=", alStr(alAt(nf, 2)), " extract_rejected=", alStr(alAt(st, 2)))
				} else if (pf == nil) {
					return alAt(nf, 0)
				} else {
					return alCat("positive failed: ", pf)
				}
			}(),
		)
	}
}

