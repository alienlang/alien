// [Alien pure view (go) | 17 fns, 0 structs | 5 effectful]
// effects: sys-exec=6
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Skip a double-quoted string literal in Swift/Kotlin source, handling backslash escapes.
// local
func xarStSkSkipStr(s string, i int64, n int64) int64 {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == 92) {
		return xarStSkSkipStr(s, alWrap((i + 2)), n)
	} else if (alAt(s, i) == 34) {
		return alWrap((i + 1))
	} else {
		return xarStSkSkipStr(s, alWrap((i + 1)), n)
	}
}

// Skip a backtick-quoted Swift/Kotlin identifier, returning -1 if unterminated.
// local
func xarStSkSkipBt(s string, i int64, n int64) int64 {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == 96) {
		return alWrap((i + 1))
	} else if (alAt(s, i) == 10) {
		return -1
	} else {
		return xarStSkSkipBt(s, alWrap((i + 1)), n)
	}
}

// Skip a nestable `/* ... */` block comment in Swift/Kotlin, returning -1 if unterminated.
// local
func xarStSkSkipBlk(s string, i int64, n int64, depth int64) int64 {
	if (depth <= 0) {
		return i
	} else if (alWrap((i + 1)) >= n) {
		return -1
	} else if ((alAt(s, i) == 47) && (alAt(s, alWrap((i + 1))) == 42)) {
		return xarStSkSkipBlk(s, alWrap((i + 2)), n, alWrap((depth + 1)))
	} else if ((alAt(s, i) == 42) && (alAt(s, alWrap((i + 1))) == 47)) {
		return xarStSkSkipBlk(s, alWrap((i + 2)), n, alWrap((depth - 1)))
	} else {
		return xarStSkSkipBlk(s, alWrap((i + 1)), n, depth)
	}
}

// Skip a `// ...` line comment to the next newline or EOF.
// local
func xarStSkSkipLine(s string, i int64, n int64) int64 {
	nl := bytesFindByte(s, i, 10)
	if (nl < 0) {
		return n
	} else {
		return alWrap((nl + 1))
	}
}

// Scan Swift/Kotlin source verifying balanced `()`, `[]`, `{}` delimiters outside strings, backticks, and comments.
// local
func xarStSkBalLoop(s string, i int64, n int64, stk any) bool {
	if (i >= n) {
		return (stk == nil)
	} else {
		cc := alAt(s, i)
		if (cc == 0) {
			return nil
		} else if (cc == 34) {
			nxt := xarStSkSkipStr(s, alWrap((i + 1)), n)
			if (nxt < 0) {
				return nil
			} else {
				return xarStSkBalLoop(s, nxt, n, stk)
			}
		} else if (cc == 96) {
			nxt := xarStSkSkipBt(s, alWrap((i + 1)), n)
			if (nxt < 0) {
				return nil
			} else {
				return xarStSkBalLoop(s, nxt, n, stk)
			}
		} else if ((cc == 47) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 47)) {
			return xarStSkBalLoop(s, xarStSkSkipLine(s, alWrap((i + 2)), n), n, stk)
		} else if ((cc == 47) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 42)) {
			nxt := xarStSkSkipBlk(s, alWrap((i + 2)), n, 1)
			if (nxt < 0) {
				return nil
			} else {
				return xarStSkBalLoop(s, nxt, n, stk)
			}
		} else if ((cc == 40) || (cc == 91) || (cc == 123)) {
			return xarStSkBalLoop(s, alWrap((i + 1)), n, alCons(cc, stk))
		} else if (cc == 41) {
			if (pairp(stk) && (alHead(stk) == 40)) {
				return xarStSkBalLoop(s, alWrap((i + 1)), n, alTail(stk))
			} else {
				panic("non-exhaustive")
			}
		} else if (cc == 93) {
			if (pairp(stk) && (alHead(stk) == 91)) {
				return xarStSkBalLoop(s, alWrap((i + 1)), n, alTail(stk))
			} else {
				panic("non-exhaustive")
			}
		} else if (cc == 125) {
			if (pairp(stk) && (alHead(stk) == 123)) {
				return xarStSkBalLoop(s, alWrap((i + 1)), n, alTail(stk))
			} else {
				panic("non-exhaustive")
			}
		} else {
			return xarStSkBalLoop(s, alWrap((i + 1)), n, stk)
		}
	}
}

