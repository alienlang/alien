// [Alien pure view (go) | 12 fns, 0 structs | 4 effectful]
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

// The Wave-T12 positive program: every construct the SPEC requires proven, including its
// headline closed-singleton-symbol-union `case` and the untouched literal length index.
// local
func xalStT12PosSrc() any {
	return alCat("(type Method (or 'get 'post 'put 'delete))\n", "(def code ((m Method)) -> i64 (ensures (>= result 200))\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(type Ok 'ok)\n", "(def okid ((x Ok)) -> Ok x)\n", "(def mixed ((x (or 'ok str))) -> i64 0)\n", "(def catchall ((m Method)) -> i64 (ensures (>= result 0)) (case m ((get) 1) (t 0)))\n", "(def pairkeys ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get post) 1) (t 2)))\n", "(type Port (i64 pv (and (>= pv 1) (<= pv 65535))))\n", "(type Port2 (i64 pv (>= pv 1) (<= pv 65535)))\n", "(type PrivPort (Port2 q (<= q 1023)))\n", "(type NonEmptyStr (str s (> (string-length s) 0)))\n", "(type NonNeg (i64 n (>= n 0)))\n", "(def clamp1 ((x Port)) -> Port x)\n", "(def clamp2 ((x Port2)) -> Port2 x)\n", "(def privok ((x PrivPort)) -> Port2 x)\n", "(struct Endpoint (host NonEmptyStr) (port Port2))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data Bounds (Range (lo NonNeg) (hi NonNeg)))\n", "(def mkep ((h NonEmptyStr) (p Port2)) -> Endpoint (make-Endpoint h p))\n", "(def epport ((e Endpoint)) -> Port2 (Endpoint-port e))\n", "(def epdown ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))\n", "(def mkiv ((h NonNeg)) -> Interval (make-Interval 0 h))\n", "(def ivhi ((v Interval)) -> i64 (ensures (>= result 0)) (Interval-hi v))\n", "(def setport ((e Endpoint) (p Port2)) -> Endpoint (Endpoint-with-port e p))\n", "(def mkb ((a NonNeg) (b NonNeg)) -> Bounds (Range a b))\n", "(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64))\n", "  -> int (requires (and (>= i 0) (< i (i64-vec-len a))))\n", "  (ensures (= result (i64-vec-ref b i))) (i64-vec-ref b i))\n", "(def (copyv N) ((a (i64-vec N))) -> (i64-vec N) a)\n", "(def (u8at N) ((a (u8-vec N)) (b (u8-vec N)) (i i64)) -> i64\n", "  (requires (and (>= i 0) (< i (u8-vec-len a)))) (ensures (>= result 0)) (u8-vec-ref b i))\n", "(def (fok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(def (f32ok N) ((a (f32-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(type P (i64 p (>= p 1)))\n", "(def pid1 ((x P)) -> i64 (ensures (>= result 1)) x)\n", "(module t12m (export R pid2)\n", "  (type R (i64 r (>= r 1)))\n", "  (def pid2 ((x R)) -> i64 (ensures (>= result 1)) x))\n", "(type MixAl (or 'ok str))\n", "(def mixal ((x MixAl)) -> i64 (fx+ 1 2))\n", "(type Meth2 Method)\n", "(def code2 ((m Meth2)) -> i64 (ensures (>= result 200)) (case m ((get) 200) (t 200)))\n", "(type MyI i64)\n", "(struct Boxed (hi (MyI h (>= h 0))))\n", "(def mkboxed ((h NonNeg)) -> Boxed (make-Boxed h))\n", "(def litv ((a (i64-vec 4)) (i i64)) -> i64 (requires (and (>= i 0) (< i 4))) (i64-vec-ref a i))\n", "(def callsym () -> Ok (okid 'ok))\n", "(def calllit ((y i64)) -> i64 (ensures (>= result 200)) (code 'post))\n", "(def callbr ((y i64)) -> i64 (ensures (>= result 200)) (code (if (fx> y 0) 'get 'delete)))\n", "(type M3 (or 'get 'post 'put))\n", "(def fnarrow1 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow2 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq 'get x) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow3 ((x M3)) -> i64 (ensures (>= result 0)) (if (equal x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow4 ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq x 'get)) (case x ((post) 2) ((put) 3)) 0))\n", "(def fnarrow5 ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))\n", "(def optp1 ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))\n", "(def optp2 ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))\n", "(type Q2 (i64 p (<= p 10)))\n", "(def pqsum ((x P) (y Q2)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))\n", "(type PSub (P p (<= p 10)))\n", "(def psub1 ((x PSub)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)\n", "(def (idveci N) ((v (vec i64 N))) -> (vec i64 N) v)\n", "(def (idveca a N) ((v (vec a N))) -> (vec a N) v)\n", "(def (pickveca a N) ((x (vec a N)) (y (vec a N))) -> (vec a N) y)\n", "(def (idi32 N) ((v (i32-vec N))) -> (i32-vec N) v)\n", "(def (idu8 N) ((v (u8-vec N))) -> (u8-vec N) v)\n", "(def main () -> i64 (ensures (>= result 200)) (calllit 1))\n")
}

