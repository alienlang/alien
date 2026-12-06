// [Alien pure view (rust) | 104 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// Lowercased print name of a symbol, the spelling every declaration table in the compiler is keyed by.
pub fn xa_ref_low(x: Val) -> Val {
    string_downcase(x.to_string())
}

/// `xa-ref-low` for a candidate binder of any shape: a non-symbol can never match a declaration name.
pub fn xa_ref_low2(x: Val) -> Val {
    if symbolp(x) {
        xa_ref_low(x)
    } else {
        ""
    }
}

/// True when `s` starts with `pfx`, used for the generated `<struct>-with-<field>` updater exemption.
pub fn xa_ref_prefix_p(s: Val, pfx: Val) -> Val {
    (if (s.len() >= pfx.len()) { string_eq_at(s, 0, pfx) } else { None })
}

/// True when `x` can bind a refinement predicate: a plain non-reserved symbol, never a keyword, number,
/// effect token, qualified name or list.
pub fn xa_ref_binder_sym_p(x: Val) -> Val {
    if symbolp(x) {
        if (!x.is_none()) {
            if (!(al_eq(x, true))) {
                {
                    let s = xa_ref_low(x);
                    (
                        (s.len() > 0) &&
                        ((!(al_at(s, 0) == 33)) && ((!(s == "_")) && ((!(s == "nil")) && (string_find(s, "/", 0) < 0))))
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

/// Binds a refinement predicate's binder to the value it constrains with a `let` instead of renaming the binder
/// inside the predicate. That is capture-avoiding in both directions: a binding inside the predicate that
/// shadows the binder keeps its own meaning, and a predicate that mentions the target name reads the target it
/// always meant, so no rename can turn a predicate into a tautology.
pub fn xa_ref_bind_pred(pred: Val, bsym: Val, to: Val) -> Val {
    if pred.is_none() {
        None
    } else {
        vec![sym("let"), vec![vec![bsym, to]], pred]
    }
}

/// Folds a predicate list into one expression: `nil` for none, the predicate itself for one, an `and` chain
/// otherwise, so a single-predicate alias keeps the exact shape the user wrote.
pub fn xa_ref_conj_list(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else if tail(ps).is_none() {
        head(ps)
    } else {
        cons(sym("and"), ps)
    }
}

/// Conjoins an alias predicate with an inline one, dropping either side when it is absent.
pub fn xa_ref_conj(a: Val, b: Val) -> Val {
    if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else {
        vec![sym("and"), a, b]
    }
}

/// True when `hd` heads a type expression rather than a predicate call, so `(map k (vec k))` is never read as a
/// refinement of `map` and `(> p 0)` always is.
pub fn xa_ref_type_head_p(hd: Val, tnames: Val) -> Val {
    if symbolp(hd) {
        {
            let s = xa_ref_low(hd);
            al_or(
                xa_builtin_type_name_p(s),
                || al_or(xa_numeric_type_name_p(s), || (!(xa_sb_has_p(s, tnames)).is_none()))
            )
        }
    } else {
        None
    }
}

/// True when every element of `ps` is a call-shaped predicate form, the locked refinement grammar for the
/// predicates of a refinement spec (several predicates mean their conjunction).
pub fn xa_ref_preds_shape_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) && al_truthy(&(xa_proper_list_p(head(ps)))) && symbolp(head(head(ps)))) {
        xa_ref_preds_shape_p(tail(ps))
    } else {
        None
    }
}

/// Names a type head that takes type arguments or structure, so it can never be the base of a refinement spec;
/// `(map k (vec k))` and `(fn (a) bool)` stay type applications.
pub fn xa_ref_param_head_p(s: Val) -> Val {
    xa_str_in(
        s,
        "fn",
        "function",
        "values",
        "struct",
        "data",
        "type",
        "module",
        "import",
        "?",
        "tuple",
        "or",
        "opt",
        "map",
        "vec",
        "vector",
        "pvec",
        "list",
        "pair",
        "future",
        "pid",
        "t",
        "nil",
        "_",
        "any",
        "record",
        "!record"
    )
}

/// True when `hd` can be the base of a refinement spec: a symbol naming an atomic type, a 0-arity declared type
/// or another refinement alias, per the locked Wave-T12 refinement grammar (never a compound type expression).
pub fn xa_ref_base_ok_p(hd: Val, tnames: Val) -> Val {
    if symbolp(hd) {
        if (!hd.is_none()) {
            {
                let s = xa_ref_low(hd);
                if (s.len() > 0) {
                    if (!(al_at(s, 0) == 33)) {
                        if xa_ref_param_head_p(s).is_none() {
                            {
                                let ar = xa_sb_get_val(s, tnames);
                                (ar.is_none() || (ar == 0))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// True when the base of a refinement spec provably takes no type arguments: an atomic builtin or numeric
/// type, or a type this unit declares with arity 0. Such a base can never head a type application, so a
/// binder that merely shares a declared type's name (`(type Port (i64 p ...))`, whose own folded name is the
/// binder, or a binder named after a sibling struct) is still a binder, not a type argument.
pub fn xa_ref_base_atomic_p(hd: Val, tnames: Val) -> Val {
    if symbolp(hd) {
        {
            let s = xa_ref_low(hd);
            al_or(
                xa_builtin_type_name_p(s),
                || al_or(xa_numeric_type_name_p(s), || (xa_sb_get_val(s, tnames) == 0))
            )
        }
    } else {
        None
    }
}

/// Classifies a type expression: 2 for a well-formed refinement spec `(Base binder pred ...)`, 1 for an attempt
/// whose binder is unusable (rejected by the caller), 0 for a plain or parameterized type.
pub fn xa_ref_spec_kind(texpr: Val, tnames: Val, tpset: Val) -> Val {
    if (pairp(texpr).is_none() || xa_proper_list_p(texpr).is_none() || (xa_list_len(texpr) < 3)) {
        0
    } else {
        let b = nth(1, texpr);
        let ps = tail(tail(texpr));
        let atomic = xa_ref_base_atomic_p(head(texpr), tnames);
        if (xa_ref_base_ok_p(head(texpr), tnames)).is_none() {
            0
        } else if xa_ref_preds_shape_p(ps).is_none() {
            0
        } else if (!(xa_sb_has_p(xa_ref_low2(b), tpset)).is_none()) {
            0
        } else if (atomic.is_none() && (!(xa_sb_has_p(xa_ref_low2(b), tnames)).is_none())) {
            0
        } else if (atomic.is_none() && symbolp(b) && al_truthy(&(xa_ref_type_head_p(b, tnames)))) {
            0
        } else if xa_ref_binder_sym_p(b).is_none() {
            1
        } else {
            2
        }
    }
}

/// Rejects a refinement spec whose binder is not a plain variable symbol, keeping a malformed alias or field
/// from silently compiling as an unconstrained type.
pub fn xa_ref_chk_spec(kind: Val, texpr: Val, ctx: Val) -> Val {
    if (kind == 1) {
        panic!("{}", concat("Type error: refinement binder must be a variable symbol in ", concat(ctx, concat(": ", format_sexp(texpr)))));
    } else {
        true
    }
}

/// Collects every declared struct, ADT and type-alias name of the unit with its arity, the vocabulary that keeps
/// a refinement spec apart from a parameterized type application.
pub fn xa_ref_collect_tnames(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            pairp(tail(f)) &&
            al_truthy(&(xa_str_in(xa_ref_low(head(f)), "type", "struct", "defstruct", "data")))) {
            let h = xa_parse_type_hdr(nth(1, f), "Type error");
            xa_ref_collect_tnames(tail(forms), xa_avl_put(nth(0, h), nth(1, h), acc))
        } else {
            xa_ref_collect_tnames(tail(forms), acc)
        }
    }
}

/// Type parameters of a `(type (Name a) ...)` header as a lookup set, so a generic alias body never reads its own
/// parameter as a refinement binder.
pub fn xa_ref_hdr_tpset(hdr: Val) -> Val {
    xa_str_list_to_avl(nth(2, xa_parse_type_hdr(hdr, "Type error")), None)
}

/// Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
/// the check never turns a pathological but legal predicate into a compile error.
pub fn xa_ref_fv_lim() -> Val {
    2048
}

/// Binding special forms the free-variable scan models exactly.
pub fn xa_ref_fv_binder_head_p(s: Val) -> Val {
    xa_str_in(s, "let", "let*", "lambda")
}

/// Heads the free-variable scan does not model: binding forms whose binders it cannot read, and `quote`,
/// whose datum is not an expression at all. Only that sub-expression is skipped. Every sibling expression
/// still has to pass, so meeting one of these can no longer wave a free variable through the rest of the
/// predicate.
pub fn xa_ref_fv_opaque_head_p(s: Val) -> Val {
    xa_str_in(
        s,
        "bind",
        "mv-let",
        "match",
        "recv-match",
        "par-let",
        "with-arena",
        "case",
        "quote",
        "for"
    )
}

/// Names that are values in their own right rather than references: `t`, `nil`, a keyword, an effect token.
pub fn xa_ref_fv_literal_sym_p(x: Val) -> Val {
    if x.is_none() {
        true
    } else {
        if al_eq(x, true) {
            true
        } else {
            {
                let s = xa_ref_low(x);
                (
                    (s == "t") ||
                    (
                        (s == "nil") ||
                        ((s == "_") || ((s.len() > 0) && ((al_at(s, 0) == 58) || (al_at(s, 0) == 33))))
                    )
                )
            }
        }
    }
}

/// Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
pub fn xa_ref_fv_bnd_name(b: Val) -> Val {
    if symbolp(b) {
        b
    } else if pairp(b).is_none() {
        None
    } else if symbolp(head(b)) {
        head(b)
    } else if (pairp(head(b)) && symbolp(head(head(b)))) {
        head(head(b))
    } else {
        None
    }
}

/// Adds every name a binding or parameter list introduces to the scope set.
pub fn xa_ref_fv_add_names(bs: Val, sc: Val) -> Val {
    if pairp(bs).is_none() {
        sc
    } else {
        let nm = xa_ref_fv_bnd_name(head(bs));
        xa_ref_fv_add_names(tail(bs), (if symbolp(nm) { xa_avl_put(xa_ref_low(nm), true, sc) } else { sc }))
    }
}

/// Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
pub fn xa_ref_fv_push_inits(bs: Val, sc: Val, stk: Val) -> Val {
    if pairp(bs).is_none() {
        stk
    } else {
        let b = head(bs);
        xa_ref_fv_push_inits(tail(bs), sc, (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), sc), stk) } else { stk }))
    }
}

/// Pushes every initializer of a `let*` binding list under the scope in effect AT that binding: the names
/// earlier bindings introduce and no later one. Extending the scope with all of them upfront would let a
/// later binding back-shadow a free name in an earlier initializer, so `(let* ((a y) (y 1)) (= p a))` read
/// the use site's `y` while the scan called it bound.
pub fn xa_ref_fv_push_inits_seq(bs: Val, sc: Val, stk: Val) -> Val {
    if pairp(bs).is_none() {
        stk
    } else {
        let b = head(bs);
        let nm = xa_ref_fv_bnd_name(b);
        let nstk = (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), sc), stk) } else { stk });
        xa_ref_fv_push_inits_seq(tail(bs), (if symbolp(nm) { xa_avl_put(xa_ref_low(nm), true, sc) } else { sc }), nstk)
    }
}

/// Pushes every form of a body list onto the scan worklist under scope `sc`.
pub fn xa_ref_fv_push_body(es: Val, sc: Val, stk: Val) -> Val {
    if pairp(es).is_none() {
        stk
    } else {
        xa_ref_fv_push_body(tail(es), sc, cons(cons(head(es), sc), stk))
    }
}

/// Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
/// tokens are types rather than expressions.
pub fn xa_ref_fv_lam_body(e: Val) -> Val {
    let rest = tail(tail(e));
    if (pairp(rest) && symbolp(head(rest)) && (xa_ref_low(head(rest)) == "->")) {
        tail(tail(rest))
    } else {
        rest
    }
}

/// Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
/// inside the predicate and a call head (a function name) may appear. A refined alias is expanded at every
/// use site, so a free name would silently capture whatever the use site happens to bind under that name
/// (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
pub fn xa_ref_fv_scan(stk: Val, bsym: Val, ctx: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else if (n > xa_ref_fv_lim()) {
        true
    } else {
        let it = head(stk);
        let e = head(it);
        let sc = tail(it);
        let rem = tail(stk);
        if al_truthy(&(xa_ref_fv_literal_sym_p(e))) {
            xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        } else if symbolp(e) {
            if ((xa_ref_low(e) == xa_ref_low(bsym)) || (!(xa_sb_has_p(xa_ref_low(e), sc)).is_none())) {
                xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
            } else {
                panic!("{}", concat("Type error: refinement predicate in ", concat(ctx, concat(" references free variable ", concat(e.to_string(), concat("; only the binder ", concat(bsym.to_string(), " and function names may appear")))))));
            }
        } else if pairp(e).is_none() {
            xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        } else if xa_proper_list_p(e).is_none() {
            xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        } else if symbolp(head(e)).is_none() {
            xa_ref_fv_scan(xa_ref_fv_push_body(e, sc, rem), bsym, ctx, (n + 1))
        } else if al_truthy(&(xa_ref_fv_opaque_head_p(xa_ref_low(head(e))))) {
            xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        } else if al_truthy(&(xa_ref_fv_binder_head_p(xa_ref_low(head(e))))) {
            let hs = xa_ref_low(head(e));
            let bs = nth(1, e);
            let nsc = xa_ref_fv_add_names(bs, sc);
            if (hs == "lambda") {
                xa_ref_fv_scan(xa_ref_fv_push_body(xa_ref_fv_lam_body(e), nsc, rem), bsym, ctx, (n + 1))
            } else if (hs == "let") {
                xa_ref_fv_scan(xa_ref_fv_push_inits(bs, sc, xa_ref_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1))
            } else {
                xa_ref_fv_scan(xa_ref_fv_push_inits_seq(bs, sc, xa_ref_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1))
            }
        } else {
            xa_ref_fv_scan(xa_ref_fv_push_body(tail(e), sc, rem), bsym, ctx, (n + 1))
        }
    }
}

/// Runs the free-variable check over every predicate of one refined alias.
pub fn xa_ref_fv_chk_preds(ps: Val, bsym: Val, ctx: Val) -> Val {
    if pairp(ps).is_none() {
        true
    } else {
        let _r = xa_ref_fv_scan(vec![cons(head(ps), None)], bsym, ctx, 0);
        xa_ref_fv_chk_preds(tail(ps), bsym, ctx)
    }
}

/// Collects the unit's refined `(type Name (Base b pred ...))` aliases into `(table plain-table order)`:
/// each refined alias records `(binder preds base)` and each plain `(type A B)` records its target, so a plain
/// alias of a refined one inherits the refinement.
pub fn xa_ref_collect_refs(forms: Val, tnames: Val, tab: Val, plains: Val, order: Val) -> Val {
    if forms.is_none() {
        vec![tab, plains, reverse(order)]
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xa_ref_low(head(f)) == "type") &&
            al_truthy(&(xa_proper_list_p(f))) &&
            (xa_list_len(f) == 3)) {
            let hdr = nth(1, f);
            let nm = nth(0, xa_parse_type_hdr(hdr, "Type error"));
            let tgt = nth(2, f);
            let kind = xa_ref_spec_kind(tgt, tnames, xa_ref_hdr_tpset(hdr));
            let _chk = xa_ref_chk_spec(kind, tgt, concat("type ", nm));
            if (kind == 2) {
                if (!(xa_sb_has_p(nm, tab)).is_none()) {
                    panic!("{}", concat("Type error: duplicate type alias ", nm));
                } else {
                    let _fv = xa_ref_fv_chk_preds(tail(tail(tgt)), nth(1, tgt), concat("type ", nm));
                    xa_ref_collect_refs(tail(forms), tnames, xa_avl_put(nm, vec![nth(1, tgt), tail(tail(tgt)), head(tgt)], tab), plains, cons(nm, order))
                }
            } else if (symbolp(tgt) && (!tgt.is_none())) {
                xa_ref_collect_refs(tail(forms), tnames, tab, xa_avl_put(nm, tgt, plains), cons(nm, order))
            } else {
                xa_ref_collect_refs(tail(forms), tnames, tab, plains, order)
            }
        } else {
            xa_ref_collect_refs(tail(forms), tnames, tab, plains, order)
        }
    }
}

