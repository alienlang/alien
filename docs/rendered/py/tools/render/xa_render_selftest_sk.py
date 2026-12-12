# [Alien pure view (python) | 17 fns, 0 structs | 5 effectful]
# effects: sys-exec=6
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Skip a double-quoted string literal in Swift/Kotlin source, handling backslash escapes.
# local
def xar_st_sk_skip_str(s: str, i: int, n: int) -> int:
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), 92):
        return xar_st_sk_skip_str(s, al_wrap((i + 2)), n)
    elif al_num_eq(al_at(s, i), 34):
        return al_wrap((i + 1))
    else:
        return xar_st_sk_skip_str(s, al_wrap((i + 1)), n)

# Skip a backtick-quoted Swift/Kotlin identifier, returning -1 if unterminated.
# local
def xar_st_sk_skip_bt(s: str, i: int, n: int) -> int:
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), 96):
        return al_wrap((i + 1))
    elif al_num_eq(al_at(s, i), 10):
        return -1
    else:
        return xar_st_sk_skip_bt(s, al_wrap((i + 1)), n)

# Skip a nestable `/* ... */` block comment in Swift/Kotlin, returning -1 if unterminated.
# local
def xar_st_sk_skip_blk(s: str, i: int, n: int, depth: int) -> int:
    if (depth <= 0):
        return i
    elif (al_wrap((i + 1)) >= n):
        return -1
    elif (al_num_eq(al_at(s, i), 47) and al_num_eq(al_at(s, al_wrap((i + 1))), 42)):
        return xar_st_sk_skip_blk(s, al_wrap((i + 2)), n, al_wrap((depth + 1)))
    elif (al_num_eq(al_at(s, i), 42) and al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
        return xar_st_sk_skip_blk(s, al_wrap((i + 2)), n, al_wrap((depth - 1)))
    else:
        return xar_st_sk_skip_blk(s, al_wrap((i + 1)), n, depth)

# Skip a `// ...` line comment to the next newline or EOF.
# local
def xar_st_sk_skip_line(s: str, i: int, n: int) -> int:
    nl = bytes_find_byte(s, i, 10)
    if (nl < 0):
        return n
    else:
        return al_wrap((nl + 1))

# Scan Swift/Kotlin source verifying balanced `()`, `[]`, `{}` delimiters outside strings, backticks, and comments.
# local
def xar_st_sk_bal_loop(s: str, i: int, n: int, stk) -> bool:
    if (i >= n):
        return al_bool((stk is None))
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 0):
            return None
        elif al_num_eq(cc, 34):
            nxt = xar_st_sk_skip_str(s, al_wrap((i + 1)), n)
            if (nxt < 0):
                return None
            else:
                return xar_st_sk_bal_loop(s, nxt, n, stk)
        elif al_num_eq(cc, 96):
            nxt = xar_st_sk_skip_bt(s, al_wrap((i + 1)), n)
            if (nxt < 0):
                return None
            else:
                return xar_st_sk_bal_loop(s, nxt, n, stk)
        elif (al_num_eq(cc, 47) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
            return xar_st_sk_bal_loop(s, xar_st_sk_skip_line(s, al_wrap((i + 2)), n), n, stk)
        elif (al_num_eq(cc, 47) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 42)):
            nxt = xar_st_sk_skip_blk(s, al_wrap((i + 2)), n, 1)
            if (nxt < 0):
                return None
            else:
                return xar_st_sk_bal_loop(s, nxt, n, stk)
        elif (al_num_eq(cc, 40) or al_num_eq(cc, 91) or al_num_eq(cc, 123)):
            return xar_st_sk_bal_loop(s, al_wrap((i + 1)), n, cons(cc, stk))
        elif al_num_eq(cc, 41):
            if (pairp(stk) and al_num_eq(head(stk), 40)):
                return xar_st_sk_bal_loop(s, al_wrap((i + 1)), n, tail(stk))
            else:
                return None
        elif al_num_eq(cc, 93):
            if (pairp(stk) and al_num_eq(head(stk), 91)):
                return xar_st_sk_bal_loop(s, al_wrap((i + 1)), n, tail(stk))
            else:
                return None
        elif al_num_eq(cc, 125):
            if (pairp(stk) and al_num_eq(head(stk), 123)):
                return xar_st_sk_bal_loop(s, al_wrap((i + 1)), n, tail(stk))
            else:
                return None
        else:
            return xar_st_sk_bal_loop(s, al_wrap((i + 1)), n, stk)

