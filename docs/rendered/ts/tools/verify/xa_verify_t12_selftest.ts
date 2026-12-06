// [Alien pure view (ts) | 16 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Wave-T12 positives, part 1 (feature #4): singleton symbol literal types, closed and mixed symbol unions, and
 * exhaustive `case` over a closed union driven by the BARE symbol keys the compiler actually matches.
 */
// local
function xanStT12GoodSym(meth: unknown): unknown {
  return [
    (meth + " (def code ((m Method)) -> i64 (ensures (>= result 200))" + " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
    (meth + " (def code ((m Method)) -> i64 (ensures (>= result 200))" + " (case m ((get post) 200) ((put delete) 204)))"),
    (meth + " (def code ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get) 200) (t 1)))"),
    "(def c ((m 'ok)) -> i64 (case m ((ok) 1)))",
    "(def c ((b bool)) -> 'ok 'ok)",
    "(type Ok 'ok) (def c ((m Ok)) -> i64 (case m ((ok) 1)))",
    "(def c ((m (or 'ok str))) -> i64 1)",
    (meth + " (def g ((s sym)) -> i64 1) (def c ((m Method)) -> i64 (g m))"),
    (meth + " (def wide ((m Method)) -> i64 1) (def c ((m (or 'get 'post))) -> i64 (wide m))"),
    (meth + " (struct S (m Method)) (def c () -> S (make-S 'get))"),
    (meth + " (def code ((m Method)) -> i64 (ensures (>= result 200))" + " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))" + " (def c () -> i64 (code 'get))"),
    (meth + " (def idem ((m Method)) -> bool (case m ((get) t) ((put) t) ((post) nil) ((delete) t)))" + " (def c () -> bool (idem 'post))")
  ];
}

/**
 * Wave-T12 positives, part 2 (feature #5): symbolic length indexes, the entry length-equality precondition, a
 * length-preserving return, and acceptance of the unmodelled float lanes.
 */
// local
function xanStT12GoodVlen(): unknown {
  return [
    ("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int" + " (requires (and (>= i 0) (< i (i64-vec-len a)))) (i64-vec-ref b i))"),
    ("(def (at3 N) ((a (vec i64 N)) (b (vec i64 N)) (i i64)) -> i64" + " (requires (and (>= i 0) (< i (vec-len a)))) (vec-ref b i))"),
    ("(def (q N) ((a (i64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)" + " (= (i64-vec-len b) (i64-vec-len c)))"),
    "(def (q N) ((a (i64-vec N)) (b (vec i64 N))) -> bool (ensures result) (= (i64-vec-len a) (vec-len b)))",
    "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) a)",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 7)",
    "(def (dot N) ((a (f32-vec N)) (b (f32-vec N))) -> i64 7)",
    ("(def (q N) ((a (f64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)" + " (= (i64-vec-len b) (i64-vec-len c)))"),
    "(def f ((a (i64-vec 4))) -> i64 (i64-vec-len a))",
    ("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)" + " (def c ((x (i64-vec 4)) (y (i64-vec 4))) -> int (q x y))"),
    ("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)" + " (def (c M) ((x (i64-vec M)) (y (i64-vec M))) -> int (q x y))"),
    ("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)" + " (def c ((x (i64-vec 4))) -> int (q x x))")
  ];
}

/**
 * Wave-T12 positives, part 3 (feature #6): refinement aliases on parameters and returns, chained refinements,
 * struct and ADT field invariants, accessor invariants usable downstream and the -with-<field> precondition.
 */
// local
function xanStT12GoodRefine(port: unknown, ep: unknown): unknown {
  return [
    (port + " (def f ((x Port)) -> i64 (ensures (>= result 1)) x)"),
    ("(type Port (i64 p (and (>= p 1) (<= p 65535))))" + " (def f ((x Port)) -> i64 (ensures (<= result 65535)) x)"),
    (port + " (def f ((x i64)) -> Port (requires (and (>= x 1) (<= x 65535))) x)"),
    (port + " (type PrivPort (Port p (<= p 1023)))" + " (def f ((x PrivPort)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
    "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
    (ep + " (def f ((h str) (p i64)) -> Endpoint" + " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535)))) (make-Endpoint h p))"),
    (ep + " (def f ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))"),
    (ep + " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 80))"),
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 1))",
    ("(struct Interval (lo i64) (hi (i64 h (>= h 0))))" + " (def f ((i Interval)) -> int (ensures (>= result 0)) (Interval-hi i))"),
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 1))"
  ];
}

