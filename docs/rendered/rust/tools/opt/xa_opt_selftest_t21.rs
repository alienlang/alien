// [Alien pure view (rust) | 6 fns, 0 structs | 4 effectful]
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

/// Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget.
// local
fn xao_st_t21_deep_len(d: i64) -> Val {
    if (d <= 0) {
        sym("n")
    } else {
        vec![sym("+"), 1, xao_st_t21_deep_len(al_wrap((d - 1)))]
    }
}

/// Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget.
// local
fn xao_st_t21_nine_tpset() -> Val {
    map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "v1", true), "v2", true), "v3", true), "v4", true), "v5", true), "v6", true), "v7", true), "v8", true), "v9", true)
}

/// Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting.
// local
// !caps: !io
fn xao_st_t21_len_grammar_ok() -> bool {
    let tp = map_put(map_put(HashMap::new(), "m", true), "n", true);
    let tp9 = xao_st_t21_nine_tpset();
    let ok_pos = xao_proper_list_all_p(
        vec![
            vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]],
            vec![sym("!vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]],
            vec![sym("&vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]],
            vec![sym("i64-vec"), vec![sym("+"), sym("m"), 1]],
            vec![sym("!i64-vec"), vec![sym("-"), sym("m"), 1]],
            vec![sym("&i64-vec"), vec![sym("*"), 2, sym("n")]],
            vec![sym("f64-vec"), vec![sym("*"), sym("n"), 3]],
            vec![sym("!f64-vec"), vec![sym("+"), 1, vec![sym("*"), 2, sym("n")]]],
            vec![sym("&f64-vec"), vec![sym("-"), vec![sym("+"), sym("m"), sym("n")], 1]],
            vec![sym("f32-vec"), vec![sym("+"), sym("m"), sym("n"), 1, 2, 3, 4, 5, 6]],
            vec![sym("!f32-vec"), vec![sym("*"), 0, sym("n")]],
            vec![sym("&f32-vec"), vec![sym("*"), 1048576, sym("n")]],
            vec![sym("i32-vec"), vec![sym("-"), vec![sym("+"), 1048576, sym("n")], 1048576]],
            vec![sym("!i32-vec"), vec![sym("+"), sym("m"), sym("n")]],
            vec![sym("&i32-vec"), vec![sym("-"), sym("m"), sym("n")]],
            vec![sym("u8-vec"), vec![sym("+"), vec![sym("*"), 2, sym("m")], vec![sym("*"), 3, sym("n")]]],
            vec![sym("!u8-vec"), vec![sym("+"), 1, sym("n")]],
            vec![sym("&u8-vec"), vec![sym("+"), sym("m"), 0]],
            vec![sym("?"), vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]]],
            vec![sym("?"), vec![sym("f64-vec"), vec![sym("-"), sym("n"), 1]]],
            vec![
                sym("fn"),
                vec![vec![sym("vec"), sym("i64"), sym("m")], vec![sym("vec"), sym("i64"), sym("n")]],
                vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]]
            ],
            vec![
                sym("record"),
                vec![sym(":v"), vec![sym("vec"), sym("i64"), sym("n")]],
                vec![sym(":w"), vec![sym("f64-vec"), 4]]
            ]
        ],
        (|ty| {
            xao_type_expr_p_with(ty, tp, None)
        })
    );
    let ok_8v = xao_type_expr_p_with(
        vec![
            sym("vec"),
            sym("i64"),
            vec![
                sym("+"),
                sym("v1"),
                sym("v2"),
                sym("v3"),
                sym("v4"),
                sym("v5"),
                sym("v6"),
                sym("v7"),
                sym("v8")
            ]
        ],
        tp9,
        None
    );
    let ok_9term = xao_type_expr_p_with(
        vec![
            sym("vec"),
            sym("i64"),
            vec![
                sym("+"),
                1,
                vec![
                    sym("+"),
                    sym("v1"),
                    sym("v2"),
                    sym("v3"),
                    sym("v4"),
                    sym("v5"),
                    sym("v6"),
                    sym("v7"),
                    sym("v8")
                ]
            ]
        ],
        tp9,
        None
    );
    let ok_ret_nosplit = (
        (xao_split_ret_refinement_with(vec![sym("f64-vec"), vec![sym("+"), sym("m"), sym("n")]], tp) == cons(vec![sym("f64-vec"), vec![sym("+"), sym("m"), sym("n")]], None)) &&
        (
            (xao_split_ret_refinement_with(vec![sym("!i64-vec"), vec![sym("-"), sym("n"), 1]], tp) == cons(vec![sym("!i64-vec"), vec![sym("-"), sym("n"), 1]], None)) &&
            (xao_split_ret_refinement_with(
                vec![
                    vec![sym("f64-vec"), vec![sym("+"), sym("m"), sym("n")]],
                    vec![sym(">"), vec![sym("f64-vec-len"), sym("result")], 0]
                ],
                tp
            ) == cons(
                vec![sym("f64-vec"), vec![sym("+"), sym("m"), sym("n")]],
                vec![sym(">"), vec![sym("f64-vec-len"), sym("result")], 0]
            ))
        )
    );
    xao_st_report(
        "t21c-len-grammar-accept",
        if al_truthy(&(ok_pos)) {
            if al_truthy(&(ok_8v)) {
                (if al_truthy(&(ok_9term)) { ok_ret_nosplit } else { None })
            } else {
                None
            }
        } else {
            None
        },
        "compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split"
    )
}

/// Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field.
// local
// !caps: !io
fn xao_st_t21_len_grammar_rej() -> bool {
    let tp = map_put(map_put(HashMap::new(), "m", true), "n", true);
    let tp9 = xao_st_t21_nine_tpset();
    let ok_neg = xao_proper_list_all_p(
        vec![
            vec![sym("vec"), sym("i64"), vec![sym("-"), 2, 5]],
            vec![sym("f64-vec"), vec![sym("-"), 0, 1]],
            vec![sym("vec"), sym("i64"), vec![sym("*"), sym("m"), sym("n")]],
            vec![sym("f64-vec"), vec![sym("*"), vec![sym("+"), sym("m"), 1], vec![sym("+"), sym("n"), 1]]],
            vec![sym("vec"), sym("i64"), vec![sym("/"), sym("n"), 2]],
            vec![sym("vec"), sym("i64"), vec![sym("mod"), sym("n"), 2]],
            vec![sym("vec"), sym("i64"), vec![sym("+"), sym("n")]],
            vec![sym("vec"), sym("i64"), vec![sym("+"), 1, 2, 3, 4, 5, 6, 7, 8, 9]],
            vec![sym("vec"), sym("i64"), vec![sym("-"), sym("n")]],
            vec![sym("vec"), sym("i64"), vec![sym("-"), sym("m"), sym("n"), 1]],
            vec![sym("vec"), sym("i64"), vec![sym("*"), -1, sym("n")]],
            vec![sym("vec"), sym("i64"), vec![sym("*"), 1048577, sym("n")]],
            vec![sym("vec"), sym("i64"), vec![sym("*"), 1048576, vec![sym("*"), 2, sym("n")]]],
            vec![sym("vec"), sym("i64"), vec![sym("+"), 1048576, 1]],
            vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("k")]],
            vec![sym("vec"), sym("n"), vec![sym("+"), sym("n"), 1]],
            vec![sym("list"), vec![sym("i64-vec"), vec![sym("+"), sym("m"), sym("n")]]],
            vec![
                sym("record"),
                vec![sym(":v"), vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]]]
            ],
            vec![sym("vec"), sym("i64"), xao_st_t21_deep_len(9)]
        ],
        (|ty| {
            (xao_type_expr_p_with(ty, tp, true)).is_none()
        })
    );
    let ok_9v = (xao_type_expr_p_with(
        vec![
            sym("vec"),
            sym("i64"),
            vec![
                sym("+"),
                sym("v1"),
                vec![
                    sym("+"),
                    sym("v2"),
                    sym("v3"),
                    sym("v4"),
                    sym("v5"),
                    sym("v6"),
                    sym("v7"),
                    sym("v8"),
                    sym("v9")
                ]
            ]
        ],
        tp9,
        true
    )).is_none();
    xao_st_report(
        "t21c-len-grammar-reject",
        (if al_truthy(&(ok_neg)) { ok_9v } else { None }),
        "C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected"
    )
}

/// Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected).
// local
// !caps: !io
fn xao_st_t21_builtins_and_guards(laws: Val) -> bool {
    let bi_ops = vec![
        sym("vec-append"),
        sym("vec-push"),
        sym("vec-sub"),
        sym("vec-take"),
        sym("vec-drop"),
        sym("vec-tail")
    ];
    let ok_pure = xao_proper_list_all_p(
        bi_ops,
        (|op| {
            xao_pure_op_p(op)
        })
    );
    let ok_nontotal = (
        (xao_total_expr_p(
            vec![sym("vec-append"), sym("a"), sym("b")],
            map_put(map_put(HashMap::new(), sym("a"), true), sym("b"), true),
            HashMap::new()
        )).is_none() &&
        (
            (xao_total_expr_p(
                vec![sym("vec-push"), sym("v"), 1],
                map_put(HashMap::new(), sym("v"), true),
                HashMap::new()
            )).is_none() &&
            (
                (xao_total_expr_p(
                    vec![sym("vec-sub"), sym("v"), 0, 1],
                    map_put(HashMap::new(), sym("v"), true),
                    HashMap::new()
                )).is_none() &&
                (
                    (xao_total_expr_p(
                        vec![sym("vec-take"), sym("v"), 1],
                        map_put(HashMap::new(), sym("v"), true),
                        HashMap::new()
                    )).is_none() &&
                    (
                        (xao_total_expr_p(
                            vec![sym("vec-drop"), sym("v"), 1],
                            map_put(HashMap::new(), sym("v"), true),
                            HashMap::new()
                        )).is_none() &&
                        (
                            (xao_total_expr_p(
                                vec![sym("vec-tail"), sym("v")],
                                map_put(HashMap::new(), sym("v"), true),
                                HashMap::new()
                            )).is_none() &&
                            (
                                (xao_int_result_p(vec![sym("vec-push"), sym("v"), 1], HashMap::new(), HashMap::new())).is_none() &&
                                (xao_fix_result_p(vec![sym("vec-tail"), sym("v")], HashMap::new(), HashMap::new())).is_none()
                            )
                        )
                    )
                )
            )
        )
    );
    let ok_shadow = if al_truthy(&(xao_pure_expr_p(vec![sym("vec-append"), sym("a"), sym("b")]))) {
        (
            (xao_pure_expr_sh_p(
                vec![sym("vec-append"), sym("a"), sym("b")],
                map_put(HashMap::new(), sym("vec-append"), true),
                None
            )).is_none() &&
            (
                (xao_pure_expr_sh_p(
                    vec![sym("vec-push"), sym("v"), sym("x")],
                    map_put(HashMap::new(), sym("vec-push"), true),
                    None
                )).is_none() &&
                (
                    (xao_pure_expr_sh_p(
                        vec![sym("vec-sub"), sym("v"), 0, 1],
                        map_put(HashMap::new(), sym("vec-sub"), true),
                        None
                    )).is_none() &&
                    (
                        (xao_pure_expr_sh_p(
                            vec![sym("vec-take"), sym("v"), 1],
                            map_put(HashMap::new(), sym("vec-take"), true),
                            None
                        )).is_none() &&
                        (
                            (xao_pure_expr_sh_p(
                                vec![sym("vec-drop"), sym("v"), 1],
                                map_put(HashMap::new(), sym("vec-drop"), true),
                                None
                            )).is_none() &&
                            (xao_pure_expr_sh_p(
                                vec![sym("vec-tail"), sym("v")],
                                map_put(HashMap::new(), sym("vec-tail"), true),
                                None
                            )).is_none()
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    xao_all_pass(
        xao_st_report(
            "t21c-builtins-pure-nontotal-shadow",
            if al_truthy(&(ok_pure)) {
                (if al_truthy(&(ok_nontotal)) { ok_shadow } else { None })
            } else {
                None
            },
            "six builtins are pure, non-total, non-int, and respect lexical shadowing"
        ),
        xao_st_check_prog(
            "t21c-no-drop-partial-and-guards-preserved",
            concat("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n", "  (let ((_dead (car (cons 1 (vec-tail a)))))\n", "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n", "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n", "  (vec-push v (fx+ x 0)))\n", "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n", "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n", "(def keep-nonint ((v (vec i64))) -> i64\n", "  (let ((x (vec-push v 1))) (fx+ x 0)))\n", "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n", "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
            vec![
                vec![
                    sym("def"),
                    vec![sym("f"), sym("m"), sym("n")],
                    vec![
                        vec![sym("a"), vec![sym("vec"), sym("i64"), sym("m")]],
                        vec![sym("b"), vec![sym("vec"), sym("i64"), sym("n")]],
                        vec![sym("k"), sym("i64")]
                    ],
                    sym("->"),
                    vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("_dead"), vec![sym("car"), vec![sym("cons"), 1, vec![sym("vec-tail"), sym("a")]]]]],
                        vec![
                            sym("if"),
                            vec![sym("fx>="), sym("k"), 0],
                            vec![sym("vec-append"), sym("a"), vec![sym("vec-sub"), sym("b"), 0, vec![sym("len"), sym("b")]]],
                            vec![sym("vec-append"), sym("a"), sym("b")]
                        ]
                    ]
                ],
                vec![
                    sym("def"),
                    vec![sym("g"), sym("n")],
                    vec![vec![sym("v"), vec![sym("f64-vec"), sym("n")]], vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("f64-vec"), vec![sym("+"), sym("n"), 1]],
                    vec![sym("vec-push"), sym("v"), sym("x")]
                ],
                vec![
                    sym("def"),
                    sym("keep-guard"),
                    vec![vec![sym("a"), vec![sym("vec"), sym("i64")]], vec![sym("b"), vec![sym("vec"), sym("i64")]]],
                    sym("->"),
                    vec![sym("vec"), sym("i64")],
                    vec![
                        sym("if"),
                        vec![sym("fx="), vec![sym("len"), sym("a")], vec![sym("len"), sym("b")]],
                        vec![sym("vec-append"), sym("a"), sym("b")],
                        vec![sym("vec-append"), sym("a"), sym("b")]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("keep-nonint"),
                    vec![vec![sym("v"), vec![sym("vec"), sym("i64")]]],
                    sym("->"),
                    sym("i64"),
                    vec![
                        sym("let"),
                        vec![vec![sym("x"), vec![sym("vec-push"), sym("v"), 1]]],
                        vec![sym("fx+"), sym("x"), 0]
                    ]
                ],
                vec![
                    sym("def"),
                    vec![sym("clash"), sym("n")],
                    vec![vec![sym("a"), vec![sym("vec"), sym("n"), vec![sym("+"), sym("n"), 1]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("bad-rec"), sym("m"), sym("n")],
                    vec![
                        vec![
                            sym("r"),
                            vec![
                                sym("record"),
                                vec![sym(":v"), vec![sym("vec"), sym("i64"), vec![sym("+"), sym("m"), sym("n")]]]
                            ]
                        ]
                    ],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t21c-shadowed-builtin-opaque",
            concat("(def vec-push (v x) !io (print x) v)\n", "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n", "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n", "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n", "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
            vec![
                vec![
                    sym("def"),
                    sym("vec-push"),
                    vec![sym("v"), sym("x")],
                    sym("!io"),
                    vec![sym("print"), sym("x")],
                    sym("v")
                ],
                vec![
                    sym("def"),
                    sym("caller"),
                    vec![vec![sym("v"), vec![sym("vec"), sym("i64")]], vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("vec"), sym("i64")],
                    sym("!io"),
                    vec![
                        sym("if"),
                        vec![sym("fx="), sym("x"), 0],
                        vec![sym("vec-push"), sym("v"), sym("x")],
                        vec![sym("vec-push"), sym("v"), sym("x")]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("local-shadow"),
                    vec![vec![sym("v"), vec![sym("vec"), sym("i64")]], vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![
                        sym("let"),
                        vec![vec![sym("vec-tail"), vec![sym("lambda"), vec![sym("u")], 3]]],
                        vec![sym("car"), vec![sym("cons"), sym("x"), vec![sym("funcall"), sym("vec-tail"), sym("v")]]]
                    ]
                ]
            ],
            laws
        )
    )
}

/// Run all Wave-T21 Pillar C optimizer self-tests.
// !caps: !io
pub fn xao_st_test_t21(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t21_len_grammar_ok(),
        xao_st_t21_len_grammar_rej(),
        xao_st_t21_builtins_and_guards(laws)
    )
}