// Wave-T12 programs that must FAIL CLOSED at extraction: a construct the model cannot discharge
// is rejected with a clear message, never accepted vacuously.
// local
func xalStT12ExtractNegs() any {
	return []any{
		"(type Method (or 'get 'post 'put)) (def code ((m Method)) -> i64 (case m ((get) 200) ((post) 201)))",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((geet) 201) (t 0)))",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((get) 201) (t 0)))",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get post) 200) ((post) 201) (t 0)))",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m (('get) 200) ((post) 201) (t 0)))",
		"(def code ((m sym)) -> i64 (case m ((get) 200) ((post) 201)))",
		"(type Method (or 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
		"(type Method (or 'get 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
		"(type Bad 'nil)",
		"(type Bad 't)",
		"(type Bad '(a b))",
		"(type Bad '\"s\")",
		"(type Bad '3)",
		"(def f ((v (vec 'ok))) -> i64 0)",
		"(def f ((v (map str 'ok))) -> i64 0)",
		"(def f ((v (? 'ok))) -> i64 0)",
		"(def f ((v (list 'ok))) -> i64 0)",
		"(def copyv ((a (i64-vec N))) -> i64 0)",
		"(def (f N) ((a (vec N N))) -> i64 0)",
		"(def (f N) ((a (f64-vec N))) -> (i64-vec N) a)",
		"(def (f N) ((a i64)) -> (i64-vec N) a)",
		"(def (f N) ((a (i64-vec (i64-vec N)))) -> i64 0)",
		"(def (g N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (h M) ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (g p q))",
		"(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M N2) ((p (i64-vec M)) (q (i64-vec N2))) -> i64 (g p q))",
		"(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def h ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (g p q))",
		"(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M) ((p (i64-vec 4)) (q (i64-vec M))) -> i64 (g p q))",
		"(def f ((x (or 'ok str))) -> i64 (ensures (>= result 0)) (case x ((ok) 1)))",
		"(type NonNeg (i64 n (>= n 0))) (struct Iv (hi NonNeg)) (def bad ((v (vec Iv))) -> i64 (ensures (>= result 0)) (Iv-hi (vec-ref v 0)))",
		"(type Port (i64 p (>= p 1))) (struct Iv (hi (Port p (< p 99)))) (def mk ((x i64)) -> Iv (requires (and (>= x 1) (< x 99))) (make-Iv x))",
		"(type Port (i64 p))",
		"(type A (B b (> b 0))) (type B (A a (> a 0))) (def f ((x A)) -> i64 x)",
		"(type P (P p (> p 0))) (def f ((x P)) -> i64 x)",
		"(struct Ep (host str) (port (i64 p (>= p 1)))) (def bad ((e Ep)) -> any (vec-set e 1 99))",
		"(data Bn (Range (lo (i64 p (>= p 0))) (hi i64))) (def bad ((e Bn)) -> any (vec-set e 1 99))",
		"(type NonNeg (i64 n (>= n 0))) (struct Iv (lo NonNeg)) (def bad ((x i64)) -> Iv (let ((y 1)) (make-Iv y)))",
		"(type Q (i64 p (< p x))) (def bogus ((x Q)) -> i64 (ensures (= result 999)) 0)",
		"(type A2 (i64 p (< p q))) (type B2 (A2 q (> q 0))) (def bogus ((x B2)) -> i64 (ensures (= result 999)) 0)",
		"(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 (ensures (= result 999)) 0)",
		"(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def forge ((n NonNeg)) -> Bounds (let ((n -999)) (Range n n)))",
		"(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge2 ((p Prt)) -> i64 (let ((p 0)) (Ep-port (make-Ep \"ok\" p))))",
		"(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge3 ((e Ep) (p Prt)) -> i64 (let ((p 0)) (Ep-port (Ep-with-port e p))))",
		"(def (bad1 N) ((a (f64-vec N))) -> (f64-vec N) a)",
		"(def (bad2 N) ((a (f64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
		"(def (bad3 N) ((a (i64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
		"(def (bad4 N M) ((a (f64-vec N)) (b (f64-vec M))) -> (f64-vec N) b)",
		"(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (badc M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))",
		"(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def badc2 ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (let ((x p) (y q)) (dot x y)))",
		"(def (dotm N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def badc3 ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (dotm p q))",
		"(type Method (or 'get 'post)) (def f1 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((geet) 201) ((post) 202))))",
		"(type Method (or 'get 'post)) (def f2 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((get) 201) ((post) 202))))",
		"(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2))",
		"(def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2))",
		"(def (h N) ((a (i64-vec N))) -> N a)",
		"(def f ((x (or 'get 'get))) -> i64 0)",
		"(def f ((x (or 'ok 'ok str))) -> i64 0)",
		"(struct S (m (or 'get 'get)))",
		"(def f ((x (or 'get 'GET))) -> i64 0)",
		"(def f ((v (vec (or 'get 'post)))) -> i64 0)",
		"(def f ((v (? (or 'get 'post)))) -> i64 0)",
		"(def f ((v (map str (or 'get 'post)))) -> i64 0)",
		"(def f ((x (or (or 'get 'post) 'put))) -> i64 0)",
		"(def f ((x (or (or 'get 'post) 'get))) -> i64 0)",
		"(def f ((xs (list (i64 p (> p 0))))) -> i64 (ensures (> result 0)) 1)",
		"(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
		"(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
		"(type P (P p (> p 0)))",
		"(type Prt (i64 pv (>= pv 1))) (struct Ep (port Prt)) (def bad ((e Ep)) -> any (put e 0 99))",
		"(def (oobx N) ((a (i64-vec N)) (i i64)) -> int (requires (>= i 0)) (i64-vec-ref a i))",
		"(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
		"(def badoptbool ((x i64)) -> (? bool) (ensures (not (null result))) (> x 5))",
	}
}

