// [Alien pure view (rust) | 196 fns, 0 structs | 0 effectful]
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
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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
/// `(map k (vec k))` and `(fn (a) bool)` stay type applications; Wave-T18 borrow heads (`&vec`, `&strbuf` ...) too.
pub fn xa_ref_param_head_p(s: Val) -> Val {
    al_or(
        xa_bor_head_p(s),
        || xa_str_in(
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
    xa_str_in(s, "let", "let*", "par-let", "lambda")
}

/// Heads whose sub-expression the free-variable scan skips: `quote` and `quasiquote`, whose datum is data, not
/// an expression.
pub fn xa_ref_fv_opaque_head_p(s: Val) -> Val {
    xa_str_in(s, "quote", "quasiquote")
}

/// Binding forms the free-variable scan cannot read (`bind`, `mv-let`, `match`, `recv-match`, `for`): a predicate
/// using one fails closed, since skipping it would let a free name inside capture a use-site binding.
pub fn xa_ref_fv_unmodelled_head_p(s: Val) -> Val {
    xa_str_in(s, "bind", "mv-let", "match", "recv-match", "for")
}

/// Pushes the scrutinee and every clause body of a `case` (its keys are data) onto the scan worklist.
pub fn xa_ref_fv_push_case(e: Val, sc: Val, stk: Val) -> Val {
    xa_ref_fv_push_case_cls(tail(tail(e)), sc, (if pairp(tail(e)) { cons(cons(nth(1, e), sc), stk) } else { stk }))
}

/// Clause-body worker of `xa-ref-fv-push-case`.
pub fn xa_ref_fv_push_case_cls(cls: Val, sc: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        xa_ref_fv_push_case_cls(tail(cls), sc, (if pairp(head(cls)) { xa_ref_fv_push_body(tail(head(cls)), sc, stk) } else { stk }))
    }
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
        } else if al_truthy(&(xa_ref_fv_unmodelled_head_p(xa_ref_low(head(e))))) {
            panic!("{}", concat("Type error: refinement predicate in ", concat(ctx, concat(" uses ", concat(xa_ref_low(head(e)), ", whose binders the capture check does not model")))));
        } else if (xa_ref_low(head(e)) == "case") {
            xa_ref_fv_scan(xa_ref_fv_push_case(e, sc, rem), bsym, ctx, (n + 1))
        } else if al_truthy(&(xa_ref_fv_binder_head_p(xa_ref_low(head(e))))) {
            let hs = xa_ref_low(head(e));
            let bs = nth(1, e);
            let nsc = xa_ref_fv_add_names(bs, sc);
            if (hs == "lambda") {
                xa_ref_fv_scan(xa_ref_fv_push_body(xa_ref_fv_lam_body(e), nsc, rem), bsym, ctx, (n + 1))
            } else if al_truthy(&(xa_str_in(hs, "let", "par-let"))) {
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
/// outward; a plain alias is followed through, a chain ending at a foreign refined alias (the `" ?foreign"` table of
/// `tab`) takes its serialized levels first, and a repeated name is a cycle and fails closed.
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
            xa_append_fast(xa_sb_get_val(nm, xa_sb_get_val(" ?foreign", tab)), acc)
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
            xa_ref_ctr_alias_pred(rawt, to, rtab, tnames, tpset, ctx)
        } else {
            cons(rawt, p)
        }
    } else if (!(xa_ref_ctr_parts(rawt, tnames)).is_none()) {
        xa_ref_ctr_type_pred(rawt, to, rtab, tnames, tpset, ctx)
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
            || al_or(
                tail(xa_rec_refine_pred(
                    rawret,
                    sym("result"),
                    rtab,
                    tnames,
                    tpset,
                    ctx,
                    xa_sb_get_val(" ?recalias", rtab)
                )),
                || tail(xa_ref_ctr_alias_pred(rawret, sym("result"), rtab, tnames, tpset, ctx))
            )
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
    let wbody = xa_ref_wr_body(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx);
    let body = if (al_truthy(&(isvals)) && (!tail(vr).is_none())) {
        xa_append_fast(tail(vr), wbody)
    } else {
        wbody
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
        } else if (al_truthy(&(xa_rec_type_p(tgt))) || (!(xa_ref_ctr_parts(tgt, tnames)).is_none())) {
            vec![head(f), hdr, xa_rec_strip_ref(tgt, tnames, tpset)]
        } else {
            f
        }
    }
}

/// True for the length index of a length-indexed `(vec E N)`: an integer literal or a length variable symbol.
pub fn xa_ref_len_idx_p(x: Val) -> Val {
    ((numberp(x) && (!f64p(x))) || (symbolp(x) && (!x.is_none())))
}

/// Splits a container annotation whose element types may carry refinements into `(kind key-type elem-type)`:
/// `(list E)`, `(vec E)`, a length-indexed `(vec E N)` and `(pvec E)` give a nil key type and `(map K V)` gives
/// both; a unique `(!vec E)` / `(!vec E N)` / `(!map K V)` reports kind `"uniq"`. Nil for every other type,
/// including a head the unit declares itself.
pub fn xa_ref_ctr_parts(rawt: Val, tnames: Val) -> Val {
    if (pairp(rawt) &&
        al_truthy(&(xa_proper_list_p(rawt))) &&
        symbolp(head(rawt)) &&
        (!head(rawt).is_none())) {
        let h = xa_ref_low(head(rawt));
        let n = xa_list_len(rawt);
        if (!(xa_sb_has_p(h, tnames)).is_none()) {
            None
        } else if ((n == 2) && al_truthy(&(xa_str_in(h, "list", "vec", "pvec")))) {
            vec![h, None, nth(1, rawt)]
        } else if ((n == 2) && (h == "vector")) {
            vec!["vec", None, nth(1, rawt)]
        } else if ((n == 3) &&
            al_truthy(&(xa_str_in(h, "vec", "vector"))) &&
            al_truthy(&(xa_ref_len_idx_p(nth(2, rawt))))) {
            vec!["vec", None, nth(1, rawt)]
        } else if ((n == 3) && (h == "map")) {
            vec!["map", nth(1, rawt), nth(2, rawt)]
        } else if ((n == 2) && (h == "!vec")) {
            vec!["uniq", None, nth(1, rawt)]
        } else if ((n == 3) && (h == "!vec") && al_truthy(&(xa_ref_len_idx_p(nth(2, rawt))))) {
            vec!["uniq", None, nth(1, rawt)]
        } else if ((n == 3) && (h == "!map")) {
            vec!["uniq", nth(1, rawt), nth(2, rawt)]
        } else {
            None
        }
    } else {
        None
    }
}

