// [Alien pure view (rust) | 18 fns, 0 structs | 1 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Wave-T12 positives, part 1 (feature #4): singleton symbol literal types, closed and mixed symbol unions, and
/// exhaustive `case` over a closed union driven by the BARE symbol keys the compiler actually matches.
// local
fn xan_st_t12_good_sym(meth: Val) -> Val {
    vec![
        concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
        concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get post) 200) ((put delete) 204)))"),
        concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get) 200) (t 1)))"),
        "(def c ((m 'ok)) -> i64 (case m ((ok) 1)))",
        "(def c ((b bool)) -> 'ok 'ok)",
        "(type Ok 'ok) (def c ((m Ok)) -> i64 (case m ((ok) 1)))",
        "(def c ((m (or 'ok str))) -> i64 1)",
        concat(meth, " (def g ((s sym)) -> i64 1) (def c ((m Method)) -> i64 (g m))"),
        concat(meth, " (def wide ((m Method)) -> i64 1) (def c ((m (or 'get 'post))) -> i64 (wide m))"),
        concat(meth, " (struct S (m Method)) (def c () -> S (make-S 'get))"),
        concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))", " (def c () -> i64 (code 'get))"),
        concat(meth, " (def idem ((m Method)) -> bool (case m ((get) t) ((put) t) ((post) nil) ((delete) t)))", " (def c () -> bool (idem 'post))")
    ]
}

/// Wave-T12 positives, part 2 (feature #5): symbolic length indexes, the entry length-equality precondition, a
/// length-preserving return, and acceptance of the unmodelled float lanes.
// local
fn xan_st_t12_good_vlen() -> Val {
    vec![
        concat("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int", " (requires (and (>= i 0) (< i (i64-vec-len a)))) (i64-vec-ref b i))"),
        concat("(def (at3 N) ((a (vec i64 N)) (b (vec i64 N)) (i i64)) -> i64", " (requires (and (>= i 0) (< i (vec-len a)))) (vec-ref b i))"),
        concat("(def (q N) ((a (i64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)", " (= (i64-vec-len b) (i64-vec-len c)))"),
        "(def (q N) ((a (i64-vec N)) (b (vec i64 N))) -> bool (ensures result) (= (i64-vec-len a) (vec-len b)))",
        "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) a)",
        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 7)",
        "(def (dot N) ((a (f32-vec N)) (b (f32-vec N))) -> i64 7)",
        concat("(def (q N) ((a (f64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)", " (= (i64-vec-len b) (i64-vec-len c)))"),
        "(def f ((a (i64-vec 4))) -> i64 (i64-vec-len a))",
        concat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def c ((x (i64-vec 4)) (y (i64-vec 4))) -> int (q x y))"),
        concat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def (c M) ((x (i64-vec M)) (y (i64-vec M))) -> int (q x y))"),
        concat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def c ((x (i64-vec 4))) -> int (q x x))")
    ]
}

/// Wave-T12 positives, part 3 (feature #6): refinement aliases on parameters and returns, chained refinements,
/// struct and ADT field invariants, accessor invariants usable downstream and the -with-<field> precondition.
// local
fn xan_st_t12_good_refine(port: Val, ep: Val) -> Val {
    vec![
        concat(port, " (def f ((x Port)) -> i64 (ensures (>= result 1)) x)"),
        concat("(type Port (i64 p (and (>= p 1) (<= p 65535))))", " (def f ((x Port)) -> i64 (ensures (<= result 65535)) x)"),
        concat(port, " (def f ((x i64)) -> Port (requires (and (>= x 1) (<= x 65535))) x)"),
        concat(port, " (type PrivPort (Port p (<= p 1023)))", " (def f ((x PrivPort)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
        "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
        concat(ep, " (def f ((h str) (p i64)) -> Endpoint", " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535)))) (make-Endpoint h p))"),
        concat(ep, " (def f ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))"),
        concat(ep, " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 80))"),
        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 1))",
        concat("(struct Interval (lo i64) (hi (i64 h (>= h 0))))", " (def f ((i Interval)) -> int (ensures (>= result 0)) (Interval-hi i))"),
        "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 1))"
    ]
}

