// [Alien pure view (rust) | 46 fns, 0 structs | 1 effectful]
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

/// Lowercased name of a non-nil symbol, or "" for anything else.
// local
fn xal_mv_nm(x: Val) -> String {
    if (symbolp(x) && (!x.is_none())) {
        string_downcase(x.to_string())
    } else {
        ""
    }
}

/// True when a symbol spells the reserved boxing prefix in any letter case.
// local
fn xal_mv_reserved_p(x: Val) -> bool {
    let s = xal_mv_nm(x);
    al_or(xal_str_starts_with_p(s, "xal-mv"), || xal_str_starts_with_p(s, "xalmv"))
}

/// Worklist scan of every atom (quoted data included) for a reserved boxing name.
// local
fn xal_mv_any_reserved(stk: Val) -> bool {
    if stk.is_none() {
        None
    } else if pairp(head(stk)) {
        xal_mv_any_reserved(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    } else if vecp(head(stk)) {
        xal_mv_any_reserved(append(xal_vec_to_list(head(stk)), tail(stk)))
    } else if al_truthy(&(xal_mv_reserved_p(head(stk)))) {
        true
    } else {
        xal_mv_any_reserved(tail(stk))
    }
}

/// Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program.
// local
fn xal_mv_count_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if pairp(head(stk)) {
        xal_mv_count_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    } else if vecp(head(stk)) {
        xal_mv_count_syms(append(xal_vec_to_list(head(stk)), tail(stk)), acc)
    } else if (symbolp(head(stk)) && (!head(stk).is_none())) {
        let k = xal_mv_nm(head(stk));
        xal_mv_count_syms(tail(stk), map_put(acc, k, al_wrap((1 + al_map_get_or(acc, k, 0)))))
    } else {
        xal_mv_count_syms(tail(stk), acc)
    }
}

/// Component types of a homogeneous fixnum product with at least two slots, or nil.
// local
fn xal_mv_ret_types(ty: Val) -> Val {
    if (pairp(ty) &&
        (xal_mv_nm(head(ty)) == "values") &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        (xal_proper_list_len(tail(ty)) >= 2) &&
        (xal_proper_list_len(tail(ty)) <= 8) &&
        al_truthy(&(xal_mv_all_i64_p(tail(ty))))) {
        tail(ty)
    } else {
        None
    }
}

/// Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic.
// local
fn xal_mv_all_i64_p(tys: Val) -> bool {
    if tys.is_none() {
        true
    } else {
        (if al_eq(head(tys), sym("i64")) { xal_mv_all_i64_p(tail(tys)) } else { None })
    }
}