/// True for an alias target the container-alias table follows: a container form (whose head the unit does not
/// redeclare), a nullable `(? T)`, or another alias name (`(type MorePorts Ports)`).
pub fn xa_ref_talias_target_p(tgt: Val, tnames: Val) -> Val {
    if (!(xa_ref_ctr_parts(tgt, tnames)).is_none()) {
        true
    } else {
        if (symbolp(tgt) && (!tgt.is_none()) && (!(al_eq(tgt, true)))) {
            true
        } else {
            if pairp(tgt) {
                if al_truthy(&(xa_proper_list_p(tgt))) {
                    (if (xa_list_len(tgt) == 2) { xa_rec_sym_is_p(head(tgt), "?") } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Container-alias table entry of a 0-arity `(type Name T)` whose target `xa-ref-talias-target-p` accepts.
pub fn xa_ref_ctr_alias_entry(f: Val, tnames: Val, acc: Val) -> Val {
    if (pairp(f) &&
        symbolp(head(f)) &&
        (xa_ref_low(head(f)) == "type") &&
        al_truthy(&(xa_proper_list_p(f))) &&
        (xa_list_len(f) == 3) &&
        symbolp(nth(1, f)) &&
        (!(nth(1, f)).is_none()) &&
        al_truthy(&(xa_ref_talias_target_p(nth(2, f), tnames)))) {
        xa_avl_put(xa_ref_low(nth(1, f)), nth(2, f), acc)
    } else {
        acc
    }
}

/// Collects the unit's container-valued aliases (`(type Ports (vec Port))`) so a parameter typed by the alias
/// name carries the element refinement of its target.
pub fn xa_ref_collect_ctr_aliases(forms: Val, tnames: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        xa_ref_collect_ctr_aliases(tail(forms), tnames, xa_ref_ctr_alias_entry(head(forms), tnames, acc))
    }
}

/// True when following container alias names from `stk` (a worklist of raw types) never revisits `seen`
/// aliases, so the element-predicate recursion over container aliases is finite. Bounded by a node budget.
pub fn xa_ref_ctr_acyclic_p(stk: Val, ctab: Val, seen: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else if (n > 4096) {
        None
    } else if (symbolp(head(stk)) && (!head(stk).is_none())) {
        let nm = xa_ref_low(head(stk));
        let tgt = xa_sb_get_val(nm, ctab);
        if tgt.is_none() {
            xa_ref_ctr_acyclic_p(tail(stk), ctab, seen, (n + 1))
        } else if (!(xa_sb_has_p(nm, seen)).is_none()) {
            None
        } else {
            xa_ref_ctr_acyclic_p(cons(tgt, tail(stk)), ctab, xa_avl_put(nm, true, seen), (n + 1))
        }
    } else if (pairp(head(stk)) && al_truthy(&(xa_proper_list_p(head(stk))))) {
        xa_ref_ctr_acyclic_p(xa_append_fast(tail(head(stk)), tail(stk)), ctab, seen, (n + 1))
    } else {
        xa_ref_ctr_acyclic_p(tail(stk), ctab, seen, (n + 1))
    }
}

/// Keeps only the container aliases whose expansion through other container aliases is acyclic; a cyclic one is
/// left for the alias validator to reject with its own diagnostic.
pub fn xa_ref_ctr_prune(names: Val, ctab: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_ref_ctr_prune(tail(names), ctab, if al_truthy(&(xa_ref_ctr_acyclic_p(vec![head(names)], ctab, None, 0))) {
            xa_avl_put(head(names), xa_sb_get_val(head(names), ctab), acc)
        } else {
            acc
        })
    }
}

/// Element variable of the generated element-check `lambda`; each nesting level rebinds the same reserved name,
/// and the reserved `__xa_` namespace keeps user code from capturing it.
pub fn xa_ref_el_var() -> Val {
    sym("__xa_re")
}

/// `(lambda ((__xa_re any)) pred)` checking one element against `etype`, or nil when the element type is
/// unrefined. The binder is typed `any` (the container's own guard already checks element kinds), so
/// `--strict-types` accepts the lambda and no alias inside a generated predicate needs expanding.
pub fn xa_ref_el_lam(etype: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if etype.is_none() {
        None
    } else {
        let r = xa_ref_type_pred(etype, xa_ref_el_var(), rtab, tnames, tpset, ctx);
        if r.is_none() {
            None
        } else {
            vec![sym("lambda"), vec![vec![xa_ref_el_var(), sym("any")]], tail(r)]
        }
    }
}

/// Rejects an element refinement inside a unique `!vec` / `!map`: the generated all-elements check would read a
/// linear value outside its single owner, so it fails closed rather than dropping the predicate.
pub fn xa_ref_ctr_uniq_chk(lk: Val, lv: Val, ctx: Val) -> Val {
    if (lk.is_none() && lv.is_none()) {
        true
    } else {
        panic!("{}", concat("Type error: refined element type in a unique container is not supported in ", concat(ctx, "; use (vec T) / (map K V)")));
    }
}

/// All-elements predicate over `to` of a container split by `xa-ref-ctr-parts`: a call of the shadow-proof,
/// tail-recursive `__xa_ref_all_<kind>` loop the desugaring appends to the unit, or nil when no element (or map
/// key) type is refined.
pub fn xa_ref_ctr_pred(parts: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    let kind = nth(0, parts);
    let lk = xa_ref_el_lam(nth(1, parts), rtab, tnames, tpset, ctx);
    let lv = xa_ref_el_lam(nth(2, parts), rtab, tnames, tpset, ctx);
    if (kind == "uniq") {
        let _u = xa_ref_ctr_uniq_chk(lk, lv, ctx);
        None
    } else if (lk.is_none() && lv.is_none()) {
        None
    } else if (kind == "list") {
        vec![sym("__xa_ref_all_list"), to, lv]
    } else if (kind == "vec") {
        vec![sym("__xa_ref_all_vec"), to, lv, 0, vec![sym("__xa_b_len"), to]]
    } else if (kind == "pvec") {
        vec![sym("__xa_ref_all_pvec"), to, lv]
    } else {
        vec![sym("__xa_ref_all_map"), to, vec![sym("__xa_b_map-keys"), to], lk, lv]
    }
}

/// `(base . pred)` of a container annotation with a refined element type, the base keeping its spelling with inline
/// element refinements stripped (`xa-rec-strip-ref`); nil when nothing inside is refined.
pub fn xa_ref_ctr_type_pred(rawt: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    let parts = xa_ref_ctr_parts(rawt, tnames);
    if parts.is_none() {
        None
    } else {
        let p = xa_ref_ctr_pred(parts, to, rtab, tnames, tpset, ctx);
        if p.is_none() {
            None
        } else {
            cons(xa_rec_strip_ref(rawt, tnames, tpset), p)
        }
    }
}

/// `(Name . pred)` for an alias name of the container-alias table (`Ports` from `(type Ports (vec Port))`, a chained
/// `(type MorePorts Ports)`, a nullable `(type OptPorts (? (vec Port)))`), or nil. The table is pruned acyclic, so
/// the recursion through `xa-ref-type-pred` is finite.
pub fn xa_ref_ctr_alias_pred(rawt: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    let tgt = xa_sb_get_val(xa_ref_low(rawt), xa_sb_get_val(" ?ctralias", rtab));
    if tgt.is_none() {
        None
    } else {
        let r = xa_ref_type_pred(tgt, to, rtab, tnames, tpset, ctx);
        if r.is_none() {
            None
        } else {
            cons(rawt, tail(r))
        }
    }
}

/// Final non-alias target of a container-alias chain from `t0` (following alias names and peeling `(? ...)`),
/// bounded by 32 hops; `t0` itself when it is no alias.
pub fn xa_ref_ctab_final(t0: Val, rtab: Val, n: Val) -> Val {
    let t1 = head(xa_ref_unwrap_opt(t0, 0));
    if (symbolp(t1) && (!t1.is_none()) && (n < 32)) {
        let tgt = xa_sb_get_val(xa_ref_low(t1), xa_sb_get_val(" ?ctralias", rtab));
        if tgt.is_none() {
            t1
        } else {
            xa_ref_ctab_final(tgt, rtab, (n + 1))
        }
    } else {
        t1
    }
}

/// Strips inline element refinements out of a container annotation (`(vec (i64 p (> p 0)))` -> `(vec i64)`) at
/// any depth, through `xa-rec-strip-ref` so records nested in elements and containers nested in record fields agree.
pub fn xa_ref_ctr_strip(rawt: Val, tnames: Val, tpset: Val) -> Val {
    cons(head(rawt), xa_ref_ctr_strip_items(tail(rawt), tnames, tpset, None))
}

/// Strips each type argument of a container annotation.
pub fn xa_ref_ctr_strip_items(xs: Val, tnames: Val, tpset: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else {
        xa_ref_ctr_strip_items(tail(xs), tnames, tpset, cons(xa_rec_strip_ref(head(xs), tnames, tpset), acc))
    }
}

/// True when a type nests a list of 3+ items inside a container element position (also under `(? ...)` and
/// record fields), the shallow signal that an inline element refinement may be present.
pub fn xa_ref_ctr_scan_p(typ: Val) -> Val {
    xa_ref_ctr_scan_loop(vec![cons(typ, None)], 0)
}

/// Worklist worker of `xa-ref-ctr-scan-p`; each item is `(type . inside-element-p)`.
pub fn xa_ref_ctr_scan_loop(stk: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 4096)) {
        None
    } else {
        let x = head(head(stk));
        let inel = tail(head(stk));
        let rem = tail(stk);
        let parts = xa_ref_ctr_parts(x, None);
        if (!parts.is_none()) {
            xa_ref_ctr_scan_loop(cons(cons(nth(2, parts), true), cons(cons(nth(1, parts), true), rem)), (n + 1))
        } else if (if pairp(x) { xa_proper_list_p(x) } else { None }).is_none() {
            xa_ref_ctr_scan_loop(rem, (n + 1))
        } else if ((xa_list_len(x) == 2) && al_truthy(&(xa_rec_sym_is_p(head(x), "?")))) {
            xa_ref_ctr_scan_loop(cons(cons(nth(1, x), inel), rem), (n + 1))
        } else if al_truthy(&(xa_rec_type_p(x))) {
            xa_ref_ctr_scan_loop(xa_ref_ctr_scan_rec(tail(x), rem), (n + 1))
        } else if (al_truthy(&(inel)) && al_truthy(&(xa_ref_spec_maybe_p(x)))) {
            true
        } else {
            xa_ref_ctr_scan_loop(rem, (n + 1))
        }
    }
}

/// Pushes the field types of a record's items onto the container scan worklist (not as element positions).
pub fn xa_ref_ctr_scan_rec(items: Val, stk: Val) -> Val {
    if pairp(items).is_none() {
        stk
    } else if (pairp(head(items)) &&
        al_truthy(&(xa_proper_list_p(head(items)))) &&
        (xa_list_len(head(items)) >= 2)) {
        xa_ref_ctr_scan_rec(tail(items), cons(cons(head(reverse(head(items))), None), stk))
    } else {
        xa_ref_ctr_scan_rec(tail(items), stk)
    }
}

/// Collects, as a lookup set, every generated `__xa_ref_all_<kind>` loop name the worklist `stk` of rewritten forms
/// mentions outside quoted data.
pub fn xa_ref_ctr_used(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if pairp(head(stk)) {
        let x = head(stk);
        if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
            xa_ref_ctr_used(tail(stk), acc)
        } else {
            xa_ref_ctr_used(cons(head(x), cons(tail(x), tail(stk))), acc)
        }
    } else if (symbolp(head(stk)) &&
        (!head(stk).is_none()) &&
        al_truthy(&(xa_ref_prefix_p(head(stk).to_string(), "__xa_ref_all_")))) {
        xa_ref_ctr_used(tail(stk), xa_avl_put(head(stk).to_string(), true, acc))
    } else {
        xa_ref_ctr_used(tail(stk), acc)
    }
}

/// Generated all-elements loop of one container kind: tail recursive, element reads through the shadow-proof
/// `__xa_b_` builtins (a `pvec` through the private stdlib readers `xa-pvec-len` / `xa-pvec-ref`, which no user
/// definition may replace, read inside the top-level helper so no local binding can shadow them either), and a map
/// checks each key and value test that is present.
pub fn xa_ref_ctr_helper(nm: Val) -> Val {
    if (nm == "__xa_ref_all_list") {
        vec![
            sym("def-"),
            sym("__xa_ref_all_list"),
            vec![sym("xs"), sym("f")],
            vec![
                sym("if"),
                vec![sym("__xa_b_pairp"), sym("xs")],
                vec![
                    sym("if"),
                    vec![sym("__xa_b_funcall"), sym("f"), vec![sym("__xa_b_car"), sym("xs")]],
                    vec![sym("__xa_ref_all_list"), vec![sym("__xa_b_cdr"), sym("xs")], sym("f")],
                    None
                ],
                true
            ]
        ]
    } else if (nm == "__xa_ref_all_vec") {
        vec![
            sym("def-"),
            sym("__xa_ref_all_vec"),
            vec![sym("v"), sym("f"), sym("i"), sym("n")],
            vec![
                sym("if"),
                vec![sym("__xa_b_fx<"), sym("i"), sym("n")],
                vec![
                    sym("if"),
                    vec![sym("__xa_b_funcall"), sym("f"), vec![sym("__xa_b_at"), sym("v"), sym("i")]],
                    vec![sym("__xa_ref_all_vec"), sym("v"), sym("f"), vec![sym("__xa_b_fx+"), sym("i"), 1], sym("n")],
                    None
                ],
                true
            ]
        ]
    } else if (nm == "__xa_ref_all_pvec") {
        vec![
            sym("def-"),
            sym("__xa_ref_all_pvec"),
            vec![sym("v"), sym("f")],
            vec![sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), 0, vec![sym("xa-pvec-len"), sym("v")]]
        ]
    } else if (nm == "__xa_ref_all_pvec_l") {
        vec![
            sym("def-"),
            sym("__xa_ref_all_pvec_l"),
            vec![sym("v"), sym("f"), sym("i"), sym("n")],
            vec![
                sym("if"),
                vec![sym("__xa_b_fx<"), sym("i"), sym("n")],
                vec![
                    sym("if"),
                    vec![sym("__xa_b_funcall"), sym("f"), vec![sym("xa-pvec-ref"), sym("v"), sym("i")]],
                    vec![sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), vec![sym("__xa_b_fx+"), sym("i"), 1], sym("n")],
                    None
                ],
                true
            ]
        ]
    } else {
        vec![
            sym("def-"),
            sym("__xa_ref_all_map"),
            vec![sym("m"), sym("ks"), sym("kf"), sym("vf")],
            vec![
                sym("if"),
                vec![sym("__xa_b_pairp"), sym("ks")],
                vec![
                    sym("if"),
                    vec![
                        sym("if"),
                        vec![sym("__xa_b_null"), sym("kf")],
                        true,
                        vec![sym("__xa_b_funcall"), sym("kf"), vec![sym("__xa_b_car"), sym("ks")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("if"),
                            vec![sym("__xa_b_null"), sym("vf")],
                            true,
                            vec![
                                sym("__xa_b_funcall"),
                                sym("vf"),
                                vec![sym("__xa_b_map-get"), sym("m"), vec![sym("__xa_b_car"), sym("ks")]]
                            ]
                        ],
                        vec![sym("__xa_ref_all_map"), sym("m"), vec![sym("__xa_b_cdr"), sym("ks")], sym("kf"), sym("vf")],
                        None
                    ],
                    None
                ],
                true
            ]
        ]
    }
}