// Wave-T12 programs that must extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
func xalStT12KernelNegs() any {
	return []any{
		"(type Method (or 'get 'post 'put 'delete)) (def code ((m Method)) -> i64 (ensures (>= result 205)) (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))",
		"(type Ok 'ok) (def bad ((x Ok)) -> i64 (ensures (= result 1)) 0)",
		"(type Method (or 'get 'post)) (def bad ((m Method)) -> i64 (ensures (>= result 2)) (case m ((get) 1) (t 3)))",
		"(type Port2 (i64 p (>= p 1) (<= p 65535))) (def bad ((x Port2)) -> i64 (ensures (>= result 2)) x)",
		"(type Port2 (i64 p (>= p 1) (<= p 65535))) (type PrivPort (Port2 q (<= q 1023))) (def bad ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)",
		"(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad () -> Endpoint (make-Endpoint \"ok\" 0))",
		"(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def bad () -> Interval (make-Interval 0 -1))",
		"(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def bad () -> Bounds (Range 0 -1))",
		"(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))",
		"(def (oob N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len a)))) (ensures (= result 0)) (i64-vec-ref b i))",
		"(def (cpv N) ((a (i64-vec N)) (b (i64-vec N))) -> (i64-vec N) (ensures (= (i64-vec-len result) 7)) b)",
		"(def (cpv2 N) ((a (i64-vec N))) -> (i64-vec N) (ensures (> (i64-vec-len result) (i64-vec-len a))) a)",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code 'delete))",
		"(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code (if (fx> y 0) 'get 'delete)))",
		"(type Ok 'ok) (def okid ((x Ok)) -> Ok x) (def bad () -> Ok (okid 'nope))",
		"(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (ensures (>= result 3)) (if (eq x 'get) 3 (case x ((post) 2) ((put) 3))))",
		"(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def badop ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))",
		"(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bador ((x i64)) -> (? Port) x)",
		"(def (badvec N M) ((a (vec i64 N)) (b (vec i64 M))) -> (vec i64 N) b)",
		"(def (badi32 N M) ((a (i32-vec N)) (b (i32-vec M))) -> (i32-vec N) b)",
		"(def (badu8 N M) ((a (u8-vec N)) (b (u8-vec M))) -> (u8-vec N) b)",
	}
}

