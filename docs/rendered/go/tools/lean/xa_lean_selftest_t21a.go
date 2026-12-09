// [Alien pure view (go) | 16 fns, 0 structs | 5 effectful]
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

// Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
// nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
// local
func xalStT21aPosSrc() string {
	return alCat("(newtype UserId i64)\n", "(newtype OrderId i64)\n", "(newtype Meters f64)\n", "(newtype Price f64 amount)\n", "(newtype Name str)\n", "(newtype (Tagged a) a)\n", "(struct User (u i64))\n", "(newtype (Id a) i64)\n", "(newtype A i64)\n", "(newtype B A)\n", "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(struct Server (port Port))\n", "(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(newtype Flag bool)\n", "(data Ep (Tcp (p Port)) (Udp (n i64)))\n", "(struct carid (val (__xa_ntbase i64)))\n", "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n", "(trait (Tag a) (tag-num ((x a)) -> i64))\n", "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n", "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n", "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n", "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n", "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n", "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n", "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n", "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n", "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n", "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n", "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n", "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n", "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n", "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n", "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n", "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n", "(def mk-ep ((p Port)) -> Ep (Tcp p))\n", "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n", "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n", "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n", "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n", "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n", "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n", "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n", "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n", "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n", "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n", "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n", "  (if (< x 0) nil (make-userid x)))\n", "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n", "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n", "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n", "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n")
}

// Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
// operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
// nullable return or inside an equality.
// local
func xalStT24Knegs() any {
	nts := "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n"
	return []any{
		[]any{
			"t24_kneg_eq",
			"T24KNegEq",
			alCat(nts, "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n"),
		},
		[]any{
			"t24_kneg_eq_mk",
			"T24KNegEqMk",
			alCat(nts, "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n"),
		},
		[]any{
			"t24_kneg_pred",
			"T24KNegPred",
			alCat(nts, "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n"),
		},
		[]any{
			"t24_kneg_opt",
			"T24KNegOpt",
			alCat(nts, "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n"),
		},
		[]any{
			"t24_kneg_opt_port",
			"T24KNegOptPort",
			alCat(nts, "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n"),
		},
		[]any{
			"t24_kneg_eq_port",
			"T24KNegEqPort",
			alCat(nts, "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n"),
		},
		[]any{
			"t24_kneg_pred_req",
			"T24KNegPredReq",
			alCat(nts, "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n"),
		},
		[]any{
			"t24_kneg_opt_port_inv",
			"T24KNegOptPortInv",
			alCat(nts, "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n"),
		},
		[]any{
			"t24_kneg_chain_eq",
			"T24KNegChainEq",
			alCat(nts, "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n"),
		},
	}
}

// Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows).
// local
func xalStT21aModSrc() string {
	return alCat("(module acct (export UserId make-userid userid-val Port make-port port-val)\n", "  (newtype UserId i64)\n", "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n", "(import acct)\n", "(newtype Buf !i64-vec)\n", "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n", "(newtype Ids i64-vec)\n", "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n", "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n")
}

// Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation.
// local
func xalStT21aKnegZero() string {
	return alCat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def bad () -> Port (make-port 0))\n")
}

// Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range.
// local
func xalStT21aKnegUnref() string {
	return alCat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n")
}

// Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
// always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
// local
func xalStT21aKnegForgeAny() string {
	return alCat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(law forge-any (x) (>= (port-val x) 1) t)\n")
}

// Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`.
// local
func xalStT21aKnegWrapP() string {
	return alCat("(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(law bad-wrap (x) (wrap-p x) t)\n")
}

// Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`.
// local
func xalStT21aKnegFlagP() string {
	return alCat("(newtype Flag bool)\n", "(law bad-flag (x) (flag-p x) t)\n")
}

// Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics.
// local
func xalStT21aExtractNegs() any {
	port := "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n"
	return []any{
		[]any{
			alCat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
			"cannot extract contract for forge",
		},
		[]any{
			alCat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (use-port x))\n"),
			"untyped function 'forge' calls or references 'use-port'",
		},
		[]any{
			alCat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge (x) (use-port x))\n"),
			"untyped function 'forge' calls or references 'use-port'",
		},
		[]any{"(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"},
		[]any{"(newtype or i64)\n", "newtype: invalid type name"},
		[]any{"(newtype (Box tuple) (list tuple))\n", "newtype: invalid type parameter"},
		[]any{"(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"},
		[]any{"(newtype Bad !nil)\n", "newtype: invalid base type"},
		[]any{"(newtype Bad i64 p)\n", "newtype: invalid field name"},
		[]any{"(newtype Bad i64 _)\n", "newtype: invalid field name"},
		[]any{"(newtype A B) (newtype B A)\n", "newtype: cyclic newtype definition"},
		[]any{"(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"},
		[]any{
			alCat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
			"cannot extract contract for f",
		},
		[]any{
			alCat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
			"cannot extract contract for f",
		},
		[]any{
			alCat("(newtype Flag bool)\n", "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
			"cannot extract contract for f",
		},
	}
}