/// Do not box before declarations that can change name resolution or produce more code.
// local
fn xal_mv_expanded_top_p(forms: Val) -> bool {
    if forms.is_none() {
        true
    } else {
        if pairp(head(forms)) {
            if (al_eq(head(head(forms)), sym("def")) || al_eq(head(head(forms)), sym("def-"))) {
                xal_mv_expanded_top_p(tail(forms))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil.
// local
fn xal_mv_candidate(f: Val) -> Val {
    if (pairp(f) &&
        al_truthy(&(xal_proper_list_p(f))) &&
        (xal_proper_list_len(f) == 6) &&
        (al_eq(head(f), sym("def")) || al_eq(head(f), sym("def-"))) &&
        symbolp(nth(1, f)) &&
        (!((nth(1, f)).is_none())) &&
        (xal_mv_nm(nth(3, f)) == "->")) {
        let tys = xal_mv_ret_types(nth(4, f));
        if tys.is_none() {
            None
        } else {
            cons(nth(1, f), tys)
        }
    } else {
        None
    }
}

/// Counts the top-level definitions of each lowercased name.
// local
fn xal_mv_def_counts(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let nm = xal_roots_def_name(head(forms));
        xal_mv_def_counts(tail(forms), (if nm.is_none() { acc } else { xal_mv_hit(acc, nm) }))
    }
}

/// Initial candidate map: lowercased name -> component types, for names defined exactly once.
// local
fn xal_mv_candidates(forms: Val, defs: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let c = xal_mv_candidate(head(forms));
        xal_mv_candidates(tail(forms), defs, if ((!c.is_none()) && (al_map_get_or(defs, xal_mv_nm(head(c)), 0) == 1)) {
            map_put(acc, xal_mv_nm(head(c)), tail(c))
        } else {
            acc
        })
    }
}

/// Whether symbol x names a member of the candidate map s.
// local
fn xal_mv_mem(s: Val, x: Val) -> Val {
    (symbolp(x) && ((!x.is_none()) && s.contains_key(xal_mv_nm(x))))
}

/// Body forms of a let-like form after its header (or nil when malformed).
// local
fn xal_mv_tail_of(e: Val, skip: Val) -> Val {
    if (al_truthy(&(xal_proper_list_p(e))) && (xal_proper_list_len(e) > skip)) {
        xal_mv_drop(skip, e)
    } else {
        None
    }
}

/// Drops the first n elements of a list.
// local
fn xal_mv_drop(n: Val, xs: Val) -> Val {
    if ((n <= 0) || (!pairp(xs))) {
        xs
    } else {
        xal_mv_drop(al_wrap((n - 1)), tail(xs))
    }
}

/// Last element of a non-empty list.
// local
fn xal_mv_last(xs: Val) -> Val {
    if pairp(tail(xs)) {
        xal_mv_last(tail(xs))
    } else {
        head(xs)
    }
}

/// True when e, in tail position of a boxed definition with types tys, always yields the n boxed values.
// local
fn xal_mv_tail_ok(e: Val, s: Val, tys: Val) -> Val {
    if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))))) {
        None
    } else {
        let h = xal_mv_nm(head(e));
        if (h == "values") {
            (xal_proper_list_len(tail(e)) == xal_proper_list_len(tys))
        } else if al_truthy(&(xal_mv_mem(s, head(e)))) {
            (s.get(xal_mv_nm(head(e))) == tys)
        } else if (h == "if") {
            if (xal_proper_list_len(e) == 4) {
                if al_truthy(&(xal_mv_tail_ok(nth(2, e), s, tys))) {
                    xal_mv_tail_ok(nth(3, e), s, tys)
                } else {
                    None
                }
            } else {
                None
            }
        } else if (h == "cond") {
            xal_mv_cond_ok(tail(e), s, tys)
        } else if ((h == "let") || (h == "let*")) {
            xal_mv_last_ok(xal_mv_tail_of(e, 2), s, tys)
        } else if ((h == "bind") || (h == "mv-let")) {
            xal_mv_last_ok(xal_mv_tail_of(e, 3), s, tys)
        } else if (h == "progn") {
            xal_mv_last_ok(tail(e), s, tys)
        } else {
            None
        }
    }
}

/// The last form of a non-empty body is tail-ok.
// local
fn xal_mv_last_ok(body: Val, s: Val, tys: Val) -> Val {
    (if pairp(body) { xal_mv_tail_ok(xal_mv_last(body), s, tys) } else { None })
}

/// Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default.
// local
fn xal_mv_cond_ok(cls: Val, s: Val, tys: Val) -> Val {
    if (!pairp(cls)) {
        None
    } else if (!(pairp(head(cls)) && al_truthy(&(xal_proper_list_p(head(cls)))) && pairp(tail(head(cls))))) {
        None
    } else if (!(al_truthy(&(xal_mv_last_ok(tail(head(cls)), s, tys))))) {
        None
    } else if tail(cls).is_none() {
        (al_eq(head(head(cls)), true) || (xal_mv_nm(head(head(cls))) == "else"))
    } else {
        xal_mv_cond_ok(tail(cls), s, tys)
    }
}