// Verify that rendered Swift or Kotlin source has balanced delimiters and zero NUL bytes.
func xarStSkBalancedP(s string) bool {
	return ((alLen(s) > 0) && alTruthy(xarStSkBalLoop(s, 0, alLen(s), nil)))
}

// Build a standalone compile-clean Alien fixture suitable for external `swiftc -parse` and `kotlinc` verification.
// local
func xarStSkStandaloneSrc() string {
	return alCat(";; Counter state struct.\n", "(struct State (count i64))\n", ";; Recursive tree ADT.\n", "(data Tree (Leaf (v i64)) (Node (l Tree) (r Tree)))\n", ";; Generic option ADT.\n", "(data (Option a) (None) (Some (val a)))\n", "(type PosI64 (i64 n (> n 0)))\n", "(type NoSlash (str s (not (equal s \"/*\"))))\n", "(type OptUnion (? (or str i64)))\n", ";; Start the counter at zero.\n", "(def init () -> State (make-State 0))\n", ";; Private helper with refinement and let*.\n", "(def- bump ((s State) (delta i64 (>= delta 0))) -> (i64 (>= result 0))\n", "  (let* ((c (State-count s))\n", "         (f (lambda ((x i64)) -> i64 (+ x delta))))\n", "    (funcall f c)))\n", ";; ADT match with :when guard.\n", "(def unwrap-pos ((o (Option i64)) (fallback i64)) -> i64\n", "  (match o\n", "    (None fallback)\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some _) fallback)))\n", ";; Simple unguarded ADT match.\n", "(def tree-sum ((tr Tree)) -> i64\n", "  (match tr\n", "    ((Leaf v) v)\n", "    ((Node l r) (+ (tree-sum l) (tree-sum r)))))\n", ";; Cond, effects, bool params, wildcard params, and keyword identifiers.\n", "(def classify ((default i64) (in i64) (val i64) (when i64) (flag bool) (_ i64)) -> str !io\n", "  (progn\n", "    (print \"$100\")\n", "    (if flag\n", "      \"flag\"\n", "      (cond\n", "        ((let ((y default)) (< y in)) \"lo\")\n", "        ((= val when) \"eq\")\n", "        (t \"hi\")))))\n", "(def collections ((xs (vec i64)) (m (map str i64)) (p (tuple str i64))) -> (? i64)\n", "  (if (> (len xs) 0)\n", "    (get-or m (car p) 0)\n", "    nil))\n")
}

// Build the extended regression fixture covering nested sub-patterns, partial ADT match, quasiquote, recv-match, and bare top-level forms.
// local
func xarStSkEdgeSrc() string {
	return alCat("(struct State (count i64))\n", "(data (Option a) (None) (Some (val a)))\n", "(type RegPid (? (pid (list (or str i64)))))\n", "(def nested-match ((o (Option i64))) -> str\n", "  (match o\n", "    ((Some 0) \"zero\")\n", "    ((Some (or 1 2)) \"small\")\n", "    ((Some _) \"other\")\n", "    (None \"none\")))\n", "(def partial-match ((o (Option i64))) -> i64\n", "  (match o\n", "    ((Some v) v)))\n", "(def qq-demo (x) `(a ,x))\n", "(def actor-wait () !actors (recv-match (nil 0) (x x) (after 10 -1)))\n", "(def helpers ((s State) (tag sym) (pr (pair i64 i64)))\n", "  (let* ((s2 (State-with-count s 9))\n", "         (ok (State-p s2))\n", "         (c (case tag ((a b) 1) (else 2))))\n", "    (match pr\n", "      ((cons h tail) (+ h (+ tail c)))\n", "      (_ (if ok 1 0)))))\n", "(print \"top\")\n")
}

