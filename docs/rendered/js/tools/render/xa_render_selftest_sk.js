// [Alien pure view (js) | 17 fns, 0 structs | 5 effectful]
// effects: sys-exec=6
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Skip a double-quoted string literal in Swift/Kotlin source, handling backslash escapes. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarStSkSkipStr(s, i, n) {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === 92n)) {
    return xarStSkSkipStr(s, al_wrap((i + 2n)), n);
  } else if ((al_at(s, i) === 34n)) {
    return al_wrap((i + 1n));
  } else {
    return xarStSkSkipStr(s, al_wrap((i + 1n)), n);
  }
}

/** Skip a backtick-quoted Swift/Kotlin identifier, returning -1 if unterminated. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarStSkSkipBt(s, i, n) {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === 96n)) {
    return al_wrap((i + 1n));
  } else if ((al_at(s, i) === 10n)) {
    return -1n;
  } else {
    return xarStSkSkipBt(s, al_wrap((i + 1n)), n);
  }
}

/** Skip a nestable `/ * ... * /` block comment in Swift/Kotlin, returning -1 if unterminated. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @returns {bigint} */
function xarStSkSkipBlk(s, i, n, depth) {
  if ((depth <= 0n)) {
    return i;
  } else if ((al_wrap((i + 1n)) >= n)) {
    return -1n;
  } else if (((al_at(s, i) === 47n) && (al_at(s, al_wrap((i + 1n))) === 42n))) {
    return xarStSkSkipBlk(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)));
  } else if (((al_at(s, i) === 42n) && (al_at(s, al_wrap((i + 1n))) === 47n))) {
    return xarStSkSkipBlk(s, al_wrap((i + 2n)), n, al_wrap((depth - 1n)));
  } else {
    return xarStSkSkipBlk(s, al_wrap((i + 1n)), n, depth);
  }
}

/** Skip a `// ...` line comment to the next newline or EOF. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarStSkSkipLine(s, i, n) {
  const nl = bytesFindByte(s, i, 10n);
  if ((nl < 0n)) {
    return n;
  } else {
    return al_wrap((nl + 1n));
  }
}

/** Scan Swift/Kotlin source verifying balanced `()`, `[]`, `{}` delimiters outside strings, backticks, and comments. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarStSkBalLoop(s, i, n, stk) {
  if ((i >= n)) {
    return al_bool((stk === null));
  } else {
    const cc = al_at(s, i);
    if ((cc === 0n)) {
      return null;
    } else if ((cc === 34n)) {
      const nxt = xarStSkSkipStr(s, al_wrap((i + 1n)), n);
      if ((nxt < 0n)) {
        return null;
      } else {
        return xarStSkBalLoop(s, nxt, n, stk);
      }
    } else if ((cc === 96n)) {
      const nxt = xarStSkSkipBt(s, al_wrap((i + 1n)), n);
      if ((nxt < 0n)) {
        return null;
      } else {
        return xarStSkBalLoop(s, nxt, n, stk);
      }
    } else if (((cc === 47n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 47n))) {
      return xarStSkBalLoop(s, xarStSkSkipLine(s, al_wrap((i + 2n)), n), n, stk);
    } else if (((cc === 47n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 42n))) {
      const nxt = xarStSkSkipBlk(s, al_wrap((i + 2n)), n, 1n);
      if ((nxt < 0n)) {
        return null;
      } else {
        return xarStSkBalLoop(s, nxt, n, stk);
      }
    } else if (((cc === 40n) || (cc === 91n) || (cc === 123n))) {
      return xarStSkBalLoop(s, al_wrap((i + 1n)), n, cons(cc, stk));
    } else if ((cc === 41n)) {
      if ((pairp(stk) && (head(stk) === 40n))) {
        return xarStSkBalLoop(s, al_wrap((i + 1n)), n, tail(stk));
      } else {
        return null;
      }
    } else if ((cc === 93n)) {
      if ((pairp(stk) && (head(stk) === 91n))) {
        return xarStSkBalLoop(s, al_wrap((i + 1n)), n, tail(stk));
      } else {
        return null;
      }
    } else if ((cc === 125n)) {
      if ((pairp(stk) && (head(stk) === 123n))) {
        return xarStSkBalLoop(s, al_wrap((i + 1n)), n, tail(stk));
      } else {
        return null;
      }
    } else {
      return xarStSkBalLoop(s, al_wrap((i + 1n)), n, stk);
    }
  }
}

/** Verify that rendered Swift or Kotlin source has balanced delimiters and zero NUL bytes. */
/** @param {string} s @returns {boolean} */
function xarStSkBalancedP(s) {
  return ((al_len(s) > 0n) ? xarStSkBalLoop(s, 0n, al_len(s), null) : null);
}

