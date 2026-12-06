// [Alien pure view (go) | 10 fns, 0 structs | 4 effectful]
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

// Shared Wave-T18D declarations used across positive and negative suites.
// local
func xalStT18Prelude() string {
	return alCat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type PrivPort (Port q (<= q 1023)))\n", "(type NE (str s (> (string-length s) 0)))\n", "(type PortList (list Port))\n", "(type Config (record (:host NE) (:port Port) (:timeout :opt Port)))\n", "(type Opn (record (:host str) (:port i64) &open))\n", "(type OpnRef (record (:host NE) (:port Port) (:timeout :opt i64) &open))\n")
}

// Positive Wave-T18D program: refined list/vec/pvec/map, refined records, and open records.
// local
func xalStT18PosSrc() string {
	return alCat(xalStT18Prelude(), "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def head-port ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 65535))) (car xs))\n", "(def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs)))) (ensures (>= result 1)) (nth i xs))\n", "(def head-or-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 80))\n", "(def tail-ports ((xs (list Port))) -> (list Port) (cdr xs))\n", "(def add-port ((p Port) (xs (list Port))) -> (list Port) (cons p xs))\n", "(def mk-ports () -> (list Port) (list 80 443))\n", "(def empty-ports () -> (list Port) nil)\n", "(def rev-ports ((xs (list Port))) -> (list Port) (reverse xs))\n", "(def cat-ports ((xs (list Port)) (ys (list Port))) -> (list Port) (append xs ys))\n", "(def len-nonnull-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (if (> (len xs) 0) (car xs) 80))\n", "(def call-first-port () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))\n", "(def priv-head ((xs (list PrivPort))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 1023))) (car xs))\n", "(def ne-head-len ((xs (list NE))) -> i64 (requires (not (null xs))) (ensures (>= result 1)) (string-length (car xs)))\n", "(def alias-first-port ((xs PortList)) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def vec-get-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 1)) (vec-ref v i))\n", "(def vec-at-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len v)))) (ensures (>= result 1)) (at v i))\n", "(def vec-getor-port ((v (vec Port)) (i i64)) -> i64 (ensures (>= result 1)) (vec-get-or v i 80))\n", "(def vec-set-port ((v (vec Port)) (i i64) (p Port)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (vec-set v i p))\n", "(def vec-put-lit ((v (vec Port)) (i i64)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (put v i 443))\n", "(def mk-vec-ports () -> (vec Port) (vec 80 443))\n", "(def vec-if-head ((v (vec Port))) -> i64 (ensures (>= result 1)) (if (> (vec-len v) 0) (vec-ref v 0) 80))\n", "(def vec-set-from-list ((v (vec Port)) (xs (list Port))) -> (vec Port) (requires (and (> (vec-len v) 0) (not (null xs)))) (vec-set v 0 (car xs)))\n", "(def id-pvec ((pv (pvec Port))) -> (pvec Port) pv)\n", "(def call-pvec ((pv (pvec Port))) -> (pvec Port) (id-pvec pv))\n", "(def map-get-port ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def map-if-get ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (has m k) (get m k) 80))\n", "(def map-getor-port ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 80))\n", "(def map-put-port ((m (map str Port)) (k str) (p Port)) -> (map str Port) (put m k p))\n", "(def map-del-port ((m (map str Port)) (k str)) -> (map str Port) (del m k))\n", "(def mk-map-ports () -> (map str Port) (map \"http\" 80 \"https\" 443))\n", "(def empty-map-ports () -> (map str Port) (make-map))\n", "(def sym-map-get ((m (map sym Port)) (k sym)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def cfg-port ((c Config)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (get c ':port))\n", "(def cfg-host-len ((c Config)) -> i64 (ensures (>= result 1)) (string-length (get c ':host)))\n", "(def cfg-tmo-if ((c Config)) -> i64 (ensures (>= result 1)) (if (has c ':timeout) (get c ':timeout) 80))\n", "(def cfg-tmo-getor ((c Config)) -> i64 (ensures (>= result 1)) (get-or c ':timeout 80))\n", "(def cfg-mk () -> Config (map ':host \"localhost\" ':port 80))\n", "(def cfg-call-ok () -> i64 (ensures (>= result 1)) (cfg-port (map ':host \"h\" ':port 80)))\n", "(def cfg-put-ok ((c Config)) -> Config (put c ':port 443))\n", "(def cfg-put-var ((c Config) (p Port)) -> Config (put c ':port p))\n", "(def cfg-del-tmo ((c Config)) -> Config (del c ':timeout))\n", "(def cfg-roundtrip ((c Config)) -> i64 (ensures (= result 443)) (cfg-port (cfg-put-ok c)))\n", "(def opn-get-port ((o Opn)) -> i64 (get o ':port))\n", "(def opn-getor-port ((o Opn)) -> i64 (get-or o ':port 80))\n", "(def opn-has-host ((o Opn)) -> bool (ensures (eq result t)) (has o ':host))\n", "(def opn-put-port ((o Opn)) -> Opn (put o ':port 443))\n", "(def opn-put-keeps-host ((o Opn)) -> str (ensures (equal result (get o ':host))) (get (put o ':port 443) ':host))\n", "(def opn-extra-lit () -> Opn (map ':host \"h\" ':port 80 ':extra 99))\n", "(def opnref-port ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port))\n", "(def opnref-put-ok ((o OpnRef)) -> OpnRef (put o ':port 443))\n", "(def opnref-opt-getor ((o OpnRef)) -> i64 (get-or o ':timeout 5000))\n", "(def opnref-extra-lit () -> OpnRef (map ':host \"h\" ':port 80 ':extra 99))\n")
}