# Verify that rendered Swift or Kotlin source has balanced delimiters and zero NUL bytes.
def xar_st_sk_balanced_p(s: str) -> bool:
    return (xar_st_sk_bal_loop(s, 0, al_len(s), None) if (al_len(s) > 0) else None)

# Build a standalone compile-clean Alien fixture suitable for external `swiftc -parse` and `kotlinc` verification.
# local
def xar_st_sk_standalone_src() -> str:
    return (";; Counter state struct.\n" + "(struct State (count i64))\n" + ";; Recursive tree ADT.\n" + "(data Tree (Leaf (v i64)) (Node (l Tree) (r Tree)))\n" + ";; Generic option ADT.\n" + "(data (Option a) (None) (Some (val a)))\n" + "(type PosI64 (i64 n (> n 0)))\n" + "(type NoSlash (str s (not (equal s \"/*\"))))\n" + "(type OptUnion (? (or str i64)))\n" + ";; Start the counter at zero.\n" + "(def init () -> State (make-State 0))\n" + ";; Private helper with refinement and let*.\n" + "(def- bump ((s State) (delta i64 (>= delta 0))) -> (i64 (>= result 0))\n" + "  (let* ((c (State-count s))\n" + "         (f (lambda ((x i64)) -> i64 (+ x delta))))\n" + "    (funcall f c)))\n" + ";; ADT match with :when guard.\n" + "(def unwrap-pos ((o (Option i64)) (fallback i64)) -> i64\n" + "  (match o\n" + "    (None fallback)\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some _) fallback)))\n" + ";; Simple unguarded ADT match.\n" + "(def tree-sum ((tr Tree)) -> i64\n" + "  (match tr\n" + "    ((Leaf v) v)\n" + "    ((Node l r) (+ (tree-sum l) (tree-sum r)))))\n" + ";; Cond, effects, bool params, wildcard params, and keyword identifiers.\n" + "(def classify ((default i64) (in i64) (val i64) (when i64) (flag bool) (_ i64)) -> str !io\n" + "  (progn\n" + "    (print \"$100\")\n" + "    (if flag\n" + "      \"flag\"\n" + "      (cond\n" + "        ((let ((y default)) (< y in)) \"lo\")\n" + "        ((= val when) \"eq\")\n" + "        (t \"hi\")))))\n" + "(def collections ((xs (vec i64)) (m (map str i64)) (p (tuple str i64))) -> (? i64)\n" + "  (if (> (len xs) 0)\n" + "    (get-or m (car p) 0)\n" + "    nil))\n")

# Build the extended regression fixture covering nested sub-patterns, partial ADT match, quasiquote, recv-match, and bare top-level forms.
# local
def xar_st_sk_edge_src() -> str:
    return ("(struct State (count i64))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(type RegPid (? (pid (list (or str i64)))))\n" + "(def nested-match ((o (Option i64))) -> str\n" + "  (match o\n" + "    ((Some 0) \"zero\")\n" + "    ((Some (or 1 2)) \"small\")\n" + "    ((Some _) \"other\")\n" + "    (None \"none\")))\n" + "(def partial-match ((o (Option i64))) -> i64\n" + "  (match o\n" + "    ((Some v) v)))\n" + "(def qq-demo (x) `(a ,x))\n" + "(def actor-wait () !actors (recv-match (nil 0) (x x) (after 10 -1)))\n" + "(def helpers ((s State) (tag sym) (pr (pair i64 i64)))\n" + "  (let* ((s2 (State-with-count s 9))\n" + "         (ok (State-p s2))\n" + "         (c (case tag ((a b) 1) (else 2))))\n" + "    (match pr\n" + "      ((cons h tail) (+ h (+ tail c)))\n" + "      (_ (if ok 1 0)))))\n" + "(print \"top\")\n")