/// True when the unit already defines `nm` at top level (a second desugaring run over its own output).
pub fn xa_ref_defines_p(forms: Val, nm: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) &&
        pairp(tail(head(forms))) &&
        symbolp(nth(1, head(forms))) &&
        ((nth(1, head(forms))).to_string() == nm)) {
        true
    } else {
        xa_ref_defines_p(tail(forms), nm)
    }
}

/// Appends the generated loop of every container kind the rewritten unit references and does not define yet.
pub fn xa_ref_ctr_add_helpers(forms: Val) -> Val {
    let used = xa_ref_ctr_used(forms, None);
    if used.is_none() {
        forms
    } else {
        xa_append_fast(
            forms,
            xa_ref_ctr_helpers_for(vec![
                "__xa_ref_all_list",
                "__xa_ref_all_vec",
                "__xa_ref_all_pvec",
                "__xa_ref_all_pvec_l",
                "__xa_ref_all_map"
            ], used, forms, None)
        )
    }
}

/// Helper definitions for the used, not yet defined loop names of `nms`.
pub fn xa_ref_ctr_helpers_for(nms: Val, used: Val, forms: Val, acc: Val) -> Val {
    if nms.is_none() {
        reverse(acc)
    } else if (((!(xa_sb_has_p(head(nms), used)).is_none()) ||
            ((head(nms) == "__xa_ref_all_pvec_l") && (!(xa_sb_has_p("__xa_ref_all_pvec", used)).is_none()))) &&
        (xa_ref_defines_p(forms, head(nms))).is_none()) {
        xa_ref_ctr_helpers_for(tail(nms), used, forms, cons(xa_ref_ctr_helper(head(nms)), acc))
    } else {
        xa_ref_ctr_helpers_for(tail(nms), used, forms, acc)
    }
}

/// Value variable of a generated write check; reserved, so user code can neither bind nor capture it.
pub fn xa_ref_wr_var() -> Val {
    sym("__xa_rv")
}

/// Container parts `(kind key-type elem-type)` a declared binder type denotes, peeling `(? ...)` and following
/// container-alias chains; nil when the type is no container.
pub fn xa_ref_wr_parts(rawt: Val, rtab: Val, tnames: Val) -> Val {
    xa_ref_ctr_parts(xa_ref_ctab_final(rawt, rtab, 0), tnames)
}

/// Name a `let` / `let*` binding, `lambda` parameter or `bind` variable entry introduces (`x`, `(x T)`, `(x init)`,
/// `((x T) init)`), with its declared type when the entry carries one: `(name . type-or-nil)`, or nil.
pub fn xa_ref_wr_bnd(b: Val, let_p: Val) -> Val {
    if (symbolp(b) && (!b.is_none())) {
        cons(b, None)
    } else if pairp(b).is_none() {
        None
    } else if (pairp(head(b)) && symbolp(head(head(b))) && pairp(tail(head(b)))) {
        cons(head(head(b)), nth(1, head(b)))
    } else if (symbolp(head(b)) && al_truthy(&(let_p))) {
        cons(head(b), None)
    } else if (symbolp(head(b)) && pairp(tail(b))) {
        cons(head(b), nth(1, b))
    } else if symbolp(head(b)) {
        cons(head(b), None)
    } else {
        None
    }
}

/// Extends the write-check scope with one binder: a typed binder records its declared type, an untyped one
/// shadows any outer tracked binder of the same name.
pub fn xa_ref_wr_env_add(env: Val, nb: Val) -> Val {
    if (nb.is_none() || head(nb).is_none()) {
        env
    } else {
        xa_avl_put(xa_ref_low(head(nb)), (if tail(nb).is_none() { " ?sh" } else { tail(nb) }), env)
    }
}

/// Receiver a write or alias names, seen through `(progn ... last)` wrappers: the symbol or the original form.
pub fn xa_ref_wr_recv(c: Val) -> Val {
    if (pairp(c) &&
        symbolp(head(c)) &&
        (xa_ref_low(head(c)) == "progn") &&
        pairp(tail(c)) &&
        al_truthy(&(xa_proper_list_p(c)))) {
        xa_ref_wr_recv(head(reverse(c)))
    } else {
        c
    }
}

/// One `let` binding `(nm init)` as a scope entry: an untyped binding whose initializer names a tracked binder of
/// `oenv` (directly or through `progn`) inherits that binder's declared type, so `(let ((ys xs)) ...)` keeps the
/// write check; every other entry goes through `xa-ref-wr-bnd`.
pub fn xa_ref_wr_let_bnd(b: Val, oenv: Val) -> Val {
    let init = if (pairp(b) && symbolp(head(b)) && pairp(tail(b)) && tail(tail(b)).is_none()) {
        xa_ref_wr_recv(nth(1, b))
    } else {
        None
    };
    let ty = if (symbolp(init) && (!init.is_none())) {
        xa_sb_get_val(xa_ref_low(init), oenv)
    } else {
        None
    };
    if (ty.is_none() || (ty == " ?sh")) {
        xa_ref_wr_bnd(b, true)
    } else {
        cons(head(b), ty)
    }
}

/// Extends `env` with every binding of a parallel `let` list, initializers read in the outer scope `oenv`.
pub fn xa_ref_wr_env_lets(env: Val, bs: Val, oenv: Val) -> Val {
    if pairp(bs).is_none() {
        env
    } else {
        xa_ref_wr_env_lets(xa_ref_wr_env_add(env, xa_ref_wr_let_bnd(head(bs), oenv)), tail(bs), oenv)
    }
}

/// Extends the scope with every entry of a binding or parameter list.
pub fn xa_ref_wr_env_adds(env: Val, bs: Val, let_p: Val) -> Val {
    if pairp(bs).is_none() {
        env
    } else {
        xa_ref_wr_env_adds(xa_ref_wr_env_add(env, xa_ref_wr_bnd(head(bs), let_p)), tail(bs), let_p)
    }
}

/// Shadows every symbol of a pattern (a `match` / `recv-match` clause head or a loop spec): conservative, since
/// a pattern binds names in shapes this pass does not model.
pub fn xa_ref_wr_env_shadow(stk: Val, env: Val) -> Val {
    if stk.is_none() {
        env
    } else if pairp(head(stk)) {
        xa_ref_wr_env_shadow(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), env)
    } else if (symbolp(head(stk)) && (!head(stk).is_none())) {
        xa_ref_wr_env_shadow(tail(stk), xa_avl_put(xa_ref_low(head(stk)), " ?sh", env))
    } else {
        xa_ref_wr_env_shadow(tail(stk), env)
    }
}

/// Plan items walking every element of `xs` as an expression under `env` (an improper tail stays verbatim).
pub fn xa_ref_wr_items(xs: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xa_rev_prepend(acc, vec![cons(sym("tail"), xs)])
    } else {
        xa_ref_wr_items(tail(xs), env, cons(vec![sym("e"), head(xs), env], acc))
    }
}

/// Plan items of a parallel `let` binding list: each initializer under the outer scope.
pub fn xa_ref_wr_let_items(bs: Val, env: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else if pairp(bs).is_none() {
        xa_rev_prepend(acc, vec![cons(sym("tail"), bs)])
    } else if (pairp(head(bs)) && al_truthy(&(xa_proper_list_p(head(bs)))) && (xa_list_len(head(bs)) == 2)) {
        xa_ref_wr_let_items(tail(bs), env, cons(
            vec![sym("s"), vec![cons(sym("r"), head(head(bs))), vec![sym("e"), nth(1, head(bs)), env]]],
            acc
        ))
    } else {
        xa_ref_wr_let_items(tail(bs), env, cons(cons(sym("r"), head(bs)), acc))
    }
}