// Build the mobile UI fixture modeled on `examples/touch/counter.aln`.
// local
func xarStSkTouchSrc() string {
	return alCat("(struct State (count i64))\n", ";; Start the counter at zero on a fresh app instance.\n", "(def init () -> State (make-State 0))\n", ";; Increment only on the counter button's committed tap binding.\n", "(def update ((s State) (ev Event))\n", "  (cons (if (= (ev-handler-id ev) 1) (make-State (+ (State-count s) 1)) s) nil))\n", ";; Keep widget identities stable.\n", "(def view ((s State))\n", "  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))\n", "        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))\n", "    (v-vstack 1 st\n", "      (vec (v-text 2 (default-style) (str-cat \"Count: \" (int->str (State-count s))))\n", "           (v-button 3 button-style \"Increment\" 1)))))\n")
}

// Build the regression fixture covering H1-H3, M6-M8, and L1 across Swift and Kotlin.
// local
func xarStSkRegressSrc() string {
	return alCat("(struct Pt (x i64) (y i64))\n", "(data (Res a) (Ok (v a)) (Err (v a)))\n", "(module m\n", "  (data Color (Red) (Blue))\n", "  (extern-c c-add \"c_add\" ((a i64)) -> i64)\n", "  (export-c \"al_add\" c-add ((a i64)) -> i64))\n", "(def pair-guard ((p (pair i64 i64))) -> i64\n", "  (match p ((cons a b) :when (> a b) a) (_ 0)))\n", "(def pt-guard ((pt Pt)) -> i64\n", "  (match pt ((Pt x y) :when (or (> x 0) (> y 0)) (+ x y)) (_ 0)))\n", "(def unwrap-or ((x (Res i64))) -> i64\n", "  (match x ((or (Ok v) (Err v)) v)))\n", "(def unwrap-or-pos ((x (Res i64))) -> i64\n", "  (match x ((or (Ok v) (Err v)) :when (> v 0) v) (_ 0)))\n", "(def greet ((flag bool)) -> str\n", "  (cat (if flag \"yes\" \"no\") \"!\"))\n", "(def str-lens ((s str) (arr (vec i64))) -> i64\n", "  (let ((s2 (cat s \"!\"))\n", "        (t2 (sub s 0 1))\n", "        (n2 (str (len arr))))\n", "    (+ (len s) (len s2) (len t2) (len n2) (len (string-downcase s)))))\n", "(def mut-demo ((n i64)) -> i64\n", "  (let ((acc 0) (step 1))\n", "    (let* ((i 0) (k 2))\n", "      (while (< i n)\n", "        (setq acc (+ acc step))\n", "        (setq i (+ i 1)))\n", "      (+ acc k))))\n", "(def color-code ((c m/Color)) -> i64\n", "  (match c (m/Red 1) (m/Blue 2)))\n", "(def drop-rest ((_ i64) &rest (_ (list str))) -> i64 0)\n", "(def packed-nums () -> (list i64)\n", "  (vec 10000 20000 30000 40000 50000 60000 70000 80000 90000 100000 110000 120000 130000 140000))\n", "(def opt-vec-rec ((x (? (vec (record (:a i64)))))) -> (? (vec (record (:a i64)))) x)\n", "(def opt-map-sym ((x (? (map (or 'a 'b) i64)))) -> (? (map (or 'a 'b) i64)) x)\n", "(def opt-fn-rec ((x (? (fn ((record (:a i64))) i64)))) -> (? (fn ((record (:a i64))) i64)) x)\n", "(def opt-vec-len ((x (? (vec (record (:a i64)) 3)))) -> (? (vec (record (:a i64)) 3)) x)\n", "(def opt-vec-fn ((x (? (vec (fn (i64) i64))))) -> (? (vec (fn (i64) i64))) x)\n", "(def opt-fn-ret-opt ((x (? (fn (i64) (? i64))))) -> (? (fn (i64) (? i64))) x)\n", "(def opt-fn-ret-opt-fn ((x (? (fn (i64) (? (fn (i64) i64)))))) -> (? (fn (i64) (? (fn (i64) i64)))) x)\n", "(def opt-vec-sym-glob ((x (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))))) -> (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))) x)\n", "(def prec-neg-diff ((a i64) (b i64) (c i64) (d i64)) -> i64 (- (- (+ a b) (+ c d))))\n", "(def prec-not-eq ((a i64) (b i64) (c i64) (d i64)) -> bool (not (= (+ a b) (+ c d))))\n", "(def prec-str-diff ((a i64) (b i64) (c i64) (d i64)) -> str (str (- (+ a b) (+ c d))))\n", "(def prec-cond-if ((a (? i64)) (x (? i64)) (y (? i64))) -> i64 (if (if a x y) 1 2))\n", "(def prec-cat-null ((s str) (x (? i64))) -> str (cat s (null x)))\n", "(def prec-str-paren ((a (? i64)) (b (? i64))) -> i64 (if (equal (if a \"(a\" \"b\") (if b \"c\" \")\")) 1 2))\n")
}