# Build the mobile UI fixture modeled on `examples/touch/counter.aln`.
# local
def xar_st_sk_touch_src() -> str:
    return ("(struct State (count i64))\n" + ";; Start the counter at zero on a fresh app instance.\n" + "(def init () -> State (make-State 0))\n" + ";; Increment only on the counter button's committed tap binding.\n" + "(def update ((s State) (ev Event))\n" + "  (cons (if (= (ev-handler-id ev) 1) (make-State (+ (State-count s) 1)) s) nil))\n" + ";; Keep widget identities stable.\n" + "(def view ((s State))\n" + "  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))\n" + "        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))\n" + "    (v-vstack 1 st\n" + "      (vec (v-text 2 (default-style) (str-cat \"Count: \" (int->str (State-count s))))\n" + "           (v-button 3 button-style \"Increment\" 1)))))\n")

# Build the regression fixture covering H1-H3, M6-M8, and L1 across Swift and Kotlin.
# local
def xar_st_sk_regress_src() -> str:
    return ("(struct Pt (x i64) (y i64))\n" + "(data (Res a) (Ok (v a)) (Err (v a)))\n" + "(module m\n" + "  (data Color (Red) (Blue))\n" + "  (extern-c c-add \"c_add\" ((a i64)) -> i64)\n" + "  (export-c \"al_add\" c-add ((a i64)) -> i64))\n" + "(def pair-guard ((p (pair i64 i64))) -> i64\n" + "  (match p ((cons a b) :when (> a b) a) (_ 0)))\n" + "(def pt-guard ((pt Pt)) -> i64\n" + "  (match pt ((Pt x y) :when (or (> x 0) (> y 0)) (+ x y)) (_ 0)))\n" + "(def unwrap-or ((x (Res i64))) -> i64\n" + "  (match x ((or (Ok v) (Err v)) v)))\n" + "(def unwrap-or-pos ((x (Res i64))) -> i64\n" + "  (match x ((or (Ok v) (Err v)) :when (> v 0) v) (_ 0)))\n" + "(def greet ((flag bool)) -> str\n" + "  (cat (if flag \"yes\" \"no\") \"!\"))\n" + "(def str-lens ((s str) (arr (vec i64))) -> i64\n" + "  (let ((s2 (cat s \"!\"))\n" + "        (t2 (sub s 0 1))\n" + "        (n2 (str (len arr))))\n" + "    (+ (len s) (len s2) (len t2) (len n2) (len (string-downcase s)))))\n" + "(def mut-demo ((n i64)) -> i64\n" + "  (let ((acc 0) (step 1))\n" + "    (let* ((i 0) (k 2))\n" + "      (while (< i n)\n" + "        (setq acc (+ acc step))\n" + "        (setq i (+ i 1)))\n" + "      (+ acc k))))\n" + "(def color-code ((c m/Color)) -> i64\n" + "  (match c (m/Red 1) (m/Blue 2)))\n" + "(def drop-rest ((_ i64) &rest (_ (list str))) -> i64 0)\n" + "(def packed-nums () -> (list i64)\n" + "  (vec 10000 20000 30000 40000 50000 60000 70000 80000 90000 100000 110000 120000 130000 140000))\n" + "(def opt-vec-rec ((x (? (vec (record (:a i64)))))) -> (? (vec (record (:a i64)))) x)\n" + "(def opt-map-sym ((x (? (map (or 'a 'b) i64)))) -> (? (map (or 'a 'b) i64)) x)\n" + "(def opt-fn-rec ((x (? (fn ((record (:a i64))) i64)))) -> (? (fn ((record (:a i64))) i64)) x)\n" + "(def opt-vec-len ((x (? (vec (record (:a i64)) 3)))) -> (? (vec (record (:a i64)) 3)) x)\n" + "(def opt-vec-fn ((x (? (vec (fn (i64) i64))))) -> (? (vec (fn (i64) i64))) x)\n" + "(def opt-fn-ret-opt ((x (? (fn (i64) (? i64))))) -> (? (fn (i64) (? i64))) x)\n" + "(def opt-fn-ret-opt-fn ((x (? (fn (i64) (? (fn (i64) i64)))))) -> (? (fn (i64) (? (fn (i64) i64)))) x)\n" + "(def opt-vec-sym-glob ((x (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))))) -> (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))) x)\n" + "(def prec-neg-diff ((a i64) (b i64) (c i64) (d i64)) -> i64 (- (- (+ a b) (+ c d))))\n" + "(def prec-not-eq ((a i64) (b i64) (c i64) (d i64)) -> bool (not (= (+ a b) (+ c d))))\n" + "(def prec-str-diff ((a i64) (b i64) (c i64) (d i64)) -> str (str (- (+ a b) (+ c d))))\n" + "(def prec-cond-if ((a (? i64)) (x (? i64)) (y (? i64))) -> i64 (if (if a x y) 1 2))\n" + "(def prec-cat-null ((s str) (x (? i64))) -> str (cat s (null x)))\n" + "(def prec-str-paren ((a (? i64)) (b (? i64))) -> i64 (if (equal (if a \"(a\" \"b\") (if b \"c\" \")\")) 1 2))\n")