/**
 * Wave-T12 negatives, part 1 (feature #4): every singleton-symbol annotation and every `case` arm the model
 * cannot discharge must fail closed, including the quoted case key that can never match a symbol scrutinee.
 */
// local
function xanStT12BadSym(meth: unknown): unknown {
  return [
    (meth + " (def code ((m Method)) -> i64 (ensures (>= result 205))" + " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200)))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 1) ((post) 1) ((put) 1) ((delete) 1) ((geet) 2)))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((geet) 1) (t 2)))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 1) ((get) 2) (t 3)))"),
    (meth + " (def c ((m Method)) -> i64 (case m (('get) 200) (t 1)))"),
    "(def c ((m sym)) -> i64 (case m (('get) 200) (t 1)))",
    "(type M1 (or 'get)) (def c ((m M1)) -> i64 1)",
    "(def c ((m (or 'get 'get))) -> i64 1)",
    "(def c ((m 'nil)) -> i64 1)",
    "(def c ((m 't)) -> i64 1)",
    "(def c ((m '(a b))) -> i64 1)",
    "(def c ((m '3)) -> i64 1)",
    "(def c ((m (vec 'ok))) -> i64 1)",
    "(def c ((m (? 'ok))) -> i64 1)",
    "(def c ((m (map str 'ok))) -> i64 1)",
    "(def c ((m (list 'ok))) -> i64 1)",
    (meth + " (def c ((m Method)) -> i64 1) (def g ((s sym)) -> i64 (c s))"),
    (meth + " (def narrow ((m (or 'get 'post))) -> i64 1) (def c ((m Method)) -> i64 (narrow m))"),
    "(def c ((b bool)) -> 'ok 'nope)",
    (meth + " (struct S (m Method)) (def c () -> S (make-S 'nope))")
  ];
}

/**
 * Wave-T12 negatives, part 2 (feature #5): every length annotation nothing discharges, and every call site that
 * would instantiate one length variable two different ways.
 */
// local
function xanStT12BadVlen(qsig: unknown): unknown {
  return [
    "(def f ((a (i64-vec N))) -> i64 1)",
    "(def (f N) ((a (vec N N))) -> i64 1)",
    "(def (mk N) ((x i64)) -> (i64-vec N) (i64-vec-make 3 x))",
    "(def (f N) ((a (f64-vec N))) -> (f64-vec N) a)",
    "(def (f N) ((a (list (i64-vec N)))) -> i64 1)",
    "(def (f N) ((a (vec (i64-vec N)))) -> i64 1)",
    "(def f ((a (f64-vec 4))) -> i64 1)",
    "(def f ((a (f32-vec 4))) -> i64 1)",
    "(def (q N) ((a (i64-vec N))) -> bool (ensures result) (> (i64-vec-len a) 0))",
    ("(def (q N M) ((a (i64-vec N)) (b (i64-vec M))) -> bool (ensures result)" + " (= (i64-vec-len a) (i64-vec-len b)))"),
    ("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int" + " (requires (>= i 0)) (i64-vec-ref b i))"),
    "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) (i64-vec-make 3 0))",
    (qsig + " (def c ((x (i64-vec 4)) (y (i64-vec 8))) -> int (q x y))"),
    (qsig + " (def (c M N) ((x (i64-vec M)) (y (i64-vec N))) -> int (q x y))"),
    (qsig + " (def (c M) ((x (i64-vec 4)) (y (i64-vec M))) -> int (q x y))")
  ];
}

/**
 * Wave-T12 negatives, part 3 (feature #6): refinement predicates nothing discharges, capture, cycles, and the
 * raw positional write that could forge a value violating a field invariant.
 */
// local
function xanStT12BadRefine(port: unknown, ep: unknown): unknown {
  return [
    (port + " (def f ((x i64)) -> Port x)"),
    (port + " (type PrivPort (Port p (<= p 1023))) (def f ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)"),
    "(type Bad (i64 p)) (def f ((x Bad)) -> i64 x)",
    "(type (Bad a) (i64 p (> p 0))) (def f ((x i64)) -> i64 x)",
    (port + " (def f ((x (vec Port))) -> i64 1)"),
    (port + " (def f ((x (list Port))) -> i64 1)"),
    (port + " (def f ((x i64)) -> (vec Port) (vec-make 1 x))"),
    (port + " (def f ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))"),
    (port + " (def f ((x i64)) -> (? Port) x)"),
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
    "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 lo)",
    "(type A (B p (> p 0))) (type B (A q (< q 9))) (def f ((x A)) -> i64 x)",
    (ep + " (def f () -> Endpoint (make-Endpoint \"ok\" 0))"),
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 -1))",
    (ep + " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))"),
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 -1))",
    ("(type NonNeg (i64 n (>= n 0))) (struct S (v NonNeg))" + " (def f ((xs (vec S))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))" + " (S-v (vec-ref xs 0)))"),
    "(struct P2 (a i64)) (def f ((s P2)) -> i64 (P2-a (vec-set s 0 1)))",
    "(data B2 (R2 (lo i64))) (def f ((s B2)) -> i64 (match (vec-set s 0 1) ((R2 x) x)))"
  ];
}