/// Wave-T12 negatives, part 1 (feature #4): every singleton-symbol annotation and every `case` arm the model
/// cannot discharge must fail closed, including the quoted case key that can never match a symbol scrutinee.
// local
fn xan_st_t12_bad_sym(meth: Val) -> Val {
    vec![
        concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 205))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 1) ((post) 1) ((put) 1) ((delete) 1) ((geet) 2)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((geet) 1) (t 2)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 1) ((get) 2) (t 3)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m (('get) 200) (t 1)))"),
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
        concat(meth, " (def c ((m Method)) -> i64 1) (def g ((s sym)) -> i64 (c s))"),
        concat(meth, " (def narrow ((m (or 'get 'post))) -> i64 1) (def c ((m Method)) -> i64 (narrow m))"),
        "(def c ((b bool)) -> 'ok 'nope)",
        concat(meth, " (struct S (m Method)) (def c () -> S (make-S 'nope))")
    ]
}

/// Wave-T12 negatives, part 2 (feature #5): every length annotation nothing discharges, and every call site that
/// would instantiate one length variable two different ways.
// local
fn xan_st_t12_bad_vlen(qsig: Val) -> Val {
    vec![
        "(def f ((a (i64-vec N))) -> i64 1)",
        "(def (f N) ((a (vec N N))) -> i64 1)",
        "(def (mk N) ((x i64)) -> (i64-vec N) (i64-vec-make 3 x))",
        "(def (f N) ((a (f64-vec N))) -> (f64-vec N) a)",
        "(def (f N) ((a (list (i64-vec N)))) -> i64 1)",
        "(def (f N) ((a (vec (i64-vec N)))) -> i64 1)",
        "(def f ((a (f64-vec 4))) -> i64 1)",
        "(def f ((a (f32-vec 4))) -> i64 1)",
        "(def (q N) ((a (i64-vec N))) -> bool (ensures result) (> (i64-vec-len a) 0))",
        concat("(def (q N M) ((a (i64-vec N)) (b (i64-vec M))) -> bool (ensures result)", " (= (i64-vec-len a) (i64-vec-len b)))"),
        concat("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int", " (requires (>= i 0)) (i64-vec-ref b i))"),
        "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) (i64-vec-make 3 0))",
        concat(qsig, " (def c ((x (i64-vec 4)) (y (i64-vec 8))) -> int (q x y))"),
        concat(qsig, " (def (c M N) ((x (i64-vec M)) (y (i64-vec N))) -> int (q x y))"),
        concat(qsig, " (def (c M) ((x (i64-vec 4)) (y (i64-vec M))) -> int (q x y))")
    ]
}

/// Wave-T12 negatives, part 3 (feature #6): refinement predicates nothing discharges, capture, cycles, and the
/// raw positional write that could forge a value violating a field invariant.
// local
fn xan_st_t12_bad_refine(port: Val, ep: Val) -> Val {
    vec![
        concat(port, " (def f ((x i64)) -> Port x)"),
        concat(port, " (type PrivPort (Port p (<= p 1023))) (def f ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)"),
        "(type Bad (i64 p)) (def f ((x Bad)) -> i64 x)",
        "(type (Bad a) (i64 p (> p 0))) (def f ((x i64)) -> i64 x)",
        concat(port, " (def f ((x (vec (vec Port)))) -> i64 1)"),
        concat(port, " (def f ((x (pair Port i64))) -> i64 1)"),
        concat(port, " (def f ((x (map Port i64))) -> i64 1)"),
        concat(port, " (def f ((x i64)) -> (vec Port) (vec-make 1 x))"),
        concat(port, " (def f ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))"),
        concat(port, " (def f ((x i64)) -> (? Port) x)"),
        "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
        "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 lo)",
        "(type A (B p (> p 0))) (type B (A q (< q 9))) (def f ((x A)) -> i64 x)",
        concat(ep, " (def f () -> Endpoint (make-Endpoint \"ok\" 0))"),
        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 -1))",
        concat(ep, " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))"),
        "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 -1))",
        concat("(type NonNeg (i64 n (>= n 0))) (struct S (v NonNeg))", " (def f ((xs (vec S))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))", " (S-v (vec-ref xs 0)))"),
        "(struct P2 (a i64)) (def f ((s P2)) -> i64 (P2-a (vec-set s 0 1)))",
        "(data B2 (R2 (lo i64))) (def f ((s B2)) -> i64 (match (vec-set s 0 1) ((R2 x) x)))"
    ]
}