// Checks every extraction-time negative case, returning `(cons ok count-or-detail)`.
// local
func xalStT21aChkNegs(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		c := alHead(cases)
		src := alAt(c, 0)
		want := alAt(c, 1)
		pr := xalParseLisp(src)
		if (alHead(pr) == nil) {
			return alCons(nil, alCat("parse failed on negative: ", alTail(pr)))
		} else {
			ok, msg, _, _ := xalTranslateProgramOpts(alTail(pr), "T21aNeg", nil)
			if alTruthy(ok) {
				return alCons(nil, alCat("accepted negative case: ", src))
			} else if (!(alTruthy(xalStrContainsP(msg, want)))) {
				return alCons(nil, alCat("wrong diagnostic (", msg, ") expected (", want, ")"))
			} else {
				return xalStT21aChkNegs(alTail(cases), alWrap((n + 1)))
			}
		}
	}
}

// Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
// erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
// local
func xalStT21aModelOkP(c1 string, c2 string) bool {
	return ((!(alTruthy(xalStrContainsP(c1, "sorry")))) &&
		(!(alTruthy(xalStrContainsP(c2, "sorry")))) &&
		alTruthy(xalStrContainsP(c1, "structure Userid where\n  val : Int")) &&
		alTruthy(xalStrContainsP(c1, "structure Port where\n  val : Int")) &&
		alTruthy(xalStrContainsP(c1, "structure Meters where\n  val : Float")) &&
		alTruthy(xalStrContainsP(c1, "structure Name where\n  val : List UInt8")) &&
		alTruthy(xalStrContainsP(c1, "structure Id (a : Type) where\n  val : Int")) &&
		(!(alTruthy(xalStrContainsP(c1, "__struct_userid")))) &&
		(!(alTruthy(xalStrContainsP(c1, "__struct_port")))) &&
		(!(alTruthy(xalStrContainsP(c1, "__struct_meters")))) &&
		(!(alTruthy(xalStrContainsP(c1, "AVal.rawStruct 0 \"__struct_userid\"")))) &&
		alTruthy(xalStrContainsP(
			c1,
			"def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil",
		)) &&
		alTruthy(xalStrContainsP(
			c1,
			"def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil",
		)) &&
		alTruthy(xalStrContainsP(c1, "theorem rt_uid_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem use_port_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem srv_port_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem ep_ok_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem tag_u_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem eq_uid_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem eq_name_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem uid_p_ok_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem opt_uid_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem mk_opt_uid_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem eq_b_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem opt_port_spec")) &&
		alTruthy(xalStrContainsP(c1, "theorem uid_p_req_spec")) &&
		alTruthy(xalStrContainsP(c2, "theorem ok_mod_spec")) &&
		alTruthy(xalStrContainsP(c2, "theorem ok_mport_spec")) &&
		alTruthy(xalStrContainsP(c2, "theorem peek_buf_spec")) &&
		alTruthy(xalStrContainsP(c2, "theorem peek_ids_spec")))
}

// Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`.
// local
// !caps: !fs
func xalStT21aPrepKneg(key string, modName string, src string, tmpDir string, usePre any) any {
	pr := xalParseLisp(src)
	if (alHead(pr) == nil) {
		return alCons(nil, alCat("T21A ", key, " failed to parse"))
	} else {
		ok, code, _, _ := xalTranslateProgramOpts(alTail(pr), modName, usePre)
		if (ok == nil) {
			return alCons(nil, alCat("T21A ", key, " failed to extract: ", code))
		} else {
			fp := alCat(tmpDir, "/", key, ".lean")
			writeFile(fp, code)
			return alCons(true, []any{key, fp})
		}
	}
}

// Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`.
// local
// !caps: !fs
func xalStT21aPrepKnegs(specs any, tmpDir string, usePre any, acc any) any {
	if (specs == nil) {
		return alCons(true, reverse(acc))
	} else {
		sp := alHead(specs)
		r := xalStT21aPrepKneg(nth(0, sp), nth(1, sp), nth(2, sp), tmpDir, usePre)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalStT21aPrepKnegs(alTail(specs), tmpDir, usePre, alCons(alTail(r), acc))
		}
	}
}

// Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
// returning `(cons ok count-or-detail)`.
// local
// !caps: (!io !exec)
func xalStT21aChkKnegs(jobs any, leanBin any, tmpDir any, resMap any, usePre any, n int64) any {
	if (jobs == nil) {
		return alCons(true, n)
	} else {
		j := alHead(jobs)
		e := xalStGetLeanRes(leanBin, tmpDir, resMap, nth(0, j), nth(1, j), usePre)
		out := alCat(nth(1, e), "\n", nth(2, e))
		if ((!(nth(0, e) == 0)) &&
			(alTruthy(xalStrContainsP(out, "unsolved goals")) ||
				alTruthy(xalStrContainsP(out, "could not synthesize default value")))) {
			return xalStT21aChkKnegs(alTail(jobs), leanBin, tmpDir, resMap, usePre, alWrap((n + 1)))
		} else {
			return alCons(nil, alCat(nth(0, j), " rc=", alStr(nth(0, e)), " out=", out))
		}
	}
}

// Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives.
// !caps: !fs
func xalStPrepT21a(leanBin any, tmpDir any, usePre any) any {
	nr := xalStT21aChkNegs(xalStT21aExtractNegs(), 0)
	if (alHead(nr) == nil) {
		return []any{alSym("done"), nil, alCat("T21A negative extraction failed: ", alTail(nr))}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		p1 := xalParseLisp(xalStT21aPosSrc())
		p2 := xalParseLisp(xalStT21aModSrc())
		if ((alHead(p1) == nil) || (alHead(p2) == nil)) {
			return []any{alSym("done"), nil, "T21A positive source failed to parse"}
		} else {
			ok1, c1, dc1, _ := xalTranslateProgramOpts(alTail(p1), "T21aPos", usePre)
			ok2, c2, _, _ := xalTranslateProgramOpts(alTail(p2), "T21aMod", usePre)
			if (ok1 == nil) {
				return []any{alSym("done"), nil, alCat("T21A positive failed to extract: ", c1)}
			} else if (ok2 == nil) {
				return []any{alSym("done"), nil, alCat("T21A module positive failed to extract: ", c2)}
			} else {
				kr := xalStT21aPrepKnegs(
					alCons([]any{"t21a_kneg_zero", "T21aKNegZero", xalStT21aKnegZero()}, alCons([]any{"t21a_kneg_unref", "T21aKNegUnref", xalStT21aKnegUnref()}, alCons([]any{"t21a_kneg_forge_any", "T21aKNegForgeAny", xalStT21aKnegForgeAny()}, alCons([]any{"t21a_kneg_wrap_p", "T21aKNegWrapP", xalStT21aKnegWrapP()}, alCons([]any{"t21a_kneg_flag_p", "T21aKNegFlagP", xalStT21aKnegFlagP()}, xalStT24Knegs()))))),
					tmpDir,
					usePre,
					nil,
				)
				if (alHead(kr) == nil) {
					return []any{alSym("done"), nil, alTail(kr)}
				} else {
					f1 := alCat(tmpDir, "/t21a_pos.lean")
					f2 := alCat(tmpDir, "/t21a_mod.lean")
					mok := xalStT21aModelOkP(c1, c2)
					writeFile(f1, c1)
					writeFile(f2, c2)
					return []any{
						alSym("run"),
						alCons([]any{"t21a_pos", f1}, alCons([]any{"t21a_mod", f2}, alTail(kr))),
						[]any{f1, f2, alTail(kr), dc1, alTail(nr), mok},
					}
				}
			}
		}
	}
}

// Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted).
// !caps: (!io !exec)
func xalStFinishT21a(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t21a-newtypes-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t21a-newtypes-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		e1 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t21a_pos", alAt(st, 0), usePre)
		e2 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t21a_mod", alAt(st, 1), usePre)
		ok1 := alAnd(
			(nth(0, e1) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, e1), nth(2, e1)),
					func() any {
						return xalStNoWarnP(nth(1, e1), nth(2, e1))
					},
				)
			},
		)
		ok2 := alAnd(
			(nth(0, e2) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, e2), nth(2, e2)),
					func() any {
						return xalStNoWarnP(nth(1, e2), nth(2, e2))
					},
				)
			},
		)
		kr := xalStT21aChkKnegs(alAt(st, 2), leanBin, tmpDir, resMap, usePre, 0)
		pass := alAnd(
			alAt(st, 5),
			func() any {
				return alAnd(ok1, func() any { return alAnd(ok2, func() any { return alHead(kr) }) })
			},
		)
		return xalStReport(
			"t21a-newtypes-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 defuns=", alStr(alAt(st, 3)), " extract_rej=", alStr(alAt(st, 4)), " kernel_refuted=", alStr(alTail(kr)), "/", alStr(alTail(kr))) }; return alCat("mok=", func() any { if alTruthy(alAt(st, 5)) { return "t" }; return "nil" }(), " ok1=", func() any { if alTruthy(ok1) { return "t" }; return "nil" }(), " rc1=", alStr(nth(0, e1)), " err1=", nth(2, e1), " ok2=", func() any { if alTruthy(ok2) { return "t" }; return "nil" }(), " rc2=", alStr(nth(0, e2)), " err2=", nth(2, e2), " kneg=", func() any { if alTruthy(alHead(kr)) { return "ok" }; return alStr(alTail(kr)) }()) }(),
		)
	}
}