/// Plan items of a sequential `let*` binding list: each initializer under the scope its predecessors extend;
/// returns `(items . body-env)`.
pub fn xa_ref_wr_letstar_items(bs: Val, env: Val, acc: Val) -> Val {
    if bs.is_none() {
        cons(reverse(acc), env)
    } else if pairp(bs).is_none() {
        cons(xa_rev_prepend(acc, vec![cons(sym("tail"), bs)]), env)
    } else if (pairp(head(bs)) && al_truthy(&(xa_proper_list_p(head(bs)))) && (xa_list_len(head(bs)) == 2)) {
        xa_ref_wr_letstar_items(tail(bs), xa_ref_wr_env_add(env, xa_ref_wr_let_bnd(head(bs), env)), cons(
            vec![sym("s"), vec![cons(sym("r"), head(head(bs))), vec![sym("e"), nth(1, head(bs)), env]]],
            acc
        ))
    } else {
        xa_ref_wr_letstar_items(tail(bs), xa_ref_wr_env_add(env, xa_ref_wr_bnd(head(bs), true)), cons(cons(sym("r"), head(bs)), acc))
    }
}

/// Plan items of `match` / `case` / `recv-match` clauses: a clause head stays verbatim and its body is walked,
/// under a scope where every pattern symbol is shadowed when `pat-p`.
pub fn xa_ref_wr_clause_items(cls: Val, env: Val, pat_p: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xa_rev_prepend(acc, vec![cons(sym("tail"), cls)])
    } else if (pairp(head(cls)) && al_truthy(&(xa_proper_list_p(head(cls))))) {
        let cenv = (if al_truthy(&(pat_p)) { xa_ref_wr_env_shadow(vec![head(head(cls))], env) } else { env });
        xa_ref_wr_clause_items(tail(cls), env, pat_p, cons(
            vec![sym("s"), cons(cons(sym("r"), head(head(cls))), xa_ref_wr_items(tail(head(cls)), cenv, None))],
            acc
        ))
    } else {
        xa_ref_wr_clause_items(tail(cls), env, pat_p, cons(cons(sym("r"), head(cls)), acc))
    }
}

/// Plan items of `cond` clauses: every element of a clause (test and body) is walked as an expression, but the
/// clause list itself is never a call, so `(cond (vec-set xs 0 0) ...)` is not mistaken for a write.
pub fn xa_ref_wr_cond_items(cls: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xa_rev_prepend(acc, vec![cons(sym("tail"), cls)])
    } else if pairp(head(cls)) {
        xa_ref_wr_cond_items(tail(cls), env, cons(vec![sym("s"), xa_ref_wr_items(head(cls), env, None)], acc))
    } else {
        xa_ref_wr_cond_items(tail(cls), env, cons(cons(sym("r"), head(cls)), acc))
    }
}

/// Plan items of a `lambda`: parameters and an optional `-> T` stay verbatim, the body is walked under the
/// parameters' scope (a typed refined-container parameter is tracked).
pub fn xa_ref_wr_lam_items(x: Val, env: Val) -> Val {
    let benv = xa_ref_wr_env_adds(env, nth(1, x), None);
    let rest = tail(tail(x));
    let arrow = (
        pairp(rest) &&
        (symbolp(head(rest)) && ((xa_ref_low(head(rest)) == "->") && pairp(tail(rest))))
    );
    cons(
        cons(sym("r"), head(x)),
        cons(
            cons(sym("r"), nth(1, x)),
            if al_truthy(&(arrow)) {
                cons(
                    cons(sym("r"), head(rest)),
                    cons(cons(sym("r"), nth(1, rest)), xa_ref_wr_items(tail(tail(rest)), benv, None))
                )
            } else {
                xa_ref_wr_items(rest, benv, None)
            }
        )
    )
}

/// Plan of the binding forms (`let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`) for the write-check walk.
pub fn xa_ref_wr_plan_bind(x: Val, hs: Val, env: Val) -> Val {
    if (hs == "lambda") {
        xa_ref_wr_lam_items(x, env)
    } else if al_truthy(&(xa_str_in(hs, "let", "par-let"))) {
        cons(
            cons(sym("r"), head(x)),
            cons(
                vec![sym("s"), xa_ref_wr_let_items(nth(1, x), env, None)],
                xa_ref_wr_items(tail(tail(x)), xa_ref_wr_env_lets(env, nth(1, x), env), None)
            )
        )
    } else if (hs == "let*") {
        let r = xa_ref_wr_letstar_items(nth(1, x), env, None);
        cons(
            cons(sym("r"), head(x)),
            cons(vec![sym("s"), head(r)], xa_ref_wr_items(tail(tail(x)), tail(r), None))
        )
    } else {
        cons(
            cons(sym("r"), head(x)),
            cons(
                cons(sym("r"), nth(1, x)),
                cons(
                    vec![sym("e"), nth(2, x), env],
                    xa_ref_wr_items(tail(tail(tail(x))), xa_ref_wr_env_adds(env, nth(1, x), None), None)
                )
            )
        )
    }
}

/// Plan items of one pair node: how each element is rebuilt (`r` verbatim, `e` walked under a scope, `s` a nested
/// list of items, `tail` an improper tail). Quoted data is never walked; binding forms extend the scope.
pub fn xa_ref_wr_plan(x: Val, env: Val) -> Val {
    let hs = (if symbolp(head(x)) { xa_ref_low(head(x)) } else { "" });
    if xa_proper_list_p(x).is_none() {
        xa_ref_wr_items(x, env, None)
    } else if al_truthy(&(xa_str_in(hs, "quote", "quasiquote"))) {
        None
    } else if (al_truthy(&(xa_str_in(hs, "let", "let*", "par-let", "lambda"))) &&
        pairp(tail(x)) &&
        pairp(tail(tail(x)))) {
        xa_ref_wr_plan_bind(x, hs, env)
    } else if (al_truthy(&(xa_str_in(hs, "bind", "mv-let"))) && (xa_list_len(x) >= 3)) {
        xa_ref_wr_plan_bind(x, hs, env)
    } else if (al_truthy(&(xa_str_in(hs, "match", "case"))) && pairp(tail(x))) {
        cons(
            cons(sym("r"), head(x)),
            cons(
                vec![sym("e"), nth(1, x), env],
                xa_ref_wr_clause_items(tail(tail(x)), env, (hs == "match"), None)
            )
        )
    } else if (hs == "recv-match") {
        cons(cons(sym("r"), head(x)), xa_ref_wr_clause_items(tail(x), env, true, None))
    } else if (hs == "cond") {
        cons(cons(sym("r"), head(x)), xa_ref_wr_cond_items(tail(x), env, None))
    } else if (al_truthy(&(xa_str_in(hs, "for", "dolist", "dotimes", "do"))) && pairp(tail(x))) {
        let benv = xa_ref_wr_env_shadow(vec![nth(1, x)], env);
        cons(
            cons(sym("r"), head(x)),
            cons(cons(sym("r"), nth(1, x)), xa_ref_wr_items(tail(tail(x)), benv, None))
        )
    } else {
        xa_ref_wr_items(x, env, None)
    }
}

/// Wraps a written element `expr` in the `__xa_contract_check` marker testing it against `etype` (lowered to an
/// active check under `--check-contracts`, to `expr` itself otherwise); unchanged when `etype` is unrefined.
pub fn xa_ref_wr_wrap(expr: Val, etype: Val, cx: Val, hs: Val, nm: Val) -> Val {
    let p = if etype.is_none() {
        None
    } else {
        xa_ref_type_pred(etype, xa_ref_wr_var(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx))
    };
    if p.is_none() {
        expr
    } else {
        vec![
            sym("__xa_contract_check"),
            expr,
            xa_ref_wr_var(),
            tail(p),
            concat("Contract violation: ", concat(hs, concat(" element written into ", concat(nm.to_string(), " failed refinement check"))))
        ]
    }
}

/// Rewrites one rebuilt write `(vec-set c i v)`, `(put c k v)`, `(map-put m k v)`, `(pvec-set c i v)`,
/// `(pvec-push c v)` or `(map-merge m other)`, also called through `(funcall vec-set ...)`, whose container is a
/// binder in scope with a refined-element container type, so the written key and element are checked; every other
/// node is returned unchanged. A write through any other receiver expression is checked at the next refined boundary.
pub fn xa_ref_wr_fix(node: Val, env: Val, cx: Val) -> Val {
    let hs = (if (pairp(node) && symbolp(head(node))) { xa_ref_low(head(node)) } else { "" });
    if ((hs == "funcall") &&
        pairp(tail(node)) &&
        symbolp(nth(1, node)) &&
        (!(nth(1, node)).is_none()) &&
        (xa_sb_get_val("funcall", env)).is_none()) {
        cons(head(node), xa_ref_wr_fix_direct(tail(node), env, cx))
    } else {
        xa_ref_wr_fix_direct(node, env, cx)
    }
}

/// `xa-ref-wr-fix` of a direct call node (also the callee-and-arguments tail of `(funcall vec-set ...)`): the
/// container is a refined binder in scope, named directly or through `progn` (and an untyped `let` alias of one,
/// see `xa-ref-wr-let-bnd`). `(map-merge m other)` into a refined map checks every key and value of `other`.
pub fn xa_ref_wr_fix_direct(node: Val, env: Val, cx: Val) -> Val {
    let hs = (if (pairp(node) && symbolp(head(node))) { xa_ref_low(head(node)) } else { "" });
    let n = if al_truthy(&(xa_str_in(hs, "vec-set", "put", "map-put", "pvec-set", "pvec-push", "map-merge"))) {
        xa_list_len(node)
    } else {
        0
    };
    let c = (if (n > 2) { nth(1, node) } else { None });
    let rc = xa_ref_wr_recv(c);
    let ty = if (symbolp(rc) && (!rc.is_none()) && (xa_sb_get_val(hs, env)).is_none()) {
        xa_sb_get_val(xa_ref_low(rc), env)
    } else {
        None
    };
    let parts = if (ty.is_none() || (ty == " ?sh")) {
        None
    } else {
        xa_ref_wr_parts(ty, nth(0, cx), nth(1, cx))
    };
    let kind = (if parts.is_none() { "" } else { nth(0, parts) });
    if ((n == 4) && (kind == "vec") && al_truthy(&(xa_str_in(hs, "vec-set", "put")))) {
        vec![head(node), c, nth(2, node), xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)]
    } else if ((n == 4) && (kind == "map") && al_truthy(&(xa_str_in(hs, "put", "map-put")))) {
        vec![
            head(node),
            c,
            xa_ref_wr_wrap(nth(2, node), nth(1, parts), cx, hs, rc),
            xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)
        ]
    } else if ((n == 4) && (kind == "pvec") && (hs == "pvec-set")) {
        vec![head(node), c, nth(2, node), xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)]
    } else if ((n == 3) && (kind == "pvec") && (hs == "pvec-push")) {
        vec![head(node), c, xa_ref_wr_wrap(nth(2, node), nth(2, parts), cx, hs, rc)]
    } else if ((n == 3) && (kind == "map") && (hs == "map-merge")) {
        vec![head(node), c, xa_ref_wr_wrap_all(nth(2, node), parts, cx, hs, rc)]
    } else {
        node
    }
}