/**
 * Wave-T12 adversarial-review regressions, positives: a plain alias INHERITS the refinement it points at, a
 * closed-union struct field carries its membership through the accessor, and an effectful body may still build
 * a type that declares no invariant.
 */
// local
function xanStT12GoodReview(port: unknown, meth2: unknown): unknown {
  return [
    (port + " (type A Port) (def f ((x A)) -> i64 (ensures (>= result 1)) x)"),
    (port + " (type A Port) (type A2 A) (def f ((x A2)) -> i64 (ensures (>= result 1)) x)"),
    (meth2 + " (struct S (m Method)) (def f ((s S)) -> Method (S-m s))"),
    (meth2 + " (struct S (m Method)) (def f ((s S)) -> i64 (ensures (>= result 200))" + " (case (S-m s) ((get) 200) ((post) 201)))"),
    "(struct P (a i64)) (def ok () (!io) -> P (make-P 1))",
    "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
    "(def f ((c bool)) -> i64 (ensures (>= result 0)) (let ((m (if c 'get 'post))) (case m ((get) 1) ((post) 2) ((put) 3) (t 0))))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq 'get x)) (case x ((post) 2) ((put) 3)) 0))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))",
    (port + " (def f ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))"),
    (port + " (def f ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))"),
    "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def f ((x P) (y Q)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))",
    "(type P (i64 p (>= p 1))) (type Q (P p (<= p 10))) (def f ((x Q)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)"
  ];
}

/**
 * Wave-T12 adversarial-review regressions, negatives: an effectful body can never establish a field invariant,
 * a plain alias never silently drops the predicate it points at, a refinement never captures a free name, and
 * the raw-write guard fires exactly on the types that declare an invariant.
 */
// local
function xanStT12BadReview(port: unknown, meth2: unknown): unknown {
  return [
    (port + " (struct E (port Port)) (def forge () (!io) -> E (make-E \"x\" 0))"),
    (port + " (struct E (port Port)) (def forge ((e E)) (!io) -> E (E-with-port e 0))"),
    "(type NN (i64 n (>= n 0))) (data B (R (lo NN))) (def forge () (!io) -> B (R -1))",
    (port + " (type A Port) (type B (A q (<= q 1023))) (def g ((x i64)) -> B (requires (<= x 1023)) x)"),
    (port + " (type A Port) (def h ((x i64)) -> A x)"),
    "(type Q (i64 p (> p lo))) (def f ((lo i64) (y Q)) -> i64 y)",
    "(type NN (i64 n (>= n 0))) (struct P (a NN)) (def f ((s P)) -> int (P-a (put s 0 1)))",
    (meth2 + " (struct S (m Method)) (def c () -> S (make-S 'nope))")
  ];
}

/**
 * Wave-T12 coordinator-review regressions, positives: the updater and the accessor still work on a VALIDATED
 * receiver, a chained alias over a plain alias keeps the inherited predicate, and a let-bound alias of one
 * rigid length variable still agrees with itself at a call site.
 */
// local
function xanStT12GoodReview2(port: unknown): unknown {
  return [
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f ((v Interval)) -> int (ensures (>= result 0)) (Interval-hi (Interval-with-lo v 0)))",
    (port + " (struct E (port Port) (n i64)) (def f ((e E)) -> E (E-with-n e 5))"),
    (port + " (type A Port) (type B (A q (<= q 1023)))" + " (def f ((x B)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
    ("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)" + " (def (ok M) ((p (f64-vec M)) (q (f64-vec M))) -> i64 (let ((x p) (y q)) (dot x y)))"),
    "(module m (export P f) (type P (i64 p (>= p 1))) (def f ((x P)) -> i64 (ensures (>= result 1)) x))"
  ];
}