/// Walks an alias chain from `nm`, collecting each level as `(binder . predicates)` from the innermost base
/// outward; a plain alias is followed through, and a repeated name is a cycle and fails closed.
pub fn xa_ref_chain_loop(nm: Val, tab: Val, plains: Val, seen: Val, acc: Val) -> Val {
    if (!(xa_sb_has_p(nm, seen)).is_none()) {
        panic!("{}", concat("Type error: cyclic refined type alias ", nm));
    } else {
        let ent = xa_sb_get_val(nm, tab);
        let pl = xa_sb_get_val(nm, plains);
        if (!ent.is_none()) {
            xa_ref_chain_loop(xa_ref_low(nth(2, ent)), tab, plains, xa_avl_put(nm, true, seen), cons(cons(nth(0, ent), nth(1, ent)), acc))
        } else if (!pl.is_none()) {
            xa_ref_chain_loop(xa_ref_low(pl), tab, plains, xa_avl_put(nm, true, seen), acc)
        } else {
            acc
        }
    }
}

/// Resolves one alias to its base-first list of `(binder . predicates)` levels, so a chained alias such as
/// `(type PrivPort (Port p (<= p 1023)))` carries `Port`'s range ahead of its own bound.
pub fn xa_ref_resolve_one(nm: Val, tab: Val, plains: Val) -> Val {
    xa_ref_chain_loop(nm, tab, plains, None, None)
}