/// Wave-T12 adversarial-review regressions, positives: a plain alias INHERITS the refinement it points at, a
/// closed-union struct field carries its membership through the accessor, and an effectful body may still build
/// a type that declares no invariant.
// local
fn xan_st_t12_good_review(port: Val, meth2: Val) -> Val {
    vec![
        concat(port, " (type A Port) (def f ((x A)) -> i64 (ensures (>= result 1)) x)"),
        concat(port, " (type A Port) (type A2 A) (def f ((x A2)) -> i64 (ensures (>= result 1)) x)"),
        concat(meth2, " (struct S (m Method)) (def f ((s S)) -> Method (S-m s))"),
        concat(meth2, " (struct S (m Method)) (def f ((s S)) -> i64 (ensures (>= result 200))", " (case (S-m s) ((get) 200) ((post) 201)))"),
        "(struct P (a i64)) (def ok () (!io) -> P (make-P 1))",
        "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
        "(def f ((c bool)) -> i64 (ensures (>= result 0)) (let ((m (if c 'get 'post))) (case m ((get) 1) ((post) 2) ((put) 3) (t 0))))",
        "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))",
        "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq 'get x)) (case x ((post) 2) ((put) 3)) 0))",
        "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))",
        concat(port, " (def f ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))"),
        concat(port, " (def f ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))"),
        "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def f ((x P) (y Q)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))",
        "(type P (i64 p (>= p 1))) (type Q (P p (<= p 10))) (def f ((x Q)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)"
    ]
}

/// Wave-T12 adversarial-review regressions, negatives: an effectful body can never establish a field invariant,
/// a plain alias never silently drops the predicate it points at, a refinement never captures a free name, and
/// the raw-write guard fires exactly on the types that declare an invariant.
// local
fn xan_st_t12_bad_review(port: Val, meth2: Val) -> Val {
    vec![
        concat(port, " (struct E (port Port)) (def forge () (!io) -> E (make-E \"x\" 0))"),
        concat(port, " (struct E (port Port)) (def forge ((e E)) (!io) -> E (E-with-port e 0))"),
        "(type NN (i64 n (>= n 0))) (data B (R (lo NN))) (def forge () (!io) -> B (R -1))",
        concat(port, " (type A Port) (type B (A q (<= q 1023))) (def g ((x i64)) -> B (requires (<= x 1023)) x)"),
        concat(port, " (type A Port) (def h ((x i64)) -> A x)"),
        "(type Q (i64 p (> p lo))) (def f ((lo i64) (y Q)) -> i64 y)",
        "(type NN (i64 n (>= n 0))) (struct P (a NN)) (def f ((s P)) -> int (P-a (put s 0 1)))",
        concat(meth2, " (struct S (m Method)) (def c () -> S (make-S 'nope))")
    ]
}

/// Wave-T12 coordinator-review regressions, positives: the updater and the accessor still work on a VALIDATED
/// receiver, a chained alias over a plain alias keeps the inherited predicate, and a let-bound alias of one
/// rigid length variable still agrees with itself at a call site.
// local
fn xan_st_t12_good_review2(port: Val) -> Val {
    vec![
        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f ((v Interval)) -> int (ensures (>= result 0)) (Interval-hi (Interval-with-lo v 0)))",
        concat(port, " (struct E (port Port) (n i64)) (def f ((e E)) -> E (E-with-n e 5))"),
        concat(port, " (type A Port) (type B (A q (<= q 1023)))", " (def f ((x B)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
        concat("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)", " (def (ok M) ((p (f64-vec M)) (q (f64-vec M))) -> i64 (let ((x p) (y q)) (dot x y)))"),
        "(module m (export P f) (type P (i64 p (>= p 1))) (def f ((x P)) -> i64 (ensures (>= result 1)) x))"
    ]
}