/// Wraps a whole merged-in map `expr` in a `__xa_contract_check` of the refined map's all-entries predicate.
pub fn xa_ref_wr_wrap_all(expr: Val, parts: Val, cx: Val, hs: Val, nm: Val) -> Val {
    let p = xa_ref_ctr_pred(parts, xa_ref_wr_var(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx));
    if p.is_none() {
        expr
    } else {
        vec![
            sym("__xa_contract_check"),
            expr,
            xa_ref_wr_var(),
            p,
            concat("Contract violation: ", concat(hs, concat(" entries merged into ", concat(nm.to_string(), " failed refinement check"))))
        ]
    }
}

/// Starts walking expression `x` under scope `env`: a leaf or quoted datum is a finished value, a pair pushes a
/// node frame `(n items acc env tail)` holding its rebuild plan.
pub fn xa_ref_wr_eval(x: Val, env: Val, cx: Val, kstk: Val) -> Val {
    if pairp(x).is_none() {
        xa_ref_wr_cont(x, cx, kstk)
    } else if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
        xa_ref_wr_cont(x, cx, kstk)
    } else {
        xa_ref_wr_step(cx, cons(vec![sym("n"), xa_ref_wr_plan(x, env), None, env, None], kstk))
    }
}

/// Advances the top frame by one plan item; a finished node frame is rebuilt and passed through
/// `xa-ref-wr-fix`, a finished nested list frame is rebuilt as is.
pub fn xa_ref_wr_step(cx: Val, kstk: Val) -> Val {
    let fr = head(kstk);
    let items = nth(1, fr);
    let acc = nth(2, fr);
    let rem = tail(kstk);
    if items.is_none() {
        let v = xa_rev_prepend(acc, nth(4, fr));
        xa_ref_wr_cont((if al_eq(head(fr), sym("n")) { xa_ref_wr_fix(v, nth(3, fr), cx) } else { v }), cx, rem)
    } else {
        let it = head(items);
        let nfr = vec![head(fr), tail(items), acc, nth(3, fr), nth(4, fr)];
        if al_eq(head(it), sym("r")) {
            xa_ref_wr_step(cx, cons(vec![head(fr), tail(items), cons(tail(it), acc), nth(3, fr), nth(4, fr)], rem))
        } else if al_eq(head(it), sym("tail")) {
            xa_ref_wr_step(cx, cons(vec![head(fr), tail(items), acc, nth(3, fr), tail(it)], rem))
        } else if al_eq(head(it), sym("s")) {
            xa_ref_wr_step(cx, cons(vec![sym("s"), nth(1, it), None, None, None], cons(nfr, rem)))
        } else {
            xa_ref_wr_eval(nth(1, it), nth(2, it), cx, cons(nfr, rem))
        }
    }
}

/// Hands a finished value to the frame below it (or returns it when the stack is empty).
pub fn xa_ref_wr_cont(v: Val, cx: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        v
    } else {
        let fr = head(kstk);
        xa_ref_wr_step(cx, cons(vec![head(fr), nth(1, fr), cons(v, nth(2, fr)), nth(3, fr), nth(4, fr)], tail(kstk)))
    }
}

/// True when a definition's parameters declare a container type, the cheap gate for the write-check walk.
pub fn xa_ref_wr_any_ctr_p(ps: Val, rtab: Val, tnames: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        (!(xa_ref_wr_parts(nth(1, head(ps)), rtab, tnames)).is_none())) {
        true
    } else {
        xa_ref_wr_any_ctr_p(tail(ps), rtab, tnames)
    }
}

/// True when a body mentions a lambda or typed binder that may declare a container (a cheap textual gate: any
/// `lambda`, `let`, `let*`, `par-let`, `bind` or `mv-let` head outside quoted data).
pub fn xa_ref_wr_binders_p(stk: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 200000)) {
        (n > 200000)
    } else if pairp(head(stk)) {
        let x = head(stk);
        if (symbolp(head(x)) && al_truthy(&(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote")))) {
            xa_ref_wr_binders_p(tail(stk), (n + 1))
        } else if (symbolp(head(x)) &&
            al_truthy(&(xa_str_in(xa_ref_low(head(x)), "lambda", "let", "let*", "par-let", "bind", "mv-let")))) {
            true
        } else {
            xa_ref_wr_binders_p(cons(head(x), cons(tail(x), tail(stk))), (n + 1))
        }
    } else {
        xa_ref_wr_binders_p(tail(stk), (n + 1))
    }
}

/// Write-check walk of one definition body (a list of forms) under the scope of its raw parameter list `ps`.
pub fn xa_ref_wr_body(body: Val, ps: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val) -> Val {
    if ((xa_ref_wr_any_ctr_p(ps, rtab, tnames)).is_none() &&
        (xa_ref_wr_binders_p(vec![body], 0)).is_none()) {
        body
    } else {
        xa_ref_wr_eval(body, xa_ref_wr_env_adds(None, ps, None), vec![rtab, tnames, tpset, ctx], None)
    }
}

/// Node budget of one serialized refinement mark, so a hostile interface record cannot make validation loop.
pub fn xa_ref_mark_lim() -> Val {
    4096
}

/// True when the worklist `stk` holds no symbol in the reserved `__xa_` namespace and fits the node budget.
pub fn xa_ref_mark_clean_p(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else if (n > xa_ref_mark_lim()) {
        None
    } else if pairp(head(stk)) {
        xa_ref_mark_clean_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1))
    } else if (symbolp(head(stk)) &&
        (!head(stk).is_none()) &&
        al_truthy(&(xa_ref_prefix_p(xa_ref_low(head(stk)), "__xa_")))) {
        None
    } else {
        xa_ref_mark_clean_p(tail(stk), (n + 1))
    }
}

/// Fails closed on a malformed refinement mark of foreign alias `nm`.
pub fn xa_ref_mark_err(nm: Val) -> Val {
    panic!("{}", concat("Type error: malformed refinement predicate in __xa_type_meta record for ", nm));
}