/// Builds the resolved refinement table keyed by alias name; a plain alias of a refined one resolves to the
/// same levels, so `(type MyPort Port)` keeps `Port`'s predicate.
pub fn xa_ref_resolve_all(names: Val, tab: Val, plains: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_ref_resolve_all(tail(names), tab, plains, xa_avl_put(head(names), xa_ref_resolve_one(head(names), tab, plains), acc))
    }
}

/// Conjoins the predicates of one chain level under a `let` binding its own binder to `to`.
pub fn xa_ref_level_pred(lv: Val, to: Val) -> Val {
    xa_ref_bind_pred(xa_ref_conj_list(tail(lv)), head(lv), to)
}

/// Folds every chain level of a resolved alias into one predicate over `to`.
pub fn xa_ref_levels_pred(lvs: Val, to: Val, acc: Val) -> Val {
    if lvs.is_none() {
        acc
    } else {
        xa_ref_levels_pred(tail(lvs), to, xa_ref_conj(acc, xa_ref_level_pred(head(lvs), to)))
    }
}

/// Predicate of refined alias `nm` over the value `to`, or nil when `nm` carries no refinement.
pub fn xa_ref_alias_pred(nm: Val, to: Val, rtab: Val) -> Val {
    let lvs = xa_sb_get_val(nm, rtab);
    if lvs.is_none() {
        None
    } else {
        xa_ref_levels_pred(lvs, to, None)
    }
}

/// Peels outer nullable `(? ...)` wrappers off `rawt`, returning `(inner . depth)` tail-recursively.
pub fn xa_ref_unwrap_opt(rawt: Val, depth: Val) -> Val {
    if (pairp(rawt) &&
        al_truthy(&(xa_proper_list_p(rawt))) &&
        (xa_list_len(rawt) == 2) &&
        symbolp(head(rawt)) &&
        (xa_ref_low(head(rawt)) == "?")) {
        xa_ref_unwrap_opt(nth(1, rawt), (depth + 1))
    } else {
        cons(rawt, depth)
    }
}

/// Re-applies `depth` nullable `(? ...)` type wrappers around `base` tail-recursively.
pub fn xa_ref_rewrap_opt(base: Val, depth: Val) -> Val {
    if (depth <= 0) {
        base
    } else {
        xa_ref_rewrap_opt(vec![sym("?"), base], (depth - 1))
    }
}

/// Splits a non-nullable type annotation into `(base-type . predicate-for-target)`, handling a refined alias
/// name, an inline refinement spec, and an inline spec stacked on a refined alias; nil when unrefined.
pub fn xa_ref_type_pred_base(rawt: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if (!(xa_rec_refine_target(rawt, xa_sb_get_val(" ?recalias", rtab))).is_none()) {
        xa_rec_refine_pred(rawt, to, rtab, tnames, tpset, ctx, xa_sb_get_val(" ?recalias", rtab))
    } else if (symbolp(rawt) && (!rawt.is_none())) {
        let p = xa_ref_alias_pred(xa_ref_low(rawt), to, rtab);
        if p.is_none() {
            None
        } else {
            cons(rawt, p)
        }
    } else {
        let kind = xa_ref_spec_kind(rawt, tnames, tpset);
        let _chk = xa_ref_chk_spec(kind, rawt, ctx);
        if (!(kind == 2)) {
            None
        } else {
            let base = head(rawt);
            let inner = xa_ref_bind_pred(xa_ref_conj_list(tail(tail(rawt))), nth(1, rawt), to);
            let outer = (if symbolp(base) { xa_ref_alias_pred(xa_ref_low(base), to, rtab) } else { None });
            cons(base, xa_ref_conj(outer, inner))
        }
    }
}

/// Splits a type annotation into `(base-type . predicate-for-target)`, including nullable `(? T)` wrappers
/// whose predicate is guarded by `(if (null to) t <pred>)`; nil when unrefined.
pub fn xa_ref_type_pred(rawt: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    let uw = xa_ref_unwrap_opt(rawt, 0);
    let r = xa_ref_type_pred_base(head(uw), to, rtab, tnames, tpset, ctx);
    if r.is_none() {
        None
    } else if (tail(uw) > 0) {
        cons(xa_ref_rewrap_opt(head(r), tail(uw)), vec![sym("if"), vec![sym("null"), to], true, tail(r)])
    } else {
        r
    }
}

/// Rewrites one `(x T)` / `(x T pred)` binder spec so a refined type contributes its predicate to the inline
/// refinement slot; every other shape is kept verbatim for the existing parameter validation.
pub fn xa_ref_rw_binder(p: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if (pairp(p).is_none() ||
        xa_proper_list_p(p).is_none() ||
        symbolp(head(p)).is_none() ||
        pairp(tail(p)).is_none() ||
        (xa_list_len(p) > 3)) {
        p
    } else {
        let nm = head(p);
        let old = (if pairp(tail(tail(p))) { nth(2, p) } else { None });
        let r = xa_ref_type_pred(nth(1, p), nm, rtab, tnames, tpset, ctx);
        if r.is_none() {
            p
        } else {
            vec![nm, head(r), xa_ref_conj(tail(r), old)]
        }
    }
}

/// Rewrites every parameter or field spec of a list, keeping an improper tail or `&rest` marker verbatim.
pub fn xa_ref_rw_binders(ps: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xa_rev_prepend(acc, ps)
    } else {
        xa_ref_rw_binders(tail(ps), rtab, tnames, tpset, ctx, cons(xa_ref_rw_binder(head(ps), rtab, tnames, tpset, ctx), acc))
    }
}

/// Rewrites a `->` return annotation so a refined return type (including nullable `(? Port)`) becomes the
/// `(T pred)` refinement the contract lowering already turns into an `ensures` over `result`.
pub fn xa_ref_rw_ret(rawret: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if (symbolp(rawret) && (!rawret.is_none())) {
        let p = al_or(
            xa_ref_alias_pred(xa_ref_low(rawret), sym("result"), rtab),
            || tail(xa_rec_refine_pred(
                rawret,
                sym("result"),
                rtab,
                tnames,
                tpset,
                ctx,
                xa_sb_get_val(" ?recalias", rtab)
            ))
        );
        if p.is_none() {
            rawret
        } else {
            vec![rawret, p]
        }
    } else if (pairp(rawret) && al_truthy(&(xa_proper_list_p(rawret))) && (xa_list_len(rawret) == 2)) {
        let r = xa_ref_type_pred(head(rawret), sym("result"), rtab, tnames, tpset, ctx);
        if r.is_none() {
            xa_ref_rw_ret_spec(rawret, rtab, tnames, tpset, ctx)
        } else {
            vec![head(r), xa_ref_conj(tail(r), nth(1, rawret))]
        }
    } else {
        xa_ref_rw_ret_spec(rawret, rtab, tnames, tpset, ctx)
    }
}

/// Return-position half of `xa-ref-type-pred`: rewrites an inline refinement spec in a `->` annotation.
pub fn xa_ref_rw_ret_spec(rawret: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    let r = xa_ref_type_pred(rawret, sym("result"), rtab, tnames, tpset, ctx);
    if r.is_none() {
        rawret
    } else {
        vec![head(r), tail(r)]
    }
}

