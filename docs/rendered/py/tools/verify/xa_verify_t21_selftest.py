# [Alien pure view (python) | 5 fns, 0 structs | 4 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# alien-verify only: a measured cycle through a dispatcher is still a call-graph cycle, so the Gabow SCC (which
# sees the dispatcher's edges to every packed impl) classifies it as mutual recursion and fails closed.
# local
def xan_st_t21_extra_bad():
    return [
        [
            "t21_dyn_rec_measured",
            ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" + " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" + " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" + " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "Verification error in walk: mutually recursive typed function is not supported"
        ],
        [
            "t21_rf_result_param_kind_test",
            "(def f ((result int (funcall (lambda ((q i64)) (> q 0)) result))) -> (i64 (= result 1)) 1) (def g () -> i64 (f 4611686018427387904))",
            "could not prove requires of f"
        ],
        [
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "Non-bool variable used as condition: x"
        ],
        [
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ],
        [
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ],
        [
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "Hygiene violation in requires of f: cannot call local variable 'x' in call-head position"
        ],
        [
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable 'x' in call-head position"
        ],
        [
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable '__xa_rf0' in call-head position"
        ]
    ]

# Run every positive; `(cons ok count-or-detail)`.
# local
# !caps: (!try)
def xan_st_t21_all_good(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        r = xan_verify_source(al_at(head(cases), 1))
        if al_truthy(head(r)):
            return xan_st_t21_all_good(tail(cases), al_wrap((n + 1)))
        else:
            return cons(None, (al_at(head(cases), 0) + ": " + tail(r)))

# Run every kernel negative: each must be rejected by a failed proof obligation, never accepted.
# local
# !caps: (!try)
def xan_st_t21_all_refuted(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        r = xan_verify_source(al_at(head(cases), 1))
        if al_truthy(head(r)):
            return cons(None, ("accepted false contract: " + al_at(head(cases), 0)))
        elif (not al_truthy(xan_str_contains_p(tail(r), "could not prove"))):
            return cons(None, (al_at(head(cases), 0) + " not refuted: " + tail(r)))
        else:
            return xan_st_t21_all_refuted(tail(cases), al_wrap((n + 1)))

# Run every fail-closed negative and confirm its exact diagnostic.
# local
# !caps: (!try)
def xan_st_t21_all_bad(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        r = xan_verify_source(al_at(c, 1))
        if al_truthy(head(r)):
            return cons(None, ("accepted: " + al_at(c, 0)))
        elif (not al_truthy(xan_str_contains_p(tail(r), al_at(c, 2)))):
            return cons(None, (al_at(c, 0) + ": wrong reason (" + tail(r) + ") expected (" + al_at(c, 2) + ")"))
        else:
            return xan_st_t21_all_bad(tail(cases), al_wrap((n + 1)))

# Wave-T21 self-test suite for alien-verify.
# !caps: (!io !try)
def xan_st_t21_dyn_refines():
    gr = xan_st_t21_all_good(xat21_st_good(), 0)
    nr = xan_st_t21_all_refuted(xat21_st_refuted(), 0)
    br = xan_st_t21_all_bad(xan_append_fast(xat21_st_bad(), xan_st_t21_extra_bad()), 0)
    ok = ((head(br) if al_truthy(head(nr)) else None) if al_truthy(head(gr)) else None)
    return xan_st_report(
        "t21d-dyn-refines",
        ok,
        (("positive suite failed: " + str(tail(gr))) if (not al_truthy(head(gr))) else (("kernel-negative suite failed: " + str(tail(nr))) if (not al_truthy(head(nr))) else (("fail-closed suite failed: " + str(tail(br))) if (not al_truthy(head(br))) else ("positive=" + str(tail(gr)) + " refuted=" + str(tail(nr)) + "/" + str(tail(nr)) + " rejected=" + str(tail(br)) + "/" + str(tail(br))))))
    )

