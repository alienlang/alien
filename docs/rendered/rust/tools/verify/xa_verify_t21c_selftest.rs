// [Alien pure view (rust) | 6 fns, 0 structs | 3 effectful]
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

/// Positive Pillar C programs that alien-verify must prove cleanly with certifying kernel checks.
// local
fn xan_st_t21c_good() -> Val {
    let port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))";
    vec![
        "(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))",
        "(def join-lit () -> (i64-vec 9) (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))",
        "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N)) (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724)) (vec-append a b))",
        "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N)) (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456)) (vec-append a b))",
        "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N)) (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-append a b))",
        "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
        "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 9223372036854775807))",
        "(def (push-i64-min N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v -9223372036854775808))",
        "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807))) (vec-push v x))",
        "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647))) (vec-push v x))",
        "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255))) (vec-push v x))",
        "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1))) (vec-push v x))",
        concat(port, " (def (push-port N) ((v (vec Port N)) (p Port)) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v p))"),
        "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v)))) (ensures (= result (- hi lo))) (i64-vec-len (vec-sub v lo hi)))",
        "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result k)) (i64-vec-len (vec-take v k)))",
        "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result (- (i64-vec-len v) k))) (i64-vec-len (vec-drop v k)))",
        "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v))",
        "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N) (requires (< (i64-vec-len v) 33554432)) (vec-tail (vec-push v x)))",
        "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N) (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v)))) (vec-append (vec-take v k) (vec-drop v k)))",
        "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N) (vec-tail a))",
        "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N) (requires (< (i64-vec-len a) 33554432)) (vec-push a 0))",
        "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64 (ensures (= result (* 2 (i64-vec-len a)))) (i64-vec-len b))",
        "(def c5 ((a (i64-vec (+ 2 3)))) -> i64 (ensures (= result 5)) (i64-vec-len a))",
        "(def (lin2 M N) ((a (i64-vec M)) (b (i64-vec N)) (c (i64-vec (+ (* 2 M) N)))) -> i64 (ensures (= result (+ (* 2 (i64-vec-len a)) (i64-vec-len b)))) (i64-vec-len c))",
        "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def use-tail ((v (i64-vec 4))) -> i64 (ensures (= result 3)) (i64-vec-len (my-tail v)))",
        concat(port, " (def take0 ((v vec)) -> (vec Port) (vec-take v 0))"),
        concat(port, " (def sub0 ((v vec)) -> (vec Port) (vec-sub v 0 0))"),
        concat(port, " (def drop-all ((v vec)) -> (vec Port) (vec-drop v (vec-len v)))"),
        concat(port, " (def tail1 ((v vec)) -> (vec Port) (requires (= (vec-len v) 1)) (vec-tail v))"),
        concat(port, " (def push0 ((v vec)) -> (vec Port) (requires (= (vec-len v) 0)) (vec-push v 80))")
    ]
}

/// Negative Pillar C cases asserting rejection on the EXACT intended definedness obligation.
// local
fn xan_st_t21c_bad_definedness() -> Val {
    let port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))";
    vec![
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))",
            "vec-append result length <= max-len"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))",
            "vec-append result length <= max-len"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))",
            "vec-append family mismatch"
        ),
        cons(
            "(struct Uid (val i64)) (struct Oid (val i64)) (def (bad M N) ((a (vec Uid M)) (b (vec Oid N))) -> i64 (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-len (vec-append a b)))",
            "vec-append element type mismatch"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))",
            "vec-push result length <= max-len"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
            "vec-push i64-vec element i64"
        ),
        cons(
            "(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))",
            "vec-push i64-vec element i64"
        ),
        cons(
            "(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v -9223372036854775809))",
            "vec-push i64-vec element i64"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (x i64)) -> (i64-vec 5) (vec-push v (* 16 x)))",
            "vec-push i64-vec element i64"
        ),
        cons(
            "(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))",
            "vec-push i32-vec element i32"
        ),
        cons(
            "(def bad ((v (i32-vec 4))) -> (i32-vec 5) (vec-push v 2147483648))",
            "vec-push i32-vec element i32"
        ),
        cons(
            "(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))",
            "vec-push u8-vec element u8"
        ),
        cons("(def bad ((v (u8-vec 4))) -> (u8-vec 5) (vec-push v 256))", "vec-push u8-vec element u8"),
        cons(
            "(def bad ((v f32-vec)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (vec-push v \"bad\"))",
            "vec-push f32-vec element"
        ),
        cons(
            concat(port, " (def (bad N) ((v (vec Port N))) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v 0))"),
            "vec-push element"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (<= lo hi) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))",
            "vec-sub lo >= 0"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))",
            "vec-sub lo <= hi"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi))) (i64-vec-len (vec-sub v lo hi)))",
            "vec-sub hi <= len"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))",
            "vec-take k <= len"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))",
            "vec-drop k >= 0"
        ),
        cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "vec-tail len >= 1"),
        cons(
            "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (my-tail v)))",
            "requires"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))",
            "ensures"
        ),
        cons(
            concat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-tail v))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            concat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 1)) (vec-take v 1))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            concat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-drop v 1))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            concat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-sub v 0 1))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            concat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (let ((w (vec-tail v))) w))"),
            "requires a modelled vector family"
        ),
        cons(
            concat(port, " (def bad ((c bool) (v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (if c (vec-tail v) (vec 80)))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            concat(port, " (def bad ((v vec) (p (vec Port))) -> (vec Port) (requires (<= (+ (vec-len v) (vec-len p)) 100)) (vec-append v p))"),
            "cannot promote non-empty unparameterized vec"
        ),
        cons(
            "(def bad ((v vec)) -> (vec i64) (requires (< (vec-len v) 10)) (vec-push v 1))",
            "cannot promote non-empty unparameterized vec"
        )
    ]
}