/// Rewrites each slot of a `-> (values T0 T1 ...)` return type into `(base-values . ensures-forms)`, binding
/// slot `idx` to `result` / `__xa_cr<idx>` to match `xa-contract-result-names`.
pub fn xa_ref_rw_values_slots(slots: Val, idx: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, bacc: Val, eacc: Val) -> Val {
    if pairp(slots).is_none() {
        cons(cons(sym("values"), reverse(bacc)), reverse(eacc))
    } else {
        let rsym = (if (idx == 0) { sym("result") } else { string_to_symbol(concat("__xa_cr", idx.to_string())) });
        let r = xa_ref_type_pred(head(slots), rsym, rtab, tnames, tpset, ctx);
        if r.is_none() {
            xa_ref_rw_values_slots(tail(slots), (idx + 1), rtab, tnames, tpset, ctx, cons(head(slots), bacc), eacc)
        } else {
            xa_ref_rw_values_slots(tail(slots), (idx + 1), rtab, tnames, tpset, ctx, cons(head(r), bacc), cons(vec![sym("ensures"), tail(r)], eacc))
        }
    }
}

/// True when `rawret` is a multi-value `(values T0 ...)` return annotation.
pub fn xa_ref_values_ret_p(rawret: Val) -> Val {
    if pairp(rawret) {
        if al_truthy(&(xa_proper_list_p(rawret))) {
            (
                (xa_list_len(rawret) >= 2) &&
                (symbolp(head(rawret)) && (xa_ref_low(head(rawret)) == "values"))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Rewrites one `def` / `def-` / `defun` / `defun-local`: parameter refinements and the return refinement
/// (including `(? Port)` and multi-value `(values Port ...)` slots), leaving capabilities and body intact.
pub fn xa_ref_rw_def(f: Val, rtab: Val, tnames: Val) -> Val {
    let hdr = nth(1, f);
    let tps = (if pairp(hdr) { nth(2, xa_parse_fn_hdr(hdr, "Function error")) } else { None });
    let tpset = xa_str_list_to_avl(tps, None);
    let ctx = concat(xa_ref_low(head(f)), concat(" ", xa_def_hdr_name(hdr).to_string()));
    let nps = xa_ref_rw_binders(nth(2, f), rtab, tnames, tpset, ctx, None);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let hasret = nth(0, sig);
    let rawret = (if al_truthy(&(hasret)) { nth(1, sig) } else { None });
    let isvals = (if al_truthy(&(hasret)) { xa_ref_values_ret_p(rawret) } else { None });
    let vr = if al_truthy(&(isvals)) {
        xa_ref_rw_values_slots(tail(rawret), 0, rtab, tnames, tpset, ctx, None, None)
    } else {
        None
    };
    let nret = (if al_truthy(&(isvals)) { head(vr) } else { (if al_truthy(&(hasret)) { xa_ref_rw_ret(rawret, rtab, tnames, tpset, ctx) } else { None }) });
    let body = if (al_truthy(&(isvals)) && (!tail(vr).is_none())) {
        xa_append_fast(tail(vr), nth(4, sig))
    } else {
        nth(4, sig)
    };
    let withcap = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), body) } else { body });
    let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
    cons(head(f), cons(hdr, cons(nps, nrest)))
}

/// Rewrites a `struct` / `defstruct` declaration's field specs, giving every refined field the third-element
/// predicate the generated constructor, updater and accessor read.
pub fn xa_ref_rw_struct(f: Val, rtab: Val, tnames: Val) -> Val {
    let hdr = nth(1, f);
    let tpset = xa_ref_hdr_tpset(hdr);
    let ctx = concat("struct ", nth(0, xa_parse_type_hdr(hdr, "Struct error")));
    cons(head(f), cons(hdr, xa_ref_rw_binders(tail(tail(f)), rtab, tnames, tpset, ctx, None)))
}

/// Rewrites one ADT variant's field specs; a bare variant symbol and an improper variant tail pass through.
pub fn xa_ref_rw_variant(v: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if pairp(v).is_none() {
        v
    } else {
        cons(head(v), xa_ref_rw_binders(tail(v), rtab, tnames, tpset, ctx, None))
    }
}

/// Rewrites every variant of a `data` declaration.
pub fn xa_ref_rw_vars(vs: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, acc: Val) -> Val {
    if vs.is_none() {
        reverse(acc)
    } else if pairp(vs).is_none() {
        xa_rev_prepend(acc, vs)
    } else {
        xa_ref_rw_vars(tail(vs), rtab, tnames, tpset, ctx, cons(xa_ref_rw_variant(head(vs), rtab, tnames, tpset, ctx), acc))
    }
}

/// Rewrites a `data` declaration's variant field specs so ADT constructors inherit their field invariants.
pub fn xa_ref_rw_data(f: Val, rtab: Val, tnames: Val) -> Val {
    let hdr = nth(1, f);
    let tpset = xa_ref_hdr_tpset(hdr);
    let ctx = concat("data ", nth(0, xa_parse_type_hdr(hdr, "Data error")));
    cons(head(f), cons(hdr, xa_ref_rw_vars(tail(tail(f)), rtab, tnames, tpset, ctx, None)))
}

/// Replaces a refined `(type Name (Base b pred ...))` declaration with the plain `(type Name Base)` alias the
/// existing expander validates and expands; the predicate lives on in the refinement table. A record-valued alias
/// keeps its record with inline field refinements stripped (`xa-rec-strip-ref`); the record alias table holds them.
pub fn xa_ref_rw_type_form(f: Val, tnames: Val) -> Val {
    if (xa_proper_list_p(f).is_none() || (!(xa_list_len(f) == 3))) {
        f
    } else {
        let hdr = nth(1, f);
        let tgt = nth(2, f);
        let tpset = xa_ref_hdr_tpset(hdr);
        let kind = xa_ref_spec_kind(tgt, tnames, tpset);
        if (kind == 2) {
            vec![head(f), hdr, head(tgt)]
        } else if al_truthy(&(xa_rec_type_p(tgt))) {
            vec![head(f), hdr, xa_rec_strip_ref(tgt, tnames, tpset)]
        } else {
            f
        }
    }
}

/// Builds the always-on parameter check a refined `lambda` binder lowers to. A lambda already validates its
/// declared parameter types at run time, so its refinement is checked the same way rather than being skipped.
pub fn xa_ref_lam_guard(nm: Val, pred: Val) -> Val {
    vec![
        sym("if"),
        pred,
        None,
        vec![
            sym("__xa_b_error"),
            concat("Type error: lambda parameter ", concat(nm.to_string(), " failed refinement check"))
        ]
    ]
}

/// Collects the guard statements of a refined lambda parameter list and the de-refined parameter list itself,
/// returning `(params . guards)`.
pub fn xa_ref_lam_params(ps: Val, rtab: Val, tnames: Val, pacc: Val, gacc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(pacc), reverse(gacc))
    } else if pairp(ps).is_none() {
        cons(xa_rev_prepend(pacc, ps), reverse(gacc))
    } else {
        let p = head(ps);
        let np = xa_ref_rw_binder(p, rtab, tnames, None, "lambda");
        if (pairp(np).is_none() || pairp(tail(np)).is_none() || pairp(tail(tail(np))).is_none()) {
            xa_ref_lam_params(tail(ps), rtab, tnames, cons(p, pacc), gacc)
        } else {
            xa_ref_lam_params(tail(ps), rtab, tnames, cons(vec![head(np), nth(1, np)], pacc), cons(xa_ref_lam_guard(head(np), nth(2, np)), gacc))
        }
    }
}

/// True for a plausible `lambda` parameter list: every entry is a bare symbol or a `(name T [pred])` spec. It
/// keeps a `case` clause keyed on the bare symbol `lambda` from being rewritten as a lambda form.
pub fn xa_ref_lam_plist_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else if (symbolp(head(ps)) && (!head(ps).is_none())) {
        xa_ref_lam_plist_p(tail(ps))
    } else if (pairp(head(ps)) &&
        al_truthy(&(xa_proper_list_p(head(ps)))) &&
        symbolp(head(head(ps))) &&
        (!head(head(ps)).is_none()) &&
        pairp(tail(head(ps))) &&
        (xa_list_len(head(ps)) <= 3)) {
        xa_ref_lam_plist_p(tail(ps))
    } else {
        None
    }
}