/// Wave-T12 coordinator-review regressions, negatives: the functional updater must never launder an
/// unvalidated struct into a validated one, a length variable may not reach the return type on an unmodelled
/// lane, a let-bound alias may not hide a call-site length disagreement, and an alias may not erase a
/// refinement by mentioning it in a nested position.
// local
fn xan_st_t12_bad_review2(port: Val) -> Val {
    vec![
        concat(port, " (type NES (str s (> (len s) 0))) (struct Endpoint (host NES) (port Port))", " (def launder ((xs (vec Endpoint))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1))", " (Endpoint-port (Endpoint-with-host (vec-ref xs 0) \"ok\")))"),
        concat("(struct Interval (lo i64) (hi (i64 h (>= h 0))))", " (def launder-raw ((xs (vec Interval))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))", " (Interval-hi (Interval-with-lo (vec-ref xs 0) 0)))"),
        "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec N)) (c f64-vec)) -> (f64-vec N) c)",
        concat("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)", " (def (bad M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))"),
        concat("(def (q2 N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def (bad M K) ((p (i64-vec M)) (r (i64-vec K))) -> int (let ((x p) (y r)) (q2 x y)))"),
        concat(port, " (type Ports (vec Port)) (def bad-nested ((xs Ports)) -> i64 1)"),
        concat(port, " (type OP (? Port)) (def bad-opt ((x OP)) -> i64 1)")
    ]
}

/// Build a source fragment repeating a template with a counter, used to exercise the Wave-T12 resource caps
/// without checking a hand-written thousand-arm literal into the suite.
// local
fn xan_st_t12_repeat(n: Val, pfx: Val, sfx: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xan_st_t12_repeat(al_wrap((n - 1)), pfx, sfx, concat(acc, " ", pfx, n.to_string(), sfx))
    }
}

/// Build a chain of CHAINED refinement aliases, each conjoining one more predicate. Emitted deepest-first so
/// the closure cannot memoize its way down one link at a time, which is what the depth cap guards against.
/// A chain of plain aliases is deliberately not capped: it accumulates nothing.
// local
fn xan_st_t12_chain(i: Val, n: Val, acc: Val) -> Val {
    if (i < 1) {
        acc
    } else {
        xan_st_t12_chain(al_wrap((i - 1)), n, concat(acc, " (type C", i.to_string(), " (C", (al_wrap((i - 1))).to_string(), " q", i.to_string(), " (>= q", i.to_string(), " 0)))"))
    }
}

/// Build a chain of PLAIN aliases over one refinement alias, which stays linear and must keep verifying.
// local
fn xan_st_t12_plain_chain(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        acc
    } else {
        xan_st_t12_plain_chain(al_wrap((i + 1)), n, concat(acc, " (type D", i.to_string(), " D", (al_wrap((i - 1))).to_string(), ")"))
    }
}

/// Wave-T12 resource-bound and binder-hygiene regressions: every pathological annotation fails closed with a
/// clear message instead of running the verifier out of time, and a binder may not shadow a declaration.
// local
fn xan_st_t12_bad_limits() -> Val {
    vec![
        concat("(def c ((m (or", xan_st_t12_repeat(600, "'s", "", ""), "))) -> i64 1)"),
        concat("(type Many (i64 p", xan_st_t12_repeat(70, "(>= p ", ")", ""), ")) (def f ((x Many)) -> i64 x)"),
        concat(xan_st_t12_chain(40, 40, ""), " (type C0 (i64 p (>= p 0))) (def f ((x C40)) -> i64 x)"),
        "(type C0 (i64 p (>= p 0))) (type C1 (C0 cat (>= cat 1))) (def f ((x C1)) -> i64 x)",
        "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
        "(module m (export f) (struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x))",
        "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
        "(struct Foo (a i64)) (struct S (v (i64 Foo (> Foo 0)))) (def f ((s S)) -> int (S-v s))"
    ]
}