/// Validates one serialized chain level `(binder pred ...)` of foreign alias `nm` exactly as a local refined alias
/// is validated (binder shape, predicate grammar, free variables, and the frontend's internal-op scan).
pub fn xa_ref_chk_level(lv: Val, nm: Val) -> Val {
    if (if pairp(lv) {
        if al_truthy(&(xa_proper_list_p(lv))) {
            if (xa_list_len(lv) >= 2) {
                if al_truthy(&(xa_ref_binder_sym_p(head(lv)))) {
                    xa_ref_preds_shape_p(tail(lv))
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
    }).is_none() {
        xa_ref_mark_err(nm)
    } else {
        let _fv = xa_ref_fv_chk_preds(tail(lv), head(lv), concat("type ", nm));
        let _fe = xa_fe_scan_forms_opts(tail(lv), None);
        true
    }
}

/// Validates every chain level of a `(refine lv ...)` mark.
pub fn xa_ref_chk_levels(lvs: Val, nm: Val) -> Val {
    if lvs.is_none() {
        true
    } else if pairp(lvs).is_none() {
        xa_ref_mark_err(nm)
    } else {
        let _l = xa_ref_chk_level(head(lvs), nm);
        xa_ref_chk_levels(tail(lvs), nm)
    }
}

/// Validates slot 5 of a foreign `__xa_type_meta`: `(refine lv ...)` (a refined alias with its base-first chain
/// levels) or `(ctr T)` (a container alias whose raw target carries element refinements); returns the mark.
pub fn xa_ref_chk_mark(nm: Val, mark: Val) -> Val {
    if (if pairp(mark) {
        if al_truthy(&(xa_proper_list_p(mark))) {
            (if pairp(tail(mark)) { xa_ref_mark_clean_p(vec![mark], 0) } else { None })
        } else {
            None
        }
    } else {
        None
    }).is_none() {
        xa_ref_mark_err(nm)
    } else if (symbolp(head(mark)) && (xa_ref_low(head(mark)) == "refine")) {
        let _c = xa_ref_chk_levels(tail(mark), nm);
        mark
    } else if (symbolp(head(mark)) &&
        (xa_ref_low(head(mark)) == "ctr") &&
        tail(tail(mark)).is_none() &&
        al_truthy(&(xa_ref_mark_top_type_p(nth(1, mark))))) {
        let _t = xa_ref_chk_type_mark(vec![nth(1, mark)], nm, 0);
        mark
    } else {
        xa_ref_mark_err(nm)
    }
}

/// True for the top of a `(ctr T)` mark: a container, a nullable `(? container)` or `(? Name)`, or a record form.
pub fn xa_ref_mark_top_type_p(x: Val) -> Val {
    let uw = xa_ref_unwrap_opt(x, 0);
    let t0 = head(uw);
    al_or(
        xa_rec_type_p(t0),
        || (
            ((tail(uw) > 0) && (symbolp(t0) && ((!t0.is_none()) && (!(al_eq(t0, true)))))) ||
            ((!(xa_ref_ctr_parts(t0, None)).is_none()) && (!(head(xa_ref_ctr_parts(t0, None)) == "uniq")))
        )
    )
}

/// Validates every type node of a `(ctr T)` mark: names, length indices, containers (never unique), `(? T)`,
/// record forms and inline refinement specs, each spec's predicates checked like a `(refine ...)` level.
pub fn xa_ref_chk_type_mark(stk: Val, nm: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (n > xa_ref_mark_lim()) {
            xa_ref_mark_err(nm)
        } else if (symbolp(x) || al_truthy(&(xa_ref_len_idx_p(x)))) {
            xa_ref_chk_type_mark(rem, nm, (n + 1))
        } else if (if pairp(x) { xa_proper_list_p(x) } else { None }).is_none() {
            xa_ref_mark_err(nm)
        } else if (!(xa_ref_ctr_parts(x, None)).is_none()) {
            if (head(xa_ref_ctr_parts(x, None)) == "uniq") {
                xa_ref_mark_err(nm)
            } else {
                xa_ref_chk_type_mark(xa_append_fast(tail(x), rem), nm, (n + 1))
            }
        } else if ((xa_list_len(x) == 2) && al_truthy(&(xa_rec_sym_is_p(head(x), "?")))) {
            xa_ref_chk_type_mark(cons(nth(1, x), rem), nm, (n + 1))
        } else if al_truthy(&(xa_rec_type_p(x))) {
            xa_ref_chk_type_mark(xa_rec_ref_scan_items(tail(x), rem), nm, (n + 1))
        } else if (xa_ref_spec_kind(x, None, None) == 2) {
            let _l = xa_ref_chk_level(cons(nth(1, x), tail(tail(x))), nm);
            xa_ref_chk_type_mark(cons(head(x), rem), nm, (n + 1))
        } else {
            xa_ref_mark_err(nm)
        }
    }
}

/// Shallow shape of a slot-5 refinement mark, the interface-reader check (`xa-ta-valid-meta-p`); the full
/// validation runs when a unit's refinement pass seeds itself from the record (`xa-ref-chk-mark`).
pub fn xa_ref_mark_shape_p(mark: Val) -> Val {
    if pairp(mark) {
        if al_truthy(&(xa_proper_list_p(mark))) {
            if symbolp(head(mark)) {
                (if pairp(tail(mark)) { xa_str_in(xa_ref_low(head(mark)), "refine", "ctr") } else { None })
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

/// Raw foreign alias tables `(alias-table . container-table)` read from the sibling interface metas `ifm`: every
/// `__xa_type_meta` maps to `(own-levels . target)` (own levels from a validated `(refine ...)` mark, else nil), and a
/// validated `(ctr T)` mark maps the alias to its raw container target.
pub fn xa_ref_foreign_raw(ifm: Val, at: Val, ct: Val) -> Val {
    if pairp(ifm).is_none() {
        cons(at, ct)
    } else {
        let m = head(ifm);
        if (pairp(m) &&
            symbolp(head(m)) &&
            (xa_ref_low(head(m)) == "__xa_type_meta") &&
            al_truthy(&(xa_proper_list_p(m))) &&
            (xa_list_len(m) >= 5) &&
            stringp(nth(1, m))) {
            let nm = string_downcase(nth(1, m));
            let mark = if ((xa_list_len(m) == 6) && pairp(nth(5, m))) {
                xa_ref_chk_mark(nm, nth(5, m))
            } else {
                None
            };
            let refp = ((!mark.is_none()) && (xa_ref_low(head(mark)) == "refine"));
            let at1 = xa_avl_put(nm, cons((if al_truthy(&(refp)) { tail(mark) } else { None }), nth(4, m)), at);
            let ctgt = (if al_truthy(&(refp)) { None } else { (if (!mark.is_none()) { nth(1, mark) } else { xa_ref_plain_ctr_target(nth(4, m)) }) });
            xa_ref_foreign_raw(tail(ifm), at1, (if ctgt.is_none() { ct } else { xa_avl_put(nm, ctgt, ct) }))
        } else {
            xa_ref_foreign_raw(tail(ifm), at, ct)
        }
    }
}

/// Container-alias table target an UNMARKED foreign alias contributes: its target when it is an alias name, a
/// nullable, container or record form carrying no inline refinement spec (an interface written before a sibling's
/// refined element alias was known keeps that name, so the importer still resolves it); else nil.
pub fn xa_ref_plain_ctr_target(tgt: Val) -> Val {
    if (symbolp(tgt) && (!tgt.is_none()) && (!(al_eq(tgt, true)))) {
        tgt
    } else if (xa_ref_mark_top_type_p(tgt).is_none() ||
        al_truthy(&(xa_ref_ctr_scan_p(tgt))) ||
        al_truthy(&(xa_rec_ref_scan_p(tgt)))) {
        None
    } else if (xa_ref_mark_clean_p(vec![tgt], 0)).is_none() {
        None
    } else {
        tgt
    }
}

/// Base-first refinement levels of foreign alias `nm`: its own serialized levels after those of the foreign alias
/// its target names, followed through plain and refined foreign aliases alike (an interface written before its
/// siblings were known keeps a chained base unexpanded); a cycle stops the walk for the alias validator to reject.
pub fn xa_ref_foreign_resolve(nm: Val, at: Val, seen: Val, acc: Val) -> Val {
    let e = xa_sb_get_val(nm, at);
    if (e.is_none() || (!(xa_sb_has_p(nm, seen)).is_none())) {
        acc
    } else {
        let acc1 = xa_append_fast(head(e), acc);
        let tg = tail(e);
        if (symbolp(tg) && (!tg.is_none())) {
            xa_ref_foreign_resolve(xa_ref_low(tg), at, xa_avl_put(nm, true, seen), acc1)
        } else {
            acc1
        }
    }
}

/// Resolved foreign levels table over every name of the raw alias table, keeping the refined ones.
pub fn xa_ref_foreign_levels(names: Val, at: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let lvs = xa_ref_foreign_resolve(head(names), at, None, None);
        xa_ref_foreign_levels(tail(names), at, (if lvs.is_none() { acc } else { xa_avl_put(head(names), lvs, acc) }))
    }
}

/// Foreign refinement tables `(levels-table . container-table)` seeded from the sibling interface metas `ifm`,
/// validating every serialized mark; nil tables when no sibling publishes a refinement.
pub fn xa_ref_foreign_tabs(ifm: Val, lt: Val, ct: Val) -> Val {
    let raw = xa_ref_foreign_raw(ifm, None, ct);
    let at = head(raw);
    cons(
        (if at.is_none() { lt } else { xa_ref_foreign_levels(xa_avl_keys_stk(vec![at], None), at, lt) }),
        tail(raw)
    )
}

/// Copies every foreign alias's levels into the resolved table unless the unit resolved that name itself.
pub fn xa_ref_add_foreign(names: Val, lt: Val, rtab: Val) -> Val {
    if names.is_none() {
        rtab
    } else {
        xa_ref_add_foreign(tail(names), lt, if (xa_sb_has_p(head(names), rtab)).is_none() {
            xa_avl_put(head(names), xa_sb_get_val(head(names), lt), rtab)
        } else {
            rtab
        })
    }
}

/// Foreign container-alias table entries (every non-record target of the foreign table `ct`).
pub fn xa_ref_foreign_ctr_aliases(ct: Val, tnames: Val) -> Val {
    xa_ref_foreign_split(xa_avl_keys_stk(vec![ct], None), ct, None, tnames, None)
}

/// Record alias table seeded with the record-form targets of the foreign table `ct`.
pub fn xa_ref_foreign_rec_aliases(ct: Val, ratab: Val) -> Val {
    xa_ref_foreign_split(xa_avl_keys_stk(vec![ct], None), ct, true, None, ratab)
}

/// Worker of the two foreign splits: copies the record-form targets when `rec-p`, every other accepted target
/// otherwise, keeping an entry the unit already declares.
pub fn xa_ref_foreign_split(names: Val, ct: Val, rec_p: Val, tnames: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let tg = xa_sb_get_val(head(names), ct);
        let isrec = xa_rec_type_p(tg);
        let take = if (xa_sb_has_p(head(names), acc)).is_none() {
            if al_truthy(&(rec_p)) {
                isrec
            } else {
                (if isrec.is_none() { xa_ref_talias_target_p(tg, tnames) } else { None })
            }
        } else {
            None
        };
        xa_ref_foreign_split(tail(names), ct, rec_p, tnames, (if al_truthy(&(take)) { xa_avl_put(head(names), tg, acc) } else { acc }))
    }
}

/// Builds `(rtab tnames)` for a unit seeded with the foreign tables `ft`: local refined aliases (a local alias whose
/// chain reaches a foreign refined alias inherits its levels), foreign refined aliases, record aliases, and local
/// plus foreign container aliases.
pub fn xa_ref_build_tabs(forms: Val, ft: Val) -> Val {
    let tnames = xa_ref_collect_tnames(forms, None);
    let col = xa_ref_collect_refs(forms, tnames, None, None, None);
    let lt = head(ft);
    let tab = (if lt.is_none() { nth(0, col) } else { xa_avl_put(" ?foreign", lt, nth(0, col)) });
    let rtab00 = xa_ref_resolve_all(nth(2, col), tab, nth(1, col), None);
    let rtab0 = if lt.is_none() {
        rtab00
    } else {
        xa_ref_add_foreign(xa_avl_keys_stk(vec![lt], None), lt, rtab00)
    };
    let ratab = xa_ref_foreign_rec_aliases(tail(ft), xa_rec_collect_aliases(forms, None));
    let ctab0 = xa_ref_collect_ctr_aliases(forms, tnames, xa_ref_foreign_ctr_aliases(tail(ft), tnames));
    let ctab = if ctab0.is_none() {
        None
    } else {
        xa_ref_ctr_prune(xa_avl_keys_stk(vec![ctab0], None), ctab0, None)
    };
    let rtab1 = (if ratab.is_none() { rtab0 } else { xa_avl_put(" ?recalias", ratab, rtab0) });
    let rtab = (if ctab.is_none() { rtab1 } else { xa_avl_put(" ?ctralias", ctab, rtab1) });
    let _self = xa_ref_chk_no_self(nth(2, col), rtab);
    let _tfv = xa_ref_fv_chk_type_forms(forms, tnames);
    vec![rtab, tnames]
}

/// Runs the free-variable check over the inline refinement specs nested inside every compound `(type Name T)` target
/// (container elements, `(? ...)`, record fields): an alias is expanded at every use site, so such a predicate may
/// name only its own binder and functions, exactly like a top-level refined alias.
pub fn xa_ref_fv_chk_type_forms(forms: Val, tnames: Val) -> Val {
    if forms.is_none() {
        true
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (xa_ref_low(head(head(forms))) == "type") &&
        al_truthy(&(xa_proper_list_p(head(forms)))) &&
        (xa_list_len(head(forms)) == 3) &&
        pairp(nth(2, head(forms))) &&
        (!(xa_ref_spec_kind(nth(2, head(forms)), tnames, None) == 2))) {
        let _c = xa_ref_fv_chk_type(vec![nth(2, head(forms))], tnames, concat("type ", (nth(1, head(forms))).to_string()), 0);
        xa_ref_fv_chk_type_forms(tail(forms), tnames)
    } else {
        xa_ref_fv_chk_type_forms(tail(forms), tnames)
    }
}

/// Worklist worker of `xa-ref-fv-chk-type-forms` over one target's type nodes, bounded by a node budget.
pub fn xa_ref_fv_chk_type(stk: Val, tnames: Val, ctx: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 4096)) {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (if pairp(x) { xa_proper_list_p(x) } else { None }).is_none() {
            xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))
        } else if (!(xa_ref_ctr_parts(x, tnames)).is_none()) {
            xa_ref_fv_chk_type(xa_append_fast(tail(x), rem), tnames, ctx, (n + 1))
        } else if ((xa_list_len(x) == 2) && al_truthy(&(xa_rec_sym_is_p(head(x), "?")))) {
            xa_ref_fv_chk_type(cons(nth(1, x), rem), tnames, ctx, (n + 1))
        } else if al_truthy(&(xa_rec_type_p(x))) {
            xa_ref_fv_chk_type(xa_rec_ref_scan_items(tail(x), rem), tnames, ctx, (n + 1))
        } else if (xa_ref_spec_kind(x, tnames, None) == 2) {
            let _f = xa_ref_fv_chk_preds(tail(tail(x)), nth(1, x), ctx);
            xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))
        } else {
            xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))
        }
    }
}