/** Build a standalone compile-clean Alien fixture suitable for external `swiftc -parse` and `kotlinc` verification. */
// local
/** @returns {string} */
function xarStSkStandaloneSrc() {
  return (";; Counter state struct.\n" + "(struct State (count i64))\n" + ";; Recursive tree ADT.\n" + "(data Tree (Leaf (v i64)) (Node (l Tree) (r Tree)))\n" + ";; Generic option ADT.\n" + "(data (Option a) (None) (Some (val a)))\n" + "(type PosI64 (i64 n (> n 0)))\n" + "(type NoSlash (str s (not (equal s \"/*\"))))\n" + "(type OptUnion (? (or str i64)))\n" + ";; Start the counter at zero.\n" + "(def init () -> State (make-State 0))\n" + ";; Private helper with refinement and let*.\n" + "(def- bump ((s State) (delta i64 (>= delta 0))) -> (i64 (>= result 0))\n" + "  (let* ((c (State-count s))\n" + "         (f (lambda ((x i64)) -> i64 (+ x delta))))\n" + "    (funcall f c)))\n" + ";; ADT match with :when guard.\n" + "(def unwrap-pos ((o (Option i64)) (fallback i64)) -> i64\n" + "  (match o\n" + "    (None fallback)\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some _) fallback)))\n" + ";; Simple unguarded ADT match.\n" + "(def tree-sum ((tr Tree)) -> i64\n" + "  (match tr\n" + "    ((Leaf v) v)\n" + "    ((Node l r) (+ (tree-sum l) (tree-sum r)))))\n" + ";; Cond, effects, bool params, wildcard params, and keyword identifiers.\n" + "(def classify ((default i64) (in i64) (val i64) (when i64) (flag bool) (_ i64)) -> str !io\n" + "  (progn\n" + "    (print \"$100\")\n" + "    (if flag\n" + "      \"flag\"\n" + "      (cond\n" + "        ((let ((y default)) (< y in)) \"lo\")\n" + "        ((= val when) \"eq\")\n" + "        (t \"hi\")))))\n" + "(def collections ((xs (vec i64)) (m (map str i64)) (p (tuple str i64))) -> (? i64)\n" + "  (if (> (len xs) 0)\n" + "    (get-or m (car p) 0)\n" + "    nil))\n");
}

/** Build the extended regression fixture covering nested sub-patterns, partial ADT match, quasiquote, recv-match, and bare top-level forms. */
// local
/** @returns {string} */
function xarStSkEdgeSrc() {
  return ("(struct State (count i64))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(type RegPid (? (pid (list (or str i64)))))\n" + "(def nested-match ((o (Option i64))) -> str\n" + "  (match o\n" + "    ((Some 0) \"zero\")\n" + "    ((Some (or 1 2)) \"small\")\n" + "    ((Some _) \"other\")\n" + "    (None \"none\")))\n" + "(def partial-match ((o (Option i64))) -> i64\n" + "  (match o\n" + "    ((Some v) v)))\n" + "(def qq-demo (x) `(a ,x))\n" + "(def actor-wait () !actors (recv-match (nil 0) (x x) (after 10 -1)))\n" + "(def helpers ((s State) (tag sym) (pr (pair i64 i64)))\n" + "  (let* ((s2 (State-with-count s 9))\n" + "         (ok (State-p s2))\n" + "         (c (case tag ((a b) 1) (else 2))))\n" + "    (match pr\n" + "      ((cons h tail) (+ h (+ tail c)))\n" + "      (_ (if ok 1 0)))))\n" + "(print \"top\")\n");
}