/**
 * Wave-T12 coordinator-review regressions, negatives: the functional updater must never launder an
 * unvalidated struct into a validated one, a length variable may not reach the return type on an unmodelled
 * lane, a let-bound alias may not hide a call-site length disagreement, and an alias may not erase a
 * refinement by mentioning it in a nested position.
 */
// local
function xanStT12BadReview2(port: unknown): unknown {
  return [
    (port + " (type NES (str s (> (len s) 0))) (struct Endpoint (host NES) (port Port))" + " (def launder ((xs (vec Endpoint))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1))" + " (Endpoint-port (Endpoint-with-host (vec-ref xs 0) \"ok\")))"),
    ("(struct Interval (lo i64) (hi (i64 h (>= h 0))))" + " (def launder-raw ((xs (vec Interval))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))" + " (Interval-hi (Interval-with-lo (vec-ref xs 0) 0)))"),
    "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec N)) (c f64-vec)) -> (f64-vec N) c)",
    ("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)" + " (def (bad M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))"),
    ("(def (q2 N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)" + " (def (bad M K) ((p (i64-vec M)) (r (i64-vec K))) -> int (let ((x p) (y r)) (q2 x y)))"),
    (port + " (type Ports (vec Port)) (def bad-nested ((xs Ports)) -> i64 1)"),
    (port + " (type OP (? Port)) (def bad-opt ((x OP)) -> i64 1)")
  ];
}

/**
 * Build a source fragment repeating a template with a counter, used to exercise the Wave-T12 resource caps
 * without checking a hand-written thousand-arm literal into the suite.
 */
// local
function xanStT12Repeat(n: unknown, pfx: unknown, sfx: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xanStT12Repeat(al_wrap((n - 1n)), pfx, sfx, (acc + " " + pfx + al_str(n) + sfx));
  }
}

/**
 * Build a chain of CHAINED refinement aliases, each conjoining one more predicate. Emitted deepest-first so
 * the closure cannot memoize its way down one link at a time, which is what the depth cap guards against.
 * A chain of plain aliases is deliberately not capped: it accumulates nothing.
 */
// local
function xanStT12Chain(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i < 1n)) {
    return acc;
  } else {
    return xanStT12Chain(al_wrap((i - 1n)), n, (acc + " (type C" + al_str(i) + " (C" + al_str(al_wrap((i - 1n))) + " q" + al_str(i) + " (>= q" + al_str(i) + " 0)))"));
  }
}

/** Build a chain of PLAIN aliases over one refinement alias, which stays linear and must keep verifying. */
// local
function xanStT12PlainChain(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    return xanStT12PlainChain(al_wrap((i + 1n)), n, (acc + " (type D" + al_str(i) + " D" + al_str(al_wrap((i - 1n))) + ")"));
  }
}

/**
 * Wave-T12 resource-bound and binder-hygiene regressions: every pathological annotation fails closed with a
 * clear message instead of running the verifier out of time, and a binder may not shadow a declaration.
 */
// local
function xanStT12BadLimits(): unknown {
  return [
    ("(def c ((m (or" + xanStT12Repeat(600n, "'s", "", "") + "))) -> i64 1)"),
    ("(type Many (i64 p" + xanStT12Repeat(70n, "(>= p ", ")", "") + ")) (def f ((x Many)) -> i64 x)"),
    (xanStT12Chain(40n, 40n, "") + " (type C0 (i64 p (>= p 0))) (def f ((x C40)) -> i64 x)"),
    "(type C0 (i64 p (>= p 0))) (type C1 (C0 cat (>= cat 1))) (def f ((x C1)) -> i64 x)",
    "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
    "(module m (export f) (struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x))",
    "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
    "(struct Foo (a i64)) (struct S (v (i64 Foo (> Foo 0)))) (def f ((s S)) -> int (S-v s))"
  ];
}

/** Wave-T12 resource-bound positives: an annotation comfortably inside every cap still verifies. */
// local
function xanStT12GoodLimits(): unknown {
  return [
    ("(def c ((m (or" + xanStT12Repeat(10n, "'s", "", "") + "))) -> i64 1)"),
    ("(type Many (i64 p" + xanStT12Repeat(8n, "(>= p -", ")", "") + "))" + " (def f ((x Many)) -> i64 (ensures (>= result -8)) x)"),
    (xanStT12Chain(8n, 8n, "") + " (type C0 (i64 p (>= p 0)))" + " (def f ((x C8)) -> i64 (ensures (>= result 0)) x)"),
    ("(type D0 (i64 p (>= p 0)))" + xanStT12PlainChain(1n, 40n, "") + " (def f ((x D40)) -> i64 (ensures (>= result 0)) x)")
  ];
}