/// Slot-5 mark the unit publishes for its own alias `nm`: `(refine lv ...)` when it resolves to refinement levels
/// (refined, chained, or a plain alias of a refined one), `(ctr T)` with `T` the raw container (or `(? container)`)
/// a container-alias chain ends at, or the raw record form of a record alias, when it carries a refinement; else nil.
pub fn xa_ref_own_mark(nm: Val, rtab: Val, tnames: Val) -> Val {
    let lvs = xa_sb_get_val(nm, rtab);
    let ctgt = xa_sb_get_val(nm, xa_sb_get_val(" ?ctralias", rtab));
    let cfin = (if ctgt.is_none() { None } else { xa_ref_ctr_final_form(ctgt, rtab) });
    let rtgt = xa_rec_refine_target(string_to_symbol(nm), xa_sb_get_val(" ?recalias", rtab));
    if (!lvs.is_none()) {
        cons(sym("refine"), lvs)
    } else if ((!cfin.is_none()) &&
        (!(head(xa_ref_ctr_parts(head(xa_ref_unwrap_opt(cfin, 0)), tnames)) == "uniq")) &&
        (!(xa_ref_type_pred(cfin, sym("__xa_re"), rtab, tnames, None, concat("type ", nm))).is_none())) {
        vec![sym("ctr"), cfin]
    } else if ((!rtgt.is_none()) &&
        (!(xa_rec_refine_pred(
            rtgt,
            sym("__xa_re"),
            rtab,
            tnames,
            None,
            concat("type ", nm),
            xa_sb_get_val(" ?recalias", rtab)
        )).is_none())) {
        vec![sym("ctr"), rtgt]
    } else {
        None
    }
}

/// Raw form a container-alias chain ends at, keeping one `(? ...)` wrapper when any link is nullable: the container
/// form, `(? container)` or `(? Name)` (a nullable refined alias) a `(ctr T)` mark publishes, or nil otherwise.
pub fn xa_ref_ctr_final_form(tgt: Val, rtab: Val) -> Val {
    let fin = xa_ref_ctab_final(tgt, rtab, 0);
    let opt = xa_ref_ctab_opt_p(tgt, rtab, 0);
    if (al_truthy(&(opt)) && symbolp(fin) && (!fin.is_none())) {
        vec![sym("?"), fin]
    } else if (xa_ref_ctr_parts(fin, None)).is_none() {
        None
    } else if al_truthy(&(opt)) {
        vec![sym("?"), fin]
    } else {
        fin
    }
}

/// True when some link of a container-alias chain from `t0` is a nullable `(? ...)`.
pub fn xa_ref_ctab_opt_p(t0: Val, rtab: Val, n: Val) -> Val {
    if (n > 32) {
        None
    } else if (tail(xa_ref_unwrap_opt(t0, 0)) > 0) {
        true
    } else if (symbolp(t0) && (!t0.is_none())) {
        let tgt = xa_sb_get_val(xa_ref_low(t0), xa_sb_get_val(" ?ctralias", rtab));
        if tgt.is_none() {
            None
        } else {
            xa_ref_ctab_opt_p(tgt, rtab, (n + 1))
        }
    } else {
        None
    }
}

/// Marks of the unit's own `(type Name ...)` aliases as a table name -> mark, read from the RAW forms (the
/// desugaring rewrites refined aliases into plain ones) under the foreign tables of `ifm`.
pub fn xa_ref_export_marks(forms0: Val, ifm: Val) -> Val {
    let ft = xa_ref_foreign_tabs(ifm, None, None);
    if (head(ft).is_none() &&
        tail(ft).is_none() &&
        xa_ref_needs_top_p(forms0).is_none() &&
        (xa_ref_collect_ctr_aliases(forms0, None, None)).is_none()) {
        None
    } else {
        let bt = xa_ref_build_tabs(forms0, ft);
        xa_ref_export_loop(forms0, nth(0, bt), nth(1, bt), None)
    }
}