/** Build the mobile UI fixture modeled on `examples/touch/counter.aln`. */
// local
/** @returns {string} */
function xarStSkTouchSrc() {
  return ("(struct State (count i64))\n" + ";; Start the counter at zero on a fresh app instance.\n" + "(def init () -> State (make-State 0))\n" + ";; Increment only on the counter button's committed tap binding.\n" + "(def update ((s State) (ev Event))\n" + "  (cons (if (= (ev-handler-id ev) 1) (make-State (+ (State-count s) 1)) s) nil))\n" + ";; Keep widget identities stable.\n" + "(def view ((s State))\n" + "  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))\n" + "        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))\n" + "    (v-vstack 1 st\n" + "      (vec (v-text 2 (default-style) (str-cat \"Count: \" (int->str (State-count s))))\n" + "           (v-button 3 button-style \"Increment\" 1)))))\n");
}

/** Build the regression fixture covering H1-H3, M6-M8, and L1 across Swift and Kotlin. */
// local
/** @returns {string} */
function xarStSkRegressSrc() {
  return ("(struct Pt (x i64) (y i64))\n" + "(data (Res a) (Ok (v a)) (Err (v a)))\n" + "(module m\n" + "  (data Color (Red) (Blue))\n" + "  (extern-c c-add \"c_add\" ((a i64)) -> i64)\n" + "  (export-c \"al_add\" c-add ((a i64)) -> i64))\n" + "(def pair-guard ((p (pair i64 i64))) -> i64\n" + "  (match p ((cons a b) :when (> a b) a) (_ 0)))\n" + "(def pt-guard ((pt Pt)) -> i64\n" + "  (match pt ((Pt x y) :when (or (> x 0) (> y 0)) (+ x y)) (_ 0)))\n" + "(def unwrap-or ((x (Res i64))) -> i64\n" + "  (match x ((or (Ok v) (Err v)) v)))\n" + "(def unwrap-or-pos ((x (Res i64))) -> i64\n" + "  (match x ((or (Ok v) (Err v)) :when (> v 0) v) (_ 0)))\n" + "(def greet ((flag bool)) -> str\n" + "  (cat (if flag \"yes\" \"no\") \"!\"))\n" + "(def str-lens ((s str) (arr (vec i64))) -> i64\n" + "  (let ((s2 (cat s \"!\"))\n" + "        (t2 (sub s 0 1))\n" + "        (n2 (str (len arr))))\n" + "    (+ (len s) (len s2) (len t2) (len n2) (len (string-downcase s)))))\n" + "(def mut-demo ((n i64)) -> i64\n" + "  (let ((acc 0) (step 1))\n" + "    (let* ((i 0) (k 2))\n" + "      (while (< i n)\n" + "        (setq acc (+ acc step))\n" + "        (setq i (+ i 1)))\n" + "      (+ acc k))))\n" + "(def color-code ((c m/Color)) -> i64\n" + "  (match c (m/Red 1) (m/Blue 2)))\n" + "(def drop-rest ((_ i64) &rest (_ (list str))) -> i64 0)\n" + "(def packed-nums () -> (list i64)\n" + "  (vec 10000 20000 30000 40000 50000 60000 70000 80000 90000 100000 110000 120000 130000 140000))\n" + "(def opt-vec-rec ((x (? (vec (record (:a i64)))))) -> (? (vec (record (:a i64)))) x)\n" + "(def opt-map-sym ((x (? (map (or 'a 'b) i64)))) -> (? (map (or 'a 'b) i64)) x)\n" + "(def opt-fn-rec ((x (? (fn ((record (:a i64))) i64)))) -> (? (fn ((record (:a i64))) i64)) x)\n" + "(def opt-vec-len ((x (? (vec (record (:a i64)) 3)))) -> (? (vec (record (:a i64)) 3)) x)\n" + "(def opt-vec-fn ((x (? (vec (fn (i64) i64))))) -> (? (vec (fn (i64) i64))) x)\n" + "(def opt-fn-ret-opt ((x (? (fn (i64) (? i64))))) -> (? (fn (i64) (? i64))) x)\n" + "(def opt-fn-ret-opt-fn ((x (? (fn (i64) (? (fn (i64) i64)))))) -> (? (fn (i64) (? (fn (i64) i64)))) x)\n" + "(def opt-vec-sym-glob ((x (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))))) -> (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))) x)\n" + "(def prec-neg-diff ((a i64) (b i64) (c i64) (d i64)) -> i64 (- (- (+ a b) (+ c d))))\n" + "(def prec-not-eq ((a i64) (b i64) (c i64) (d i64)) -> bool (not (= (+ a b) (+ c d))))\n" + "(def prec-str-diff ((a i64) (b i64) (c i64) (d i64)) -> str (str (- (+ a b) (+ c d))))\n" + "(def prec-cond-if ((a (? i64)) (x (? i64)) (y (? i64))) -> i64 (if (if a x y) 1 2))\n" + "(def prec-cat-null ((s str) (x (? i64))) -> str (cat s (null x)))\n" + "(def prec-str-paren ((a (? i64)) (b (? i64))) -> i64 (if (equal (if a \"(a\" \"b\") (if b \"c\" \")\")) 1 2))\n");
}

