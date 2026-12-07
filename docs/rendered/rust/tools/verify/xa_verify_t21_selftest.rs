// [Alien pure view (rust) | 5 fns, 0 structs | 4 effectful]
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

/// alien-verify only: a measured cycle through a dispatcher is still a call-graph cycle, so the Gabow SCC (which
/// sees the dispatcher's edges to every packed impl) classifies it as mutual recursion and fails closed.
// local
fn xan_st_t21_extra_bad() -> Val {
    vec![
        vec![
            "t21_dyn_rec_measured",
            concat("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))", " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))", " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))", " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "Verification error in walk: mutually recursive typed function is not supported"
        ],
        vec![
            "t21_rf_result_param_kind_test",
            "(def f ((result int (funcall (lambda ((q i64)) (> q 0)) result))) -> (i64 (= result 1)) 1) (def g () -> i64 (f 4611686018427387904))",
            "could not prove requires of f"
        ],
        vec![
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "Non-bool variable used as condition: x"
        ],
        vec![
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ],
        vec![
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ],
        vec![
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "Hygiene violation in requires of f: cannot call local variable 'x' in call-head position"
        ],
        vec![
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable 'x' in call-head position"
        ],
        vec![
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable '__xa_rf0' in call-head position"
        ]
    ]
}

/// Run every positive; `(cons ok count-or-detail)`.
// local
// !caps: (!try)
fn xan_st_t21_all_good(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let r = xan_verify_source(al_at(head(cases), 1));
        if al_truthy(&(head(r))) {
            xan_st_t21_all_good(tail(cases), al_wrap((n + 1)))
        } else {
            cons(None, concat(al_at(head(cases), 0), ": ", tail(r)))
        }
    }
}

/// Run every kernel negative: each must be rejected by a failed proof obligation, never accepted.
// local
// !caps: (!try)
fn xan_st_t21_all_refuted(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let r = xan_verify_source(al_at(head(cases), 1));
        if al_truthy(&(head(r))) {
            cons(None, concat("accepted false contract: ", al_at(head(cases), 0)))
        } else if (!(al_truthy(&(xan_str_contains_p(tail(r), "could not prove"))))) {
            cons(None, concat(al_at(head(cases), 0), " not refuted: ", tail(r)))
        } else {
            xan_st_t21_all_refuted(tail(cases), al_wrap((n + 1)))
        }
    }
}

/// Run every fail-closed negative and confirm its exact diagnostic.
// local
// !caps: (!try)
fn xan_st_t21_all_bad(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let r = xan_verify_source(al_at(c, 1));
        if al_truthy(&(head(r))) {
            cons(None, concat("accepted: ", al_at(c, 0)))
        } else if (!(al_truthy(&(xan_str_contains_p(tail(r), al_at(c, 2)))))) {
            cons(None, concat(al_at(c, 0), ": wrong reason (", tail(r), ") expected (", al_at(c, 2), ")"))
        } else {
            xan_st_t21_all_bad(tail(cases), al_wrap((n + 1)))
        }
    }
}

/// Wave-T21 self-test suite for alien-verify.
// !caps: (!io !try)
pub fn xan_st_t21_dyn_refines() -> Val {
    let gr = xan_st_t21_all_good(xat21_st_good(), 0);
    let nr = xan_st_t21_all_refuted(xat21_st_refuted(), 0);
    let br = xan_st_t21_all_bad(xan_append_fast(xat21_st_bad(), xan_st_t21_extra_bad()), 0);
    let ok = if al_truthy(&(head(gr))) {
        (if al_truthy(&(head(nr))) { head(br) } else { None })
    } else {
        None
    };
    xan_st_report(
        "t21d-dyn-refines",
        ok,
        (if (!al_truthy(&(head(gr)))) { concat("positive suite failed: ", tail(gr).to_string()) } else { (if (!al_truthy(&(head(nr)))) { concat("kernel-negative suite failed: ", tail(nr).to_string()) } else { (if (!al_truthy(&(head(br)))) { concat("fail-closed suite failed: ", tail(br).to_string()) } else { concat("positive=", tail(gr).to_string(), " refuted=", tail(nr).to_string(), "/", tail(nr).to_string(), " rejected=", tail(br).to_string(), "/", tail(br).to_string()) }) }) })
    )
}