/// Worker of `xa-ref-export-marks`.
pub fn xa_ref_export_loop(forms: Val, rtab: Val, tnames: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xa_ref_low(head(f)) == "type") &&
            al_truthy(&(xa_proper_list_p(f))) &&
            (xa_list_len(f) == 3)) {
            let nm = string_downcase(nth(0, xa_parse_type_hdr(nth(1, f), "Type error")));
            let mk = xa_ref_own_mark(nm, rtab, tnames);
            xa_ref_export_loop(tail(forms), rtab, tnames, (if mk.is_none() { acc } else { xa_avl_put(nm, mk, acc) }))
        } else {
            xa_ref_export_loop(tail(forms), rtab, tnames, acc)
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
/// returning `(params . guards)`. The reserved element binder of a generated element-check lambda is kept as is:
/// its predicate is the lambda's whole body already.
pub fn xa_ref_lam_params(ps: Val, rtab: Val, tnames: Val, pacc: Val, gacc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(pacc), reverse(gacc))
    } else if pairp(ps).is_none() {
        cons(xa_rev_prepend(pacc, ps), reverse(gacc))
    } else if (pairp(head(ps)) && al_eq(head(head(ps)), xa_ref_el_var())) {
        xa_ref_lam_params(tail(ps), rtab, tnames, cons(head(ps), pacc), gacc)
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
/// reads, it accepts the two-element `(T pred)` form a `def` return already accepts (`T` a refined alias, a
/// container alias or a refined container), so
/// `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
/// both. The inline predicate names its value `result`, exactly as on a `def`.
pub fn xa_ref_lam_ret_pred(rawret: Val, rtab: Val, tnames: Val) -> Val {
    let r = xa_ref_type_pred(rawret, sym("__xa_lrr"), rtab, tnames, None, "lambda");
    if (!r.is_none()) {
        r
    } else if (if pairp(rawret) {
        if al_truthy(&(xa_proper_list_p(rawret))) {
            ((xa_list_len(rawret) == 2) && (!head(rawret).is_none()))
        } else {
            None
        }
    } else {
        None
    }).is_none() {
        None
    } else {
        let r2 = xa_ref_type_pred(head(rawret), sym("__xa_lrr"), rtab, tnames, None, "lambda");
        if r2.is_none() {
            None
        } else {
            cons(
                head(r2),
                xa_ref_conj(tail(r2), xa_ref_bind_pred(nth(1, rawret), sym("result"), sym("__xa_lrr")))
            )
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

/// True when `ty` could be a refinement spec `(Base b pred ...)` (never false-negative: matches every form for which
/// `xa-ref-spec-kind` returns 1 or 2, while rejecting plain compound types like `(map K V)`, `(pair A B)` and `(fn ...)`).
pub fn xa_ref_spec_maybe_p(ty: Val) -> Val {
    if pairp(ty) {
        if al_truthy(&(xa_proper_list_p(ty))) {
            if (xa_list_len(ty) >= 3) {
                if symbolp(head(ty)) {
                    if (!head(ty).is_none()) {
                        if al_truthy(&({
                                let s = xa_ref_low(head(ty));
                                ((s.len() > 0) && ((!(al_at(s, 0) == 33)) && xa_ref_param_head_p(s).is_none()))
                            })) {
                            xa_ref_preds_shape_p(tail(tail(ty)))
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

/// Explicit-stack check: true when any type on `stk` may hold an inline refinement spec (directly, inside `values`,
/// `?`, `or`, a record field or a container element). Conservatively returns `t` if the node budget is exceeded.
pub fn xa_ref_ty_refined_loop(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > 4096) {
        true
    } else {
        let ty = head(stk);
        let rem = tail(stk);
        if (!(pairp(ty) && al_truthy(&(xa_proper_list_p(ty))))) {
            xa_ref_ty_refined_loop(rem, (n + 1))
        } else if al_truthy(&(xa_ref_spec_maybe_p(ty))) {
            true
        } else if (symbolp(head(ty)) && al_truthy(&(xa_str_in(xa_ref_low(head(ty)), "values", "or", "?")))) {
            xa_ref_ty_refined_loop(xa_append_fast(tail(ty), rem), (n + 1))
        } else if (al_truthy(&(xa_rec_ref_scan_p(ty))) || al_truthy(&(xa_ref_ctr_scan_p(ty)))) {
            true
        } else {
            xa_ref_ty_refined_loop(rem, (n + 1))
        }
    }
}

/// True when raw type `ty` may hold an inline refinement spec at any depth.
pub fn xa_ref_ty_refined_p(ty: Val) -> Val {
    (if pairp(ty) { xa_ref_ty_refined_loop(vec![ty], 0) } else { None })
}

/// True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
/// without refined aliases still need the pass.
pub fn xa_ref_binders_refined_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        al_truthy(&(xa_ref_ty_refined_p(nth(1, head(ps)))))) {
        true
    } else {
        xa_ref_binders_refined_p(tail(ps))
    }
}

/// True when a `lambda` parameter list carries refinement syntax: a nested inline spec on a binder type or an
/// inline predicate written directly on the binder (`(x Port (> x 1023))`, `(x i64 strict)`).
pub fn xa_ref_lam_binders_need_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) &&
        al_truthy(&(xa_proper_list_p(head(ps)))) &&
        (xa_list_len(head(ps)) == 3) &&
        symbolp(head(head(ps)))) {
        true
    } else if al_truthy(&(xa_ref_binders_refined_p(vec![head(ps)]))) {
        true
    } else {
        xa_ref_lam_binders_need_p(tail(ps))
    }
}

/// Shape view of a `lambda` parameter list for the pre-macro check: an inline predicate written directly on a
/// binder (`(x T pred)`) is dropped so the binder is checked like `(x T)`; the refinement pass rewrites the
/// predicate into the lambda's always-on entry check later. Every other entry, and an improper tail, is kept.
pub fn xa_ref_lam_strip_preds(ps: Val) -> Val {
    xa_ref_lam_strip_loop(ps, None)
}

/// Worker of `xa-ref-lam-strip-preds`.
pub fn xa_ref_lam_strip_loop(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xa_rev_prepend(acc, ps)
    } else if (pairp(head(ps)) &&
        al_truthy(&(xa_proper_list_p(head(ps)))) &&
        (xa_list_len(head(ps)) == 3) &&
        symbolp(head(head(ps)))) {
        xa_ref_lam_strip_loop(tail(ps), cons(vec![head(head(ps)), nth(1, head(ps))], acc))
    } else {
        xa_ref_lam_strip_loop(tail(ps), cons(head(ps), acc))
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
    (if al_truthy(&(nth(0, sig))) { xa_ref_ty_refined_p(nth(1, sig)) } else { None })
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
                al_truthy(&(xa_ref_ty_refined_p(nth(2, f))))) {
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

/// True when a `let` / `let*` / `par-let` binding list has a typed binder `((x T) init)` whose type nests an inline
/// refinement spec (directly, in a record field or in a container element).
pub fn xa_ref_let_bnds_refined_p(bs: Val) -> Val {
    if pairp(bs).is_none() {
        None
    } else if (pairp(head(bs)) &&
        al_truthy(&(xa_proper_list_p(head(bs)))) &&
        (xa_list_len(head(bs)) == 2) &&
        pairp(head(head(bs))) &&
        symbolp(head(head(head(bs)))) &&
        al_truthy(&(xa_ref_binders_refined_p(vec![head(head(bs))])))) {
        true
    } else {
        xa_ref_let_bnds_refined_p(tail(bs))
    }
}

/// True when string `s` contains an ASCII uppercase letter from index `i` onward.
pub fn xa_ref_has_upper_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let c = al_at(s, i);
        ((c >= 65) && (c <= 90))
    })) {
        true
    } else {
        xa_ref_has_upper_p(s, al_wrap((i + 1)), n)
    }
}

/// Classifies a form head symbol for `xa-ref-lam-refined-p` without allocating on common lowercase symbols:
/// 1 quote/quasiquote, 2 lambda, 3 let/let*/par-let, 4 bind/mv-let, 0 other.
pub fn xa_ref_lam_head_kind(c: Val) -> Val {
    if (c.is_none() || (!symbolp(c))) {
        0
    } else if (al_eq(c, sym("quote")) || al_eq(c, sym("quasiquote"))) {
        1
    } else if al_eq(c, sym("lambda")) {
        2
    } else if (al_eq(c, sym("let")) || al_eq(c, sym("let*")) || al_eq(c, sym("par-let"))) {
        3
    } else if (al_eq(c, sym("bind")) || al_eq(c, sym("mv-let"))) {
        4
    } else {
        let s = c.to_string();
        let n = s.len();
        if ((n >= 3) && (n <= 10) && al_truthy(&(xa_ref_has_upper_p(s, 0, n)))) {
            let hs = string_downcase(s);
            if al_truthy(&(xa_str_in(hs, "quote", "quasiquote"))) {
                1
            } else if (hs == "lambda") {
                2
            } else if al_truthy(&(xa_str_in(hs, "let", "let*", "par-let"))) {
                3
            } else if al_truthy(&(xa_str_in(hs, "bind", "mv-let"))) {
                4
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Pushes every compound element (and improper pair tail) of list spine `xs` onto `rem`, never treating spine tails
/// as form heads.
pub fn xa_ref_lam_push_spine(xs: Val, rem: Val) -> Val {
    if xs.is_none() {
        rem
    } else if (!pairp(xs)) {
        rem
    } else if pairp(head(xs)) {
        xa_ref_lam_push_spine(tail(xs), cons(head(xs), rem))
    } else {
        xa_ref_lam_push_spine(tail(xs), rem)
    }
}

/// True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
/// return, or some typed `let` / `bind` binder carries one. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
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
        let hk = xa_ref_lam_head_kind(head(x));
        if (hk == 1) {
            xa_ref_lam_refined_p(rem)
        } else if ((hk == 2) &&
            pairp(tail(x)) &&
            pairp(tail(tail(x))) &&
            al_truthy(&(xa_ref_lam_plist_p(nth(1, x)))) &&
            (al_truthy(&(xa_ref_lam_binders_need_p(nth(1, x)))) ||
                al_truthy(&(xa_ref_ret_refined_p(tail(tail(x))))))) {
            true
        } else if ((hk == 3) &&
            pairp(tail(x)) &&
            pairp(tail(tail(x))) &&
            al_truthy(&(xa_ref_let_bnds_refined_p(nth(1, x))))) {
            true
        } else if ((hk == 4) &&
            pairp(tail(x)) &&
            pairp(tail(tail(x))) &&
            pairp(tail(tail(tail(x)))) &&
            al_truthy(&(xa_ref_binders_refined_p(nth(1, x))))) {
            true
        } else {
            let rem1 = xa_ref_lam_push_spine(tail(x), rem);
            xa_ref_lam_refined_p((if pairp(head(x)) { cons(head(x), rem1) } else { rem1 }))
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
    let wbody = xa_ref_wr_body(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx);
    let body = (if (al_truthy(&(isvals)) && (!tail(vr).is_none())) { xa_append_fast(tail(vr), wbody) } else { (if al_truthy(&(refined)) { cons(vec![sym("ensures"), nth(1, nr)], wbody) } else { wbody }) });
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
    xa_ref_desugar_if(forms, None)
}

/// `xa-ref-desugar` seeded with the sibling interface metas `ifm`, so an alias refined in another compilation unit
/// keeps its predicate here; a unit with foreign refinement marks always runs the pass, which also validates them.
pub fn xa_ref_desugar_if(forms: Val, ifm: Val) -> Val {
    let ft = xa_ref_foreign_tabs(ifm, None, None);
    if (head(ft).is_none() && tail(ft).is_none() && xa_ref_needs_p(forms).is_none()) {
        forms
    } else {
        let bt = xa_ref_build_tabs(forms, ft);
        let top = xa_ref_rw_top(forms, nth(0, bt), nth(1, bt), None);
        xa_mpat_ref_mark(
            xa_ref_ctr_add_helpers(xa_ref_rw_lams(top, nth(0, bt), nth(1, bt), None)),
            nth(0, bt)
        )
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

/// Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` or `__xa_contract_check` marker.
pub fn xa_ref_has_assert_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if pairp(head(stk)).is_none() {
        xa_ref_has_assert_p(tail(stk))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        let hd = head(x);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("quasiquote"))) {
            xa_ref_has_assert_p(rem)
        } else if (al_eq(hd, sym("__xa_contract_assert")) || al_eq(hd, sym("__xa_contract_check"))) {
            true
        } else if (symbolp(hd) && (!hd.is_none()) && (xa_ref_lam_head_kind(hd) == 1)) {
            xa_ref_has_assert_p(rem)
        } else {
            let rem1 = xa_ref_lam_push_spine(tail(x), rem);
            xa_ref_has_assert_p((if pairp(hd) { cons(hd, rem1) } else { rem1 }))
        }
    }
}

/// Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
/// `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise, and
/// every `__xa_contract_check` write-check marker through `xa-ref-lower-check`.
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
            let out = (if (symbolp(head(node)) &&
                (head(node).to_string() == "__xa_contract_assert") &&
                pairp(tail(node)) &&
                pairp(tail(tail(node)))) { if al_truthy(&(check_p)) {
                vec![sym("if"), nth(1, node), None, vec![sym("__xa_contract_fail"), nth(2, node)]]
            } else {
                None
            } } else { (if (symbolp(head(node)) &&
                (head(node).to_string() == "__xa_contract_check") &&
                al_truthy(&(xa_proper_list_p(node))) &&
                (xa_list_len(node) == 5)) { xa_ref_lower_check(node, check_p) } else { node }) });
            xa_ref_lower_assert_cont(out, check_p, rem)
        }
    }
}

/// Lowers one `(__xa_contract_check expr var pred msg)` write-check marker: under `--check-contracts` the value is
/// bound once to `var` and returned only when `pred` holds, otherwise the marker erases to `expr` itself.
pub fn xa_ref_lower_check(node: Val, check_p: Val) -> Val {
    if al_truthy(&(check_p)) {
        vec![
            sym("let"),
            vec![vec![nth(2, node), nth(1, node)]],
            vec![sym("if"), nth(3, node), nth(2, node), vec![sym("__xa_contract_fail"), nth(4, node)]]
        ]
    } else {
        nth(1, node)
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