/**
 * Test 27 (Wave-T12): singleton symbol literal types with exhaustive `case` (#4), polymorphic length-indexed
 * vectors (#5) and refinement type aliases with struct/ADT field invariants (#6). Every positive carries real
 * kernel certificates and every negative fails closed for its own stated reason. The headline obligations are
 * that a closed symbol union plus an exhaustive case discharges a real contract while its FALSE variant is
 * refuted, that only the length RELATION (never an absolute length) is assumed for a symbolic index, and that
 * a refinement predicate is proved at every construction site before any accessor may assume it.
 */
/** @caps (!io !try) */
export function xanStT12SymPolyvecRefine(): unknown {
  const meth = "(type Method (or 'get 'post 'put 'delete))";
  const meth2 = "(type Method (or 'get 'post))";
  const port = "(type Port (i64 p (>= p 1) (<= p 65535)))";
  const ep = (port + " (type NES (str s (> (len s) 0)))" + " (struct Endpoint (host NES) (port Port))");
  const qsig = "(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)";
  const good = append(
    xanStT12GoodSym(meth),
    append(
      xanStT12GoodVlen(),
      append(
        xanStT12GoodRefine(port, ep),
        append(xanStT12GoodReview(port, meth2), append(xanStT12GoodReview2(port), xanStT12GoodLimits()))
      )
    )
  );
  const bad = append(
    xanStT12BadSym(meth),
    append(
      xanStT12BadVlen(qsig),
      append(
        xanStT12BadRefine(port, ep),
        append(xanStT12BadReview(port, meth2), append(xanStT12BadReview2(port), xanStT12BadLimits()))
      )
    )
  );
  const gr = xanStAllRejectedNot(good, 0n);
  const br = xanStAllRejected(bad, 0n);
  const cnt = xanVerifySource((meth + " (def code ((m Method)) -> i64 (ensures (>= result 200))" + " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"));
  const cnt6 = xanVerifySource((ep + " (def f ((h str) (p i64)) -> Endpoint" + " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535))))" + " (make-Endpoint h p))"));
  const eq1 = xanVerifyOptEquiv(
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 200) (t (+ 1 0))))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))")
  );
  const eq2 = xanVerifyOptEquiv(
    "(def (copy N) ((a (i64-vec N))) -> int (+ (i64-vec-len a) 0))",
    "(def (copy N) ((a (i64-vec N))) -> int (i64-vec-len a))"
  );
  const eqb1 = xanVerifyOptEquiv(
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))"),
    (meth + " (def c ((m Method)) -> i64 (case m ((get) 201) (t 1)))")
  );
  const ok = (
    al_truthy(head(gr))
      ? (
        al_truthy(head(br))
          ? (
            al_truthy(head(cnt))
              ? (
                al_truthy(head(cnt6))
                  ? (al_truthy(head(eq1)) ? (al_truthy(head(eq2)) ? al_bool((head(eqb1) === null)) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xanStReport(
    "t12-sym-polyvec-refine",
    ok,
    ((!al_truthy(head(gr))) ? ("positive suite failed: " + al_str(tail(gr))) : ((!al_truthy(head(br))) ? ("negative suite failed: " + al_str(tail(br))) : ((!al_truthy(head(cnt))) ? ("counted symbol-union positive failed: " + al_str(tail(cnt))) : ((!al_truthy(head(cnt6))) ? ("counted field-invariant positive failed: " + al_str(tail(cnt6))) : ((!al_truthy(head(eq1))) ? ("closed-union case equivalence failed: " + al_str(tail(eq1))) : ((!al_truthy(head(eq2))) ? ("length-indexed equivalence failed: " + al_str(tail(eq2))) : (al_truthy(head(eqb1)) ? "a drifted closed-union case body was accepted as equivalent" : ("positive=" + al_str(tail(gr)) + " rejected=" + al_str(tail(br)) + "/" + al_str(tail(br)) + " case_vcs=" + al_str(al_at(tail(cnt), 3n)) + " case_kernel_certs=" + al_str(al_at(tail(cnt), 4n)) + " field_vcs=" + al_str(al_at(tail(cnt6), 3n)) + " field_kernel_certs=" + al_str(al_at(tail(cnt6), 4n)) + " equiv_valid=2/2 equiv_bad_rejected=1/1"))))))))
  );
}