// Prepares the Wave-T12 suite: the positive file, the fail-closed rejections, and the programs
// whose deliberately false contracts the live kernel must refute.
// local
// !caps: !fs
func xalStPrepT12(leanBin any, tmpDir any, usePre any) any {
	negs := xalStT12ExtractNegs()
	allRej := xalStAllRejectedP(negs)
	rejCnt := xalProperListLen(negs)
	pres := xalParseLisp(xalStT12PosSrc())
	if (allRej == nil) {
		return []any{alSym("done"), nil, "T12 negative extraction case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alSym("done"), nil, alTail(pres)}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _ := xalTranslateProgramOpts(alTail(pres), "T12TypesTest", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T12 positive suite failed to extract: ", leanCode)}
		} else {
			p := alCat(tmpDir, "/t12_types.lean")
			thms := xalStCountOcc(leanCode, "\ntheorem ", 0, 0)
			hasModel := alAnd(
				xalStrContainsP(leanCode, "theorem code_spec"),
				func() any {
					return alAnd(
						xalStrContainsP(leanCode, "__xal_var_m = (AVal.sym \"delete\")"),
						func() any {
							return alAnd(
								xalStrContainsP(leanCode, "__xal_var_m = (AVal.sym \"put\")"),
								func() any {
									return alAnd(
										xalStrContainsP(leanCode, "theorem okid_spec"),
										func() any {
											return alAnd(
												xalStrContainsP(leanCode, "theorem catchall_spec"),
												func() any {
													return alAnd(
														xalStrContainsP(leanCode, "theorem pairkeys_spec"),
														func() any {
															return alAnd(
																xalStrContainsP(leanCode, "theorem clamp1_spec"),
																func() any {
																	return alAnd(
																		xalStrContainsP(leanCode, "theorem clamp2_spec"),
																		func() any {
																			return alAnd(
																				xalStrContainsP(leanCode, "theorem privok_spec"),
																				func() any {
																					return alAnd(
																						xalStrContainsP(leanCode, "theorem mkep_spec"),
																						func() any {
																							return alAnd(
																								xalStrContainsP(leanCode, "theorem epport_spec"),
																								func() any {
																									return alAnd(
																										xalStrContainsP(leanCode, "theorem epdown_spec"),
																										func() any {
																											return alAnd(
																												xalStrContainsP(leanCode, "theorem mkiv_spec"),
																												func() any {
																													return alAnd(
																														xalStrContainsP(leanCode, "theorem ivhi_spec"),
																														func() any {
																															return alAnd(
																																xalStrContainsP(leanCode, "theorem setport_spec"),
																																func() any {
																																	return alAnd(
																																		xalStrContainsP(leanCode, "theorem mkb_spec"),
																																		func() any {
																																			return alAnd(
																																				xalStrContainsP(leanCode, "theorem at2_spec"),
																																				func() any {
																																					return alAnd(
																																						xalStrContainsP(leanCode, "theorem pid1_spec"),
																																						func() any {
																																							return alAnd(
																																								xalStrContainsP(leanCode, "theorem t12m_pid2_spec"),
																																								func() any {
																																									return alAnd(
																																										xalStrContainsP(leanCode, "def mixal "),
																																										func() any {
																																											return alAnd(
																																												xalStrContainsP(leanCode, "theorem code2_spec"),
																																												func() any {
																																													return alAnd(
																																														xalStrContainsP(leanCode, "theorem mkboxed_spec"),
																																														func() any {
																																															return alAnd(
																																																xalStrContainsP(leanCode, "theorem copyv_spec"),
																																																func() any {
																																																	return alAnd(
																																																		xalStrContainsP(leanCode, "theorem u8at_spec"),
																																																		func() any {
																																																			return alAnd(
																																																				xalStrContainsP(leanCode, "theorem fok_spec"),
																																																				func() any {
																																																					return alAnd(
																																																						xalStrContainsP(leanCode, "theorem f32ok_spec"),
																																																						func() any {
																																																							return alAnd(
																																																								xalStrContainsP(leanCode, "theorem callsym_spec"),
																																																								func() any {
																																																									return alAnd(
																																																										xalStrContainsP(leanCode, "theorem calllit_spec"),
																																																										func() any {
																																																											return alAnd(
																																																												xalStrContainsP(leanCode, "theorem callbr_spec"),
																																																												func() any {
																																																													return alAnd(
																																																														xalStrContainsP(leanCode, "theorem main_spec"),
																																																														func() any {
																																																															return alAnd(
																																																																xalStrContainsP(leanCode, "(okid_typed (AVal.sym \"ok\"))"),
																																																																func() any {
																																																																	return alAnd(
																																																																		xalStrContainsP(leanCode, "(code_typed (AVal.sym \"post\"))"),
																																																																		func() any {
																																																																			return xalStrContainsP(leanCode, "def litv_typed")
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
			noFalseKey := (!(alTruthy(xalStrContainsP(leanCode, "inductive Method"))))
			noSorrySrc := (!(alTruthy(xalStrContainsP(leanCode, "sorry"))))
			nr := func() any {
				writeFile(p, leanCode)
				return xalStPrepNegBatches(xalStT12KernelNegs(), tmpDir, "T12Neg", 0, nil, nil)
			}()
			return []any{
				alSym("run"),
				alCons([]any{"t12_types", p}, alHead(nr)),
				[]any{p, dcnt, rejCnt, noSorrySrc, hasModel, thms, alTail(nr), noFalseKey},
			}
		}
	}
}

// Checks the live Lean 4.36.0 results for the Wave-T12 suite: singleton symbol unions, polymorphic
// length-indexed vectors and refinement invariants proved with 0 sorry and 0 warnings, every
// fail-closed case rejected at extraction, and every false contract refuted by the kernel.
// local
// !caps: (!io !exec)
func xalStFinishT12(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t12-symunion-vlen-refine-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t12-symunion-vlen-refine-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		p := alAt(st, 0)
		dcnt := alAt(st, 1)
		rejCnt := alAt(st, 2)
		noSorrySrc := alAt(st, 3)
		hasModel := alAt(st, 4)
		thms := alAt(st, 5)
		nkeys := alAt(st, 6)
		noFalseKey := alAt(st, 7)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t12_types", p, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(
									noWarn,
									func() any {
										return alAnd(hasModel, func() any { return alAnd(noFalseKey, func() any { return kernOk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"t12-symunion-vlen-refine-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 theorems=", alStr(thms), " defuns=", alStr(dcnt), " rejected=", alStr(rejCnt), " kernel_refuted=", alStr(xalProperListLen(xalStT12KernelNegs()))) }; return alCat("rc=", alStr(rc), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " has_model=", func() any { if alTruthy(hasModel) { return "t" }; return "nil" }(), " no_false_key=", func() any { if alTruthy(noFalseKey) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Shared declarations of the Wave-T14 programs: a refined alias, a closed symbol union, a refined
// string alias, and a generic two-variant result type.
// local
func xalStT14Prelude() string {
	return alCat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type Verb (or 'get 'post))\n", "(data (Result a e) (Good (val a)) (Bad (err e)))\n", "(def verb-code ((v Verb)) -> i64 (case v ((get) 1) ((post) 2)))\n")
}

// The Wave-T14 positive program: refined-alias, inline, string and symbol-union payloads, wildcard,
// nested, generic, constructor-built and module-qualified binders, all proved from the ADT model.
// local
func xalStT14PosSrc() string {
	return alCat(xalStT14Prelude(), "(type NE (str s (> (string-length s) 0)))\n", "(data Res (Err (v Verb)))\n", "(def rc ((r Res)) -> i64 (match r ((Err v) (verb-code v))))\n", "(data Ep (Tcp (port Port)) (No))\n", "(def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))\n", "(def plret ((e Ep)) -> Port (match e ((Tcp p) p) ((No) 80)))\n", "(def plw ((e Ep)) -> i64 (ensures (>= result 0)) (match e ((Tcp _) 1) ((No) 0)))\n", "(data Iv (R (lo i64) (hi (i64 h (>= h 0)))))\n", "(def ivm ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) b)))\n", "(data Span (SpanRange (lo Port) (hi Port)))\n", "(def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((SpanRange lo hi) lo)))\n", "(data Wrapped (Wrap (inner Span)))\n", "(def nested-port ((w Wrapped)) -> i64 (ensures (>= result 1)) (match w ((Wrap (SpanRange _ p)) p)))\n", "(def mkw ((a Port) (b Port)) -> Wrapped (Wrap (SpanRange a b)))\n", "(def usemk () -> i64 (ensures (>= result 1)) (match (mkw 80 443) ((Wrap (SpanRange a _)) a)))\n", "(data Hst (Host (hn NE)))\n", "(def hl ((x Hst)) -> i64 (ensures (>= result 1)) (match x ((Host h) (string-length h))))\n", "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))\n", "(def generic-verb ((r (Result i64 Verb))) -> i64 (match r ((Good _) 2) ((Bad v) (verb-code v))))\n", "(def make-generic ((p Port)) -> (Result Port str) (Good p))\n", "(def rebuild ((e Ep)) -> (Result Port str) (match e ((Tcp p) (Good p)) ((No) (Bad \"none\"))))\n", "(def epeq ((a Ep) (b Ep)) -> i64 (if (equal a b) 1 0))\n", "(module t14m (export MCap MYes MNo inside)\n", "  (type InPort (i64 p (>= p 1)))\n", "  (data MCap (MYes (port InPort)) (MNo))\n", "  (def inside ((r MCap)) -> i64 (ensures (>= result 1)) (match r ((MYes p) p) ((MNo) 1))))\n", "(module t14n (import t14m) (export outside)\n", "  (def outside ((r t14m/MCap)) -> i64 (ensures (>= result 1))\n", "    (match r ((t14m/MYes p) p) ((t14m/MNo) 1))))\n")
}

// Wave-T14 programs that must FAIL CLOSED at extraction: a forged proof marker, an untyped
// scrutinee, a forged value cast from `any`, an untyped caller, a refined container element, the unextracted
// construction paths (C1 top-level calls, C2 untyped or effectful forgery), and the merge-review triggers
// (tparam-shadowed symbol union, generic constructors, refined structs and calls at top level, `:after`, `vec-set`).
// local
func xalStT14ExtractNegs() []string {
	pre := xalStT14Prelude()
	ep := "(data Ep (Tcp (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))"
	gp := "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))"
	return []any{
		alCat(pre, gp, " (generic-port (Good (- 0 5)))"),
		alCat(pre, ep, " (pl (Tcp (- 0 5)))"),
		alCat(pre, ep, " (Tcp (- 0 5))"),
		alCat(pre, ep, " (def- forge () (Tcp (- 0 5))) (def use () -> i64 (ensures (>= result 1)) (pl (forge)))"),
		alCat(pre, ep, " (def- forge () (Tcp (- 0 5))) (pl (forge))"),
		alCat(pre, ep, " (def- forge () !io (pl (Tcp (- 0 5))))"),
		alCat(pre, "(struct S (r (Result Port str))) (def- mk () (make-S (Good (- 0 5))))"),
		alCat(pre, "(struct S (r (Result Port str)))", " (def g ((s S)) -> i64 (ensures (>= result 1)) (match (S-r s) ((Good p) p) ((Bad _) 1)))", " (g (make-S (Good (- 0 5))))"),
		"(type a (or 'get 'post)) (data (G a) (Mk (v a))) (def use ((g (G sym))) -> i64 (ensures (<= result 2)) (match g ((Mk v) (case v ((get) 1) ((post) 2) (else 99)))))",
		alCat(pre, gp, " (def mkbad () -> (Result Port str) (let ((v (vec (- 0 5)))) (Good (vec-ref v 0))))"),
		alCat(pre, gp, " (def (wrap a) ((x a)) -> (Result a str) (Good x)) (def mkbad () -> (Result Port str) (wrap (- 0 5)))"),
		alCat(pre, gp, " (def- forge () (Good (- 0 5)))"),
		alCat(pre, gp, " (Good (- 0 5))"),
		alCat(pre, "(struct Box (port Port)) (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (make-Box (- 0 5)))"),
		alCat(pre, "(struct Box (port Port)) (def ok-box () -> Box (make-Box 80))", " (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (Box-with-port (ok-box) (- 0 5)))"),
		alCat(pre, "(def pq ((p Port)) -> i64 (ensures (>= result 1)) p) (pq (- 0 5))"),
		alCat(pre, ep, " (def main () -> i64 (!io !actors) (recv-match ('never 0) ((:after (progn (print (pl (Tcp (- 0 5)))) 0)) 0)))"),
		alCat(pre, ep, " (def- tamper (e) (vec-set e 1 (- 0 5)))"),
		alCat(pre, "(def pick ((v (vec (Result Port str)))) -> (Result Port str) (vec-ref v 0))"),
		"(data D (A (x (__xat_match_field i64 q (>= q 1))))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((A x) x)))",
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def f ((e any)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) (_ 1)))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def- cast ((v any)) -> Ep v)", " (def f ((x any)) -> i64 (ensures (>= result 1)) (match (cast x) ((Tcp p) p) ((No) 1)))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def g ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))", " (def- cast ((v any)) -> Ep v) (def f ((x any)) -> i64 (g (cast x)))"),
		alCat(pre, "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
		alCat(pre, "(def g ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))", " (def h ((x any)) -> i64 (g x))"),
	}
}

// Wave-T14 programs that must extract and then be REFUTED by the live kernel: a binder proves
// exactly its own variant's invariant, never another variant's, a plain field's or a shadow's.
// local
func xalStT14KernelNegs() []string {
	pre := xalStT14Prelude()
	return []any{
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 99999)) (match e ((Tcp p) p) ((No) 1)))"),
		"(data Ep (Tcp (port i64)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))",
		alCat(pre, "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((B x) x) ((A x) x)))"),
		alCat(pre, "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((or (A x) (B x)) x)))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) (let ((p (- 0 5))) p)) ((No) 1)))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((a i64)) -> Ep (Tcp a))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> Port (match e ((Tcp p) (- p 1)) ((No) 80)))"),
		alCat(pre, "(def wrong ((r (Result i64 str))) -> i64 (ensures (>= result 1)) (match r ((Good v) v) ((Bad _) 1)))"),
		alCat(pre, "(def wrong ((p i64)) -> (Result Port str) (Good p))"),
		alCat(pre, "(def wrong ((r (Result i64 Verb))) -> i64 (ensures (>= result 2)) (match r ((Good _) 2) ((Bad v) (verb-code v))))"),
		alCat(pre, "(data Res (Err (v Verb))) (def wrong () -> Res (Err 'delete))"),
		alCat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong () -> Ep (let ((e (Tcp (- 0 5)))) e))"),
		alCat(pre, "(struct S (r (Result Port str))) (def wrong () -> S (make-S (Good (- 0 5))))"),
		"(type a (i64 p (>= p 100))) (data (G a) (Mk (v a))) (def wrong ((g (G i64))) -> i64 (ensures (>= result 100)) (match g ((Mk v) v)))",
		"(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def wrong ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) a)))",
	}
}

// The extracted model must show the proof-carrying representation and every expected theorem.
// local
func xalStT14ModelP(leanCode string) bool {
	return xalListAllP(
		func(s any) any {
			return xalStrContainsP(leanCode, s)
		},
		[]any{
			"(Subtype (α := Int) (fun __xal_var_p => (__xal_var_p ≥ 1 ∧ __xal_var_p ≤ 65535)))",
			"(Subtype (α := AVal)",
			"_h_t14__xal_var_p⟩",
			"def rc_typed",
			"theorem pl_spec",
			"theorem plret_spec",
			"theorem plw_spec",
			"theorem ivm_spec",
			"theorem plo_spec",
			"theorem nested_port_spec",
			"theorem mkw_spec",
			"theorem usemk_spec",
			"theorem hl_spec",
			"theorem generic_port_spec",
			"def generic_verb_typed",
			"def make_generic_typed",
			"def rebuild_typed",
			"theorem t14m_inside_spec",
			"theorem t14n_outside_spec",
		},
	)
}

// Prepares the Wave-T14 suite: the positive file, the fail-closed rejections and the kernel negatives.
// local
// !caps: !fs
func xalStPrepT14(leanBin any, tmpDir any, usePre any) any {
	negs := xalStT14ExtractNegs()
	pres := xalParseLisp(xalStT14PosSrc())
	if (xalStAllRejectedP(negs) == nil) {
		return []any{alSym("done"), nil, "T14 negative extraction case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alSym("done"), nil, alTail(pres)}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _ := xalTranslateProgramOpts(alTail(pres), "T14MatchTest", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T14 positive suite failed to extract: ", leanCode)}
		} else {
			p := alCat(tmpDir, "/t14_match.lean")
			thms := xalStCountOcc(leanCode, "\ntheorem ", 0, 0)
			good := alAnd(
				xalStT14ModelP(leanCode),
				func() any {
					return (!(alTruthy(xalStrContainsP(leanCode, "sorry"))))
				},
			)
			nr := func() any {
				writeFile(p, leanCode)
				return xalStPrepNegBatches(xalStT14KernelNegs(), tmpDir, "T14Neg", 0, nil, nil)
			}()
			return []any{
				alSym("run"),
				alCons([]any{"t14_match", p}, alHead(nr)),
				[]any{p, dcnt, xalProperListLen(negs), good, thms, alTail(nr)},
			}
		}
	}
}

// Checks the live Lean results for the Wave-T14 suite: 0 sorry, 0 warnings, standard axioms only,
// every fail-closed case rejected at extraction and every false claim refuted by the kernel.
// local
// !caps: (!io !exec)
func xalStFinishT14(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	name := "t14-match-binders-lean4"
	if alEq(tag, alSym("skip")) {
		return xalStSkip(name)
	} else if alEq(tag, alSym("done")) {
		return xalStReport(name, alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t14_match", alAt(st, 0), usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noWarn := xalStNoWarnP(out, err)
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, alAt(st, 5), usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					alAt(st, 3),
					func() any {
						return alAnd(
							xalStNoSorryAxP(out, err),
							func() any {
								return alAnd(noWarn, func() any { return kernOk })
							},
						)
					},
				)
			},
		)
		return xalStReport(
			name,
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 theorems=", alStr(alAt(st, 4)), " defuns=", alStr(alAt(st, 1)), " rejected=", alStr(alAt(st, 2)), " kernel_refuted=", alStr(xalProperListLen(xalStT14KernelNegs()))) }; return alCat("rc=", alStr(rc), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " model=", func() any { if alTruthy(alAt(st, 3)) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