// Verify Swift H1/H2/M7/M8/L1 and nested optional regressions against the rendered regression fixture.
// local
func xarStSwiftRegressOk(s string) bool {
	return (alTruthy(xarStSkBalancedP(s)) &&
		alTruthy(xarHasAll(
			s,
			"if __match.0 > __match.1 {",
			"if __match is Pt && (__match.x > 0 || __match.y > 0) {",
			"case .ok(let v), .err(let v):\n        return v",
			"case .ok(let v) where v > 0, .err(let v) where v > 0:",
			"var acc = 0",
			"let step = 1",
			"var i = 0",
			"let k = 2",
			"    // !caps: !ffi\n    // extern-c:",
			"    // export-c:",
			"func dropRest(_: Int64, _: String...) -> Int64",
			"func optVecRec(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]?) -> [[AnyHashable: Any] /* record {:a: Int64} */]?",
			"func optMapSym(_ x: [String /* 'a | 'b */: Int64]?) -> [String /* 'a | 'b */: Int64]?",
			"func optFnRec(_ x: (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?) -> (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?",
			"func optVecLen(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */) -> [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */",
			"func optVecFn(_ x: [(Int64) -> Int64]?) -> [(Int64) -> Int64]?",
			"func optFnRetOpt(_ x: ((Int64) -> Int64?)?) -> ((Int64) -> Int64?)?",
			"func optFnRetOptFn(_ x: ((Int64) -> ((Int64) -> Int64)?)?) -> ((Int64) -> ((Int64) -> Int64)?)?",
			"func optVecSymGlob(_ x: [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?) -> [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?",
			"return -((a + b) - (c + d))",
			"return !((a + b) == (c + d))",
			"return s + (x == nil)",
		)) &&
		(!(alTruthy(xarStrContainsP(s, "return -(a + b) - (c + d)")))) &&
		(!(alTruthy(xarStrContainsP(s, "return !(a + b) == (c + d)")))) &&
		(!(alTruthy(xarStrContainsP(s, "return s + x == nil")))) &&
		(!(alTruthy(xarStrContainsP(s, "if a > b {")))) &&
		(!(alTruthy(xarStrContainsP(s, "let v2")))) &&
		(!(alTruthy(xarStrContainsP(s, "fatalError(\"non-exhaustive\")")))) &&
		(!(alTruthy(xarStrContainsP(s, "_ _:")))) &&
		(!(alTruthy(xarStrContainsP(s, "[String? /* 'a | 'b */: Int64]")))) &&
		(!(alTruthy(xarStrContainsP(s, "opt/ */bin")))))
}