# Verify Swift H1/H2/M7/M8/L1 and nested optional regressions against the rendered regression fixture.
# local
def xar_st_swift_regress_ok(s: str) -> bool:
    return (
        (
            (
                al_bool((not al_truthy(xar_str_contains_p(s, "return -(a + b) - (c + d)")))) and
                (
                    al_bool((not al_truthy(xar_str_contains_p(s, "return !(a + b) == (c + d)")))) and
                    (
                        al_bool((not al_truthy(xar_str_contains_p(s, "return s + x == nil")))) and
                        (
                            al_bool((not al_truthy(xar_str_contains_p(s, "if a > b {")))) and
                            (
                                al_bool((not al_truthy(xar_str_contains_p(s, "let v2")))) and
                                (
                                    al_bool((not al_truthy(xar_str_contains_p(s, "fatalError(\"non-exhaustive\")")))) and
                                    (
                                        al_bool((not al_truthy(xar_str_contains_p(s, "_ _:")))) and
                                        (
                                            al_bool((not al_truthy(xar_str_contains_p(s, "[String? /* 'a | 'b */: Int64]")))) and
                                            al_bool((not al_truthy(xar_str_contains_p(s, "opt/ */bin"))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(xar_has_all(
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
                "return s + (x == nil)"
            ))
            else None
        )
        if al_truthy(xar_st_sk_balanced_p(s))
        else None
    )

# Verify Kotlin H2/H3/M6/M7/M8 and nested optional regressions against the rendered regression fixture.
# local
def xar_st_kotlin_regress_ok(s: str) -> bool:
    return (
        (
            (
                al_bool((not al_truthy(xar_str_contains_p(s, "return -(a + b) - (c + d)")))) and
                (
                    al_bool((not al_truthy(xar_str_contains_p(s, "return !(a + b) == (c + d)")))) and
                    (
                        al_bool((not al_truthy(xar_str_contains_p(s, "return (a + b) - (c + d).toString()")))) and
                        (
                            al_bool((not al_truthy(xar_str_contains_p(s, "if (if (a != null) x else y != null)")))) and
                            (
                                al_bool((not al_truthy(xar_str_contains_p(s, "if (if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")")))) and
                                (
                                    al_equal(xar_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") and
                                    (
                                        al_equal(xar_wrap_recv("[1] + [2]"), "([1] + [2])") and
                                        (
                                            al_equal(xar_go_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") and
                                            (
                                                al_equal(xar_cpp_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") and
                                                (
                                                    al_equal(xar_t21_pat_binders([sym("record"), [sym(":s")], [sym(":t"), sym(":opt"), sym("u"), "fb"]], None), [sym("u"), sym("s")]) and
                                                    (
                                                        al_bool((not al_truthy(xar_str_contains_p(s, "10000L,\n        20000L,")))) and
                                                        (
                                                            al_bool((not al_truthy(xar_str_contains_p(s, "s.size")))) and
                                                            (
                                                                al_bool((not al_truthy(xar_str_contains_p(s, "s2.size")))) and
                                                                (
                                                                    al_bool((not al_truthy(xar_str_contains_p(s, "error(\"non-exhaustive\")")))) and
                                                                    (
                                                                        al_bool((not al_truthy(xar_str_contains_p(s, "Map<String? /* 'a | 'b */, Long>")))) and
                                                                        al_bool((not al_truthy(xar_str_contains_p(s, "opt/ */bin"))))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(xar_has_all(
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
                "if ((if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")) {"
            ))
            else None
        )
        if al_truthy(xar_st_sk_balanced_p(s))
        else None
    )

# Optional external `swiftc -parse` check; emits `[SKIP]` when `swiftc` is unavailable.
# local
# !caps: (!io !fs !exec)
def xar_st_swift_tool_check(td, code: str) -> bool:
    swb = xar_which_cached("swiftc", td)
    if al_equal(swb, ""):
        xar_skip("swiftc", "swift syntax check", (td + "/x"))
        return True
    else:
        p = xar_path_join(td, "st_check.swift")
        _w = write_file(p, code)
        r = sys_exec([swb, "-parse", p], "")
        xar_safe_unlink(p)
        return al_bool(al_num_eq(head(r), 0))

# Optional external `kotlinc` check on the standalone fixture; emits `[SKIP]` when `kotlinc` is unavailable.
# local
# !caps: (!io !fs !exec)
def xar_st_kotlin_tool_check(td, code: str) -> bool:
    ktb = xar_which_cached("kotlinc", td)
    if al_equal(ktb, ""):
        xar_skip("kotlinc", "kotlin syntax check", (td + "/x"))
        return True
    else:
        p = xar_path_join(td, "st_check.kt")
        jar = xar_path_join(td, "st_check.jar")
        _w = write_file(p, code)
        r = sys_exec([ktb, p, "-d", jar], "")
        xar_safe_unlink(p)
        xar_safe_unlink(jar)
        return al_bool(al_num_eq(head(r), 0))

# Self-test case 50: Swift renderer (`--lang swift`) core language, regressions (H1-H5/M1-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
# !caps: (!io !fs !exec)
def xar_st_swift(td):
    csrc = xar_st_sk_standalone_src()
    esrc = xar_st_sk_edge_src()
    msrc = xar_st_sk_touch_src()
    rsrc = xar_st_sk_regress_src()
    cp = xar_parse_lisp(csrc)
    ep = xar_parse_lisp(esrc)
    mp = xar_parse_lisp(msrc)
    rp = xar_parse_lisp(rsrc)
    if ((head(cp) is None) or (head(ep) is None) or (head(mp) is None) or (head(rp) is None)):
        return xar_st_report("swift-renderer", None, "self-test source parse error")
    else:
        sw1, _d1, _s1, _e1, _l1 = xar_render_program_src(csrc, tail(cp), "swift", None)
        sw2, _d2, _s2, _e2, _l2 = xar_render_program_src(csrc, tail(cp), "swift", None)
        sw_ann, _d3, _s3, _e3, _l3 = xar_render_program_src(csrc, tail(cp), "swift", True)
        sw_edge, _d4, _s4, _e4, _l4 = xar_render_program_src(esrc, tail(ep), "swift", None)
        sw_mob, _d5, _s5, _e5, _l5 = xar_render_program_src(msrc, tail(mp), "swift", None)
        sw_reg, _d6, _s6, _e6, _l6 = xar_render_program_src(rsrc, tail(rp), "swift", None)
        det = al_equal(sw1, sw2)
        bal = (
            (
                (xar_st_sk_balanced_p(sw_mob) if al_truthy(xar_st_sk_balanced_p(sw_edge)) else None)
                if al_truthy(xar_st_sk_balanced_p(sw_ann))
                else None
            )
            if al_truthy(xar_st_sk_balanced_p(sw1))
            else None
        )
        core_ok = (
            al_bool((not al_truthy(xar_str_contains_p(sw1, "_ _:"))))
            if al_truthy(xar_has_all(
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
                "-> Int64?"
            ))
            else None
        )
        edge_ok = xar_has_all(
            sw_edge,
            "typealias RegPid = Any? /* pid<[Any]> */",
            "if case Option.some(let _p0) = __match { return _p0 == 0 }",
            "(_p0 == 1 || _p0 == 2)",
            "default:\n        fatalError(\"non-exhaustive\")",
            "[\"a\", x]",
            "State(count: 9)",
            "(s2 is State)",
            "case \"a\", \"b\":"
        )
        reg_ok = xar_st_swift_regress_ok(sw_reg)
        ann_ok = xar_str_contains_p(sw_ann, "// Alien: (struct state (count i64))")
        mob_ok = xar_has_all(
            sw_mob,
            "struct State {",
            "func `init`() -> State {",
            "func update(_ s: State, _ ev: Event) -> Any?",
            "State(count: 0)",
            "State(count: s.count + 1)",
            "evHandlerId(ev) == 1",
            "vVstack(",
            "\"Count: \" + String(s.count)",
            "vButton(3, buttonStyle, \"Increment\", 1)"
        )
        tool_ok = (xar_st_swift_tool_check(td, sw_edge) if al_truthy(xar_st_swift_tool_check(td, sw1)) else None)
        ok = (
            (
                (
                    (
                        (
                            ((tool_ok if al_truthy(mob_ok) else None) if al_truthy(ann_ok) else None)
                            if al_truthy(reg_ok)
                            else None
                        )
                        if al_truthy(edge_ok)
                        else None
                    )
                    if al_truthy(core_ok)
                    else None
                )
                if al_truthy(bal)
                else None
            )
            if al_truthy(det)
            else None
        )
        return xar_st_report(
            "swift-renderer",
            ok,
            (
                "swift struct/indirect-enum/switch-where/nested-pat/let/cond/lambda/private/effects/refinements/keywords/annotate/mobile-UI/regressions balanced and deterministic"
                if al_truthy(ok)
                else xar_st_m_flags(
                    "det"(det),
                    "bal"(bal),
                    "core"(core_ok),
                    "edge"(edge_ok),
                    "reg"(reg_ok),
                    "ann"(ann_ok),
                    "mob"(mob_ok),
                    "tool"(tool_ok)
                )
            )
        )

# Verify standalone alien-render --out rejects symlinks, input aliasing, and directories without clobbering targets.
# local
# !caps: (!io !fs !exec)
def xar_st_out_guard_ok(td) -> bool:
    src_p = xar_path_join(td, "og_src.aln")
    tgt_p = xar_path_join(td, "og_tgt.txt")
    sym_p = xar_path_join(td, "og_sym.out")
    _w1 = write_file(src_p, "(def f ((x i64)) -> i64 (+ x 1))\n")
    _w2 = write_file(tgt_p, "KEEP")
    _ln = sys_exec(["/bin/ln", "-s", tgt_p, sym_p], "")
    self_bin = head(sys_argv())
    r_sym = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", self_bin, "--file", src_p, "--lang", "py", "--out", sym_p],
        ""
    )
    r_ali = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", self_bin, "--file", src_p, "--lang", "py", "--out", src_p],
        ""
    )
    r_dir = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", self_bin, "--file", src_p, "--lang", "py", "--out", td],
        ""
    )
    ok = (
        (
            (
                (
                    al_bool((not al_num_eq(head(r_dir), 0)))
                    if al_truthy(xar_str_contains_p(read_file(src_p), "(def f"))
                    else None
                )
                if (not al_num_eq(head(r_ali), 0))
                else None
            )
            if al_equal(read_file(tgt_p), "KEEP")
            else None
        )
        if (not al_num_eq(head(r_sym), 0))
        else None
    )
    xar_safe_unlink(sym_p)
    xar_safe_unlink(tgt_p)
    xar_safe_unlink(src_p)
    return ok

# Self-test case 51: Kotlin renderer (`--lang kotlin` / `kt`) core language, regressions (H2-H5/M2-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
# !caps: (!io !fs !exec)
def xar_st_kotlin(td):
    csrc = xar_st_sk_standalone_src()
    esrc = xar_st_sk_edge_src()
    msrc = xar_st_sk_touch_src()
    rsrc = xar_st_sk_regress_src()
    cp = xar_parse_lisp(csrc)
    ep = xar_parse_lisp(esrc)
    mp = xar_parse_lisp(msrc)
    rp = xar_parse_lisp(rsrc)
    if ((head(cp) is None) or (head(ep) is None) or (head(mp) is None) or (head(rp) is None)):
        return xar_st_report("kotlin-renderer", None, "self-test source parse error")
    else:
        kt1, _d1, _s1, _e1, _l1 = xar_render_program_src(csrc, tail(cp), "kotlin", None)
        kt2, _d2, _s2, _e2, _l2 = xar_render_program_src(csrc, tail(cp), "kotlin", None)
        kt_ann, _d3, _s3, _e3, _l3 = xar_render_program_src(csrc, tail(cp), "kotlin", True)
        kt_edge, _d4, _s4, _e4, _l4 = xar_render_program_src(esrc, tail(ep), "kotlin", None)
        kt_mob, _d5, _s5, _e5, _l5 = xar_render_program_src(msrc, tail(mp), "kotlin", None)
        kt_reg, _d6, _s6, _e6, _l6 = xar_render_program_src(rsrc, tail(rp), "kotlin", None)
        det = al_equal(kt1, kt2)
        bal = (
            (
                (xar_st_sk_balanced_p(kt_mob) if al_truthy(xar_st_sk_balanced_p(kt_edge)) else None)
                if al_truthy(xar_st_sk_balanced_p(kt_ann))
                else None
            )
            if al_truthy(xar_st_sk_balanced_p(kt1))
            else None
        )
        core_ok = xar_has_all(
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
            "): Long?"
        )
        edge_ok = xar_has_all(
            kt_edge,
            "typealias RegPid = Any? /* pid<List<Any?>> */",
            "o is Option.Some && o.`val` == 0L -> {",
            "o is Option.Some && (o.`val` == 1L || o.`val` == 2L) -> {",
            "else -> {\n            error(\"non-exhaustive\")",
            "listOf(\"a\", x)",
            "private fun alInit",
            "s.copy(count = 9L)",
            "(s2 is State)",
            "\"a\", \"b\" -> {"
        )
        reg_ok = xar_st_kotlin_regress_ok(kt_reg)
        ann_ok = xar_str_contains_p(kt_ann, "// Alien: (struct state (count i64))")
        mob_ok = (
            al_bool((not al_truthy(xar_str_contains_p(kt_mob, "-1L,\n        -1L,"))))
            if al_truthy(xar_has_all(
                kt_mob,
                "data class State(val count: Long)",
                "fun init(): State {",
                "State(0L)",
                "State(s.count + 1L)",
                "Pair(if (evHandlerId(ev) == 1L) State(s.count + 1L) else s, null)",
                "makeStyle(\n        -1L, -1L, 0L, 536870911L, 0L, 536870911L, 16L, 16L, 16L, 16L, 16L, 0L, 1L,\n        -1L, 3L, 0L, 255L\n    )",
                "makeStyle(\n        1536L, 704L, 0L, 536870911L, 0L, 536870911L, 0L, 0L, 0L, 0L, 0L, 0L, 0L,\n        -1L, 0L, 0L, 255L\n    )",
                "vVstack(\n        1L,\n        st,\n        listOf(\n",
                "\"Count: \" + s.count.toString()",
                "vButton(3L, buttonStyle, \"Increment\", 1L)"
            ))
            else None
        )
        tool_ok = xar_st_kotlin_tool_check(td, kt1)
        out_ok = xar_st_out_guard_ok(td)
        ok = (
            (
                (
                    (
                        (
                            (
                                ((out_ok if al_truthy(tool_ok) else None) if al_truthy(mob_ok) else None)
                                if al_truthy(ann_ok)
                                else None
                            )
                            if al_truthy(reg_ok)
                            else None
                        )
                        if al_truthy(edge_ok)
                        else None
                    )
                    if al_truthy(core_ok)
                    else None
                )
                if al_truthy(bal)
                else None
            )
            if al_truthy(det)
            else None
        )
        return xar_st_report(
            "kotlin-renderer",
            ok,
            (
                "kotlin data-class/sealed-interface/when/nested-pat/val/lambda/private/effects/refinements/keywords/dollar-escape/annotate/mobile-UI/regressions balanced and deterministic"
                if al_truthy(ok)
                else xar_st_m_flags(
                    "det"(det),
                    "bal"(bal),
                    "core"(core_ok),
                    "edge"(edge_ok),
                    "reg"(reg_ok),
                    "ann"(ann_ok),
                    "mob"(mob_ok),
                    "tool"(tool_ok),
                    "out"(out_ok)
                )
            )
        )