/// True when `x` is a `lambda` form whose parameter list may carry a refined binder. A null parameter list
/// counts: `(lambda () -> Port 0)` carries no refined binder but still declares a refined RETURN, and
/// rejecting the form here left that return unenforced.
pub fn xa_ref_lam_form_p(x: Val) -> Val {
    if pairp(x) {
        if symbolp(head(x)) {
            if (xa_ref_low(head(x)) == "lambda") {
                if pairp(tail(x)) {
                    if (nth(1, x)).is_none() {
                        true
                    } else {
                        (if pairp(nth(1, x)) { xa_ref_lam_plist_p(nth(1, x)) } else { None })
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

/// Wraps a refined `lambda` return in its always-on check, mirroring how a lambda already validates its
/// declared return type at run time.
pub fn xa_ref_lam_ret_guard(body: Val, pred: Val) -> Val {
    vec![
        sym("let"),
        vec![vec![sym("__xa_lrr"), xa_mac_mk_progn(body)]],
        vec![
            sym("if"),
            pred,
            sym("__xa_lrr"),
            vec![sym("__xa_b_error"), "Type error: lambda return failed refinement check"]
        ]
    ]
}

/// Base type and predicate of a `lambda` return annotation. Besides the inline spec `xa-ref-type-pred`
/// reads, it accepts the two-element `(Alias pred)` form a `def` return already accepts, so
/// `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
/// both. The inline predicate names its value `result`, exactly as on a `def`.
pub fn xa_ref_lam_ret_pred(rawret: Val, rtab: Val, tnames: Val) -> Val {
    let r = xa_ref_type_pred(rawret, sym("__xa_lrr"), rtab, tnames, None, "lambda");
    if (!r.is_none()) {
        r
    } else if (if pairp(rawret) {
        if al_truthy(&(xa_proper_list_p(rawret))) {
            ((xa_list_len(rawret) == 2) && (symbolp(head(rawret)) && (!head(rawret).is_none())))
        } else {
            None
        }
    } else {
        None
    }).is_none() {
        None
    } else {
        let p = xa_ref_alias_pred(xa_ref_low(head(rawret)), sym("__xa_lrr"), rtab);
        if p.is_none() {
            None
        } else {
            cons(head(rawret), xa_ref_conj(p, xa_ref_bind_pred(nth(1, rawret), sym("result"), sym("__xa_lrr"))))
        }
    }
}

/// Rewrites one `lambda`: strips refinements off its parameters and its return type and attaches their run-time
/// checks, leaving the capability annotation in place.
pub fn xa_ref_rw_lam(x: Val, rtab: Val, tnames: Val) -> Val {
    let r = xa_ref_lam_params(nth(1, x), rtab, tnames, None, None);
    let gs = tail(r);
    let sig = xa_split_defun_sig(tail(tail(x)));
    let rr = (if al_truthy(&(nth(0, sig))) { xa_ref_lam_ret_pred(nth(1, sig), rtab, tnames) } else { None });
    if (gs.is_none() && rr.is_none()) {
        x
    } else {
        let body0 = (if rr.is_none() { nth(4, sig) } else { vec![xa_ref_lam_ret_guard(nth(4, sig), tail(rr))] });
        let body = xa_append_fast(gs, body0);
        let withcap = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), body) } else { body });
        let rett = (if rr.is_none() { nth(1, sig) } else { head(rr) });
        let tail_2 = (if al_truthy(&(nth(0, sig))) { cons(sym("->"), cons(rett, withcap)) } else { withcap });
        cons(head(x), cons(head(r), tail_2))
    }
}

/// Builds one contract-assertion marker for a refined `let`/`let*`/`bind` binder, lowered to an `if`/`__xa_contract_fail`
/// check under `--check-contracts` and erased to `nil` otherwise.
pub fn xa_ref_mk_assert(pred: Val, who: Val, nm: Val) -> Val {
    vec![
        sym("__xa_contract_assert"),
        pred,
        concat("Contract violation: ", concat(who, concat(" binder ", concat(nm.to_string(), " failed refinement check"))))
    ]
}

/// Rewrites one parallel `let`/`par-let` binding list, checking each refined binding inside its own initializer
/// expression `(let (((nm Base) init)) (__xa_contract_assert ...) nm)` so parallel sibling bindings cannot
/// capture top-level function calls in the refinement predicate. Returns `(rewritten-bnds . changed-p)`.
pub fn xa_ref_rw_let_bnds(bnds: Val, who: Val, rtab: Val, tnames: Val, bacc: Val, chg: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(reverse(bacc), chg)
    } else {
        let b = head(bnds);
        if (pairp(b) &&
            al_truthy(&(xa_proper_list_p(b))) &&
            (xa_list_len(b) == 2) &&
            pairp(head(b)) &&
            al_truthy(&(xa_proper_list_p(head(b)))) &&
            (xa_list_len(head(b)) == 2) &&
            symbolp(head(head(b))) &&
            (!head(head(b)).is_none())) {
            let nm = head(head(b));
            let r = xa_ref_type_pred(nth(1, head(b)), nm, rtab, tnames, None, who);
            if r.is_none() {
                xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg)
            } else {
                let wrapped = vec![sym("let"), vec![vec![vec![nm, head(r)], nth(1, b)]], xa_ref_mk_assert(tail(r), who, nm), nm];
                xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons(vec![vec![nm, head(r)], wrapped], bacc), true)
            }
        } else {
            xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg)
        }
    }
}

/// Wraps sequential `let*` bindings from right to left so each refined binder's assertion runs immediately after
/// its own binding, before any subsequent initializer can read it.
pub fn xa_ref_fold_letstar(rbnds: Val, body: Val, rtab: Val, tnames: Val) -> Val {
    if rbnds.is_none() {
        body
    } else {
        let b = head(rbnds);
        let g = if (pairp(b) &&
                al_truthy(&(xa_proper_list_p(b))) &&
                (xa_list_len(b) == 2) &&
                pairp(head(b)) &&
                al_truthy(&(xa_proper_list_p(head(b)))) &&
                (xa_list_len(head(b)) == 2) &&
                symbolp(head(head(b))) &&
                (!head(head(b)).is_none())) {
            {
                let nm = head(head(b));
                let r = xa_ref_type_pred(nth(1, head(b)), nm, rtab, tnames, None, "let*");
                if r.is_none() {
                    None
                } else {
                    cons(vec![vec![nm, head(r)], nth(1, b)], xa_ref_mk_assert(tail(r), "let*", nm))
                }
            }
        } else {
            None
        };
        let nb = (if g.is_none() { b } else { head(g) });
        let nbody = if g.is_none() {
            vec![cons(sym("let"), cons(vec![nb], body))]
        } else {
            vec![cons(sym("let"), cons(vec![nb], cons(tail(g), body)))]
        };
        xa_ref_fold_letstar(tail(rbnds), nbody, rtab, tnames)
    }
}

/// Rewrites a `let`, `let*`, or `par-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
pub fn xa_ref_rw_let_form(node: Val, hn: Val, rtab: Val, tnames: Val) -> Val {
    if (xa_proper_list_p(node).is_none() ||
        (xa_list_len(node) < 3) ||
        (pairp(nth(1, node))).is_none() ||
        (xa_proper_list_p(nth(1, node))).is_none()) {
        node
    } else {
        let r = xa_ref_rw_let_bnds(nth(1, node), hn, rtab, tnames, None, None);
        if tail(r).is_none() {
            node
        } else if (hn == "let*") {
            head(xa_ref_fold_letstar(reverse(nth(1, node)), tail(tail(node)), rtab, tnames))
        } else {
            cons(head(node), cons(head(r), tail(tail(node))))
        }
    }
}

/// Rewrites a `bind`/`mv-let` binder list, returning `(rewritten-vars . guards)`.
pub fn xa_ref_rw_bind_vars(vars: Val, who: Val, rtab: Val, tnames: Val, vacc: Val, gacc: Val) -> Val {
    if pairp(vars).is_none() {
        cons(reverse(vacc), reverse(gacc))
    } else {
        let v = head(vars);
        if (pairp(v) &&
            al_truthy(&(xa_proper_list_p(v))) &&
            (xa_list_len(v) == 2) &&
            symbolp(head(v)) &&
            (!head(v).is_none())) {
            let nm = head(v);
            let r = xa_ref_type_pred(nth(1, v), nm, rtab, tnames, None, who);
            if r.is_none() {
                xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc)
            } else {
                xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons(vec![nm, head(r)], vacc), cons(xa_ref_mk_assert(tail(r), who, nm), gacc))
            }
        } else {
            xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc)
        }
    }
}

/// Rewrites a `bind` or `mv-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
pub fn xa_ref_rw_bind_form(node: Val, hn: Val, rtab: Val, tnames: Val) -> Val {
    if (xa_proper_list_p(node).is_none() ||
        (xa_list_len(node) < 4) ||
        (pairp(nth(1, node))).is_none() ||
        (xa_proper_list_p(nth(1, node))).is_none()) {
        node
    } else {
        let r = xa_ref_rw_bind_vars(nth(1, node), hn, rtab, tnames, None, None);
        if tail(r).is_none() {
            node
        } else {
            cons(head(node), cons(head(r), cons(nth(2, node), xa_append_fast(tail(r), tail(tail(tail(node)))))))
        }
    }
}