/** Verify Swift H1/H2/M7/M8/L1 and nested optional regressions against the rendered regression fixture. */
// local
/** @param {string} s @returns {boolean} */
function xarStSwiftRegressOk(s) {
  return (
    al_truthy(xarStSkBalancedP(s))
      ? (
        al_truthy(xarHasAll(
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
          ? (
            al_bool((!(al_truthy(xarStrContainsP(s, "return -(a + b) - (c + d)"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(s, "return !(a + b) == (c + d)"))))) &&
              (
                al_bool((!(al_truthy(xarStrContainsP(s, "return s + x == nil"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(s, "if a > b {"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(s, "let v2"))))) &&
                    (
                      al_bool((!(al_truthy(xarStrContainsP(s, "fatalError(\"non-exhaustive\")"))))) &&
                      (
                        al_bool((!(al_truthy(xarStrContainsP(s, "_ _:"))))) &&
                        (
                          al_bool((!(al_truthy(xarStrContainsP(s, "[String? /* 'a | 'b */: Int64]"))))) &&
                          al_bool((!(al_truthy(xarStrContainsP(s, "opt/ */bin")))))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
          : null
      )
      : null
  );
}

/** Verify Kotlin H2/H3/M6/M7/M8 and nested optional regressions against the rendered regression fixture. */
// local
/** @param {string} s @returns {boolean} */
function xarStKotlinRegressOk(s) {
  return (
    al_truthy(xarStSkBalancedP(s))
      ? (
        al_truthy(xarHasAll(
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
          ? (
            al_bool((!(al_truthy(xarStrContainsP(s, "return -(a + b) - (c + d)"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(s, "return !(a + b) == (c + d)"))))) &&
              (
                al_bool((!(al_truthy(xarStrContainsP(s, "return (a + b) - (c + d).toString()"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(s, "if (if (a != null) x else y != null)"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(s, "if (if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")"))))) &&
                    (
                      al_equal(xarWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
                      (
                        al_equal(xarWrapRecv("[1] + [2]"), "([1] + [2])") &&
                        (
                          al_equal(xarGoWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
                          (
                            al_equal(xarCppWrapRecv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
                            (
                              al_equal(xarT21PatBinders([sym("record"), [sym(":s")], [sym(":t"), sym(":opt"), sym("u"), "fb"]], null), [sym("u"), sym("s")]) &&
                              (
                                al_bool((!(al_truthy(xarStrContainsP(s, "10000L,\n        20000L,"))))) &&
                                (
                                  al_bool((!(al_truthy(xarStrContainsP(s, "s.size"))))) &&
                                  (
                                    al_bool((!(al_truthy(xarStrContainsP(s, "s2.size"))))) &&
                                    (
                                      al_bool((!(al_truthy(xarStrContainsP(s, "error(\"non-exhaustive\")"))))) &&
                                      (
                                        al_bool((!(al_truthy(xarStrContainsP(s, "Map<String? /* 'a | 'b */, Long>"))))) &&
                                        al_bool((!(al_truthy(xarStrContainsP(s, "opt/ */bin")))))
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
          : null
      )
      : null
  );
}

/** Optional external `swiftc -parse` check; emits `[SKIP]` when `swiftc` is unavailable. */
// local
/** @param {string} code @caps (!io !fs !exec) @returns {boolean} */
function xarStSwiftToolCheck(td, code) {
  const swb = xarWhichCached("swiftc", td);
  if (al_equal(swb, "")) {
    xarSkip("swiftc", "swift syntax check", (td + "/x"));
    return true;
  } else {
    const p = xarPathJoin(td, "st_check.swift");
    const _w = writeFile(p, code);
    const r = sysExec([swb, "-parse", p], "");
    xarSafeUnlink(p);
    return al_bool((head(r) === 0n));
  }
}

/** Optional external `kotlinc` check on the standalone fixture; emits `[SKIP]` when `kotlinc` is unavailable. */
// local
/** @param {string} code @caps (!io !fs !exec) @returns {boolean} */
function xarStKotlinToolCheck(td, code) {
  const ktb = xarWhichCached("kotlinc", td);
  if (al_equal(ktb, "")) {
    xarSkip("kotlinc", "kotlin syntax check", (td + "/x"));
    return true;
  } else {
    const p = xarPathJoin(td, "st_check.kt");
    const jar = xarPathJoin(td, "st_check.jar");
    const _w = writeFile(p, code);
    const r = sysExec([ktb, p, "-d", jar], "");
    xarSafeUnlink(p);
    xarSafeUnlink(jar);
    return al_bool((head(r) === 0n));
  }
}

/** Self-test case 50: Swift renderer (`--lang swift`) core language, regressions (H1-H5/M1-M9), mobile UI, `--annotate`, determinism, and balanced syntax. */
/** @caps (!io !fs !exec) */
function xarStSwift(td) {
  const csrc = xarStSkStandaloneSrc();
  const esrc = xarStSkEdgeSrc();
  const msrc = xarStSkTouchSrc();
  const rsrc = xarStSkRegressSrc();
  const cp = xarParseLisp(csrc);
  const ep = xarParseLisp(esrc);
  const mp = xarParseLisp(msrc);
  const rp = xarParseLisp(rsrc);
  if (((head(cp) === null) || (head(ep) === null) || (head(mp) === null) || (head(rp) === null))) {
    return xarStReport("swift-renderer", null, "self-test source parse error");
  } else {
    const [sw1, _d1, _s1, _e1, _l1] = xarRenderProgramSrc(csrc, tail(cp), "swift", null);
    const [sw2, _d2, _s2, _e2, _l2] = xarRenderProgramSrc(csrc, tail(cp), "swift", null);
    const [swAnn, _d3, _s3, _e3, _l3] = xarRenderProgramSrc(csrc, tail(cp), "swift", true);
    const [swEdge, _d4, _s4, _e4, _l4] = xarRenderProgramSrc(esrc, tail(ep), "swift", null);
    const [swMob, _d5, _s5, _e5, _l5] = xarRenderProgramSrc(msrc, tail(mp), "swift", null);
    const [swReg, _d6, _s6, _e6, _l6] = xarRenderProgramSrc(rsrc, tail(rp), "swift", null);
    const det = al_equal(sw1, sw2);
    const bal = (
      al_truthy(xarStSkBalancedP(sw1))
        ? (
          al_truthy(xarStSkBalancedP(swAnn))
            ? (al_truthy(xarStSkBalancedP(swEdge)) ? xarStSkBalancedP(swMob) : null)
            : null
        )
        : null
    );
    const coreOk = (
      al_truthy(xarHasAll(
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
        ? al_bool((!(al_truthy(xarStrContainsP(sw1, "_ _:")))))
        : null
    );
    const edgeOk = xarHasAll(
      swEdge,
      "typealias RegPid = Any? /* pid<[Any]> */",
      "if case Option.some(let _p0) = __match { return _p0 == 0 }",
      "(_p0 == 1 || _p0 == 2)",
      "default:\n        fatalError(\"non-exhaustive\")",
      "[\"a\", x]",
      "State(count: 9)",
      "(s2 is State)",
      "case \"a\", \"b\":"
    );
    const regOk = xarStSwiftRegressOk(swReg);
    const annOk = xarStrContainsP(swAnn, "// Alien: (struct state (count i64))");
    const mobOk = xarHasAll(
      swMob,
      "struct State {",
      "func `init`() -> State {",
      "func update(_ s: State, _ ev: Event) -> Any?",
      "State(count: 0)",
      "State(count: s.count + 1)",
      "evHandlerId(ev) == 1",
      "vVstack(",
      "\"Count: \" + String(s.count)",
      "vButton(3, buttonStyle, \"Increment\", 1)"
    );
    const toolOk = (al_truthy(xarStSwiftToolCheck(td, sw1)) ? xarStSwiftToolCheck(td, swEdge) : null);
    const ok = (
      al_truthy(det)
        ? (
          al_truthy(bal)
            ? (
              al_truthy(coreOk)
                ? (
                  al_truthy(edgeOk)
                    ? (al_truthy(regOk) ? (al_truthy(annOk) ? (al_truthy(mobOk) ? toolOk : null) : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xarStReport(
      "swift-renderer",
      ok,
      (
        al_truthy(ok)
          ? "swift struct/indirect-enum/switch-where/nested-pat/let/cond/lambda/private/effects/refinements/keywords/annotate/mobile-UI/regressions balanced and deterministic"
          : xarStMFlags(
            "det"(det),
            "bal"(bal),
            "core"(coreOk),
            "edge"(edgeOk),
            "reg"(regOk),
            "ann"(annOk),
            "mob"(mobOk),
            "tool"(toolOk)
          )
      )
    );
  }
}

/** Verify standalone alien-render --out rejects symlinks, input aliasing, and directories without clobbering targets. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarStOutGuardOk(td) {
  const srcP = xarPathJoin(td, "og_src.aln");
  const tgtP = xarPathJoin(td, "og_tgt.txt");
  const symP = xarPathJoin(td, "og_sym.out");
  const _w1 = writeFile(srcP, "(def f ((x i64)) -> i64 (+ x 1))\n");
  const _w2 = writeFile(tgtP, "KEEP");
  const _ln = sysExec(["/bin/ln", "-s", tgtP, symP], "");
  const selfBin = head(sysArgv());
  const rSym = sysExec(
    ["/bin/sh", "-c", "exec -- \"$@\"", "_", selfBin, "--file", srcP, "--lang", "py", "--out", symP],
    ""
  );
  const rAli = sysExec(
    ["/bin/sh", "-c", "exec -- \"$@\"", "_", selfBin, "--file", srcP, "--lang", "py", "--out", srcP],
    ""
  );
  const rDir = sysExec(
    ["/bin/sh", "-c", "exec -- \"$@\"", "_", selfBin, "--file", srcP, "--lang", "py", "--out", td],
    ""
  );
  const ok = (
    (!(head(rSym) === 0n))
      ? (
        al_equal(readFile(tgtP), "KEEP")
          ? (
            (!(head(rAli) === 0n))
              ? (al_truthy(xarStrContainsP(readFile(srcP), "(def f")) ? al_bool((!(head(rDir) === 0n))) : null)
              : null
          )
          : null
      )
      : null
  );
  xarSafeUnlink(symP);
  xarSafeUnlink(tgtP);
  xarSafeUnlink(srcP);
  return ok;
}

/** Self-test case 51: Kotlin renderer (`--lang kotlin` / `kt`) core language, regressions (H2-H5/M2-M9), mobile UI, `--annotate`, determinism, and balanced syntax. */
/** @caps (!io !fs !exec) */
function xarStKotlin(td) {
  const csrc = xarStSkStandaloneSrc();
  const esrc = xarStSkEdgeSrc();
  const msrc = xarStSkTouchSrc();
  const rsrc = xarStSkRegressSrc();
  const cp = xarParseLisp(csrc);
  const ep = xarParseLisp(esrc);
  const mp = xarParseLisp(msrc);
  const rp = xarParseLisp(rsrc);
  if (((head(cp) === null) || (head(ep) === null) || (head(mp) === null) || (head(rp) === null))) {
    return xarStReport("kotlin-renderer", null, "self-test source parse error");
  } else {
    const [kt1, _d1, _s1, _e1, _l1] = xarRenderProgramSrc(csrc, tail(cp), "kotlin", null);
    const [kt2, _d2, _s2, _e2, _l2] = xarRenderProgramSrc(csrc, tail(cp), "kotlin", null);
    const [ktAnn, _d3, _s3, _e3, _l3] = xarRenderProgramSrc(csrc, tail(cp), "kotlin", true);
    const [ktEdge, _d4, _s4, _e4, _l4] = xarRenderProgramSrc(esrc, tail(ep), "kotlin", null);
    const [ktMob, _d5, _s5, _e5, _l5] = xarRenderProgramSrc(msrc, tail(mp), "kotlin", null);
    const [ktReg, _d6, _s6, _e6, _l6] = xarRenderProgramSrc(rsrc, tail(rp), "kotlin", null);
    const det = al_equal(kt1, kt2);
    const bal = (
      al_truthy(xarStSkBalancedP(kt1))
        ? (
          al_truthy(xarStSkBalancedP(ktAnn))
            ? (al_truthy(xarStSkBalancedP(ktEdge)) ? xarStSkBalancedP(ktMob) : null)
            : null
        )
        : null
    );
    const coreOk = xarHasAll(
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
    );
    const edgeOk = xarHasAll(
      ktEdge,
      "typealias RegPid = Any? /* pid<List<Any?>> */",
      "o is Option.Some && o.`val` == 0L -> {",
      "o is Option.Some && (o.`val` == 1L || o.`val` == 2L) -> {",
      "else -> {\n            error(\"non-exhaustive\")",
      "listOf(\"a\", x)",
      "private fun alInit",
      "s.copy(count = 9L)",
      "(s2 is State)",
      "\"a\", \"b\" -> {"
    );
    const regOk = xarStKotlinRegressOk(ktReg);
    const annOk = xarStrContainsP(ktAnn, "// Alien: (struct state (count i64))");
    const mobOk = (
      al_truthy(xarHasAll(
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
        "vButton(3L, buttonStyle, \"Increment\", 1L)"
      ))
        ? al_bool((!(al_truthy(xarStrContainsP(ktMob, "-1L,\n        -1L,")))))
        : null
    );
    const toolOk = xarStKotlinToolCheck(td, kt1);
    const outOk = xarStOutGuardOk(td);
    const ok = (
      al_truthy(det)
        ? (
          al_truthy(bal)
            ? (
              al_truthy(coreOk)
                ? (
                  al_truthy(edgeOk)
                    ? (
                      al_truthy(regOk)
                        ? (al_truthy(annOk) ? (al_truthy(mobOk) ? (al_truthy(toolOk) ? outOk : null) : null) : null)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xarStReport(
      "kotlin-renderer",
      ok,
      (
        al_truthy(ok)
          ? "kotlin data-class/sealed-interface/when/nested-pat/val/lambda/private/effects/refinements/keywords/dollar-escape/annotate/mobile-UI/regressions balanced and deterministic"
          : xarStMFlags(
            "det"(det),
            "bal"(bal),
            "core"(coreOk),
            "edge"(edgeOk),
            "reg"(regOk),
            "ann"(annOk),
            "mob"(mobOk),
            "tool"(toolOk),
            "out"(outOk)
          )
      )
    );
  }
}