/// Adds one recognized use of name x to the counter map.
// local
fn xal_mv_hit(acc: Val, x: Val) -> Val {
    let k = xal_mv_nm(x);
    map_put(acc, k, al_wrap((1 + al_map_get_or(acc, k, 0))))
}

/// Walks a list of forms in non-tail position.
// local
fn xal_mv_walk_all(es: Val, s: Val, own: Val, acc: Val) -> Val {
    if (!pairp(es)) {
        acc
    } else {
        xal_mv_walk_all(tail(es), s, own, xal_mv_walk(head(es), s, own, None, acc))
    }
}

/// Walks a body: every form but the last in non-tail position, the last with the given tail flag.
// local
fn xal_mv_walk_body(es: Val, s: Val, own: Val, tail_2: Val, acc: Val) -> Val {
    if (!pairp(es)) {
        acc
    } else if tail(es).is_none() {
        xal_mv_walk(head(es), s, own, tail_2, acc)
    } else {
        xal_mv_walk_body(tail(es), s, own, tail_2, xal_mv_walk(head(es), s, own, None, acc))
    }
}

/// Walks the values of a let header in non-tail position.
// local
fn xal_mv_walk_binds(bs: Val, s: Val, own: Val, acc: Val) -> Val {
    if (!pairp(bs)) {
        acc
    } else {
        xal_mv_walk_binds(tail(bs), s, own, if (pairp(head(bs)) && pairp(tail(head(bs)))) {
            xal_mv_walk(head(tail(head(bs))), s, own, None, acc)
        } else {
            acc
        })
    }
}

/// Walks cond clauses: tests in non-tail position, clause bodies with the tail flag.
// local
fn xal_mv_walk_cond(cls: Val, s: Val, own: Val, tail_2: Val, acc: Val) -> Val {
    if (!pairp(cls)) {
        acc
    } else {
        xal_mv_walk_cond(tail(cls), s, own, tail_2, if pairp(head(cls)) {
            xal_mv_walk_body(tail(head(cls)), s, own, tail_2, xal_mv_walk(head(head(cls)), s, own, None, acc))
        } else {
            acc
        })
    }
}