/// Rewrites a rebuilt node when it is a `lambda` or a refined `let`/`let*`/`par-let`/`bind`/`mv-let`, after its
/// own children are done, so guards this pass synthesizes are never walked again.
pub fn xa_ref_lam_fix(node: Val, rtab: Val, tnames: Val) -> Val {
    if al_truthy(&(xa_ref_lam_form_p(node))) {
        xa_ref_rw_lam(node, rtab, tnames)
    } else if (pairp(node) && symbolp(head(node))) {
        let hn = xa_ref_low(head(node));
        if al_truthy(&(xa_str_in(hn, "let", "let*", "par-let"))) {
            xa_ref_rw_let_form(node, hn, rtab, tnames)
        } else if al_truthy(&(xa_str_in(hn, "bind", "mv-let"))) {
            xa_ref_rw_bind_form(node, hn, rtab, tnames)
        } else {
            node
        }
    } else {
        node
    }
}

/// Explicit-stack post-order walk rewriting every `lambda` and refined `let`/`bind` reachable in an expression
/// tree, skipping quoted and quasiquoted data/templates.
pub fn xa_ref_lam_eval(x: Val, rtab: Val, tnames: Val, kstk: Val) -> Val {
    if pairp(x).is_none() {
        xa_ref_lam_cont(x, rtab, tnames, kstk)
    } else if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
        xa_ref_lam_cont(x, rtab, tnames, kstk)
    } else {
        xa_ref_lam_eval(head(x), rtab, tnames, cons(vec![0, tail(x)], kstk))
    }
}

/// Continuation machine of `xa-ref-lam-eval` rebuilding each visited cons cell and rewriting completed lambdas.
pub fn xa_ref_lam_cont(val: Val, rtab: Val, tnames: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        if (head(fr) == 0) {
            xa_ref_lam_eval(nth(1, fr), rtab, tnames, cons(vec![1, val], rem))
        } else {
            xa_ref_lam_cont(xa_ref_lam_fix(cons(nth(1, fr), val), rtab, tnames), rtab, tnames, rem)
        }
    }
}

/// Rewrites refined `lambda` binders across every top-level form of the unit.
pub fn xa_ref_rw_lams(forms: Val, rtab: Val, tnames: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        xa_ref_rw_lams(tail(forms), rtab, tnames, cons(xa_ref_lam_eval(head(forms), rtab, tnames, None), acc))
    }
}

/// True for the definition heads whose signature carries refinable parameters and return types.
pub fn xa_ref_def_head_p(hn: Val) -> Val {
    xa_str_in(hn, "def", "def-", "defun", "defun-local")
}

/// True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
/// without refined aliases still need the pass.
pub fn xa_ref_binders_refined_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        pairp(nth(1, head(ps))) &&
        al_truthy(&(xa_proper_list_p(nth(1, head(ps))))) &&
        ((xa_list_len(nth(1, head(ps))) >= 3) || al_truthy(&(xa_rec_ref_scan_p(nth(1, head(ps))))))) {
        true
    } else {
        xa_ref_binders_refined_p(tail(ps))
    }
}

/// True when any variant of a `data` form nests an inline refined field spec.
pub fn xa_ref_vars_refined_p(vs: Val) -> Val {
    if pairp(vs).is_none() {
        None
    } else if (pairp(head(vs)) && al_truthy(&(xa_ref_binders_refined_p(tail(head(vs)))))) {
        true
    } else {
        xa_ref_vars_refined_p(tail(vs))
    }
}

/// True when a definition's `->` return annotation nests an inline refinement spec (also on a record field).
pub fn xa_ref_ret_refined_p(rest: Val) -> Val {
    let sig = xa_split_defun_sig(rest);
    if al_truthy(&(nth(0, sig))) {
        if pairp(nth(1, sig)) {
            if al_truthy(&(xa_proper_list_p(nth(1, sig)))) {
                (if (xa_list_len(nth(1, sig)) >= 3) { true } else { xa_rec_ref_scan_p(nth(1, sig)) })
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

/// Shallow scan of the unit's top-level declarations for refinement syntax: a refined alias, struct, ADT, or
/// a refined parameter or return on a definition.
pub fn xa_ref_needs_top_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f).is_none() || symbolp(head(f)).is_none() || pairp(tail(f)).is_none()) {
            xa_ref_needs_top_p(tail(forms))
        } else {
            let hn = xa_ref_low(head(f));
            if ((hn == "type") &&
                al_truthy(&(xa_proper_list_p(f))) &&
                (xa_list_len(f) == 3) &&
                pairp(nth(2, f)) &&
                al_truthy(&(xa_proper_list_p(nth(2, f)))) &&
                ((xa_list_len(nth(2, f)) >= 3) || al_truthy(&(xa_rec_ref_scan_p(nth(2, f)))))) {
                true
            } else if (al_truthy(&(xa_str_in(hn, "struct", "defstruct"))) &&
                al_truthy(&(xa_ref_binders_refined_p(tail(tail(f)))))) {
                true
            } else if ((hn == "data") && al_truthy(&(xa_ref_vars_refined_p(tail(tail(f)))))) {
                true
            } else if (al_truthy(&(xa_ref_def_head_p(hn))) &&
                pairp(tail(tail(f))) &&
                (al_truthy(&(xa_ref_binders_refined_p(nth(2, f)))) ||
                    al_truthy(&(xa_ref_ret_refined_p(tail(tail(tail(f)))))))) {
                true
            } else {
                xa_ref_needs_top_p(tail(forms))
            }
        }
    }
}

/// True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
/// return. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
/// inside a `lambda`, and only this deeper worklist scan sees it; without it the lambda pass never ran and
/// the refinement was silently dropped. Quoted data is skipped: it is not code.
pub fn xa_ref_lam_refined_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if pairp(head(stk)).is_none() {
        xa_ref_lam_refined_p(tail(stk))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        let hs = xa_ref_low2(head(x));
        if al_truthy(&(xa_str_in(hs, "quote", "quasiquote"))) {
            xa_ref_lam_refined_p(rem)
        } else if ((hs == "lambda") &&
            pairp(tail(x)) &&
            (al_truthy(&(xa_ref_binders_refined_p(nth(1, x)))) ||
                (pairp(tail(tail(x))) && al_truthy(&(xa_ref_ret_refined_p(tail(tail(x)))))))) {
            true
        } else {
            xa_ref_lam_refined_p(cons(head(x), cons(tail(x), rem)))
        }
    }
}

/// Decides whether a unit uses any refinement syntax at all, so an ordinary program pays one top-level pass
/// and, only when that finds nothing, one read-only tree scan for inline `lambda` refinements.
pub fn xa_ref_needs_p(forms: Val) -> Val {
    if xa_ref_needs_top_p(forms).is_none() {
        xa_ref_lam_refined_p(forms)
    } else {
        true
    }
}

/// Rewrites all top-level declarations of the unit under the resolved refinement table.
pub fn xa_ref_rw_top(forms: Val, rtab: Val, tnames: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f).is_none() || symbolp(head(f)).is_none() || pairp(tail(f)).is_none()) {
            xa_ref_rw_top(tail(forms), rtab, tnames, cons(f, acc))
        } else {
            let hn = xa_ref_low(head(f));
            if (hn == "type") {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_type_form(f, tnames), acc))
            } else if al_truthy(&(xa_str_in(hn, "struct", "defstruct"))) {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_struct(f, rtab, tnames), acc))
            } else if (hn == "data") {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_data(f, rtab, tnames), acc))
            } else if (al_truthy(&(xa_ref_def_head_p(hn))) && pairp(tail(tail(f)))) {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_def(f, rtab, tnames), acc))
            } else if al_truthy(&(xa_str_in(hn, "impl", "trait"))) {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_members(f, rtab, tnames, None), acc))
            } else {
                xa_ref_rw_top(tail(forms), rtab, tnames, cons(f, acc))
            }
        }
    }
}

/// Scans a worklist for a symbol naming a refined alias, skipping quoted data and the level's own binder,
/// whose name may legitimately coincide with a declared alias (`(type P (i64 p (>= p 1)))` folds both to `p`).
pub fn xa_ref_names_alias_loop(stk: Val, rtab: Val, skip: Val) -> Val {
    if stk.is_none() {
        None
    } else if pairp(head(stk)) {
        let x = head(stk);
        if (symbolp(head(x)) && (xa_ref_low(head(x)) == "quote")) {
            xa_ref_names_alias_loop(tail(stk), rtab, skip)
        } else {
            xa_ref_names_alias_loop(cons(head(x), cons(tail(x), tail(stk))), rtab, skip)
        }
    } else if (symbolp(head(stk)) &&
        (!head(stk).is_none()) &&
        (xa_ref_low(head(stk)) == skip).is_none() &&
        (!(xa_sb_has_p(xa_ref_low(head(stk)), rtab)).is_none())) {
        xa_ref_low(head(stk))
    } else {
        xa_ref_names_alias_loop(tail(stk), rtab, skip)
    }
}