// Appended positive theorems verifying open-record extra-key preservation and `aAllPvec` semantics.
// local
func xalStT18ExtraPosThms(opnPred string) string {
	return alCat("theorem t18_open_put_preserves_extra (o : AVal) (h : ", opnPred, " o = true) :\n", "    aMapGet (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapGet o (AVal.sym \":extra\") := by\n", "  grind [", opnPred, ", aMapGet_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra\n", "theorem t18_open_put_preserves_extra_has (o : AVal) (h : ", opnPred, " o = true) :\n", "    aMapHasB (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapHasB o (AVal.sym \":extra\") := by\n", "  grind [", opnPred, ", aMapHasB_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra_has\n", "theorem t18_pvec_ok : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 80 :: List.replicate 31 AVal.nil)]) = true := by decide\n", "#print axioms t18_pvec_ok\n", "theorem t18_pvec_bad_false : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = false := by decide\n", "#print axioms t18_pvec_bad_false\n")
}

// Direct Lean theorems appended to the extracted file that the Lean 4.36.0 kernel MUST refute.
// local
func xalStT18DirectNegs(opnPred string) []string {
	return []any{
		alCat("theorem t18_neg_open_extra_absent (o : AVal) (h : ", opnPred, " o = true) :\n", "    aMapHasB o (AVal.sym \":extra\") = false := by\n", "  grind [", opnPred, "]\n"),
		alCat("theorem t18_neg_pvec_zero : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = true := by decide\n"),
	}
}

// Wave-T18D programs that MUST fail closed at extraction (unmodelled shapes & forgery paths).
// local
func xalStT18ExtractNegs() []string {
	pre := xalStT18Prelude()
	return []any{
		alCat(pre, "(def f ((xs (list (list Port)))) -> i64 0)"),
		alCat(pre, "(def f ((xs (vec (list Port)))) -> i64 0)"),
		alCat(pre, "(def f ((xs (list (vec Port)))) -> i64 0)"),
		alCat(pre, "(def f ((m (map str (list Port)))) -> i64 0)"),
		alCat(pre, "(def f ((pv (pvec (vec Port)))) -> i64 0)"),
		alCat(pre, "(def f ((m (map Port i64))) -> i64 0)"),
		alCat(pre, "(def f ((xs (list (i64 p (> p 0))))) -> i64 0)"),
		alCat(pre, "(struct S (xs (list Port))) (def f ((s S)) -> i64 0)"),
		alCat(pre, "(data D (Mk (v (vec Port)))) (def f ((d D)) -> i64 0)"),
		alCat(pre, "(def f ((c (record (:a (list Port))))) -> i64 0)"),
		alCat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
		alCat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (nth 0 xs))"),
		alCat(pre, "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
		alCat(pre, "(def f ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
		alCat(pre, "(def f ((o Opn)) -> any (map-keys o))"),
		alCat(pre, "(def f ((o Opn) (k sym)) -> any (get o k))"),
		alCat(pre, "(def f ((o Opn)) -> any (get o ':undeclared))"),
		alCat(pre, "(def f ((o Opn)) -> any (get-or o ':undeclared 0))"),
		alCat(pre, "(def f ((o Opn)) -> bool (has o ':undeclared))"),
		alCat(pre, "(def f ((o Opn)) -> Opn (put o ':undeclared 1))"),
		alCat(pre, "(def f ((o Opn)) -> i64 (len o))"),
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (use-cfg (map ':host \"h\" ':port 0))"),
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 !io (use-cfg (map ':host \"h\" ':port 0)))"),
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def- unt (x) (use-cfg x))"),
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (law bad-l (x) (use-cfg x) 1)"),
		alCat(pre, "(def bad ((x any)) -> i64 (let (((c Config) x)) (get c ':port)))"),
		alCat(pre, "(def bad ((c Config)) -> any (get c ':port))"),
		alCat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (first-p (list 0))"),
		alCat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 !io (first-p (list 0)))"),
		alCat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def- unt (xs) (first-p xs))"),
		alCat(pre, "(def v-id ((v (vec Port))) -> (vec Port) v) (def- tamper (v) (vec-set v 0 0))"),
		"(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (list AnyInt) (list (Box-v b)))",
		"(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (vec AnyInt) (vec (Box-v b)))",
		"(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (map str AnyInt) (map \"k\" (Box-v b)))",
		"(type AnyStr (str s (>= (string-length s) 0))) (struct (Box a) (v a)) (def mk ((b (Box str))) -> (list AnyStr) (list (Box-v b)))",
		"(def f ((a i64-vec) (b i64-vec) (i i64)) -> i64 (if (and (>= i 0) (= (length a) (length b)) (< i (i64-vec-len a))) (i64-vec-ref b i) 0))",
		alCat(pre, "(def mk () -> (? Config) (map ':host \"h\" ':port 0))"),
		alCat(pre, "(def mk ((xs (list Config))) -> i64 0)"),
		alCat(pre, "(def mk ((xs (vec Config))) -> i64 0)"),
		alCat(pre, "(def mk ((m (map str Config))) -> i64 0)"),
		alCat(pre, "(def mk () -> (or i64 Config) 0)"),
		alCat(pre, "(struct WrapC (c Config)) (def f ((w WrapC)) -> i64 0)"),
		alCat(pre, "(def bad-oob ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v 99 80))) 80))"),
		alCat(pre, "(def bad-oob-neg ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v (- 0 99) 80))) 80))"),
		alCat(pre, "(def bad-put-oob ((v (vec Port)) (i i64)) -> (vec Port) (put v i 80))"),
		"(type BigFx (int x (fx> x 0))) (def f ((xs (list BigFx))) -> int (requires (not (null xs))) (ensures (> result 0)) (car xs))",
		"(type BigSum (i64 x (fx> (+ x x) 0))) (def f ((xs (list BigSum))) -> i64 (requires (not (null xs))) (ensures (> result 0)) (car xs))",
		"(type BigFx (int x (fx> x 0))) (type RecFx (record (:x BigFx))) (def f ((r RecFx)) -> int (get r ':x))",
		"(def f ((x __xal_t18_ctr)) -> i64 0)",
	}
}