/// Wave-T12 resource-bound positives: an annotation comfortably inside every cap still verifies.
// local
fn xan_st_t12_good_limits() -> Val {
    vec![
        concat("(def c ((m (or", xan_st_t12_repeat(10, "'s", "", ""), "))) -> i64 1)"),
        concat("(type Many (i64 p", xan_st_t12_repeat(8, "(>= p -", ")", ""), "))", " (def f ((x Many)) -> i64 (ensures (>= result -8)) x)"),
        concat(xan_st_t12_chain(8, 8, ""), " (type C0 (i64 p (>= p 0)))", " (def f ((x C8)) -> i64 (ensures (>= result 0)) x)"),
        concat("(type D0 (i64 p (>= p 0)))", xan_st_t12_plain_chain(1, 40, ""), " (def f ((x D40)) -> i64 (ensures (>= result 0)) x)")
    ]
}

/// Wave-T14 match-binder positives: monomorphic refined alias, inline field refinement, closed symbol union,
/// generic ADTs instantiated with refined/union type args, nested patterns, wildcards, and module-qualified variants.
// local
fn xan_st_t14_good_match(port: Val, meth2: Val) -> Val {
    let res = "(data (Result a e) (Ok (val a)) (Err (err e)))";
    let ep = "(data Ep (Ok (port Port)) (No))";
    let vr = "(data Res (Err (v Method)))";
    let vc = "(def vc ((v Method)) -> i64 (case v ((get) 1) ((post) 2)))";
    vec![
        concat(meth2, " ", vr, " ", vc, " (def rc ((r Res)) -> i64 (match r ((Err v) (vc v))))"),
        concat(meth2, " ", vr, " (def rc ((r Res)) -> i64 (ensures (>= result 1)) (match r ((Err v) (case v ((get) 1) ((post) 2)))))"),
        concat(meth2, " ", vr, " (def rc ((r Res)) -> i64 (ensures (>= result 1)) (match r ((Err v) (if (eq v 'get) 1 (if (eq v 'post) 2 -99)))))"),
        concat(meth2, " ", vr, " (def rc ((r Res)) -> Method (match r ((Err v) v)))"),
        concat(meth2, " ", vr, " (def rc ((r Res)) -> Res (match r ((Err v) (Err v))))"),
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))"),
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) (_ 1)))"),
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) :when (< p 1) (- 0 5)) ((Ok p) p) ((No) 1)))"),
        concat(port, " (data Span (Range (lo Port) (hi Port))) (def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((Range lo hi) lo)))"),
        "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def phi ((x Iv)) -> i64 (ensures (>= result 0)) (match x ((R a b) b)))",
        concat(port, " (data PairPort (Mk (a Port) (b i64))) (def pf ((x PairPort)) -> i64 (ensures (>= result 1)) (match x ((Mk p _) p)))"),
        concat(port, " ", res, " (def mk ((p Port)) -> (Result Port i64) (Ok p)) (def gp ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))"),
        concat(meth2, " ", res, " ", vc, " (def gv ((r (Result i64 Method))) -> i64 (match r ((Ok n) n) ((Err v) (vc v))))"),
        concat(port, " (type PrivPort (Port p (<= p 1023))) ", res, " (def f ((r (Result Port PrivPort))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err q) q)))"),
        concat(port, " (type P2 Port) ", res, " (def f ((r (Result P2 i64))) -> (Result Port i64) r) (def g ((r (Result P2 i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))"),
        concat(port, " ", ep, " (data Outer (Wrap (ep Ep)) (Empty)) (def pl ((o Outer)) -> i64 (ensures (>= result 1)) (match o ((Wrap (Ok p)) p) ((Wrap (No)) 1) ((Empty) 1)))"),
        concat(port, " (data (Plist a) (Pnil) (Pcons (hd a) (tl (Plist a)))) (def snd-or ((xs (Plist Port))) -> i64 (ensures (>= result 1)) (match xs ((Pcons _ (Pcons p _)) p) ((Pcons p Pnil) p) (Pnil 1)))"),
        concat("(module m (export Port Ep Ok No pl) ", port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1))))"),
        concat("(module m (export Port Method Result Ok Err) ", port, " ", meth2, " ", res, ") (import m)", " (def vc ((v m/Method)) -> i64 (case v ((get) 1) ((post) 2)))", " (def gp ((r (m/Result m/Port i64))) -> i64 (ensures (>= result 1)) (match r ((m/Ok p) p) ((m/Err e) 1)))", " (def gv ((r (m/Result i64 m/Method))) -> i64 (match r ((m/Ok n) n) ((m/Err v) (vc v))))")
    ]
}