// Verify Kotlin H2/H3/M6/M7/M8 and nested optional regressions against the rendered regression fixture.
// local
func xarStKotlinRegressOk(s string) bool {
	return (alTruthy(xarStSkBalancedP(s)) &&
		alTruthy(xarHasAll(
			s,
			"is Res.Ok -> {\n            val v = x.v\n            return v",
			"is Res.Err -> {\n            val v = x.v\n            return v",
			"x is Res.Ok && x.v > 0L -> {",
			"x is Res.Err && x.v > 0L -> {",
			"(if (flag) \"yes\" else \"no\") + \"!\"",
			"arr.size",
			"s.length",
			"s2.length",
			"t2.length",
			"n2.length",
			"stringDowncase(s).length",
			"var acc = 0L",
			"val step = 1L",
			"var i = 0L",
			"val k = 2L",
			"    // !caps: !ffi\n    // extern-c:",
			"    // export-c:",
			"listOf(\n        10000L, 20000L, 30000L, 40000L, 50000L, 60000L, 70000L, 80000L, 90000L,\n        100000L, 110000L, 120000L, 130000L, 140000L\n    )",
			"fun optVecRec(x: List<Map<Any, Any?> /* record {:a: Long} */>?): List<Map<Any, Any?> /* record {:a: Long} */>?",
			"fun optMapSym(x: Map<String /* 'a | 'b */, Long>?): Map<String /* 'a | 'b */, Long>?",
			"fun optFnRec(x: ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?): ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?",
			"fun optVecLen(x: List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */): List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */",
			"fun optVecFn(x: List<(Long) -> Long>?): List<(Long) -> Long>?",
			"fun optFnRetOpt(x: ((Long) -> Long?)?): ((Long) -> Long?)?",
			"fun optFnRetOptFn(x: ((Long) -> ((Long) -> Long)?)?): ((Long) -> ((Long) -> Long)?)?",
			"fun optVecSymGlob(x: List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?): List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?",
			"return -((a + b) - (c + d))",
			"return !((a + b) == (c + d))",
			"return ((a + b) - (c + d)).toString()",
			"if ((if (a != null) x else y) != null) {",
			"if ((if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")) {",
		)) &&
		(!(alTruthy(xarStrContainsP(s, "return -(a + b) - (c + d)")))) &&
		(!(alTruthy(xarStrContainsP(s, "return !(a + b) == (c + d)")))) &&
		(!(alTruthy(xarStrContainsP(s, "return (a + b) - (c + d).toString()")))) &&
		(!(alTruthy(xarStrContainsP(s, "if (if (a != null) x else y != null)")))) &&
		(!(alTruthy(xarStrContainsP(s, "if (if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")")))) &&
		alEqual(xarWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
		alEqual(xarWrapRecv("[1] + [2]"), "([1] + [2])") &&
		alEqual(xarGoWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
		alEqual(xarCppWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
		alEqual(xarT21PatBinders(
			[]any{alSym("record"), []any{alSym(":s")}, []any{alSym(":t"), alSym(":opt"), alSym("u"), "fb"}},
			nil,
		), []any{alSym("u"), alSym("s")}) &&
		(!(alTruthy(xarStrContainsP(s, "10000L,\n        20000L,")))) &&
		(!(alTruthy(xarStrContainsP(s, "s.size")))) &&
		(!(alTruthy(xarStrContainsP(s, "s2.size")))) &&
		(!(alTruthy(xarStrContainsP(s, "error(\"non-exhaustive\")")))) &&
		(!(alTruthy(xarStrContainsP(s, "Map<String? /* 'a | 'b */, Long>")))) &&
		(!(alTruthy(xarStrContainsP(s, "opt/ */bin")))))
}

// Optional external `swiftc -parse` check; emits `[SKIP]` when `swiftc` is unavailable.
// local
// !caps: (!io !fs !exec)
func xarStSwiftToolCheck(td any, code string) bool {
	swb := xarWhichCached("swiftc", td)
	if alEqual(swb, "") {
		xarSkip("swiftc", "swift syntax check", alCat(td, "/x"))
		return true
	} else {
		p := xarPathJoin(td, "st_check.swift")
		_w := writeFile(p, code)
		r := sysExec([]any{swb, "-parse", p}, "")
		xarSafeUnlink(p)
		return (alHead(r) == 0)
	}
}

// Optional external `kotlinc` check on the standalone fixture; emits `[SKIP]` when `kotlinc` is unavailable.
// local
// !caps: (!io !fs !exec)
func xarStKotlinToolCheck(td any, code string) bool {
	ktb := xarWhichCached("kotlinc", td)
	if alEqual(ktb, "") {
		xarSkip("kotlinc", "kotlin syntax check", alCat(td, "/x"))
		return true
	} else {
		p := xarPathJoin(td, "st_check.kt")
		jar := xarPathJoin(td, "st_check.jar")
		_w := writeFile(p, code)
		r := sysExec([]any{ktb, p, "-d", jar}, "")
		xarSafeUnlink(p)
		xarSafeUnlink(jar)
		return (alHead(r) == 0)
	}
}

// Self-test case 50: Swift renderer (`--lang swift`) core language, regressions (H1-H5/M1-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
// !caps: (!io !fs !exec)
func xarStSwift(td any) any {
	csrc := xarStSkStandaloneSrc()
	esrc := xarStSkEdgeSrc()
	msrc := xarStSkTouchSrc()
	rsrc := xarStSkRegressSrc()
	cp := xarParseLisp(csrc)
	ep := xarParseLisp(esrc)
	mp := xarParseLisp(msrc)
	rp := xarParseLisp(rsrc)
	if ((alHead(cp) == nil) || (alHead(ep) == nil) || (alHead(mp) == nil) || (alHead(rp) == nil)) {
		return xarStReport("swift-renderer", nil, "self-test source parse error")
	} else {
		sw1, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "swift", nil)
		sw2, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "swift", nil)
		swAnn, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "swift", true)
		swEdge, _, _, _, _ := xarRenderProgramSrc(esrc, alTail(ep), "swift", nil)
		swMob, _, _, _, _ := xarRenderProgramSrc(msrc, alTail(mp), "swift", nil)
		swReg, _, _, _, _ := xarRenderProgramSrc(rsrc, alTail(rp), "swift", nil)
		det := alEqual(sw1, sw2)
		bal := alAnd(
			xarStSkBalancedP(sw1),
			func() any {
				return alAnd(
					xarStSkBalancedP(swAnn),
					func() any {
						return alAnd(xarStSkBalancedP(swEdge), func() any { return xarStSkBalancedP(swMob) })
					},
				)
			},
		)
		coreOk := alAnd(
			xarHasAll(
				sw1,
				"// Generated by alien-render --lang swift",
				"/// Counter state struct.",
				"struct State {",
				"let count: Int64",
				"indirect enum Tree {",
				"case leaf(Int64)",
				"case node(Tree, Tree)",
				"enum Option<A> {",
				"case none",
				"case some(A)",
				"typealias PosI64 = Int64 /* refine n: (> n 0) */",
				"typealias OptUnion = Any? /* String | Int64 */",
				"func `init`() -> State {",
				"return State(count: 0)",
				"private func bump(_ s: State, _ delta: Int64) -> Int64 {",
				"precondition(delta >= 0, \"requires contract failed\")",
				"precondition(result >= 0, \"ensures contract failed\")",
				"switch o {",
				"case .none:",
				"case .some(let v) where v > 0:",
				"if flag {",
				"if ({\n",
				"// !caps: !io",
				"_ `default`: Int64, _ `in`: Int64",
				"_: Int64",
				"[Int64]",
				"[String: Int64]",
				"(String, Int64)",
				"-> Int64?",
			),
			func() any {
				return (!(alTruthy(xarStrContainsP(sw1, "_ _:"))))
			},
		)
		edgeOk := xarHasAll(
			swEdge,
			"typealias RegPid = Any? /* pid<[Any]> */",
			"if case Option.some(let _p0) = __match { return _p0 == 0 }",
			"(_p0 == 1 || _p0 == 2)",
			"default:\n        fatalError(\"non-exhaustive\")",
			"[\"a\", x]",
			"State(count: 9)",
			"(s2 is State)",
			"case \"a\", \"b\":",
		)
		regOk := xarStSwiftRegressOk(swReg)
		annOk := xarStrContainsP(swAnn, "// Alien: (struct state (count i64))")
		mobOk := xarHasAll(
			swMob,
			"struct State {",
			"func `init`() -> State {",
			"func update(_ s: State, _ ev: Event) -> Any?",
			"State(count: 0)",
			"State(count: s.count + 1)",
			"evHandlerId(ev) == 1",
			"vVstack(",
			"\"Count: \" + String(s.count)",
			"vButton(3, buttonStyle, \"Increment\", 1)",
		)
		toolOk := alAnd(xarStSwiftToolCheck(td, sw1), func() any { return xarStSwiftToolCheck(td, swEdge) })
		ok := alAnd(
			det,
			func() any {
				return alAnd(
					bal,
					func() any {
						return alAnd(
							coreOk,
							func() any {
								return alAnd(
									edgeOk,
									func() any {
										return alAnd(
											regOk,
											func() any {
												return alAnd(annOk, func() any { return alAnd(mobOk, func() any { return toolOk }) })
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
		return xarStReport(
			"swift-renderer",
			ok,
			func() any {
				if alTruthy(ok) {
					return "swift struct/indirect-enum/switch-where/nested-pat/let/cond/lambda/private/effects/refinements/keywords/annotate/mobile-UI/regressions balanced and deterministic"
				} else {
					return xarStMFlags(
						"det"(det),
						"bal"(bal),
						"core"(coreOk),
						"edge"(edgeOk),
						"reg"(regOk),
						"ann"(annOk),
						"mob"(mobOk),
						"tool"(toolOk),
					)
				}
			}(),
		)
	}
}

// Verify standalone alien-render --out rejects symlinks, input aliasing, and directories without clobbering targets.
// local
// !caps: (!io !fs !exec)
func xarStOutGuardOk(td any) bool {
	srcP := xarPathJoin(td, "og_src.aln")
	tgtP := xarPathJoin(td, "og_tgt.txt")
	symP := xarPathJoin(td, "og_sym.out")
	_w1 := writeFile(srcP, "(def f ((x i64)) -> i64 (+ x 1))\n")
	_w2 := writeFile(tgtP, "KEEP")
	_ln := sysExec([]any{"/bin/ln", "-s", tgtP, symP}, "")
	selfBin := alHead(sysArgv())
	rSym := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec -- \"$@\"",
			"_",
			selfBin,
			"--file",
			srcP,
			"--lang",
			"py",
			"--out",
			symP,
		},
		"",
	)
	rAli := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec -- \"$@\"",
			"_",
			selfBin,
			"--file",
			srcP,
			"--lang",
			"py",
			"--out",
			srcP,
		},
		"",
	)
	rDir := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec -- \"$@\"",
			"_",
			selfBin,
			"--file",
			srcP,
			"--lang",
			"py",
			"--out",
			td,
		},
		"",
	)
	ok := alAnd(
		(!(alHead(rSym) == 0)),
		func() any {
			return alAnd(
				alEqual(readFile(tgtP), "KEEP"),
				func() any {
					return alAnd(
						(!(alHead(rAli) == 0)),
						func() any {
							return alAnd(xarStrContainsP(readFile(srcP), "(def f"), func() any { return (!(alHead(rDir) == 0)) })
						},
					)
				},
			)
		},
	)
	xarSafeUnlink(symP)
	xarSafeUnlink(tgtP)
	xarSafeUnlink(srcP)
	return ok
}

// Self-test case 51: Kotlin renderer (`--lang kotlin` / `kt`) core language, regressions (H2-H5/M2-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
// !caps: (!io !fs !exec)
func xarStKotlin(td any) any {
	csrc := xarStSkStandaloneSrc()
	esrc := xarStSkEdgeSrc()
	msrc := xarStSkTouchSrc()
	rsrc := xarStSkRegressSrc()
	cp := xarParseLisp(csrc)
	ep := xarParseLisp(esrc)
	mp := xarParseLisp(msrc)
	rp := xarParseLisp(rsrc)
	if ((alHead(cp) == nil) || (alHead(ep) == nil) || (alHead(mp) == nil) || (alHead(rp) == nil)) {
		return xarStReport("kotlin-renderer", nil, "self-test source parse error")
	} else {
		kt1, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "kotlin", nil)
		kt2, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "kotlin", nil)
		ktAnn, _, _, _, _ := xarRenderProgramSrc(csrc, alTail(cp), "kotlin", true)
		ktEdge, _, _, _, _ := xarRenderProgramSrc(esrc, alTail(ep), "kotlin", nil)
		ktMob, _, _, _, _ := xarRenderProgramSrc(msrc, alTail(mp), "kotlin", nil)
		ktReg, _, _, _, _ := xarRenderProgramSrc(rsrc, alTail(rp), "kotlin", nil)
		det := alEqual(kt1, kt2)
		bal := alAnd(
			xarStSkBalancedP(kt1),
			func() any {
				return alAnd(
					xarStSkBalancedP(ktAnn),
					func() any {
						return alAnd(xarStSkBalancedP(ktEdge), func() any { return xarStSkBalancedP(ktMob) })
					},
				)
			},
		)
		coreOk := xarHasAll(
			kt1,
			"// Generated by alien-render --lang kotlin",
			"// Counter state struct.",
			"data class State(val count: Long)",
			"sealed interface Tree {",
			"data class Leaf(val v: Long) : Tree",
			"data class Node(val l: Tree, val r: Tree) : Tree",
			"sealed interface Option<out A> {",
			"data object None : Option<Nothing>",
			"data class Some<out A>(val `val`: A) : Option<A>",
			"typealias PosI64 = Long /* refine n: (> n 0) */",
			"typealias OptUnion = Any? /* String | Long */",
			"fun init(): State {",
			"return State(0L)",
			"private fun bump(s: State, delta: Long): Long {",
			"require(delta >= 0L) { \"requires contract failed\" }",
			"check(result >= 0L) { \"ensures contract failed\" }",
			"when (tr) {",
			"is Tree.Leaf -> {",
			"is Tree.Node -> {",
			"o is Option.Some && o.`val` > 0L -> {",
			"if (flag) {",
			"// !caps: !io",
			"println(\"\\$100\")",
			"`in`: Long, `val`: Long, `when`: Long, flag: Boolean, _unused: Long",
			"xs.size > 0L",
			"List<Long>",
			"Map<String, Long>",
			"Pair<String, Long>",
			"): Long?",
		)
		edgeOk := xarHasAll(
			ktEdge,
			"typealias RegPid = Any? /* pid<List<Any?>> */",
			"o is Option.Some && o.`val` == 0L -> {",
			"o is Option.Some && (o.`val` == 1L || o.`val` == 2L) -> {",
			"else -> {\n            error(\"non-exhaustive\")",
			"listOf(\"a\", x)",
			"private fun alInit",
			"s.copy(count = 9L)",
			"(s2 is State)",
			"\"a\", \"b\" -> {",
		)
		regOk := xarStKotlinRegressOk(ktReg)
		annOk := xarStrContainsP(ktAnn, "// Alien: (struct state (count i64))")
		mobOk := alAnd(
			xarHasAll(
				ktMob,
				"data class State(val count: Long)",
				"fun init(): State {",
				"State(0L)",
				"State(s.count + 1L)",
				"Pair(if (evHandlerId(ev) == 1L) State(s.count + 1L) else s, null)",
				"makeStyle(\n        -1L, -1L, 0L, 536870911L, 0L, 536870911L, 16L, 16L, 16L, 16L, 16L, 0L, 1L,\n        -1L, 3L, 0L, 255L\n    )",
				"makeStyle(\n        1536L, 704L, 0L, 536870911L, 0L, 536870911L, 0L, 0L, 0L, 0L, 0L, 0L, 0L,\n        -1L, 0L, 0L, 255L\n    )",
				"vVstack(\n        1L,\n        st,\n        listOf(\n",
				"\"Count: \" + s.count.toString()",
				"vButton(3L, buttonStyle, \"Increment\", 1L)",
			),
			func() any {
				return (!(alTruthy(xarStrContainsP(ktMob, "-1L,\n        -1L,"))))
			},
		)
		toolOk := xarStKotlinToolCheck(td, kt1)
		outOk := xarStOutGuardOk(td)
		ok := alAnd(
			det,
			func() any {
				return alAnd(
					bal,
					func() any {
						return alAnd(
							coreOk,
							func() any {
								return alAnd(
									edgeOk,
									func() any {
										return alAnd(
											regOk,
											func() any {
												return alAnd(
													annOk,
													func() any {
														return alAnd(mobOk, func() any { return alAnd(toolOk, func() any { return outOk }) })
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
		return xarStReport(
			"kotlin-renderer",
			ok,
			func() any {
				if alTruthy(ok) {
					return "kotlin data-class/sealed-interface/when/nested-pat/val/lambda/private/effects/refinements/keywords/dollar-escape/annotate/mobile-UI/regressions balanced and deterministic"
				} else {
					return xarStMFlags(
						"det"(det),
						"bal"(bal),
						"core"(coreOk),
						"edge"(edgeOk),
						"reg"(regOk),
						"ann"(annOk),
						"mob"(mobOk),
						"tool"(toolOk),
						"out"(outOk),
					)
				}
			}(),
		)
	}
}