// Wave-T18D programs that MUST extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
func xalStT18KernelNegs() []string {
	pre := xalStT18Prelude()
	return []any{
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
		alCat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"\" ':port 80)))"),
		alCat(pre, "(def bad-ret ((c Config)) -> Config (put c ':port 0))"),
		alCat(pre, "(def bad-hi ((c Config)) -> Config (put c ':port 70000))"),
		alCat(pre, "(def bad-tmo ((c Config)) -> Config (put c ':timeout 0))"),
		alCat(pre, "(def bad-over ((c Config)) -> i64 (ensures (>= result 2)) (get c ':port))"),
		alCat(pre, "(def bad-drop ((c Config)) -> i64 (ensures (>= result 1)) (let ((c2 (put c ':port 0))) (get c2 ':port)))"),
		alCat(pre, "(def use-opn ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port)) (def bad () -> i64 (use-opn (map ':host \"h\" ':port 0 ':extra 1)))"),
		alCat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 (first-p (list 80 0)))"),
		alCat(pre, "(def bad () -> (list Port) (list 0))"),
		alCat(pre, "(def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"),
		alCat(pre, "(def bad ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (>= result 2)) (car xs))"),
		alCat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
		alCat(pre, "(def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (let ((v2 (vec-set v 0 0))) 1))"),
		alCat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (put v 0 0))"),
		alCat(pre, "(def bad () -> (vec Port) (vec 80 0))"),
		alCat(pre, "(def bad ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 2)) (vec-ref v i))"),
		alCat(pre, "(def bad ((m (map str Port))) -> (map str Port) (put m \"a\" 0))"),
		alCat(pre, "(def bad ((m (map str Port))) -> i64 (let ((m2 (put m \"a\" 0))) 1))"),
		alCat(pre, "(def bad () -> (map str Port) (map \"a\" 0))"),
		alCat(pre, "(def bad ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 2)) (get m k))"),
	}
}

// Writes direct Lean negative theorems appended to `code`, returning `(cons jobs keys)`.
// local
// !caps: !fs
func xalStT18WriteDirectNegs(negs any, code string, tmpDir string, i int64, jobs any, keys any) any {
	if (negs == nil) {
		return alCons(reverse(jobs), reverse(keys))
	} else {
		key := alCat("t18_dneg_", alStr(i))
		p := alCat(tmpDir, "/", key, ".lean")
		writeFile(p, xalStT15Insert(code, "T18Test", alHead(negs)))
		return xalStT18WriteDirectNegs(
			alTail(negs),
			code,
			tmpDir,
			alWrap((i + 1)),
			alCons([]any{key, p}, jobs),
			alCons(alCons(key, p), keys),
		)
	}
}