/// Wave-T14 match-binder soundness negatives: over-strong ensures, plain/cross-variant fields, shadowing, any/utd
/// scrutinees, wrapper laundering, generic retype/polymorphic laundering, container fields, and effectful forgery.
// local
fn xan_st_t14_bad_match(port: Val, meth2: Val) -> Val {
    let res = "(data (Result a e) (Ok (val a)) (Err (err e)))";
    let ep = "(data Ep (Ok (port Port)) (No))";
    let vr = "(data Res (Err (v Method)))";
    let vc = "(def vc ((v Method)) -> i64 (case v ((get) 1) ((post) 2)))";
    vec![
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 99999)) (match e ((Ok p) p) ((No) 1)))"),
        "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def f ((x Iv)) -> i64 (ensures (>= result 0)) (match x ((R a b) a)))",
        concat(port, " (data D (A (x Port)) (B (x i64))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((A x) x) ((B x) x)))"),
        concat(port, " (data D (A (x Port)) (B (x i64))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((or (A x) (B x)) x)))"),
        concat(port, " ", ep, " (def f ((x any)) -> i64 (ensures (>= result 1)) (match x ((Ok p) p) (_ 1)))"),
        concat(port, " ", ep, " (def f ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (let ((p (- 0 5))) p)) ((No) 1)))"),
        concat(port, " ", ep, " (data Pl (P (v i64))) (def f ((e Ep) (q Pl)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (match q ((P p) p))) ((No) 1)))"),
        "(type Empty (i64 n (and (< n 0) (> n 0)))) (data Weird (W (e Empty) (x i64))) (def f ((w Weird)) -> i64 (ensures (>= result 999)) (match w ((W _ x) x)))",
        concat(port, " ", ep, " (def bad () -> Ep (Ok 0))"),
        "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def bad () -> Iv (R 1 -1))",
        concat(port, " ", res, " (def bad () -> (Result Port i64) (Ok 0))"),
        concat(meth2, " ", res, " (def bad () -> (Result i64 Method) (Err 'delete))"),
        concat(port, " (data (Plist a) (Pnil) (Pcons (hd a) (tl (Plist a)))) (def bad () -> (Plist Port) (Pcons 80 (Pcons 0 (Pnil))))"),
        concat(port, " ", ep, " (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Ok p) p) ((No) 1)))"),
        concat(meth2, " ", vr, " ", vc, " (def bad ((xs (vec Res))) -> i64 (requires (> (vec-len xs) 0)) (match (vec-ref xs 0) ((Err v) (vc v))))"),
        concat(meth2, " ", vr, " (def bad ((xs (vec Res))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Err v) (case v ((get) 1) ((post) 2)))))"),
        concat(port, " ", ep, " (data Outer (Wrap (ep Ep)) (Empty)) (def bad ((xs (vec Outer))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Wrap (Ok p)) p) ((Wrap (No)) 1) ((Empty) 1)))"),
        concat(port, " ", ep, " (data Outer (Wrap (ep Ep))) (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap (vec-ref xs 0)) ((Wrap (Ok p)) p) ((Wrap (No)) 1)))"),
        concat(port, " ", ep, " (data (Box a) (Wrap (val a))) (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap (vec-ref xs 0)) ((Wrap (Ok p)) p) ((Wrap (No)) 1)))"),
        concat(port, " ", ep, " (struct Wrap (ep Ep)) (def bad ((xs (vec Wrap))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap-ep (vec-ref xs 0)) ((Ok p) p) ((No) 1)))"),
        concat(port, " ", res, " (def bad ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) e)))"),
        concat(port, " ", res, " (def bad ((r (Result i64 i64))) -> (Result Port i64) (match r ((Ok n) r) ((Err e) (Err e))))"),
        concat(port, " (type PrivPort (Port p (<= p 1023))) ", res, " (def bad ((r (Result i64 Port))) -> (Result i64 PrivPort) (match r ((Ok n) (Ok n)) ((Err e) r)))"),
        concat(port, " ", res, " (def (wrap a) ((x a)) -> (Result a i64) (Ok x)) (def bad () -> (Result Port i64) (wrap 0))"),
        concat(port, " ", res, " (def (id-res a) ((r (Result a i64)) (x a)) -> (Result a i64) (Ok x)) (def bad ((r (Result Port i64))) -> (Result Port i64) (id-res r 0))"),
        concat(meth2, " ", res, " ", vr, " (def (rmk a) ((n i64) (r (Result a i64)) (x a)) -> (Result a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (Ok x) (rmk (- n 1) r x))) (def bad ((r (Result Method i64)) (xs (vec Res))) -> (Result Method i64) (requires (> (vec-len xs) 0)) (match (vec-ref xs 0) ((Err v) (rmk 1 r v))))"),
        concat(port, " (data (Bag a) (One (x a)) (Many (xs (vec a)))) (def bad ((b (Bag Port))) -> i64 (match b ((One x) x) ((Many xs) 1)))"),
        concat(port, " ", res, " (def forge () -> (Result Port i64) (!io) (Ok -5))"),
        concat(meth2, " ", res, " (struct Wrap (r (Result i64 Method))) (def forge () -> Wrap (!io) (make-Wrap (Err 'nope)))"),
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (funcall Ok 0)))"),
        concat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (apply Ok (list 0))))"),
        concat(port, " (struct S (port Port)) (def pl ((s S)) -> i64 (ensures (>= result 1)) (s-port s))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (funcall make-S 0)))"),
        concat(port, " ", res, " (def gp ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))", " (def mk0 () -> (Result i64 i64) (Ok 0)) (def (go !e) ((f (fn () i64 !e))) -> i64 !e (gp (mk0)))"),
        concat(port, " (def gq ((p Port)) -> i64 (ensures (>= result 1)) p)", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (gq 0))"),
        "(type a (i64 p (>= p 100))) (data (G a) (Mk (v a))) (def use ((g (G i64))) -> i64 (ensures (>= result 100)) (match g ((Mk v) v)))",
        concat(meth2, " (type a Method) (data (G a) (Mk (v a)))", " (def use ((g (G sym))) -> i64 (ensures (<= result 2)) (match g ((Mk v) (case v ((get) 1) ((post) 2) (else 99)))))")
    ]
}

