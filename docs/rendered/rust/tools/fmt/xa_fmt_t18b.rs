// [Alien pure view (rust) | 13 fns, 0 structs | 1 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Recognize effect tokens without folding a unique type annotation into an effect argument.
// local
fn xaf_t18b_effect_token_p(nd: Vec<Val>) -> bool {
    let name = xaf_sym_low(nd);
    if (!name.is_none()) {
        if (name.len() > 1) {
            if (al_at(name, 0) == 33) {
                {
                    let base = (&name[1..name.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    (
                        (!(al_truthy(&(member(
                            base,
                            vec![
                                "vec",
                                "map",
                                "record",
                                "strbuf",
                                "i64-vec",
                                "f64-vec",
                                "f32-vec",
                                "i32-vec",
                                "u8-vec",
                                "unique"
                            ]
                        ))))) &&
                        (bytes_find_byte(name, 0, 47) < 0)
                    )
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
}

/// Detect a direct effect argument or parameter, including a grouped effect list.
// local
fn xaf_t18b_effect_arg_p(nd: Vec<Val>) -> bool {
    al_or(
        xaf_t18b_effect_token_p(nd),
        || if al_eq(al_at(nd, 0), sym("list")) {
            if pairp(al_at(nd, 1)) {
                xaf_all_p(
                    al_at(nd, 1),
                    (|it| {
                        xaf_t18b_effect_token_p(xaf_item_node(it))
                    })
                )
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// Recognize the effect-parameter spelling, distinct from a concrete impl's !cap argument.
// local
fn xaf_t18b_effect_param_p(nd: Vec<Val>) -> bool {
    if al_truthy(&(xaf_t18b_effect_token_p(nd))) {
        (!al_truthy(&(xaf_cap_sym_p(xaf_sym_low(nd)))))
    } else {
        None
    }
}

/// Identify the new impl prefix independently of the effect arguments in its target.
pub fn xaf_t18b_impl_prefix_p(nd: Vec<Val>) -> bool {
    if al_eq(al_at(nd, 0), sym("list")) {
        if pairp(al_at(nd, 1)) {
            {
                let (pre, where_it, constraints) = xaf_t15_split_where(al_at(nd, 1), None);
                if pairp(pre) {
                    if al_truthy(&(xaf_all_p(pre, xaf_impl_cons_elem_p))) {
                        if ((!where_it.is_none()) && pairp(constraints)) {
                            true
                        } else {
                            xaf_any_p(
                                pre,
                                (|it| {
                                    xaf_t18b_effect_param_p(xaf_item_node(it))
                                })
                            )
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Render one header item inline only when doing so preserves every comment and quoted atom.
// local
fn xaf_t18b_header_item(src: String, it: Vec<Val>, col: i64) -> Val {
    if ((!xaf_item_triv(it).is_none()) || (xaf_item_eol(it).len() > 0)) {
        None
    } else {
        xaf_t18b_header_node(src, xaf_item_node(it), col)
    }
}

/// Reflow whitespace in a comment-free header, with no line-break budget for effect argument lists.
// local
fn xaf_t18b_header_list(src: String, items: Vec<Vec<Val>>, col: i64, acc: Vec<String>) -> Val {
    if items.is_none() {
        string_join(reverse(acc), " ")
    } else {
        let part = xaf_t18b_header_item(src, head(items), col);
        if part.is_none() {
            None
        } else {
            xaf_t18b_header_list(src, tail(items), al_wrap((col + al_wrap((part.len() + 1)))), cons(part, acc))
        }
    }
}

/// Preserve ordinary atom spelling; fall back to the existing emitter for comment-bearing or complex headers.
// local
fn xaf_t18b_header_node(src: String, nd: Vec<Val>, col: i64) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        if (!((al_at(nd, 2)).is_none())) {
            None
        } else {
            let inside = xaf_t18b_header_list(src, al_at(nd, 1), al_wrap((col + 1)), None);
            if inside.is_none() {
                None
            } else {
                concat("(", inside, ")")
            }
        }
    } else {
        let out = xaf_emit_node(src, nd, col);
        if al_truthy(&(xaf_has_nl(out))) {
            None
        } else {
            out
        }
    }
}

/// Find a direct effect argument or one within a supertrait / :where application.
// local
fn xaf_t18b_header_effect_p(nd: Vec<Val>) -> bool {
    al_or(
        xaf_t18b_effect_arg_p(nd),
        || if al_eq(al_at(nd, 0), sym("list")) {
            xaf_any_p(
                al_at(nd, 1),
                (|it| {
                    xaf_t18b_header_effect_p(xaf_item_node(it))
                })
            )
        } else {
            None
        }
    )
}

/// Flatten an effectful generic header only when width and trivia permit its normal inline layout.
pub fn xaf_t18b_flat_effect_header(src: String, nd: Vec<Val>, col: i64) -> Val {
    if al_truthy(&(xaf_t18b_header_effect_p(nd))) {
        xaf_t18b_header_node(src, nd, col)
    } else {
        None
    }
}

/// Hand the ordinary emitter the same item whenever comments, not width, need to break the line.
pub fn xaf_t18b_emit_trait_hdr_item(src: String, it: Vec<Val>, col: i64) -> String {
    let nd = xaf_item_node(it);
    let flat = if al_truthy(&(xaf_t18b_header_effect_p(nd))) {
        xaf_t18b_header_item(src, it, col)
    } else {
        None
    };
    if flat.is_none() {
        xaf_emit_item_body(src, it, col)
    } else {
        flat
    }
}

/// Force a declaration rebuild only where a comment-free effect header is not already canonical.
pub fn xaf_t18b_trait_hdr_change_p(hdr: Vec<Vec<Val>>, bound: Val) -> bool {
    let src = al_map_get_or(bound, "__xaf_src__", "");
    if (src.len() > 0) {
        xaf_any_p(
            hdr,
            (|it| {
                let nd = xaf_item_node(it);
                let start = xaf_node_start(nd);
                let stop = xaf_node_end(nd);
                let flat = if ((start >= 0) && al_truthy(&(xaf_t18b_header_effect_p(nd)))) {
                    xaf_t18b_header_item(src, it, xaf_node_col(nd))
                } else {
                    None
                };
                (
                    (!flat.is_none()) &&
                    (!(flat == (&src[start..stop] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
                )
            })
        )
    } else {
        None
    }
}

/// Rebuild only the receiver expression of a pack, leaving the effect-bearing trait spec as type syntax.
pub fn xaf_t18b_xform_pack(nd: Val, items: Val, bound: Val, flags: Val) -> Val {
    if (!(xaf_list_len(items) == 3)) {
        (None, nd)
    } else {
        let receiver = nth(2, items);
        let (changed, value) = xaf_xform_node(xaf_item_node(receiver), bound, flags);
        xaf_ret_list_if(
            changed,
            vec![head(items), head(tail(items)), xaf_item_with_node(receiver, value)],
            al_at(nd, 2),
            nd
        )
    }
}

/// Exercise reflow and idempotence for explicit, grouped and constraint-determined effects.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t18b_self_tests() -> Val {
    let flags = vec![true, true, true, true, None, None];
    xaf_all_pass(
        xaf_st_case(
            "t18b-effect-impl-header-reflow",
            concat("(impl (s !e :where (Store s !e)) (Store (Cached s)\n", "  !e)\n", "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            concat("(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n", "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            flags
        ),
        xaf_st_unchanged(
            "t18b-headers-and-pack",
            concat("(trait (Store s !e)\n", "  (store-get ((x s)) -> str !e))\n", "(impl (Store Db (!io !fs))\n", "  (def store-get ((x Db)) -> str (!io !fs) (Db-label x)))\n", "(def (get-store s !e :where (Store s !e)) ((x s)) -> str !e\n", "  (store-get x))\n", "(def wrap ((x Db)) -> (dyn (Store (!io !fs)))\n", "  (pack-dyn (Store (!io !fs)) x))\n"),
            flags
        ),
        xaf_st_case(
            "t18b-where-effect-arguments-stay-with-constraint",
            concat("(def (load s :where (Store s\n", "  (!io !fs))) ((x s)) -> str\n", "  (store-get x))\n"),
            concat("(def (load s :where (Store s (!io !fs))) ((x s)) -> str\n", "  (store-get x))\n"),
            flags
        )
    )
}