// Checks that every direct Lean negative file fails with a genuine proof refutation.
// local
// !caps: !exec
func xalStT18DnegsRefutedP(leanBin any, tmpDir any, resMap any, keys any, usePre any) any {
	if (keys == nil) {
		return true
	} else {
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, alHead(alHead(keys)), alTail(alHead(keys)), usePre)
		out := alCat(nth(1, ex), "\n", nth(2, ex))
		return alAnd(
			(!(nth(0, ex) == 0)),
			func() any {
				return alAnd(
					alOr(xalStErrKindsOk(out), func() any { return xalStrContainsP(out, "`grind` failed") }),
					func() any {
						return xalStT18DnegsRefutedP(leanBin, tmpDir, resMap, alTail(keys), usePre)
					},
				)
			},
		)
	}
}

// Prepares the Wave-T18D suite: positive theorems, extraction-time rejections, and kernel negatives.
// !caps: !fs
func xalStPrepT18(leanBin any, tmpDir any, usePre any) any {
	negs := xalStT18ExtractNegs()
	allRej := xalStAllRejectedP(negs)
	pres := xalParseLisp(xalStT18PosSrc())
	if (allRej == nil) {
		return []any{alSym("done"), nil, "T18 negative extraction case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alSym("done"), nil, alTail(pres)}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _ := xalTranslateProgramOpts(alTail(pres), "T18Test", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T18 positive suite failed to extract: ", leanCode)}
		} else {
			forms := alTail(pres)
			opnPred := xalStT15PredName("opn", nil, forms)
			p := alCat(tmpDir, "/t18_refine.lean")
			full := xalStT15Insert(leanCode, "T18Test", xalStT18ExtraPosThms(opnPred))
			thms := xalStCountOcc(full, "\ntheorem ", 0, 0)
			hasModel := alAnd(
				xalStrContainsP(leanCode, "theorem first_port_spec"),
				func() any {
					return alAnd(
						xalStrContainsP(leanCode, "theorem cfg_port_spec"),
						func() any {
							return alAnd(
								xalStrContainsP(leanCode, "theorem opn_put_keeps_host_spec"),
								func() any {
									return alAnd(
										xalStrContainsP(leanCode, "aAllList"),
										func() any {
											return alAnd(
												xalStrContainsP(leanCode, "aAllVec"),
												func() any {
													return alAnd(
														xalStrContainsP(leanCode, "aAllPvec"),
														func() any {
															return alAnd(
																xalStrContainsP(leanCode, "aAllMapVals"),
																func() any {
																	return alAnd(
																		xalStrContainsP(leanCode, "aVecSetChecked"),
																		func() any {
																			return alAnd(
																				xalStrContainsP(leanCode, "aMapPutChecked"),
																				func() any {
																					return (!(alTruthy(xalStrContainsP(full, "sorry"))))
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
			kn := func() any {
				writeFile(p, full)
				return xalStPrepNegBatches(xalStT18KernelNegs(), tmpDir, "T18Neg", 0, nil, nil)
			}()
			dn := xalStT18WriteDirectNegs(xalStT18DirectNegs(opnPred), leanCode, tmpDir, 0, nil, nil)
			return []any{
				alSym("run"),
				alCons([]any{"t18_refine", p}, xalAppendFast(alHead(kn), alHead(dn))),
				[]any{p, dcnt, xalProperListLen(negs), hasModel, thms, alTail(kn), alTail(dn)},
			}
		}
	}
}

// Checks the live Lean 4.36.0 results for the Wave-T18D suite.
// !caps: (!io !exec)
func xalStFinishT18(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	name := "t18-refcontainers-records-lean4"
	if alEq(tag, alSym("skip")) {
		return xalStSkip(name)
	} else if alEq(tag, alSym("done")) {
		return xalStReport(name, alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t18_refine", alAt(st, 0), usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, alAt(st, 5), usePre)
		dirOk := xalStT18DnegsRefutedP(leanBin, tmpDir, resMap, alAt(st, 6), usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					alAt(st, 3),
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(noWarn, func() any { return alAnd(kernOk, func() any { return dirOk }) })
							},
						)
					},
				)
			},
		)
		return xalStReport(
			name,
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 theorems=", alStr(alAt(st, 4)), " defuns=", alStr(alAt(st, 1)), " rejected=", alStr(alAt(st, 2)), " kernel_refuted=", alStr(alWrap((xalProperListLen(xalStT18KernelNegs()) + xalProperListLen(alAt(st, 6)))))) }; return alCat("rc=", alStr(rc), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " has_model=", func() any { if alTruthy(alAt(st, 3)) { return "t" }; return "nil" }(), " kern_ok=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " dir_ok=", func() any { if alTruthy(dirOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

