// [Alien pure view (rust) | 29 fns, 0 structs | 18 effectful]
// effects: sys-exec=4
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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

/// Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
/// `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
/// are proven in one check rather than separately.
// local
// !caps: !io
fn xao_st_t12_roundtrip(name: String, src: String, expected_text: String, rc: i64, laws: Val) -> bool {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, _dc, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let out = xao_format_out(oforms);
        let pass = ((out == expected_text) && ((rcnt == rc) && (vcnt == rc)));
        xao_st_report(
            name,
            pass,
            concat(out, " (rewritten=", rcnt.to_string(), " verified=", vcnt.to_string(), " expected-rewrites=", rc.to_string(), ")")
        )
    }
}

/// Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
/// restating a whole program.
// local
fn xao_st_t12_all_in_p(txt: String, needles: Vec<String>) -> bool {
    if needles.is_none() {
        true
    } else if al_truthy(&(xao_str_contains_p(txt, head(needles)))) {
        xao_st_t12_all_in_p(txt, tail(needles))
    } else {
        None
    }
}

/// No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
/// bare case key silently turned into a quoted one.
// local
fn xao_st_t12_none_in_p(txt: String, needles: Vec<String>) -> bool {
    if needles.is_none() {
        true
    } else if al_truthy(&(xao_str_contains_p(txt, head(needles)))) {
        None
    } else {
        xao_st_t12_none_in_p(txt, tail(needles))
    }
}

/// Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
/// string may appear, and exactly `rc` defs must have been rewritten and verified.
// local
// !caps: !io
fn xao_st_t12_text_check(name: String, src: String, present: Vec<String>, absent: Vec<String>, rc: i64, laws: Val) -> bool {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, _dc, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let out = xao_format_out(oforms);
        let pass = if al_truthy(&(xao_st_t12_all_in_p(out, present))) {
            if al_truthy(&(xao_st_t12_none_in_p(out, absent))) {
                ((rcnt == rc) && (vcnt == rc))
            } else {
                None
            }
        } else {
            None
        };
        xao_st_report(name, pass, concat(out, " (rewritten=", rcnt.to_string(), ")"))
    }
}

/// Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
/// ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
// local
fn xao_st_t12_sym_src() -> String {
    concat("(type method (or 'get 'post 'put 'delete))\n", "(type ok 'ok)\n", "(type mixed (or 'ok str))\n", "(struct resp (status 'ok) (code i64))\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n", "(def ok1 ((x ok)) -> 'ok x)\n", "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n")
}

/// Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
/// two foldable bodies rewritten.
// local
fn xao_st_t12_sym_expected() -> String {
    concat("(type method (or 'get 'post 'put 'delete))\n\n", "(type ok 'ok)\n\n", "(type mixed (or 'ok str))\n\n", "(struct resp (status 'ok) (code i64))\n\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n", "(def ok1 ((x ok)) -> 'ok x)\n\n", "(def mixed-id ((x mixed)) -> i64 3)\n")
}

/// Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
/// member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
// local
// !caps: !io
fn xao_st_t12_sym_negatives(laws: Val) -> bool {
    xao_all_pass(
        xao_st_check_prog(
            "t12-sym-nested-vec-kept",
            "(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("vec"), vec![sym("quote"), sym("ok")]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-opt-kept",
            "(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("?"), vec![sym("quote"), sym("ok")]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-union-kept",
            "(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![
                        vec![
                            sym("a"),
                            vec![sym("vec"), vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]]]
                        ]
                    ],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-quoted-nil-t-kept",
            "(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("quote"), None]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("a"), vec![sym("quote"), true]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-union-arity-dup-kept",
            "(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("or"), vec![sym("quote"), sym("get")]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("a"), vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("get")]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        )
    )
}

/// Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
/// types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
// local
// !caps: !io
fn xao_st_t12_sym_grammar() -> bool {
    xao_st_report(
        "t12-sym-type-grammar",
        if al_truthy(&(xao_type_expr_p_with(vec![sym("quote"), sym("ok")], None, None))) {
            if al_truthy(&(xao_type_expr_p_with(
                    vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]],
                    None,
                    None
                ))) {
                if al_truthy(&(xao_type_expr_p_with(
                        vec![
                            sym("or"),
                            vec![sym("quote"), sym("get")],
                            vec![sym("quote"), sym("post")],
                            vec![sym("quote"), sym("put")],
                            vec![sym("quote"), sym("delete")]
                        ],
                        None,
                        None
                    ))) {
                    if al_truthy(&(xao_type_expr_p_with(vec![sym("or"), vec![sym("quote"), sym("ok")], sym("str")], None, None))) {
                        if al_truthy(&(xao_type_expr_p_with(
                                vec![sym("or"), vec![sym("or"), sym("i64"), sym("str")], sym("bool")],
                                None,
                                None
                            ))) {
                            (
                                (xao_type_expr_p_with(vec![sym("quote"), None], None, true)).is_none() &&
                                (
                                    (xao_type_expr_p_with(vec![sym("quote"), true], None, true)).is_none() &&
                                    (
                                        (xao_type_expr_p_with(vec![sym("quote"), 3], None, true)).is_none() &&
                                        (
                                            (xao_type_expr_p_with(vec![sym("quote"), "s"], None, true)).is_none() &&
                                            (
                                                (xao_type_expr_p_with(vec![sym("quote"), vec![sym("a"), sym("b")]], None, true)).is_none() &&
                                                (
                                                    (xao_type_expr_p_with(vec![sym("quote"), string_to_symbol("")], None, true)).is_none() &&
                                                    (
                                                        (xao_type_expr_p_with(vec![sym("or"), vec![sym("quote"), sym("get")]], None, true)).is_none() &&
                                                        (
                                                            (xao_type_expr_p_with(
                                                                vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("get")]],
                                                                None,
                                                                true
                                                            )).is_none() &&
                                                            (
                                                                (xao_type_expr_p_with(vec![sym("vec"), vec![sym("quote"), sym("ok")]], None, true)).is_none() &&
                                                                (
                                                                    (xao_type_expr_p_with(vec![sym("map"), sym("str"), vec![sym("quote"), sym("ok")]], None, true)).is_none() &&
                                                                    (
                                                                        (xao_type_expr_p_with(vec![sym("?"), vec![sym("quote"), sym("ok")]], None, true)).is_none() &&
                                                                        (
                                                                            (xao_type_expr_p_with(vec![sym("list"), vec![sym("quote"), sym("ok")]], None, true)).is_none() &&
                                                                            (
                                                                                (xao_type_expr_p_with(
                                                                                    vec![sym("vec"), vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]]],
                                                                                    None,
                                                                                    true
                                                                                )).is_none() &&
                                                                                (
                                                                                    (xao_type_expr_p_with(
                                                                                        vec![
                                                                                            sym("or"),
                                                                                            vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]],
                                                                                            sym("str")
                                                                                        ],
                                                                                        None,
                                                                                        true
                                                                                    )).is_none() &&
                                                                                    (
                                                                                        (xao_type_expr_p_with(
                                                                                            vec![
                                                                                                sym("or"),
                                                                                                vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]],
                                                                                                vec![sym("quote"), sym("put")]
                                                                                            ],
                                                                                            None,
                                                                                            true
                                                                                        )).is_none() &&
                                                                                        (xao_type_expr_p_with(
                                                                                            vec![
                                                                                                sym("or"),
                                                                                                vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]],
                                                                                                vec![sym("quote"), sym("get")]
                                                                                            ],
                                                                                            None,
                                                                                            true
                                                                                        )).is_none()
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
        "singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes"
    )
}

/// Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
/// optimization untouched while unrelated bodies in the same source are still folded.
// !caps: !io
pub fn xao_st_test_t12_symbol_types(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t12_roundtrip("t12-sym-type-roundtrip", xao_st_t12_sym_src(), xao_st_t12_sym_expected(), 2, laws),
        xao_st_t12_text_check("t12-case-keys-bare-vs-quoted", "(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))", vec!["(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"], vec!["(('get) 101)", "((get) 202)", "((quote get) 101)"], 1, laws),
        xao_st_t12_text_check("t12-case-arms-order-kept", "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))", vec![
            "((m (or 'get 'post 'put 'delete)))",
            "(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))"
        ], vec!["((get post)", "((post) 200)"], 1, laws),
        xao_st_t12_sym_negatives(laws),
        xao_st_t12_sym_grammar()
    )
}

/// Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
/// carrying a symbolic length, a length-preserving return type, and two foldable bodies.
// local
fn xao_st_t12_vlen_src() -> String {
    concat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n")
}

/// Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
/// and never erased to the unindexed form, with only the two foldable bodies rewritten.
// local
fn xao_st_t12_vlen_expected() -> String {
    concat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n")
}

/// Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
/// the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
// local
// !caps: !io
fn xao_st_t12_vlen_negatives(laws: Val) -> bool {
    xao_all_pass(
        xao_st_check_prog(
            "t12-vlen-free-symbol-kept",
            "(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("i64-vec"), sym("m")]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-len-clash-kept",
            "(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    vec![sym("f"), sym("n")],
                    vec![vec![sym("a"), vec![sym("vec"), sym("n"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_report(
            "t12-vlen-literal-unchanged",
            if al_truthy(&(xao_type_expr_p_with(vec![sym("i64-vec"), 0], None, None))) {
                if al_truthy(&(xao_type_expr_p_with(vec![sym("i64-vec"), 1048576], None, None))) {
                    if al_truthy(&(xao_type_expr_p_with(vec![sym("vec"), sym("i64"), 4], None, None))) {
                        (
                            (xao_type_expr_p_with(vec![sym("i64-vec"), 1048577], None, true)).is_none() &&
                            (
                                (xao_type_expr_p_with(vec![sym("i64-vec"), -1], None, true)).is_none() &&
                                (xao_type_expr_p_with(vec![sym("i64-vec"), f64("4.0")], None, true)).is_none()
                            )
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            },
            "literal length indexes and their 0..1048576 bound unchanged"
        )
    )
}

/// Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
/// and preserved exactly, while a free or doubly-bound symbol still fails closed.
// !caps: !io
pub fn xao_st_test_t12_length_vars(laws: Val) -> bool {
    let tp_n = map_put(map_put(HashMap::new(), "n", true), "e", true);
    xao_all_pass(
        xao_st_t12_roundtrip("t12-vlen-roundtrip", xao_st_t12_vlen_src(), xao_st_t12_vlen_expected(), 2, laws),
        xao_st_report(
            "t12-vlen-grammar",
            if al_truthy(&(xao_proper_list_all_p(
                    vec![
                        vec![sym("i64-vec"), sym("n")],
                        vec![sym("!i64-vec"), sym("n")],
                        vec![sym("f64-vec"), sym("n")],
                        vec![sym("!f64-vec"), sym("n")],
                        vec![sym("f32-vec"), sym("n")],
                        vec![sym("!f32-vec"), sym("n")],
                        vec![sym("i32-vec"), sym("n")],
                        vec![sym("!i32-vec"), sym("n")],
                        vec![sym("u8-vec"), sym("n")],
                        vec![sym("!u8-vec"), sym("n")],
                        vec![sym("vec"), sym("i64"), sym("n")],
                        vec![sym("vec"), sym("e"), sym("n")],
                        vec![sym("!vec"), sym("i64"), sym("n")]
                    ],
                    (|ty| {
                        xao_type_expr_p_with(ty, tp_n, None)
                    })
                ))) {
                xao_proper_list_all_p(
                    vec![
                        vec![sym("i64-vec"), sym("m")],
                        vec![sym("f64-vec"), sym("m")],
                        vec![sym("vec"), sym("i64"), sym("m")],
                        vec![sym("!vec"), sym("i64"), sym("m")],
                        vec![sym("vec"), sym("n"), sym("n")],
                        vec![sym("vec"), sym("e"), sym("e")]
                    ],
                    (|ty| {
                        (xao_type_expr_p_with(ty, tp_n, true)).is_none()
                    })
                )
            } else {
                None
            },
            "symbolic lengths accepted only for header-bound binders, never free, never dual-purpose"
        ),
        xao_st_t12_vlen_negatives(laws)
    )
}

/// Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
/// refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
// local
fn xao_st_t12_refine_src() -> String {
    concat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n", "(type privport (port p (<= p 1023)))\n", "(type nonemptystr (str s (> (string-length s) 0)))\n", "(struct endpoint (host nonemptystr) (port port))\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data bounds (range (lo port) (hi port)))\n", "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n")
}

/// Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
/// multi-predicate list never folded into a different form, with only the foldable body rewritten.
// local
fn xao_st_t12_refine_expected() -> String {
    concat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n", "(type privport (port p (<= p 1023)))\n\n", "(type nonemptystr (str s (> (string-length s) 0)))\n\n", "(struct endpoint (host nonemptystr) (port port))\n\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n", "(data bounds (range (lo port) (hi port)))\n\n", "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n")
}

/// Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
/// program is kept verbatim, and a refined alias nested in a container still fails closed per def.
// local
// !caps: !io
fn xao_st_t12_refine_negatives(laws: Val) -> bool {
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-zero-pred-kept",
            "(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![sym("type"), sym("bad"), vec![sym("i64"), sym("p")]],
                vec![
                    sym("def"),
                    sym("g"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 3, 4]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-alias-cycle-kept",
            "(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![sym("type"), sym("a"), vec![sym("b"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                vec![sym("type"), sym("b"), vec![sym("a"), sym("p"), vec![sym(">="), sym("p"), 2]]],
                vec![
                    sym("def"),
                    sym("g"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 3, 4]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-nested-kept",
            "(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![sym("type"), sym("port"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), vec![sym("?"), sym("port")]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        )
    )
}

/// Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
/// every predicate intact, while the existing inline parameter and return refinements keep working as before.
// !caps: !io
pub fn xao_st_test_t12_refinements(laws: Val) -> bool {
    xao_all_pass(
        xao_st_t12_roundtrip("t12-refine-roundtrip", xao_st_t12_refine_src(), xao_st_t12_refine_expected(), 1, laws),
        xao_st_t12_text_check("t12-refine-inline-param-unchanged", "(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))", vec!["(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"], None, 1, laws),
        xao_st_report(
            "t12-refine-grammar",
            if al_truthy(&(xao_type_expr_p_with(vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]], None, None))) {
                if al_truthy(&(xao_type_expr_p_with(
                        vec![
                            sym("i64"),
                            sym("p"),
                            vec![sym("and"), vec![sym(">="), sym("p"), 1], vec![sym("<="), sym("p"), 65535]]
                        ],
                        None,
                        None
                    ))) {
                    if al_truthy(&(xao_type_expr_p_with(
                            vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1], vec![sym("<="), sym("p"), 65535]],
                            None,
                            None
                        ))) {
                        if al_truthy(&(xao_type_expr_p_with(
                                vec![sym("str"), sym("s"), vec![sym(">"), vec![sym("string-length"), sym("s")], 0]],
                                None,
                                None
                            ))) {
                            (
                                (xao_type_expr_p_with(vec![sym("i64"), sym("p")], None, true)).is_none() &&
                                (
                                    (xao_type_expr_p_with(vec![sym("i64"), sym("i64"), vec![sym(">="), sym("i64"), 1]], None, true)).is_none() &&
                                    (
                                        (xao_type_expr_p_with(vec![sym("i64"), true, vec![sym(">="), true, 1]], None, true)).is_none() &&
                                        (
                                            (xao_type_expr_p_with(vec![sym("i64"), sym("p"), 7], None, true)).is_none() &&
                                            (
                                                (xao_type_expr_p_with(
                                                    vec![sym("?"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                                                    None,
                                                    true
                                                )).is_none() &&
                                                (xao_type_expr_p_with(
                                                    vec![sym("vec"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                                                    None,
                                                    true
                                                )).is_none()
                                            )
                                        )
                                    )
                                )
                            )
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
            "refinement shapes accepted in declaration positions, rejected nested and without a predicate"
        ),
        xao_st_t12_refine_negatives(laws)
    )
}

/// Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
/// pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
/// accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
// !caps: !io
pub fn xao_st_test_t12_review(laws: Val) -> bool {
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-int-num-fail-closed",
            "(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("type"), sym("posint"), vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]],
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("x"), vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ],
                vec![
                    sym("def"),
                    sym("g"),
                    vec![vec![sym("x"), sym("posint")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_report(
            "t12-declared-kind-through-refinement",
            (
                al_eq(xao_declared_type_kind(vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]), sym("exact-int")) &&
                (
                    al_eq(xao_declared_type_kind(vec![sym("integer"), sym("p"), vec![sym(">="), sym("p"), 0]]), sym("exact-int")) &&
                    (
                        al_eq(xao_declared_type_kind(vec![sym("num"), sym("p"), vec![sym(">="), sym("p"), 0]]), sym("num")) &&
                        (
                            al_eq(xao_declared_type_kind(vec![sym("number"), sym("p"), vec![sym(">="), sym("p"), 0]]), sym("num")) &&
                            (
                                (xao_declared_type_kind(vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 0]])).is_none() &&
                                (
                                    al_eq(xao_declared_type_kind_al(
                                        sym("myint"),
                                        map_put(HashMap::new(), "myint", vec![sym("alias"), None, sym("int")])
                                    ), sym("exact-int")) &&
                                    (xao_declared_type_kind_al(
                                        sym("myi64"),
                                        map_put(HashMap::new(), "myi64", vec![sym("alias"), None, sym("i64")])
                                    )).is_none()
                                )
                            )
                        )
                    )
                )
            ),
            "int and num keep their fail-closed kind through a refinement base and through a declared alias"
        ),
        xao_st_check_prog(
            "t12-struct-alias-accessor-not-total",
            "(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
            vec![
                vec![sym("type"), sym("port"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                vec![sym("struct"), sym("s"), vec![sym("p"), sym("port")]],
                vec![sym("def"), sym("bad"), None, vec![sym("if"), sym("s-port"), 1, 1]],
                vec![sym("def"), sym("real"), None, 1]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-head-not-an-expression",
            "(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![
                    sym("def"),
                    sym("g1"),
                    vec![vec![sym("x"), vec![sym("mytype"), sym("a"), vec![sym("!vec"), sym("i64")]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("g2"),
                    vec![vec![sym("x"), vec![sym("if"), sym("p"), vec![sym(">"), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("g3"),
                    vec![vec![sym("x"), vec![sym("fx+"), sym("p"), vec![sym(">"), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![sym("def"), sym("g4"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-in-return-kept",
            "(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
            vec![
                vec![
                    sym("def"),
                    sym("r1"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("vec"), vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]]],
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("r2"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("i64-vec"), vec![sym("quote"), sym("ok")]],
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    sym("ok1"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("or"), vec![sym("quote"), sym("get")], vec![sym("quote"), sym("post")]],
                    3
                ],
                vec![
                    sym("def"),
                    sym("ok2"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("i64"), vec![sym(">"), sym("result"), 0]],
                    3
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-container-base-accepted",
            "(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
            vec![
                vec![
                    sym("type"),
                    sym("nonemptylist"),
                    vec![sym("list"), sym("xs"), vec![sym(">"), vec![sym("len"), sym("xs")], 0]]
                ],
                vec![
                    sym("type"),
                    sym("nonemptyivec"),
                    vec![sym("i64-vec"), sym("v"), vec![sym(">"), vec![sym("i64-vec-len"), sym("v")], 0]]
                ],
                vec![
                    sym("def"),
                    sym("use"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), 3, sym("x")]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-clash-kept",
            "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
            vec![
                vec![
                    sym("def"),
                    vec![sym("f"), sym("n")],
                    vec![vec![sym("a"), vec![sym("i64-vec"), sym("n")]], vec![sym("b"), sym("n")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("g"), sym("n")],
                    vec![vec![sym("a"), vec![sym("vec"), vec![sym("list"), sym("n")], sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("h"), sym("n")],
                    vec![
                        vec![sym("a"), vec![sym("i64-vec"), sym("n")]],
                        vec![sym("b"), vec![sym("map"), sym("str"), sym("n")]]
                    ],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("i"), sym("n")],
                    vec![
                        vec![sym("a"), vec![sym("i64-vec"), sym("n")]],
                        vec![sym("b"), vec![sym("fn"), vec![sym("n")], sym("i64")]]
                    ],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("j"), sym("n")],
                    vec![vec![sym("a"), vec![sym("i64-vec"), sym("n")]]],
                    sym("->"),
                    sym("n"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("k"), sym("n")],
                    vec![vec![sym("a"), vec![sym("i64-vec"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    3
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-clash-through-alias-kept",
            "(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
            vec![
                vec![sym("type"), vec![sym("vn"), sym("k")], vec![sym("i64-vec"), sym("k")]],
                vec![
                    sym("def"),
                    vec![sym("o"), sym("n")],
                    vec![vec![sym("a"), vec![sym("vn"), sym("n")]], vec![sym("b"), sym("n")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 1, 2]
                ],
                vec![
                    sym("def"),
                    vec![sym("p"), sym("n")],
                    vec![vec![sym("a"), vec![sym("vn"), sym("n")]], vec![sym("b"), vec![sym("vn"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    3
                ]
            ],
            laws
        ),
        xao_st_test_t12_binder_shadow(laws)
    )
}

/// Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
/// whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
/// predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
/// here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
// local
// !caps: !io
fn xao_st_test_t12_binder_shadow(laws: Val) -> bool {
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias",
            "(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("type"), sym("p"), vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]],
                vec![
                    sym("def"),
                    sym("g"),
                    vec![vec![sym("x"), sym("p")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias-in-module",
            "(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![
                    sym("module"),
                    sym("m"),
                    vec![sym("export"), sym("p")],
                    vec![sym("type"), sym("p"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                    vec![
                        sym("def"),
                        sym("pid"),
                        vec![vec![sym("x"), sym("p")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                    ]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-inline-binder-shadow-kept",
            "(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("type"), sym("p"), vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]],
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("x"), vec![sym("int"), sym("p"), vec![sym(">="), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-other-decl-kept",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("struct"), sym("foo"), vec![sym("a"), sym("i64")]],
                vec![sym("type"), sym("bad"), vec![sym("i64"), sym("foo"), vec![sym(">"), sym("foo"), 0]]],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-self-base-kept",
            "(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("type"), sym("p"), vec![sym("p"), sym("p"), vec![sym(">"), sym("p"), 0]]],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx*"), vec![sym("fx+"), sym("x"), 1], 8]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t14-refine-per-decl-binder-scoping",
            "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
            vec![
                vec![sym("type"), sym("p"), vec![sym("i64"), sym("p"), vec![sym(">="), sym("p"), 1]]],
                vec![sym("type"), sym("q"), vec![sym("i64"), sym("p"), vec![sym("<="), sym("p"), 10]]],
                vec![
                    sym("def"),
                    sym("h"),
                    vec![vec![sym("x"), sym("p")], vec![sym("y"), sym("q")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fxshl"), vec![sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        )
    )
}

/// Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
/// custom marker rather than the rewrite count, so the plain program assertion cannot be used.
// local
// !caps: !io
fn xao_st_t12_prog_laws(name: String, src: String, expected: String, laws: Val) -> bool {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, _d, _r, _v, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let out = xao_format_out(oforms);
        xao_st_report(name, (out == expected), concat(out, " (expected ", expected, ")"))
    }
}

/// The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
/// non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
// local
fn xao_st_t12_custom_laws(laws: Val) -> Val {
    let r = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("t12-shr"),
                vec![sym("x")],
                vec![sym("fx*"), sym("x"), 8],
                vec![sym("fxshl"), sym("x"), 3]
            ]
        ]
    );
    if head(r).is_none() {
        laws
    } else {
        xao_append_fast(laws, tail(r))
    }
}

/// Compile and run the original and the optimized program and require identical exit status and output. A rewrite
/// that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
// local
// !caps: (!io !fs !exec !try)
fn xao_st_t12_live_parity(name: String, src: String, laws: Val, tmp_dir: Val) -> bool {
    let comp = xao_resolve_compiler();
    if comp.is_none() {
        xao_st_report(name, None, "alien-compiler binary not found")
    } else {
        let op = xao_path_join(tmp_dir, concat(name, "-o.aln"));
        let np = xao_path_join(tmp_dir, concat(name, "-n.aln"));
        let ob = xao_path_join(tmp_dir, concat(name, "-o.elf"));
        let nb = xao_path_join(tmp_dir, concat(name, "-n.elf"));
        let pres = xao_parse_lisp(src);
        if head(pres).is_none() {
            xao_st_report(name, None, tail(pres))
        } else {
            let (oforms, _d, _r, _v, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
            write_file(op, src);
            write_file(np, xao_format_out(oforms));
            let c1 = sys_exec(
                vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
                ""
            );
            let c2 = sys_exec(
                vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", np, "--out-elf", nb],
                ""
            );
            if ((!(head(c1) == 0)) || (!(head(c2) == 0))) {
                xao_st_report(
                    name,
                    None,
                    concat("compile failed rc1=", head(c1).to_string(), " rc2=", head(c2).to_string())
                )
            } else {
                let r1 = sys_exec(vec![ob], "");
                let r2 = sys_exec(vec![nb], "");
                xao_st_report(
                    name,
                    ((head(r1) == head(r2)) && (nth(1, r1) == nth(1, r2))),
                    concat("orig rc=", head(r1).to_string(), " vs opt rc=", head(r2).to_string(), " stdout ", (if (nth(1, r1) == nth(1, r2)) { "EXACT" } else { "MISMATCH" }))
                )
            }
        }
    }
}

/// Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check.
// local
fn xao_st_t12_sym_union(n: i64, acc: Val) -> Val {
    if (n <= 0) {
        cons(sym("or"), acc)
    } else {
        xao_st_t12_sym_union(al_wrap((n - 1)), cons(vec![sym("quote"), string_to_symbol(concat("s", n.to_string()))], acc))
    }
}

/// Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check.
// local
fn xao_st_t12_refine_of(n: i64, acc: Val) -> Val {
    if (n <= 0) {
        cons(sym("i64"), cons(sym("p"), acc))
    } else {
        xao_st_t12_refine_of(al_wrap((n - 1)), cons(vec![sym(">"), sym("p"), n], acc))
    }
}

/// Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
/// struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
/// type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_t12_review_b(laws: Val, tmp_dir: Val) -> bool {
    let claws = xao_st_t12_custom_laws(laws);
    xao_all_pass(
        xao_st_t12_prog_laws("t12-alias-num-return-taint", "(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", concat("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n", "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-generic-alias-param-taint", "(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", concat("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-refined-alias-field-taint", "(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))", concat("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n", "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n", "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n", "(def u3 nil (fx* (r1) 8))\n"), claws),
        xao_st_t12_prog_laws("t12-unclassified-type-exempt-from-custom-laws", "(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", concat("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n", "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-nested-symbolic-length-kept", "(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))", concat("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n", "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n", "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_check_prog(
            "t12-refine-binder-must-be-fresh",
            "(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![sym("type"), sym("bad"), vec![sym("i64"), sym("_"), vec![sym(">"), sym("_"), 0]]],
                vec![
                    sym("def"),
                    sym("ok"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 3, 4]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-not-a-type-name",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            vec![
                vec![sym("struct"), sym("foo"), vec![sym("a"), sym("i64")]],
                vec![sym("type"), sym("bad"), vec![sym("i64"), sym("foo"), vec![sym(">"), sym("foo"), 0]]],
                vec![
                    sym("def"),
                    sym("ok"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), 3, 4]
                ]
            ],
            laws
        ),
        xao_st_t12_prog_laws("t12-inline-refinement-type-kept", "(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))", concat("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n", "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n", "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n", "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"), claws),
        xao_st_report(
            "t12-grammar-caps",
            if al_truthy(&(xao_type_expr_p_with(xao_st_t12_sym_union(512, None), None, None))) {
                if (xao_type_expr_p_with(xao_st_t12_sym_union(513, None), None, true)).is_none() {
                    if al_truthy(&(xao_type_expr_p_with(xao_st_t12_refine_of(64, None), None, None))) {
                        (xao_type_expr_p_with(xao_st_t12_refine_of(65, None), None, true)).is_none()
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            },
            "closed symbol union capped at 512 arms, refinement capped at 64 predicates"
        ),
        xao_st_t12_live_parity("t12-live-alias-int-return", concat("(type MyNum i64)\n", "(def gn () -> MyNum 7)\n", "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n", "(def xa-cli-main () !io (print (f)) 0)\n"), {
            let r = xao_parse_law_forms(
                vec![
                    vec![
                        sym("law"),
                        sym("t12-sub-self"),
                        vec![sym("x")],
                        vec![sym("-"), vec![sym("+"), sym("x"), 1], vec![sym("+"), sym("x"), 1]],
                        0
                    ]
                ]
            );
            if head(r).is_none() {
                laws
            } else {
                xao_append_fast(laws, tail(r))
            }
        }, tmp_dir),
        xao_st_t12_live_parity("t12-live-generic-alias-param", concat("(type (Id a) a)\n", "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n", "(def xa-cli-main () !io (print (f 7)) 0)\n"), {
            let r = xao_parse_law_forms(
                vec![
                    vec![
                        sym("law"),
                        sym("t12-sub-self"),
                        vec![sym("x")],
                        vec![sym("-"), vec![sym("+"), sym("x"), 1], vec![sym("+"), sym("x"), 1]],
                        0
                    ]
                ]
            );
            if head(r).is_none() {
                laws
            } else {
                xao_append_fast(laws, tail(r))
            }
        }, tmp_dir)
    )
}

/// Wave-T14 match-binder taint part 1: direct int/num/i64 ADT & struct fields, aliases, refinements, and generic ADTs.
// local
// !caps: !io
fn xao_st_test_t14_match_basic(claws: Val) -> bool {
    xao_all_pass(
        xao_st_t12_prog_laws("t14-match-int-num-i64-fields", concat("(data Box (Wrap (val int))) (data NBox (NWrap (val num))) (data IBox (IWrap (val i64)))\n", "(struct S (a int) (b i64) (c num))\n", "(def f1 ((b Box)) (match b ((Wrap v) (fx* v 8))))\n", "(def f2 ((b NBox)) (match b ((NWrap v) (fx* v 8))))\n", "(def f3 ((b IBox)) (match b ((IWrap v) (fx* v 8))))\n", "(def f4 ((s S)) (match s ((S x y z) (list (fx* x 8) (fx* y 8) (fx* z 8)))))\n"), concat("(data box (wrap (val int)))\n\n(data nbox (nwrap (val num)))\n\n(data ibox (iwrap (val i64)))\n\n", "(struct s (a int) (b i64) (c num))\n\n", "(def f1 ((b box)) (match b ((wrap v) (fx* v 8))))\n\n", "(def f2 ((b nbox)) (match b ((nwrap v) (fx* v 8))))\n\n", "(def f3 ((b ibox)) (match b ((iwrap v) (fxshl v 3))))\n\n", "(def f4 ((s s)) (match s ((s x y z) (list (fx* x 8) (fxshl y 3) (fx* z 8)))))\n"), claws),
        xao_st_t12_prog_laws("t14-match-alias-refined-fields", concat("(type MyInt int) (type PosInt (int p (>= p 0))) (type (Id a) a) (type PosI64 (i64 p (>= p 0)))\n", "(data ABox (A1 (v MyInt)) (A2 (v PosInt)) (A3 (v (Id num))) (A4 (v PosI64)))\n", "(def f ((b ABox)) (match b ((A1 v) (fx* v 8)) ((A2 v) (fx* v 8)) ((A3 v) (fx* v 8)) ((A4 v) (fx* v 8))))\n"), concat("(type myint int)\n\n(type posint (int p (>= p 0)))\n\n(type (id a) a)\n\n(type posi64 (i64 p (>= p 0)))\n\n", "(data abox (a1 (v myint)) (a2 (v posint)) (a3 (v (id num))) (a4 (v posi64)))\n\n", "(def f ((b abox)) (match b ((a1 v) (fx* v 8)) ((a2 v) (fx* v 8)) ((a3 v) (fx* v 8)) ((a4 v) (fxshl v 3))))\n"), claws),
        xao_st_t12_prog_laws("t14-match-generic-adt-and-unknown", concat("(data (GBox a) (GWrap (val a))) (data UBox (UWrap val))\n", "(data (Tagged a) (Tag (id i64) (val a)))\n", "(type GBoxInt (GBox int)) (type GBoxI64 (GBox i64))\n", "(def f1 ((b (GBox int))) (match b ((GWrap v) (fx* v 8))))\n", "(def f2 ((b (GBox num))) (match b ((GWrap v) (fx* v 8))))\n", "(def f3 ((b (GBox any))) (match b ((GWrap v) (fx* v 8))))\n", "(def (f4 a) ((b (GBox a))) (match b ((GWrap v) (fx* v 8))))\n", "(def f5 (b) (match b ((GWrap v) (fx* v 8))))\n", "(def f6 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def f7 ((b GBoxInt)) (match b ((GWrap v) (fx* v 8))))\n", "(def f8 ((b GBoxI64)) (match b ((GWrap v) (fx* v 8))))\n", "(def f9 ((b UBox)) (match b ((UWrap v) (fx* v 8))))\n", "(def f10 ((t (Tagged i64))) (match t ((Tag id v) (list (fx* id 8) (fx* v 8)))))\n"), concat("(data (gbox a) (gwrap (val a)))\n\n(data ubox (uwrap val))\n\n", "(data (tagged a) (tag (id i64) (val a)))\n\n", "(type gboxint (gbox int))\n\n(type gboxi64 (gbox i64))\n\n", "(def f1 ((b (gbox int))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f2 ((b (gbox num))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f3 ((b (gbox any))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def (f4 a) ((b (gbox a))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f5 (b) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f6 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f7 ((b gboxint)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f8 ((b gboxi64)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f9 ((b ubox)) (match b ((uwrap v) (fx* v 8))))\n\n", "(def f10 ((t (tagged i64))) (match t ((tag id v) (list (fxshl id 3) (fx* v 8)))))\n"), claws)
    )
}

/// Wave-T14 match-binder taint part 2: nested patterns, wildcards, or-patterns, module-qualified variants,
/// shadowing/non-leakage, escape through match return values, and review triggers (alias shadowing tparam,
/// unchecked generic type arguments and list/vec elements, and recv-match top-level binders).
// local
// !caps: !io
fn xao_st_test_t14_match_advanced(claws: Val) -> bool {
    xao_all_pass(
        xao_st_t12_prog_laws("t14-match-nested-or-wildcard", concat("(data (GBox a) (GWrap (val a))) (data IBox (IWrap (val i64))) (data Pair2 (MkP (a int) (b i64)))\n", "(data Mix (MInt (x int)) (MI64 (y i64)) (MI64B (z i64)))\n", "(def n1 ((bb (GBox (GBox int)))) (match bb ((GWrap (GWrap v)) (fx* v 8))))\n", "(def n2 ((bb (GBox IBox))) (match bb ((GWrap (IWrap v)) (fx* v 8))))\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n", "(def n4 ((p Pair2)) (match p ((MkP _ y) (fx* y 8))))\n", "(def o1 ((m Mix)) (match m ((or (MInt v) (MI64 v)) (fx* v 8)) (_ 0)))\n", "(def o2 ((m Mix)) (match m ((or (MI64 v) (MInt v)) (fx* v 8)) (_ 0)))\n", "(def o3 ((m Mix)) (match m ((or (MI64 v) (MI64B v)) (fx* v 8)) (_ 0)))\n"), concat("(data (gbox a) (gwrap (val a)))\n\n(data ibox (iwrap (val i64)))\n\n(data pair2 (mkp (a int) (b i64)))\n\n", "(data mix (mint (x int)) (mi64 (y i64)) (mi64b (z i64)))\n\n", "(def n1 ((bb (gbox (gbox int)))) (match bb ((gwrap (gwrap v)) (fx* v 8))))\n\n", "(def n2 ((bb (gbox ibox))) (match bb ((gwrap (iwrap v)) (fxshl v 3))))\n\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n\n", "(def n4 ((p pair2)) (match p ((mkp _ y) (fxshl y 3))))\n\n", "(def o1 ((m mix)) (match m ((or (mint v) (mi64 v)) (fx* v 8)) (_ 0)))\n\n", "(def o2 ((m mix)) (match m ((or (mi64 v) (mint v)) (fx* v 8)) (_ 0)))\n\n", "(def o3 ((m mix)) (match m ((or (mi64 v) (mi64b v)) (fxshl v 3)) (_ 0)))\n"), claws),
        xao_st_t12_prog_laws("t14-match-module-qualified", concat("(module m (export Box Wrap IBox IWrap GBox GWrap) (type PrivInt int)\n", "  (data Box (Wrap (val PrivInt))) (data IBox (IWrap (val i64))) (data (GBox a) (GWrap (val a)))\n", "  (def inside ((b Box)) (match b ((Wrap v) (fx* v 8)))))\n", "(import m :as mm)\n", "(def q1 ((b m/Box)) (match b ((m/Wrap v) (fx* v 8))))\n", "(def q2 ((b mm/Box)) (match b ((mm/Wrap v) (fx* v 8))))\n", "(def q3 ((b m/IBox)) (match b ((m/IWrap v) (fx* v 8))))\n", "(def q4 ((b (m/GBox int))) (match b ((mm/GWrap v) (fx* v 8))))\n", "(def q5 ((b (m/GBox i64))) (match b ((mm/GWrap v) (fx* v 8))))\n"), concat("(module m (export box wrap ibox iwrap gbox gwrap) (type privint int) ", "(data box (wrap (val privint))) (data ibox (iwrap (val i64))) (data (gbox a) (gwrap (val a))) ", "(def inside ((b box)) (match b ((wrap v) (fx* v 8)))))\n\n", "(import m :as mm)\n\n", "(def q1 ((b m/box)) (match b ((m/wrap v) (fx* v 8))))\n\n", "(def q2 ((b mm/box)) (match b ((mm/wrap v) (fx* v 8))))\n\n", "(def q3 ((b m/ibox)) (match b ((m/iwrap v) (fxshl v 3))))\n\n", "(def q4 ((b (m/gbox int))) (match b ((mm/gwrap v) (fx* v 8))))\n\n", "(def q5 ((b (m/gbox i64))) (match b ((mm/gwrap v) (fx* v 8))))\n"), claws),
        xao_st_t12_prog_laws("t14-match-review-tparam-shadow-and-unchecked", concat("(type a i64)\n", "(type MyI i64)\n", "(data Mono (MkMono (x MyI)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (fx* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n", "(def (f MyI) ((m Mono) (b (GBox MyI))) (list (match m ((MkMono x) (fx* x 8))) (match b ((GWrap v) (fx* v 8)))))\n", "(def rv () !actors (recv-match (m (fx* m 8))))\n"), concat("(type a i64)\n\n(type myi i64)\n\n(data mono (mkmono (x myi)))\n\n(data (gbox a) (gwrap (val a)))\n\n", "(def o7 ((b (gbox int))) -> int (match b ((gwrap v) (fx* v 8))))\n\n", "(def o10 ((b any)) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o11 (b) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o16 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n\n", "(def (f myi) ((m mono) (b (gbox myi))) (list (match m ((mkmono x) (fxshl x 3))) (match b ((gwrap v) (fx* v 8)))))\n\n", "(def rv nil !actors (recv-match (m (fx* m 8))))\n"), claws),
        xao_st_t12_prog_laws("t14-match-shadowing-and-escape", concat("(data Box (Wrap (val int)) (Plain (n i64)))\n", "(def s1 ((b Box) (v i64)) (list (match b ((Wrap v) (list (let ((v 5)) (fx* v 8)) (fx* v 8))) ((Plain _) (fx* v 8))) (fx* v 8)))\n", "(def s2 ((b Box)) (fx* (match b ((Wrap v) v) ((Plain n) n)) 8))\n", "(def s3 ((b Box)) (let ((x (match b ((Wrap v) v) ((Plain n) n)))) (fx* x 8)))\n", "(def s4 ((b Box)) (match b ((Wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"), concat("(data box (wrap (val int)) (plain (n i64)))\n\n", "(def s1 ((b box) (v i64)) (list (match b ((wrap v) (list (let ((v 5)) (fxshl v 3)) (fx* v 8))) ((plain _) (fxshl v 3))) (fxshl v 3)))\n\n", "(def s2 ((b box)) (fx* (match b ((wrap v) v) ((plain n) n)) 8))\n\n", "(def s3 ((b box)) (let ((x (match b ((wrap v) v) ((plain n) n)))) (fx* x 8)))\n\n", "(def s4 ((b box)) (match b ((wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"), claws)
    )
}

/// Wave-T14 live BigInt parity tests: verify original and custom-law-optimized binaries produce identical results
/// across monomorphic int, generic (Box int)/(Box i64) with alias shadowing and untyped construction, and list cons.
// local
// !caps: (!io !fs !exec !try)
fn xao_st_test_t14_match_live(laws: Val, tmp_dir: Val) -> bool {
    let blaws = {
        let r = xao_parse_law_forms(
            vec![
                vec![
                    sym("law"),
                    sym("t14-big"),
                    vec![sym("x")],
                    vec![sym("*"), sym("x"), 8],
                    vec![sym("fxshl"), sym("x"), 3]
                ]
            ]
        );
        if head(r).is_none() {
            laws
        } else {
            xao_append_fast(laws, tail(r))
        }
    };
    xao_all_pass(
        xao_st_t12_live_parity("t14-live-match-bigint-parity", concat("(data MBox (MWrap (val int)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def f1 ((b MBox)) -> int (match b ((MWrap v) (* v 8))))\n", "(def f2 ((b (GBox int))) -> int (match b ((GWrap v) (* v 8))))\n", "(def f3 ((bb (GBox (GBox int)))) -> int (match bb ((GWrap (GWrap v)) (* v 8))))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (f1 (MWrap big)))\n", "    (print (f2 (GWrap big)))\n", "    (print (f3 (GWrap (GWrap big))))\n", "    0))\n"), blaws, tmp_dir),
        xao_st_t12_live_parity("t14-live-review-triggers-parity", concat("(type a i64)\n", "(data (GBox a) (GWrap (val a)))\n", "(data IBox (IWrap (val i64)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (* v 8))))\n", "(def o18 ((b IBox)) (match b ((IWrap v) (* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (* h 8)) (_ 0)))\n", "(def wrap (x) (GWrap x))\n", "(def mkl (x) (list x))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (o7 (GWrap big)))\n", "    (print (o10 (GWrap big)))\n", "    (print (o11 (GWrap big)))\n", "    (print (o16 (wrap big)))\n", "    (print (o18 (IWrap 5)))\n", "    (print (o19 (mkl big)))\n", "    0))\n"), blaws, tmp_dir),
        xao_st_t12_live_parity("t14-live-raw-struct-and-generic-accessor-parity", concat("(struct S (x i64))\n", "(data (GBox a) (GWrap (val a)))\n", "(data OuterG (OGWrap (inner (GBox int))))\n", "(def f ((s S)) (match s ((S x) (* x 8))))\n", "(def g ((s S)) (* (S-x s) 8))\n", "(def param-gbox ((b (GBox int))) (* (GWrap-val b) 8))\n", "(def match-gacc ((o OuterG)) (match o ((OGWrap b) (* (GWrap-val b) 8))))\n", "(def xa-cli-main () !io\n", "  (let ((s (make-S 2000000000000000000)) (big 1000000000000000000000))\n", "    (print (f s))\n", "    (print (g s))\n", "    (print (param-gbox (GWrap big)))\n", "    (print (match-gacc (OGWrap (GWrap big))))\n", "    0))\n"), blaws, tmp_dir)
    )
}

/// Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
/// keeps optimizing the rest of the same program.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_t12(laws: Val, tmp_dir: Val) -> bool {
    let claws = xao_st_t12_custom_laws(laws);
    xao_all_pass(
        xao_st_test_t12_symbol_types(laws),
        xao_st_test_t12_length_vars(laws),
        xao_st_test_t12_refinements(laws),
        xao_st_test_t12_review(laws),
        xao_st_test_t12_review_b(laws, tmp_dir),
        xao_st_test_t14_match_basic(claws),
        xao_st_test_t14_match_advanced(claws),
        xao_st_test_t14_match_live(laws, tmp_dir)
    )
}