/// Scans one resolved alias level by level, so each level's predicates are checked with that level's own
/// binder exempted; returns the offending alias name or nil.
pub fn xa_ref_self_hit_lvs(lvs: Val, rtab: Val) -> Val {
    if lvs.is_none() {
        None
    } else {
        let hit = xa_ref_names_alias_loop(tail(head(lvs)), rtab, xa_ref_low(head(head(lvs))));
        if hit.is_none() {
            xa_ref_self_hit_lvs(tail(lvs), rtab)
        } else {
            hit
        }
    }
}

/// Rejects a refinement predicate that names a refined alias. Such a predicate is only meaningful as an
/// annotation inside the predicate itself (a `lambda` binder, say), and expanding it would re-enter the very
/// alias being expanded, so it fails closed instead of growing without bound.
pub fn xa_ref_chk_no_self(names: Val, rtab: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let nm = head(names);
        let lvs = xa_sb_get_val(nm, rtab);
        let hit = xa_ref_self_hit_lvs(lvs, rtab);
        if hit.is_none() {
            xa_ref_chk_no_self(tail(names), rtab)
        } else {
            panic!("{}", concat("Type error: refinement predicate of ", concat(nm, concat(" may not name the refined type alias ", hit))));
        }
    }
}

/// Rewrites one `trait` or `impl` member definition. Parameter refinements are desugared exactly as on a
/// top-level definition. A refined RETURN becomes a leading `ensures` instead of the `(T pred)` return slot:
/// the slot changes the member's declared return type, which both the trait/impl signature comparison and
/// the type-alias expander read verbatim (`-> Port` would turn into the type application `(Port pred)`),
/// while an `ensures` leaves the declared type byte-identical and reaches the same contract lowering. So
/// `(impl (HasPort Svc) (def get-port ((x Svc)) -> Port ...))` enforces `Port` under `--check-contracts`
/// exactly as the same definition does at top level.
pub fn xa_ref_rw_member_def(f: Val, rtab: Val, tnames: Val) -> Val {
    let hdr = nth(1, f);
    let tps = (if pairp(hdr) { nth(2, xa_parse_fn_hdr(hdr, "Function error")) } else { None });
    let tpset = xa_str_list_to_avl(tps, None);
    let ctx = concat(xa_ref_low(head(f)), concat(" ", xa_def_hdr_name(hdr).to_string()));
    let nps = xa_ref_rw_binders(nth(2, f), rtab, tnames, tpset, ctx, None);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let hasret = nth(0, sig);
    let rawret = (if al_truthy(&(hasret)) { nth(1, sig) } else { None });
    let isvals = (if al_truthy(&(hasret)) { xa_ref_values_ret_p(rawret) } else { None });
    let vr = if al_truthy(&(isvals)) {
        xa_ref_rw_values_slots(tail(rawret), 0, rtab, tnames, tpset, ctx, None, None)
    } else {
        None
    };
    let nr = if (al_truthy(&(hasret)) && isvals.is_none()) {
        xa_ref_rw_ret(rawret, rtab, tnames, tpset, ctx)
    } else {
        None
    };
    let refined = if al_truthy(&(hasret)) {
        if isvals.is_none() {
            if (nr == rawret).is_none() {
                if pairp(nr) {
                    (if al_truthy(&(xa_proper_list_p(nr))) { (xa_list_len(nr) == 2) } else { None })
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
    let body = (if (al_truthy(&(isvals)) && (!tail(vr).is_none())) { xa_append_fast(tail(vr), nth(4, sig)) } else { (if al_truthy(&(refined)) { cons(vec![sym("ensures"), nth(1, nr)], nth(4, sig)) } else { nth(4, sig) }) });
    let withcap = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), body) } else { body });
    let nret = (if al_truthy(&(isvals)) { head(vr) } else { (if al_truthy(&(refined)) { head(nr) } else { rawret }) });
    let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
    cons(head(f), cons(hdr, cons(nps, nrest)))
}

/// Rewrites the member definitions of a `trait` or `impl` body, so an `impl` method and a trait default method
/// carry the same synthesized contracts a top-level definition does, parameters and return alike.
pub fn xa_ref_rw_members(f: Val, rtab: Val, tnames: Val, acc: Val) -> Val {
    if f.is_none() {
        reverse(acc)
    } else {
        let m = head(f);
        xa_ref_rw_members(tail(f), rtab, tnames, cons(
            if (pairp(m) &&
                    symbolp(head(m)) &&
                    al_truthy(&(xa_ref_def_head_p(xa_ref_low(head(m))))) &&
                    pairp(tail(m)) &&
                    pairp(tail(tail(m)))) {
                xa_ref_rw_member_def(m, rtab, tnames)
            } else {
                m
            },
            acc
        ))
    }
}

/// Lowercased names of the unit's own REFINED `(type Name (Base b pred ...))` aliases, read from the RAW
/// forms. The desugaring rewrites each into a plain `(type Name Base)`, so the interface writer has no other
/// way to tell a published refined alias apart from a plain one.
pub fn xa_ref_refined_names(forms: Val) -> Val {
    xa_ref_refined_names_loop(forms, xa_ref_collect_tnames(forms, None), None)
}

/// Worker of `xa-ref-refined-names` with the unit's declared type names resolved once.
pub fn xa_ref_refined_names_loop(forms: Val, tnames: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xa_ref_low(head(f)) == "type") &&
            al_truthy(&(xa_proper_list_p(f))) &&
            (xa_list_len(f) == 3) &&
            (xa_ref_spec_kind(nth(2, f), tnames, xa_ref_hdr_tpset(nth(1, f))) == 2)) {
            xa_ref_refined_names_loop(tail(forms), tnames, cons(string_downcase(nth(0, xa_parse_type_hdr(nth(1, f), "Type error"))), acc))
        } else {
            xa_ref_refined_names_loop(tail(forms), tnames, acc)
        }
    }
}

/// Desugars every refinement type alias, refined parameter, return and struct/ADT field of a unit into the
/// inline refinement slots the rest of the pipeline already lowers, before type-alias expansion and therefore
/// before contract lowering. Idempotent: a desugared unit declares no refined alias and is returned unchanged.
pub fn xa_ref_desugar(forms: Val) -> Val {
    if xa_ref_needs_p(forms).is_none() {
        forms
    } else {
        let tnames = xa_ref_collect_tnames(forms, None);
        let col = xa_ref_collect_refs(forms, tnames, None, None, None);
        let rtab0 = xa_ref_resolve_all(nth(2, col), nth(0, col), nth(1, col), None);
        let ratab = xa_rec_collect_aliases(forms, None);
        let rtab = (if ratab.is_none() { rtab0 } else { xa_avl_put(" ?recalias", ratab, rtab0) });
        let _self = xa_ref_chk_no_self(nth(2, col), rtab);
        let top = xa_ref_rw_top(forms, rtab, tnames, None);
        xa_ref_rw_lams(top, rtab, tnames, None)
    }
}

/// Refinement predicate carried by a field spec `(f T pred)`, or nil for a plain field.
pub fn xa_ref_field_pred(sp: Val) -> Val {
    if (pairp(sp) && pairp(tail(sp)) && pairp(tail(tail(sp)))) {
        nth(2, sp)
    } else {
        None
    }
}

/// True for the field-spec tail shapes `xa-mac-validate-fields` accepts: nothing, or exactly one refinement
/// predicate.
pub fn xa_ref_field_tail_ok_p(tl: Val) -> Val {
    (tl.is_none() || (pairp(tl) && (tail(tl).is_none() && pairp(head(tl)))))
}

/// Constructor parameter of one field spec, carrying the field invariant as an inline refinement so the
/// generated `make-<T>` gets a `requires` for every refined field.
pub fn xa_ref_mk_param(sp: Val) -> Val {
    if (pairp(sp) && pairp(tail(sp))).is_none() {
        xa_mac_field_name(sp)
    } else if xa_ref_field_pred(sp).is_none() {
        vec![head(sp), nth(1, sp)]
    } else {
        vec![head(sp), nth(1, sp), xa_ref_field_pred(sp)]
    }
}