/// Only typed scalar binders are within the fixnum boxing bridge.
// local
fn xal_mv_i64_binders_p(bs: Val) -> bool {
    if bs.is_none() {
        true
    } else {
        {
            let b = head(bs);
            if pairp(b) {
                if symbolp(head(b)) {
                    if (!head(b).is_none()) {
                        (if (tail(b) == vec![sym("i64")]) { xal_mv_i64_binders_p(tail(bs)) } else { None })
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
    }
}

/// A direct bind with an i64 binder for each boxed result, preserving its original annotation.
// local
fn xal_mv_boxed_bind_p(e: Val, s: Val) -> Val {
    if al_truthy(&(xal_proper_list_p(e))) {
        if (xal_proper_list_len(e) >= 4) {
            if (al_eq(head(e), sym("bind")) || al_eq(head(e), sym("mv-let"))) {
                if al_truthy(&(xal_proper_list_p(nth(1, e)))) {
                    if al_truthy(&(xal_mv_i64_binders_p(nth(1, e)))) {
                        if pairp(nth(2, e)) {
                            if al_truthy(&(xal_proper_list_p(nth(2, e)))) {
                                if al_truthy(&(xal_mv_mem(s, head(nth(2, e))))) {
                                    (xal_proper_list_len(nth(1, e)) == xal_proper_list_len(s.get(xal_mv_nm(head(nth(2, e))))))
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
}

/// Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil).
// local
fn xal_mv_walk(e: Val, s: Val, own: Val, tail_2: Val, acc: Val) -> Val {
    if (!pairp(e)) {
        acc
    } else {
        let h = head(e);
        if al_eq(h, sym("quote")) {
            acc
        } else if (!al_truthy(&(xal_proper_list_p(e)))) {
            xal_mv_walk_all(vec![head(e), tail(e)], s, own, acc)
        } else if al_truthy(&(xal_mv_boxed_bind_p(e, s))) {
            xal_mv_walk_body(xal_mv_drop(3, e), s, own, tail_2, xal_mv_walk_all(tail(nth(2, e)), s, own, xal_mv_hit(acc, head(nth(2, e)))))
        } else if ((al_eq(h, sym("bind")) || al_eq(h, sym("mv-let"))) && (xal_proper_list_len(e) >= 4)) {
            xal_mv_walk_body(xal_mv_drop(3, e), s, own, tail_2, xal_mv_walk(nth(2, e), s, own, None, acc))
        } else if ((al_eq(h, sym("let")) || al_eq(h, sym("let*"))) && (xal_proper_list_len(e) >= 3)) {
            xal_mv_walk_body(xal_mv_drop(2, e), s, own, tail_2, xal_mv_walk_binds(nth(1, e), s, own, acc))
        } else if (al_eq(h, sym("if")) && (xal_proper_list_len(e) == 4)) {
            xal_mv_walk(nth(3, e), s, own, tail_2, xal_mv_walk(nth(2, e), s, own, tail_2, xal_mv_walk(nth(1, e), s, own, None, acc)))
        } else if al_eq(h, sym("cond")) {
            xal_mv_walk_cond(tail(e), s, own, tail_2, acc)
        } else if al_eq(h, sym("progn")) {
            xal_mv_walk_body(tail(e), s, own, tail_2, acc)
        } else if (al_truthy(&(tail_2)) &&
            (!own.is_none()) &&
            al_truthy(&(xal_mv_mem(s, h))) &&
            (s.get(xal_mv_nm(h)) == own)) {
            xal_mv_walk_all(tail(e), s, own, xal_mv_hit(acc, h))
        } else if symbolp(h) {
            xal_mv_walk_all(tail(e), s, own, acc)
        } else {
            xal_mv_walk_all(e, s, own, acc)
        }
    }
}

/// Counts recognized uses across all top-level definitions; the walk only enters the body of a definition.
// local
fn xal_mv_walk_forms(forms: Val, s: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let c = xal_mv_candidate(f);
        let own = (if ((!c.is_none()) && al_truthy(&(xal_mv_mem(s, head(c))))) { tail(c) } else { None });
        let acc2 = if (pairp(f) && al_truthy(&(xal_proper_list_p(f))) && (!xal_roots_def_name(f).is_none())) {
            if own.is_none() {
                xal_mv_walk_all(tail(tail(f)), s, None, acc)
            } else {
                xal_mv_walk(nth(5, f), s, own, true, acc)
            }
        } else {
            xal_mv_walk_all(vec![f], s, None, acc)
        };
        xal_mv_walk_forms(tail(forms), s, acc2)
    }
}

/// Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use.
// local
fn xal_mv_keep(forms: Val, s: Val, counts: Val, hits: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let c = xal_mv_candidate(head(forms));
        let k = (if c.is_none() { "" } else { xal_mv_nm(head(c)) });
        let ok = if (!c.is_none()) {
            if s.contains_key(k) {
                if al_truthy(&(xal_mv_tail_ok(nth(5, head(forms)), s, tail(c)))) {
                    (al_map_get_or(counts, k, 0) == al_wrap((1 + al_map_get_or(hits, k, 0))))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_mv_keep(tail(forms), s, counts, hits, (if al_truthy(&(ok)) { map_put(acc, k, tail(c)) } else { acc }))
    }
}

/// Shrinks the candidate set to its greatest fixed point.
// local
fn xal_mv_fix(forms: Val, s: Val, counts: Val) -> Val {
    let s2 = xal_mv_keep(forms, s, counts, xal_mv_walk_forms(forms, s, HashMap::new()), HashMap::new());
    if (map_keys(s2).len() == map_keys(s).len()) {
        s
    } else {
        xal_mv_fix(forms, s2, counts)
    }
}

/// Assigns one struct index per distinct component type list in source order: list of (types . index).
// local
fn xal_mv_structs(forms: Val, s: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let c = xal_mv_candidate(head(forms));
        let tys = (if ((!c.is_none()) && al_truthy(&(xal_mv_mem(s, head(c))))) { tail(c) } else { None });
        xal_mv_structs(tail(forms), s, if (tys.is_none() || (!((xal_mv_assoc(tys, acc)).is_none()))) {
            acc
        } else {
            cons(cons(tys, al_wrap((1 + acc.len()))), acc)
        })
    }
}

/// Struct index of a component type list.
// local
fn xal_mv_assoc(tys: Val, tab: Val) -> Val {
    if tab.is_none() {
        None
    } else if (head(head(tab)) == tys) {
        tail(head(tab))
    } else {
        xal_mv_assoc(tys, tail(tab))
    }
}

/// Generated symbols: struct name, constructor, accessor and the depth-indexed temporary.
// local
fn xal_mv_sname(k: Val) -> Val {
    string_to_symbol(concat("XalMv", k.to_string()))
}

// local
fn xal_mv_make(k: Val) -> Val {
    string_to_symbol(concat("make-xalmv", k.to_string()))
}

// local
fn xal_mv_acc(k: Val, i: Val) -> Val {
    string_to_symbol(concat("xalmv", k.to_string(), "-v", i.to_string()))
}

// local
fn xal_mv_tmp(d: Val) -> Val {
    string_to_symbol(concat("xal-mv-t", d.to_string()))
}

/// `(struct XalMvK (v0 T1) ...)` declarations for the struct table.
// local
fn xal_mv_struct_forms(tab: Val, acc: Val) -> Val {
    if tab.is_none() {
        reverse(acc)
    } else {
        xal_mv_struct_forms(tail(tab), cons(
            cons(sym("struct"), cons(xal_mv_sname(tail(head(tab))), xal_mv_fields(head(head(tab)), 0, None))),
            acc
        ))
    }
}

/// Field list `(v0 T1) (v1 T2) ...`.
// local
fn xal_mv_fields(tys: Val, i: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xal_mv_fields(tail(tys), al_wrap((i + 1)), cons(vec![string_to_symbol(concat("v", i.to_string())), head(tys)], acc))
    }
}

/// Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation.
// local
fn xal_mv_acc_binds(bs: Val, k: Val, i: Val, tmp: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else {
        xal_mv_acc_binds(tail(bs), k, al_wrap((i + 1)), tmp, cons(vec![head(bs), vec![xal_mv_acc(k, i), tmp]], acc))
    }
}

/// Rewrites a list of forms in non-tail position.
// local
fn xal_mv_rw_all(es: Val, ctx: Val, d: Val) -> Val {
    if (!pairp(es)) {
        es
    } else {
        cons(xal_mv_rw(head(es), ctx, None, d), xal_mv_rw_all(tail(es), ctx, d))
    }
}

/// Rewrites a body: the last form keeps the tail flag.
// local
fn xal_mv_rw_body(es: Val, ctx: Val, tail_2: Val, d: Val) -> Val {
    if (!pairp(es)) {
        es
    } else if tail(es).is_none() {
        vec![xal_mv_rw(head(es), ctx, tail_2, d)]
    } else {
        cons(xal_mv_rw(head(es), ctx, None, d), xal_mv_rw_body(tail(es), ctx, tail_2, d))
    }
}

/// Rewrites the values of a let header.
// local
fn xal_mv_rw_binds(bs: Val, ctx: Val, d: Val) -> Val {
    if (!pairp(bs)) {
        bs
    } else {
        cons(
            if (pairp(head(bs)) && pairp(tail(head(bs)))) {
                vec![head(head(bs)), xal_mv_rw(head(tail(head(bs))), ctx, None, d)]
            } else {
                head(bs)
            },
            xal_mv_rw_binds(tail(bs), ctx, d)
        )
    }
}

/// Rewrites cond clauses.
// local
fn xal_mv_rw_cond(cls: Val, ctx: Val, tail_2: Val, d: Val) -> Val {
    if (!pairp(cls)) {
        cls
    } else {
        cons(
            if pairp(head(cls)) {
                cons(xal_mv_rw(head(head(cls)), ctx, None, d), xal_mv_rw_body(tail(head(cls)), ctx, tail_2, d))
            } else {
                head(cls)
            },
            xal_mv_rw_cond(tail(cls), ctx, tail_2, d)
        )
    }
}

/// Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`.
// local
fn xal_mv_rw_bind(e: Val, ctx: Val, tail_2: Val, d: Val) -> Val {
    let s = al_at(ctx, 0);
    let k = xal_mv_assoc(s.get(xal_mv_nm(head(nth(2, e)))), al_at(ctx, 1));
    let tmp = xal_mv_tmp(d);
    let call = cons(head(nth(2, e)), xal_mv_rw_all(tail(nth(2, e)), ctx, d));
    vec![
        sym("let"),
        vec![vec![vec![tmp, xal_mv_sname(k)], call]],
        cons(
            sym("let*"),
            cons(
                xal_mv_acc_binds(nth(1, e), k, 0, tmp, None),
                xal_mv_rw_body(xal_mv_drop(3, e), ctx, tail_2, al_wrap((d + 1)))
            )
        )
    ]
}

/// Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position.
// local
fn xal_mv_rw(e: Val, ctx: Val, tail_2: Val, d: Val) -> Val {
    if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))))) {
        e
    } else {
        let h = head(e);
        if al_eq(h, sym("quote")) {
            e
        } else if al_truthy(&(xal_mv_boxed_bind_p(e, al_at(ctx, 0)))) {
            xal_mv_rw_bind(e, ctx, tail_2, d)
        } else if ((al_eq(h, sym("bind")) || al_eq(h, sym("mv-let"))) && (xal_proper_list_len(e) >= 4)) {
            cons(
                h,
                cons(
                    nth(1, e),
                    cons(xal_mv_rw(nth(2, e), ctx, None, d), xal_mv_rw_body(xal_mv_drop(3, e), ctx, tail_2, d))
                )
            )
        } else if ((al_eq(h, sym("let")) || al_eq(h, sym("let*"))) && (xal_proper_list_len(e) >= 3)) {
            cons(h, cons(xal_mv_rw_binds(nth(1, e), ctx, d), xal_mv_rw_body(xal_mv_drop(2, e), ctx, tail_2, d)))
        } else if (al_eq(h, sym("if")) && (xal_proper_list_len(e) == 4)) {
            vec![
                sym("if"),
                xal_mv_rw(nth(1, e), ctx, None, d),
                xal_mv_rw(nth(2, e), ctx, tail_2, d),
                xal_mv_rw(nth(3, e), ctx, tail_2, d)
            ]
        } else if al_eq(h, sym("cond")) {
            cons(sym("cond"), xal_mv_rw_cond(tail(e), ctx, tail_2, d))
        } else if al_eq(h, sym("progn")) {
            cons(sym("progn"), xal_mv_rw_body(tail(e), ctx, tail_2, d))
        } else if (al_truthy(&(tail_2)) && (!((al_at(ctx, 2)).is_none())) && (xal_mv_nm(h) == "values")) {
            cons(xal_mv_make(al_at(ctx, 2)), xal_mv_rw_all(tail(e), ctx, d))
        } else if symbolp(h) {
            cons(h, xal_mv_rw_all(tail(e), ctx, d))
        } else {
            xal_mv_rw_all(e, ctx, d)
        }
    }
}

/// Rewrites one top-level form: boxed definitions get the struct return type and boxed tails.
// local
fn xal_mv_rw_form(f: Val, s: Val, tab: Val) -> Val {
    let c = xal_mv_candidate(f);
    let k = if ((!c.is_none()) && al_truthy(&(xal_mv_mem(s, head(c))))) {
        xal_mv_assoc(tail(c), tab)
    } else {
        None
    };
    if (!k.is_none()) {
        vec![
            nth(0, f),
            nth(1, f),
            nth(2, f),
            nth(3, f),
            xal_mv_sname(k),
            xal_mv_rw(nth(5, f), vec![s, tab, k], true, 0)
        ]
    } else if (pairp(f) && al_truthy(&(xal_proper_list_p(f))) && (!xal_roots_def_name(f).is_none())) {
        cons(head(f), cons(head(tail(f)), xal_mv_rw_all(tail(tail(f)), vec![s, tab, None], 0)))
    } else {
        f
    }
}

/// Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled.
pub fn xal_mv_box_forms(forms: Val) -> Val {
    if ((!al_truthy(&(xal_proper_list_p(forms)))) ||
        (!al_truthy(&(xal_mv_expanded_top_p(forms)))) ||
        al_truthy(&(xal_mv_any_reserved(vec![forms])))) {
        forms
    } else {
        let s0 = xal_mv_candidates(forms, xal_mv_def_counts(forms, HashMap::new()), HashMap::new());
        let s = if map_keys(s0).is_none() {
            s0
        } else {
            xal_mv_fix(forms, s0, xal_mv_count_syms(vec![forms], HashMap::new()))
        };
        if map_keys(s).is_none() {
            forms
        } else {
            let tab = xal_mv_structs(forms, s, None);
            append(
                xal_mv_struct_forms(tab, None),
                xal_list_map(
                    (|f| {
                        xal_mv_rw_form(f, s, tab)
                    }),
                    forms
                )
            )
        }
    }
}

/// Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer.
// !caps: !io
pub fn xal_st_mv_boxing() -> bool {
    let producer = vec![
        sym("def-"),
        sym("limb-pair"),
        vec![vec![sym("x"), sym("i64")]],
        sym("->"),
        vec![sym("values"), sym("i64"), sym("i64")],
        vec![sym("values"), sym("x"), vec![sym("fx+"), sym("x"), 1]]
    ];
    let tailer = vec![
        sym("def-"),
        sym("limb-copy"),
        vec![vec![sym("x"), sym("i64")]],
        sym("->"),
        vec![sym("values"), sym("i64"), sym("i64")],
        vec![sym("limb-pair"), sym("x")]
    ];
    let consumer = vec![
        sym("def"),
        sym("limb-sum"),
        vec![vec![sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        vec![
            sym("bind"),
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            vec![sym("limb-copy"), sym("x")],
            vec![sym("fx+"), sym("a"), sym("b")]
        ]
    ];
    let ok = vec![producer, tailer, consumer];
    let scalar = vec![
        producer,
        vec![
            sym("def"),
            sym("limb-first"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("limb-pair"), sym("x")]
        ]
    ];
    let shadow = vec![
        producer,
        vec![
            sym("def"),
            sym("limb-shadow"),
            vec![vec![sym("limb-pair"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("limb-pair")
        ]
    ];
    let (yes, code, _n, _lines) = xal_translate_program_roots(ok, "BoxedLimbPair", None, None);
    let (bad, _msg, _n2, _lines2) = xal_translate_program_roots(scalar, "UnboxedLimbPair", None, None);
    let pass = if al_truthy(&(yes)) {
        if al_truthy(&(xal_str_contains_p(code, "structure Xalmv1 where"))) {
            ((!al_truthy(&(bad))) && (xal_mv_box_forms(shadow) == shadow))
        } else {
            None
        }
    } else {
        None
    };
    print(concat((if al_truthy(&(pass)) { "[PASS]" } else { "[FAIL]" }), " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing"));
    pass
}