/// Negative Pillar C cases asserting fail-closed C10 and grammar/budget C1/C2/C7/C8 diagnostics.
// local
fn xan_st_t21c_bad_c10_and_grammar() -> Val {
    vec![
        cons(
            "(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
        cons(
            "(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "float-lane anchor"
        ),
        cons(
            "(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))",
            "Unmodelled length obligation"
        ),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
        cons(
            "(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
        cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "Unchecked vector length index"),
        cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
        cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
        cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
        cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
        cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator")
    ]
}

/// Check every positive Pillar C source verifies cleanly.
// local
// !caps: (!try)
fn xan_st_t21c_all_good(srcs: Val, n: i64) -> Val {
    if srcs.is_none() {
        cons(true, n)
    } else {
        let r = xan_verify_source(head(srcs));
        if al_truthy(&(head(r))) {
            xan_st_t21c_all_good(tail(srcs), al_wrap((n + 1)))
        } else {
            cons(None, concat(tail(r).to_string(), " in: ", head(srcs)))
        }
    }
}

/// Check every negative Pillar C pair fails AND its diagnostic contains the expected obligation substring.
// local
// !caps: (!try)
fn xan_st_t21c_all_bad(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let r = xan_verify_source(head(c));
        if al_truthy(&(head(r))) {
            cons(None, concat("unexpectedly verified: ", head(c)))
        } else if (!(al_truthy(&(xan_str_contains_p(tail(r).to_string(), tail(c)))))) {
            cons(
                None,
                concat("wrong diagnostic '", tail(r).to_string(), "' (expected '", tail(c), "') in: ", head(c))
            )
        } else {
            xan_st_t21c_all_bad(tail(cases), al_wrap((n + 1)))
        }
    }
}

/// Run the Wave-T21 Pillar C native verifier self-test suite.
// !caps: (!io !try)
pub fn xan_st_t21c_vecn() -> Val {
    let good = xan_st_t21c_good();
    let bad = xan_append_fast(xan_st_t21c_bad_definedness(), xan_st_t21c_bad_c10_and_grammar());
    let gr = xan_st_t21c_all_good(good, 0);
    let br = xan_st_t21c_all_bad(bad, 0);
    let cnt = xan_verify_source("(def (join M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))");
    let ok = if al_truthy(&(head(gr))) {
        (if al_truthy(&(head(br))) { head(cnt) } else { None })
    } else {
        None
    };
    xan_st_report(
        "t21c-linear-vecn",
        ok,
        (if (!al_truthy(&(head(gr)))) { concat("positive failed: ", tail(gr).to_string()) } else { (if (!al_truthy(&(head(br)))) { concat("negative failed: ", tail(br).to_string()) } else { (if (!al_truthy(&(head(cnt)))) { concat("counted proof failed: ", tail(cnt).to_string()) } else { concat("positive=", tail(gr).to_string(), " intended_neg=", tail(br).to_string(), "/", tail(br).to_string(), " vcs=", (al_at(tail(cnt), 3)).to_string(), " kernel_certs=", (al_at(tail(cnt), 4)).to_string()) }) }) })
    )
}