/// Accessor return annotation of one field spec: a refined field returns `(T pred)`, which the contract lowering
/// turns into an `ensures` over `result`.
pub fn xa_ref_acc_ret(sp: Val) -> Val {
    let p = xa_ref_field_pred(sp);
    if p.is_none() {
        nth(1, sp)
    } else {
        vec![nth(1, sp), xa_ref_bind_pred(p, head(sp), sym("result"))]
    }
}

/// Updater value parameter of one field spec: a refined field gives `<T>-with-<field>` a `requires` on the new
/// value under the updater's own binder name.
pub fn xa_ref_upd_param(sp: Val, vsym: Val) -> Val {
    let p = xa_ref_field_pred(sp);
    if p.is_none() {
        vec![vsym, nth(1, sp)]
    } else {
        vec![vsym, nth(1, sp), xa_ref_bind_pred(p, head(sp), vsym)]
    }
}

/// Declared type name inside a `"struct:<name>"` tag, the spelling the encapsulation diagnostic names.
pub fn xa_ref_type_nm(v: Val) -> Val {
    if (stringp(v) && (v.len() >= 7) && al_truthy(&(string_eq_at(v, 0, "struct:")))) {
        (&v[7..v.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        v
    }
}

/// Rejects `vec-set` / `put` into a declared struct or ADT value, sealing the forgery hole that let a write
/// build a value of a declared type that its constructor would never produce. No caller is exempt: the
/// generated updater rebuilds the value through its constructor op instead of storing into it.
pub fn xa_ref_vecset_seal(hn: Val, name: Val) -> Val {
    panic!("{}", concat("Type error: ", concat(hn, concat(" cannot mutate or forge struct/ADT value of type ", concat(name, concat("; use constructor or ", concat(name, "-with-<field>")))))));
}

/// Declared struct or ADT name of one closed-union member, or nil when the member names no declared type.
pub fn xa_ref_union_mem_nm(m: Val, st0: Val) -> Val {
    let nm = (if (stringp(m) && al_truthy(&(xa_ref_prefix_p(m, "struct:")))) { (&m[7..m.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if (pairp(m) && (head(m) == "g") && stringp(nth(1, m))) { nth(1, m) } else { None }) });
    if (nm.is_none() || (xa_sb_get_val(concat(" ?typmeta:", nm), st0)).is_none()) {
        None
    } else {
        nm
    }
}

/// Node budget of the write-seal type walk, so a pathological type code can never make the seal loop.
pub fn xa_ref_seal_lim() -> Val {
    4096
}

/// Direct children of a union-shaped type code: the member list of a closed union `("or" (m ...))`, both
/// sides of the two-sided join `("u" t1 t2)` that `pfold` and friends build, and the inner type of a
/// nullable `("?" t)`. Nil for every other type code, which the struct and ADT paths own.
pub fn xa_ref_union_parts(t0: Val) -> Val {
    if pairp(t0).is_none() {
        None
    } else if ((head(t0) == "or") && pairp(tail(t0)) && pairp(nth(1, t0))) {
        nth(1, t0)
    } else if ((head(t0) == "u") && pairp(tail(t0))) {
        tail(t0)
    } else if ((head(t0) == "?") && pairp(tail(t0))) {
        tail(t0)
    } else {
        None
    }
}

/// Seals the first declared struct or ADT reachable through the union wrappers of a written type, opening
/// `("or" ...)`, `("u" t1 t2)` and `("?" ...)` as it goes. A worklist rather than recursion, so a union
/// nested inside a union (a `pfold` accumulator joined with an optional, say) is opened to the same depth.
pub fn xa_ref_vecset_seal_stk(stk: Val, hn: Val, st0: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else if (n > xa_ref_seal_lim()) {
        true
    } else {
        let m = head(stk);
        let nm = xa_ref_union_mem_nm(m, st0);
        if nm.is_none() {
            xa_ref_vecset_seal_stk(xa_append_fast(xa_ref_union_parts(m), tail(stk)), hn, st0, (n + 1))
        } else {
            xa_ref_vecset_seal(hn, nm)
        }
    }
}

/// Union entry point of the write seal; a non-union type is left to the struct and ADT paths.
pub fn xa_ref_vecset_or_seal(hn: Val, t0: Val, st0: Val) -> Val {
    xa_ref_vecset_seal_stk(xa_ref_union_parts(t0), hn, st0, 0)
}

/// Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
/// instantiation bound to it, or the token unchanged when the alias does not parameterize it.
pub fn xa_ta_sub_eff_tok(x: Val, submap: Val) -> Val {
    if symbolp(x).is_none() {
        x
    } else {
        let hit = xa_avl_get(string_downcase(x.to_string()), submap);
        if hit.is_none() {
            x
        } else {
            tail(hit)
        }
    }
}

/// Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
/// argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
pub fn xa_ta_sub_eff_list(xs: Val, submap: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else {
        let v = xa_ta_sub_eff_tok(head(xs), submap);
        if v.is_none() {
            xa_ta_sub_eff_list(tail(xs), submap, acc)
        } else if (symbolp(v) && (string_downcase(v.to_string()) == "!pure")) {
            xa_ta_sub_eff_list(tail(xs), submap, acc)
        } else if (pairp(v) && al_truthy(&(xa_proper_list_p(v)))) {
            xa_ta_sub_eff_list(tail(xs), submap, xa_rev_prepend(v, acc))
        } else {
            xa_ta_sub_eff_list(tail(xs), submap, cons(v, acc))
        }
    }
}

/// Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
/// alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
/// and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
/// which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
pub fn xa_ta_sub_eff(eff: Val, submap: Val) -> Val {
    if submap.is_none() {
        eff
    } else {
        let r = (if symbolp(eff) { xa_ta_sub_eff_tok(eff, submap) } else { (if (pairp(eff) && al_truthy(&(xa_proper_list_p(eff)))) { {
            let l = xa_ta_sub_eff_list(eff, submap, None);
            if l.is_none() {
                sym("!pure")
            } else {
                l
            }
        } } else { eff }) });
        if al_truthy(&(xa_fn_eff_syntax_p(r))) {
            r
        } else {
            panic!("{}", "Type error: a type alias effect parameter needs an effect argument");
        }
    }
}

/// Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` marker.
pub fn xa_ref_has_assert_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if pairp(head(stk)).is_none() {
        xa_ref_has_assert_p(tail(stk))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
            xa_ref_has_assert_p(rem)
        } else if (symbolp(head(x)) && (head(x).to_string() == "__xa_contract_assert")) {
            true
        } else {
            xa_ref_has_assert_p(cons(head(x), cons(tail(x), rem)))
        }
    }
}

/// Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
/// `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise.
pub fn xa_ref_lower_assert_ev(x: Val, check_p: Val, kstk: Val) -> Val {
    if pairp(x).is_none() {
        xa_ref_lower_assert_cont(x, check_p, kstk)
    } else if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
        xa_ref_lower_assert_cont(x, check_p, kstk)
    } else {
        xa_ref_lower_assert_ev(head(x), check_p, cons(vec![0, tail(x)], kstk))
    }
}

/// Continuation machine of `xa-ref-lower-assert-ev`, rewriting completed `__xa_contract_assert` nodes.
pub fn xa_ref_lower_assert_cont(val: Val, check_p: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        if (head(fr) == 0) {
            xa_ref_lower_assert_ev(nth(1, fr), check_p, cons(vec![1, val], rem))
        } else {
            let node = cons(nth(1, fr), val);
            let out = if (symbolp(head(node)) &&
                    (head(node).to_string() == "__xa_contract_assert") &&
                    pairp(tail(node)) &&
                    pairp(tail(tail(node)))) {
                if al_truthy(&(check_p)) {
                    vec![sym("if"), nth(1, node), None, vec![sym("__xa_contract_fail"), nth(2, node)]]
                } else {
                    None
                }
            } else {
                node
            };
            xa_ref_lower_assert_cont(out, check_p, rem)
        }
    }
}

/// Entry point lowering `__xa_contract_assert` markers inside `x` only when the fast pre-scan finds one.
pub fn xa_ref_lower_asserts(x: Val, check_p: Val) -> Val {
    if al_truthy(&(xa_ref_has_assert_p(vec![x]))) {
        xa_ref_lower_assert_ev(x, check_p, None)
    } else {
        x
    }
}

/// Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
pub fn xa_parse_uint_str(s: Val, idx: Val, acc: Val) -> Val {
    if (idx >= s.len()) {
        acc
    } else {
        let c = (char_code((&s[idx..(idx + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) - 48);
        if ((c >= 0) && (c <= 9)) {
            xa_parse_uint_str(s, (idx + 1), ((acc * 10) + c))
        } else {
            acc
        }
    }
}