/// Test 27 (Wave-T12): singleton symbol literal types with exhaustive `case` (#4), polymorphic length-indexed
/// vectors (#5) and refinement type aliases with struct/ADT field invariants (#6), plus Wave-T14 ADT match-binder
/// field invariants and generic ADT instantiations. Every positive carries real kernel certificates and every
/// negative fails closed for its own stated reason.
// !caps: (!io !try)
pub fn xan_st_t12_sym_polyvec_refine() -> Val {
    let meth = "(type Method (or 'get 'post 'put 'delete))";
    let meth2 = "(type Method (or 'get 'post))";
    let port = "(type Port (i64 p (>= p 1) (<= p 65535)))";
    let ep = concat(port, " (type NES (str s (> (len s) 0)))", " (struct Endpoint (host NES) (port Port))");
    let qsig = "(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)";
    let good = append(
        xan_st_t12_good_sym(meth),
        append(
            xan_st_t12_good_vlen(),
            append(
                xan_st_t12_good_refine(port, ep),
                append(
                    xan_st_t12_good_review(port, meth2),
                    append(
                        xan_st_t12_good_review2(port),
                        append(xan_st_t12_good_limits(), xan_st_t14_good_match(port, meth2))
                    )
                )
            )
        )
    );
    let bad = append(
        xan_st_t12_bad_sym(meth),
        append(
            xan_st_t12_bad_vlen(qsig),
            append(
                xan_st_t12_bad_refine(port, ep),
                append(
                    xan_st_t12_bad_review(port, meth2),
                    append(
                        xan_st_t12_bad_review2(port),
                        append(xan_st_t12_bad_limits(), xan_st_t14_bad_match(port, meth2))
                    )
                )
            )
        )
    );
    let gr = xan_st_all_rejected_not(good, 0);
    let br = xan_st_all_rejected(bad, 0);
    let cnt = xan_verify_source(concat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"));
    let cnt6 = xan_verify_source(concat(ep, " (def f ((h str) (p i64)) -> Endpoint", " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535))))", " (make-Endpoint h p))"));
    let eq1 = xan_verify_opt_equiv(
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t (+ 1 0))))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))")
    );
    let eq2 = xan_verify_opt_equiv(
        "(def (copy N) ((a (i64-vec N))) -> int (+ (i64-vec-len a) 0))",
        "(def (copy N) ((a (i64-vec N))) -> int (i64-vec-len a))"
    );
    let eq3 = xan_verify_opt_equiv(
        concat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (+ p 0)) ((No) 1)))"),
        concat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))")
    );
    let eqb1 = xan_verify_opt_equiv(
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))"),
        concat(meth, " (def c ((m Method)) -> i64 (case m ((get) 201) (t 1)))")
    );
    let eqb2 = xan_verify_opt_equiv(
        concat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (+ p 1)) ((No) 1)))"),
        concat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))")
    );
    let ok = if al_truthy(&(head(gr))) {
        if al_truthy(&(head(br))) {
            if al_truthy(&(head(cnt))) {
                if al_truthy(&(head(cnt6))) {
                    if al_truthy(&(head(eq1))) {
                        if al_truthy(&(head(eq2))) {
                            (if al_truthy(&(head(eq3))) { (head(eqb1).is_none() && head(eqb2).is_none()) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(&(xan_st_report(
            "t12-sym-polyvec-refine",
            ok,
            (if (!al_truthy(&(head(gr)))) { concat("positive suite failed: ", tail(gr).to_string()) } else { (if (!al_truthy(&(head(br)))) { concat("negative suite failed: ", tail(br).to_string()) } else { (if (!al_truthy(&(head(cnt)))) { concat("counted symbol-union positive failed: ", tail(cnt).to_string()) } else { (if (!al_truthy(&(head(cnt6)))) { concat("counted field-invariant positive failed: ", tail(cnt6).to_string()) } else { (if (!al_truthy(&(head(eq1)))) { concat("closed-union case equivalence failed: ", tail(eq1).to_string()) } else { (if (!al_truthy(&(head(eq2)))) { concat("length-indexed equivalence failed: ", tail(eq2).to_string()) } else { (if (!al_truthy(&(head(eq3)))) { concat("match-binder equivalence failed: ", tail(eq3).to_string()) } else { (if al_truthy(&(head(eqb1))) { "a drifted closed-union case body was accepted as equivalent" } else { (if al_truthy(&(head(eqb2))) { "a drifted match-binder body was accepted as equivalent" } else { concat("positive=", tail(gr).to_string(), " rejected=", tail(br).to_string(), "/", tail(br).to_string(), " case_vcs=", (al_at(tail(cnt), 3)).to_string(), " case_kernel_certs=", (al_at(tail(cnt), 4)).to_string(), " field_vcs=", (al_at(tail(cnt6), 3)).to_string(), " field_kernel_certs=", (al_at(tail(cnt6), 4)).to_string(), " equiv_valid=3/3 equiv_bad_rejected=2/2") }) }) }) }) }) }) }) }) })
        ))) {
        xan_st_t21c_vecn()
    } else {
        None
    }
}

