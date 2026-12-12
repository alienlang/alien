// [Alien pure view (rust) | 7 fns, 0 structs | 7 effectful]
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

/// Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys).
// local
// !caps: !io
fn xao_st_t18_binders() -> bool {
    let v1 = xao_collect_match_subpat_vars(vec![sym(":"), sym("x"), sym("i64")], None);
    let v2 = xao_collect_match_subpat_vars(
        vec![sym(":"), sym("x"), vec![sym("or"), sym("i64"), sym("str")]],
        None
    );
    let v3 = xao_collect_match_subpat_vars(
        vec![
            sym("record"),
            vec![sym(":host")],
            vec![sym(":port"), sym("p")],
            vec![sym(":timeout"), sym(":opt"), sym("tmo"), vec![sym("+"), sym("a"), 1]],
            sym("&open")
        ],
        None
    );
    let v4 = xao_collect_match_subpat_vars(
        vec![
            sym("record"),
            vec![sym(":_")],
            vec![sym(":t")],
            vec![sym(":nil")],
            vec![sym(":a"), sym(":opt"), sym("_"), vec![sym("+"), sym("b"), 1]]
        ],
        None
    );
    let v5 = xao_collect_match_subpat_vars(
        vec![
            sym("record"),
            vec![sym(":a"), vec![sym(":"), sym("x"), sym("i64")]],
            vec![sym(":b"), sym(":opt"), vec![sym("cons"), sym("y"), sym("z")]]
        ],
        None
    );
    xao_st_report(
        "t18-pattern-binder-collection",
        (
            (v1 == vec![sym("x")]) &&
            (
                (v2 == vec![sym("x")]) &&
                (
                    (!((member(sym("host"), v3)).is_none())) &&
                    (
                        (!((member(sym("p"), v3)).is_none())) &&
                        (
                            (!((member(sym("tmo"), v3)).is_none())) &&
                            (
                                (v3.len() == 3) &&
                                (
                                    v4.is_none() &&
                                    (
                                        (!((member(sym("x"), v5)).is_none())) &&
                                        (
                                            (!((member(sym("y"), v5)).is_none())) &&
                                            ((!((member(sym("z"), v5)).is_none())) && (v5.len() == 3))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        ),
        "(: p T) collects only p; record collects puns, subpats, and default binders only"
    )
}

/// Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks.
// local
// !caps: !io
fn xao_st_t18_reserved_and_thread() -> bool {
    xao_st_report(
        "t18-reserved-and-thread-heads",
        if al_truthy(&(xao_macro_reserved_p(sym("if-some")))) {
            if al_truthy(&(xao_macro_reserved_p(sym("when-some")))) {
                if al_truthy(&(xao_macro_reserved_p(sym("if-match")))) {
                    if al_truthy(&(xao_macro_reserved_p(sym("when-match")))) {
                        if al_truthy(&(xao_thread_bad_head_p("if-some"))) {
                            if al_truthy(&(xao_thread_bad_head_p("when-some"))) {
                                if al_truthy(&(xao_thread_bad_head_p("if-match"))) {
                                    if al_truthy(&(xao_thread_bad_head_p("when-match"))) {
                                        if (head(xao_parse_program("(def f () (->> 1 (if-some (x 2))))"))).is_none() {
                                            if (head(xao_parse_program("(def f () (->> 1 (when-match _ 2)))"))).is_none() {
                                                if (head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->>))) x)))"))).is_none() {
                                                    head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"))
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
        },
        "if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>"
    )
}

/// Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping).
// local
// !caps: !io
fn xao_st_t18_purity() -> bool {
    xao_st_report(
        "t18-purity-defaults-and-binding-forms",
        if al_truthy(&(xao_pure_expr_p(
                vec![
                    sym("match"),
                    sym("v"),
                    vec![
                        vec![
                            sym("record"),
                            vec![sym(":a"), sym("x")],
                            vec![sym(":b"), sym(":opt"), sym("y"), vec![sym("+"), 1, 2]]
                        ],
                        vec![sym("+"), sym("x"), sym("y")]
                    ]
                ]
            ))) {
            if (xao_pure_expr_p(
                    vec![
                        sym("match"),
                        sym("v"),
                        vec![
                            vec![
                                sym("record"),
                                vec![sym(":a"), sym("x")],
                                vec![sym(":b"), sym(":opt"), sym("y"), vec![sym("print"), 1]]
                            ],
                            vec![sym("+"), sym("x"), sym("y")]
                        ]
                    ]
                )).is_none() {
                if al_truthy(&(xao_pure_expr_p(
                        vec![
                            sym("if-some"),
                            vec![vec![sym("x"), 1], vec![sym("y"), vec![sym("+"), sym("x"), 2]]],
                            vec![sym("+"), sym("x"), sym("y")],
                            0
                        ]
                    ))) {
                    if (xao_pure_expr_p(
                            vec![
                                sym("if-some"),
                                vec![vec![sym("x"), 1], vec![sym("y"), vec![sym("print"), sym("x")]]],
                                vec![sym("+"), sym("x"), sym("y")],
                                0
                            ]
                        )).is_none() {
                        if (xao_pure_expr_p(vec![sym("if-some"), vec![sym("x"), 1], sym("x"), vec![sym("print"), 0]])).is_none() {
                            if al_truthy(&(xao_pure_expr_p(vec![sym("when-some"), vec![sym("x"), 1], vec![sym("+"), sym("x"), 2]]))) {
                                if al_truthy(&(xao_pure_expr_p(
                                        vec![
                                            sym("if-match"),
                                            vec![
                                                sym("record"),
                                                vec![sym(":a"), sym("x")],
                                                vec![sym(":b"), sym(":opt"), sym("y"), vec![sym("+"), 1, 2]]
                                            ],
                                            sym("v"),
                                            vec![sym("+"), sym("x"), sym("y")],
                                            0
                                        ]
                                    ))) {
                                    if (xao_pure_expr_p(
                                            vec![
                                                sym("if-match"),
                                                vec![
                                                    sym("record"),
                                                    vec![sym(":a"), sym("x")],
                                                    vec![sym(":b"), sym(":opt"), sym("y"), vec![sym("print"), 1]]
                                                ],
                                                sym("v"),
                                                vec![sym("+"), sym("x"), sym("y")],
                                                0
                                            ]
                                        )).is_none() {
                                        xao_pure_expr_p(vec![sym("when-match"), vec![sym(":"), sym("x"), sym("i64")], sym("v"), vec![sym("+"), sym("x"), 1]])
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
                }
            } else {
                None
            }
        } else {
            None
        },
        "record defaults and if-some/when-some/if-match/when-match purity classification"
    )
}

/// Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
/// variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_t18_pattern_rewrites(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t15_chk(
            "t18-no-rewrite-in-type-or-key",
            concat("(type Pos (i64 it (> it (fx+ 0 0))))\n", "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
            vec![
                "(: x (i64 it (> it (fx+ 1 0))))",
                "(record (:a x))",
                "((: x (i64 it (> it (fx+ 1 0)))) n)",
                "((record (:a x)) n)"
            ],
            vec!["(fx+ n 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-type-name-does-not-shadow-body",
            "(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
            vec!["((: x i64) i64)"],
            vec!["(fx+ i64 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-pun-shadows-builtin-and-litget",
            concat("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n", xao_st_t15_sib()),
            vec![
                "((record (:fx+)) (fx+ x 0))",
                "((record (:get)) (get (map ':a 1) ':a))",
                "(def sib ((x i64)) -> i64 7)"
            ],
            None,
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-default-rewritten-in-enclosing-scope-body-shadowed",
            "(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
            vec!["((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"],
            vec!["(fx+ x 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-nested-default-rewritten-and-taint-safe",
            concat("(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n"),
            vec!["(:m :opt m x)", "(:q :opt q (fx* bi 8))"],
            vec!["(fx+ x 0)"],
            1,
            laws
        )
    )
}

/// Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_t18_binding_forms(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t15_chk(
            "t18-if-some-sequential-shadow-and-else-scope",
            "(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
            vec!["(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"],
            None,
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-if-some-and-when-some-rewrites",
            concat("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n", "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
            vec!["(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"],
            vec!["(fx+ a 0)", "(fx+ y 0)"],
            2,
            laws
        ),
        xao_st_t15_chk(
            "t18-if-match-scoping-and-default-rewrite",
            concat("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n", "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n", "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
            vec![
                "(if-match (record (:a :opt x x)) v (fx* x 8) x)",
                "(if-match (record (:fx+)) v (fx+ x 0) x)",
                "(when-match (: y i64) x x)"
            ],
            None,
            3,
            laws
        )
    )
}

/// Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites.
// local
// !caps: !io
fn xao_st_t18_verifier(laws: Val) -> bool {
    let lmap = xao_build_law_map(laws);
    let iv = map_put(HashMap::new(), sym("x"), sym("fix"));
    xao_st_report(
        "t18-pattern-congruence-verifier",
        if al_truthy(&(xao_t18_vstep_pat(
                vec![sym("record"), vec![sym(":a"), sym(":opt"), sym("y"), vec![sym("fx+"), sym("x"), 0]]],
                vec![sym("record"), vec![sym(":a"), sym(":opt"), sym("y"), sym("x")]],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                HashMap::new(),
                iv,
                None
            ))) {
            (
                (xao_t18_vstep_pat(
                    vec![sym(":"), sym("y"), vec![sym("fx+"), sym("x"), 0]],
                    vec![sym(":"), sym("y"), sym("x")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    HashMap::new(),
                    iv,
                    None
                )).is_none() &&
                (
                    (xao_t18_vstep_pat(
                        vec![sym("record"), vec![sym(":a"), sym("y")]],
                        vec![sym("record"), vec![sym(":b"), sym("y")]],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        HashMap::new(),
                        iv,
                        None
                    )).is_none() &&
                    (xao_t18_vstep_pat(
                        vec![sym("record"), vec![sym(":a"), sym(":opt"), sym("y"), sym("x")]],
                        vec![sym("record"), vec![sym(":a"), sym(":opt"), sym("z"), sym("x")]],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        HashMap::new(),
                        iv,
                        None
                    )).is_none()
                )
            )
        } else {
            None
        },
        "verifier accepts default rewrites and rejects forged type, key, or binder changes"
    )
}

/// Wave-T18 Pillar A gate for alien-opt.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_t18(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t18_binders(),
        xao_st_t18_reserved_and_thread(),
        xao_st_t18_purity(),
        xao_st_t18_pattern_rewrites(laws),
        xao_st_t18_binding_forms(laws),
        xao_st_t18_verifier(laws)
    )
}

