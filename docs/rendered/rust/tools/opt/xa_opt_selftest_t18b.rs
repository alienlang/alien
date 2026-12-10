// [Alien pure view (rust) | 3 fns, 0 structs | 3 effectful]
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

/// Check that the optimizer separates type positions, effect arguments and expression positions.
// local
// !caps: !io
fn xao_st_t18b_shapes() -> bool {
    xao_st_report(
        "t18b-effect-arguments-and-reservations",
        if al_truthy(&(xao_fn_hdr_valid_p(vec![sym("lookup"), sym("a"), sym("!e"), sym(":where"), vec![sym("store"), sym("a"), sym("!e")]]))) {
            if al_truthy(&(xao_fn_hdr_valid_p(
                    vec![
                        sym("lookup"),
                        sym("a"),
                        sym(":where"),
                        vec![sym("store"), sym("a"), vec![sym("!io"), sym("!fs")]]
                    ]
                ))) {
                if (!(al_truthy(&(xao_fn_hdr_valid_p(vec![sym("lookup"), sym("a"), sym(":where"), vec![sym("store"), sym("!io")]]))))) {
                    if (!(al_truthy(&(xao_fn_hdr_valid_p(vec![sym("lookup"), sym("a"), sym(":where"), vec![sym("store"), sym("a"), sym("!io"), sym("b")]]))))) {
                        if al_truthy(&(xao_opt_trait_form_p(
                                vec![
                                    sym("trait"),
                                    vec![sym("store"), sym("s"), sym("!e")],
                                    vec![sym("fetch"), vec![vec![sym("x"), sym("s")]], sym("->"), sym("str"), sym("!e")]
                                ]
                            ))) {
                            if al_truthy(&(xao_opt_param_impl_form_p(
                                    vec![
                                        sym("impl"),
                                        vec![sym("s"), sym("!e"), sym(":where"), vec![sym("store"), sym("s"), sym("!e")]],
                                        vec![sym("store"), vec![sym("cached"), sym("s")], sym("!e")]
                                    ]
                                ))) {
                                if al_truthy(&(xao_opt_impl_form_p(vec![sym("impl"), vec![sym("store"), sym("db"), vec![sym("!io"), sym("!fs")]]]))) {
                                    if al_truthy(&(xao_type_expr_p_with(
                                            vec![sym("dyn"), vec![sym("store"), sym("!io"), vec![sym("="), vec![sym("item")], sym("i64")]]],
                                            None,
                                            true
                                        ))) {
                                        if al_truthy(&(xao_macro_reserved_p(sym("pack-dyn")))) {
                                            xao_thread_bad_head_p("pack-dyn")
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
        "effectful trait headers, dyn associated bindings, and reserved pack-dyn"
    )
}

/// Exercise the ordinary program path: a pack's receiver optimizes, but its spec and impl bodies do not.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_t18b_opaque(laws: Val) -> bool {
    xao_st_t15_chk(
        "t18b-pack-rewrites-only-operand",
        concat("(trait (store s !e) (fetch ((x s)) -> i64 !e))\n", "(impl (store i64) (def fetch ((x i64)) -> i64 (fx+ 5 6)))\n", "(impl (store str (!io !fs)) (def fetch ((x str)) -> i64 (!io !fs) (fx+ 7 8)))\n", "(impl (a !e :where (store a !e)) (store (list a) !e) (def fetch ((x (list a))) -> i64 !e (fx+ 9 10)))\n", "(def wrapped () -> (dyn store) (pack-dyn (store !pure) (fx+ 1 2)))\n"),
        vec!["(trait (store s !e)", "(fx+ 5 6)", "(fx+ 7 8)", "(fx+ 9 10)", "(pack-dyn (store !pure) 3)"],
        vec!["(fx+ 1 2)"],
        1,
        laws
    )
}

/// Run both syntax and non-vacuous rewrite regressions for the T18B optimizer path.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_t18b(laws: Val) -> bool {
    xao_all_pass(xao_st_t18b_shapes(), xao_st_t18b_opaque(laws))
}

