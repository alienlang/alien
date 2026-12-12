// [Alien pure view (rust) | 95 fns, 0 structs | 16 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Lowercase method names of the `(trait ...)` forms in a module body, as an AVL set.
pub fn xa_mod_own_trait_methods(body: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        acc
    } else {
        xa_mod_own_trait_methods(tail(body), if (xa_mpm_head(head(body)) == "trait") {
            xa_mpm_put_syms(xa_mod_spec_heads(xa_list_tail_safe(head(body), 2), None, None), acc)
        } else {
            acc
        })
    }
}

/// Method names a trait body declares: a signature names itself by its head, a default method by the name after
/// `def`, while a `:super` keyword and the supertrait spec that follows it name no method at all.
pub fn xa_mod_spec_heads(ms: Val, skip: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else {
        let x = head(ms);
        let kw = if symbolp(x) {
            (if (!x.is_none()) { xa_mod_kw_name_p(x.to_string()) } else { None })
        } else {
            None
        };
        let nm = (if (al_truthy(&(skip)) || al_truthy(&(kw))) { None } else { xa_mod_trait_elem_name(x) });
        xa_mod_spec_heads(tail(ms), kw, (if nm.is_none() { acc } else { cons(nm, acc) }))
    }
}

/// Method name of one trait body element, or nil when it declares none.
pub fn xa_mod_trait_elem_name(x: Val) -> Val {
    if pairp(x).is_none() {
        None
    } else if symbolp(head(x)).is_none() {
        None
    } else if al_truthy(&(xa_str_in(string_downcase(head(x).to_string()), "def", "def-", "defun", "defun-local"))) {
        xa_def_hdr_name(xa_list_nth_safe(x, 1))
    } else if (string_find(head(x).to_string(), "/", 0) >= 0) {
        None
    } else {
        head(x)
    }
}

/// Whether a symbol name is a keyword (`:super`).
pub fn xa_mod_kw_name_p(s: Val) -> Val {
    (
        (s.len() > 1) &&
        ((&s[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ":")
    )
}

/// Tail of `x` after `n` elements, or nil when the structure runs out (improper lists included).
pub fn xa_list_tail_safe(x: Val, n: Val) -> Val {
    if pairp(x).is_none() {
        None
    } else if (n <= 0) {
        x
    } else {
        xa_list_tail_safe(tail(x), (n - 1))
    }
}

/// Element `n` of `x`, or nil when `x` is shorter or improper.
pub fn xa_list_nth_safe(x: Val, n: Val) -> Val {
    let tl = xa_list_tail_safe(x, n);
    if pairp(tl) {
        head(tl)
    } else {
        None
    }
}

/// Adds the lowercase names a `let`-style binding list binds to `bnd`, typed binders `((name T) init)` included.
pub fn xa_mod_uses_bind_names(bs: Val, bnd: Val) -> Val {
    if pairp(bs).is_none() {
        bnd
    } else {
        xa_mod_uses_bind_names(tail(bs), xa_mod_uses_bind_one(xa_mod_uses_bind_name(head(bs)), bnd))
    }
}

/// The name one binding pair binds, plain `(name init)` or typed `((name T) init)`, or nil.
pub fn xa_mod_uses_bind_name(b: Val) -> Val {
    if pairp(b).is_none() {
        None
    } else {
        let h = head(b);
        if (symbolp(h) && (!h.is_none())) {
            h
        } else if (pairp(h) && symbolp(head(h)) && (!head(h).is_none())) {
            head(h)
        } else {
            None
        }
    }
}

/// Adds one binder name to `bnd`.
pub fn xa_mod_uses_bind_one(nm: Val, bnd: Val) -> Val {
    if nm.is_none() {
        bnd
    } else {
        xa_avl_put(string_downcase(nm.to_string()), true, bnd)
    }
}

/// Adds every lowercase symbol of a parameter list or match pattern to `bnd`.
pub fn xa_mod_uses_pat_names(stk: Val, bnd: Val) -> Val {
    if stk.is_none() {
        bnd
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (symbolp(x) && (!x.is_none())) {
            xa_mod_uses_pat_names(rem, xa_avl_put(string_downcase(x.to_string()), true, bnd))
        } else if pairp(x) {
            xa_mod_uses_pat_names(cons(head(x), cons(tail(x), rem)), bnd)
        } else {
            xa_mod_uses_pat_names(rem, bnd)
        }
    }
}

/// Pushes each element of `xs` onto the call-head work stack under binder set `bnd`.
pub fn xa_mod_uses_push(xs: Val, bnd: Val, stk: Val) -> Val {
    if pairp(xs).is_none() {
        stk
    } else {
        xa_mod_uses_push(tail(xs), bnd, cons(cons(head(xs), bnd), stk))
    }
}

/// Pushes each clause body of a `match` (`patp`: under the pattern's variables, never its constructor head) or of a
/// `case` (its keys are data, and bind nothing).
pub fn xa_mod_uses_clauses(cs: Val, bnd: Val, patp: Val, stk: Val) -> Val {
    if pairp(cs).is_none() {
        stk
    } else {
        xa_mod_uses_clauses(tail(cs), bnd, patp, {
            let c = head(cs);
            if pairp(c).is_none() {
                stk
            } else {
                xa_mod_uses_push(xa_list_tail_safe(c, 1), (if al_truthy(&(patp)) { xa_mod_uses_pat_names(xa_mod_pat_vars(head(c)), bnd) } else { bnd }), (if al_truthy(&(patp)) { xa_mod_uses_push(xa_mpat_dflt_exprs(head(c)), bnd, stk) } else { stk }))
            }
        })
    }
}

/// The variable positions of a match pattern: every element but a constructor head, which names a data variant.
pub fn xa_mod_pat_vars(p: Val) -> Val {
    if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) {
        xa_list_tail_safe(p, 1)
    } else {
        vec![p]
    }
}

/// Lowercase names called in head position by the work stack's expressions, as an AVL set. Lexically bound names
/// (parameters, `let` / `bind` / `lambda` / `match` binders) and quoted data never count: only a call of a free name
/// can be captured by a module-scope binding of that name. Threading steps (`->>`, `->`) name functions in argument
/// position, and `quasiquote` templates are code wherever they unquote, so both are scanned.
pub fn xa_mod_uses_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let it = head(stk);
        let x = head(it);
        let bnd = tail(it);
        let rem = tail(stk);
        let hn = (if pairp(x) { xa_mpm_head(x) } else { "" });
        if pairp(x).is_none() {
            xa_mod_uses_loop(rem, acc)
        } else if al_truthy(&(xa_str_in(hn, "quote", "__xa_vec_lit"))) {
            xa_mod_uses_loop(rem, acc)
        } else if (hn == "quasiquote") {
            xa_mod_uses_loop(xa_mod_uses_push(xa_chk_push_qq_unq_raw(vec![cons(xa_list_nth_safe(x, 1), 0)], None), bnd, rem), acc)
        } else if al_truthy(&(xa_str_in(hn, "let", "let*", "par-let"))) {
            xa_mod_uses_loop(xa_mod_uses_let(x, hn, bnd, rem), acc)
        } else if al_truthy(&(xa_str_in(hn, "lambda", "bind", "mv-let"))) {
            xa_mod_uses_loop(xa_mod_uses_push(xa_list_tail_safe(x, (if (hn == "lambda") { 2 } else { 3 })), xa_mod_uses_pat_names(vec![xa_list_nth_safe(x, 1)], bnd), (if (hn == "lambda") { rem } else { xa_mod_uses_push(vec![xa_list_nth_safe(x, 2)], bnd, rem) })), acc)
        } else if al_truthy(&(xa_str_in(hn, "match", "recv-match"))) {
            xa_mod_uses_loop(xa_mod_uses_clauses(xa_list_tail_safe(x, 2), bnd, true, xa_mod_uses_push(vec![xa_list_nth_safe(x, 1)], bnd, rem)), acc)
        } else if (hn == "case") {
            xa_mod_uses_loop(xa_mod_uses_clauses(xa_list_tail_safe(x, 2), bnd, None, xa_mod_uses_push(vec![xa_list_nth_safe(x, 1)], bnd, rem)), acc)
        } else if (hn == "cond") {
            xa_mod_uses_loop(xa_mod_uses_cond_clauses(xa_list_tail_safe(x, 1), bnd, rem), acc)
        } else if al_truthy(&(xa_str_in(hn, "->>", "->"))) {
            xa_mod_uses_loop(xa_mod_uses_steps(xa_list_tail_safe(x, 1), bnd, rem), acc)
        } else {
            let h = head(x);
            let nm = (if (symbolp(h) && (!h.is_none())) { string_downcase(h.to_string()) } else { None });
            let acc2 = if (nm.is_none() || (!(xa_sb_has_p(nm, bnd)).is_none())) {
                acc
            } else {
                xa_avl_put(nm, true, acc)
            };
            xa_mod_uses_loop(xa_mod_uses_push((if pairp(h) { x } else { xa_list_tail_safe(x, 1) }), bnd, rem), acc2)
        }
    }
}

/// Pushes a `let` family form: the body sees every binder, while a `let*` initializer sees only the binders before
/// it and a `let` or `par-let` initializer only the outer ones.
pub fn xa_mod_uses_let(x: Val, hn: Val, bnd: Val, rem: Val) -> Val {
    let bs = xa_list_nth_safe(x, 1);
    let nb = xa_mod_uses_bind_names(bs, bnd);
    xa_mod_uses_let_inits(bs, (hn == "let*"), bnd, xa_mod_uses_push(xa_list_tail_safe(x, 2), nb, rem))
}

/// Pushes each initializer of a binding list under the binders in scope for it.
pub fn xa_mod_uses_let_inits(bs: Val, seq: Val, bnd: Val, stk: Val) -> Val {
    if pairp(bs).is_none() {
        stk
    } else {
        xa_mod_uses_let_inits(tail(bs), seq, if al_truthy(&(seq)) {
            xa_mod_uses_bind_one(xa_mod_uses_bind_name(head(bs)), bnd)
        } else {
            bnd
        }, xa_mod_uses_push(xa_list_tail_safe(head(bs), 1), bnd, stk))
    }
}

/// Pushes the steps of a `->>` / `->` chain: a bare symbol step names the function the chain calls.
pub fn xa_mod_uses_steps(xs: Val, bnd: Val, stk: Val) -> Val {
    if pairp(xs).is_none() {
        stk
    } else {
        xa_mod_uses_steps(tail(xs), bnd, if (symbolp(head(xs)) && (!head(xs).is_none())) {
            cons(cons(vec![head(xs)], bnd), stk)
        } else {
            cons(cons(head(xs), bnd), stk)
        })
    }
}

/// Pushes every element of each `cond` clause: a clause is a test plus body forms, never a call.
pub fn xa_mod_uses_cond_clauses(cs: Val, bnd: Val, stk: Val) -> Val {
    if pairp(cs).is_none() {
        stk
    } else {
        xa_mod_uses_cond_clauses(tail(cs), bnd, (if pairp(head(cs)) { xa_mod_uses_push(head(cs), bnd, stk) } else { stk }))
    }
}

/// Body forms of a definition: the `-> <type>` return annotation and the effect tags that follow it name types and
/// effects, not calls, so the scanner starts after them.
pub fn xa_mod_def_body(rest: Val) -> Val {
    if pairp(rest).is_none() {
        None
    } else if (symbolp(head(rest)) && (head(rest).to_string() == "->")) {
        xa_mod_def_body(xa_list_tail_safe(rest, 2))
    } else if al_truthy(&(xa_mod_eff_form_p(head(rest)))) {
        xa_mod_def_body(tail(rest))
    } else {
        rest
    }
}

/// Whether a form is an effect tag (`!io`) or a list of them.
pub fn xa_mod_eff_form_p(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none())) {
        xa_mod_bang_name_p(x.to_string())
    } else if (pairp(x) && symbolp(head(x)) && (!head(x).is_none())) {
        xa_mod_bang_name_p(head(x).to_string())
    } else {
        None
    }
}

/// Whether a symbol name starts with `!`.
pub fn xa_mod_bang_name_p(s: Val) -> Val {
    (
        (s.len() > 1) &&
        ((&s[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "!")
    )
}

/// Adds the lowercase parameter names of a definition header's parameter list to `bnd`.
pub fn xa_mod_uses_param_names(ps: Val, bnd: Val) -> Val {
    if pairp(ps).is_none() {
        bnd
    } else {
        xa_mod_uses_param_names(tail(ps), {
            let p = head(ps);
            if (symbolp(p) && (!p.is_none())) {
                xa_avl_put(string_downcase(p.to_string()), true, bnd)
            } else if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) {
                xa_avl_put(string_downcase(head(p).to_string()), true, bnd)
            } else {
                bnd
            }
        })
    }
}

/// Call heads of one module-body form: a definition's body under its parameter names, an impl block's methods, or a
/// top-level expression. A `defmacro` body is walked raw (every symbol of a template can become a call head), and
/// declarations and `import` / `export` clauses name nothing the body calls.
pub fn xa_mod_form_uses(f: Val, acc: Val) -> Val {
    let hn = xa_mpm_head(f);
    if al_truthy(&(xa_str_in(hn, "import", "export", "type"))) {
        acc
    } else if al_truthy(&(xa_str_in(hn, "struct", "defstruct"))) {
        xa_mod_uses_loop(xa_mod_uses_specs(xa_list_tail_safe(f, 2), None, None), acc)
    } else if (hn == "data") {
        xa_mod_uses_loop(xa_mod_uses_variant_specs(xa_list_tail_safe(f, 2), None), acc)
    } else if (hn == "trait") {
        xa_mod_trait_uses(xa_list_tail_safe(f, 2), acc)
    } else if ((hn == "defmacro") && pairp(tail(f))) {
        xa_mpm_sym_set_loop(vec![xa_list_tail_safe(f, 2)], acc)
    } else if (al_truthy(&(xa_str_in(hn, "def", "def-", "defun", "defun-local"))) && pairp(tail(f))) {
        let bnd = xa_mod_uses_param_names(xa_list_nth_safe(f, 2), None);
        xa_mod_uses_loop(xa_mod_uses_push(xa_mod_def_body(xa_list_tail_safe(f, 3)), bnd, xa_mod_uses_specs(xa_list_nth_safe(f, 2), bnd, None)), acc)
    } else if ((hn == "impl") && pairp(tail(f))) {
        xa_mod_impl_uses(xa_list_tail_safe(f, 2), acc)
    } else {
        xa_mod_uses_loop(vec![cons(f, None)], acc)
    }
}

/// Pushes the refinement predicate of each `(name type pred ...)` spec: a predicate is code, a type is not.
pub fn xa_mod_uses_specs(ps: Val, bnd: Val, stk: Val) -> Val {
    if pairp(ps).is_none() {
        stk
    } else {
        xa_mod_uses_specs(tail(ps), bnd, (if pairp(head(ps)) { xa_mod_uses_push(xa_list_tail_safe(head(ps), 2), bnd, stk) } else { stk }))
    }
}

/// Pushes the refinement predicates of every variant's fields in a `data` declaration.
pub fn xa_mod_uses_variant_specs(vs: Val, stk: Val) -> Val {
    if pairp(vs).is_none() {
        stk
    } else {
        xa_mod_uses_variant_specs(tail(vs), if pairp(head(vs)) {
            xa_mod_uses_specs(xa_list_tail_safe(head(vs), 1), None, stk)
        } else {
            stk
        })
    }
}

/// Call heads of the default method bodies a trait declaration carries; its signatures declare no calls.
pub fn xa_mod_trait_uses(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else {
        xa_mod_trait_uses(tail(ms), if (pairp(head(ms)) &&
                symbolp(head(head(ms))) &&
                al_truthy(&(xa_str_in(string_downcase(head(head(ms)).to_string()), "def", "def-", "defun", "defun-local")))) {
            xa_mod_form_uses(head(ms), acc)
        } else {
            acc
        })
    }
}

/// Call heads of an impl block's method definitions.
pub fn xa_mod_impl_uses(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else {
        xa_mod_impl_uses(tail(ms), (if pairp(head(ms)) { xa_mod_form_uses(head(ms), acc) } else { acc }))
    }
}

/// Call heads of a whole module body.
pub fn xa_mod_body_uses(body: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        acc
    } else {
        xa_mod_body_uses(tail(body), xa_mod_form_uses(head(body), acc))
    }
}

/// Adds each name of `ks` the module body calls to `acc` as `name -> "<what> in module <mname>"`, skipping the
/// methods of its own traits (`own`), which shadow a top-level trait's method of the same name by design; `pfx` is
/// nil for the body's own definitions and macros or the module an unqualified import binds `ks` from.
pub fn xa_mod_scope_binds(ks: Val, own: Val, uses: Val, pfx: Val, mname: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_mod_scope_binds(tail(ks), own, uses, pfx, mname, if (al_truthy(&(xa_sb_has_p(head(ks), own))) || (xa_sb_has_p(head(ks), uses)).is_none()) {
            acc
        } else {
            xa_avl_put(
                head(ks),
                concat(if pfx.is_none() {
                    concat("the definition of ", head(ks))
                } else {
                    concat("imported ", concat(pfx, concat("/", head(ks))))
                }, concat(" in module ", mname)),
                acc
            )
        })
    }
}

/// Adds the names each unqualified `(import ...)` clause of a module body binds and calls (`:only` names, or every
/// export when there is neither `:as` nor `:only`) to `acc` through `xa-mod-scope-binds`.
pub fn xa_mod_import_binds(body: Val, modmap: Val, uses: Val, mname: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        acc
    } else {
        let f = head(body);
        let tname = if ((xa_mpm_head(f) == "import") && pairp(tail(f)) && symbolp(nth(1, f))) {
            string_downcase((nth(1, f)).to_string())
        } else {
            None
        };
        let mhit = (if tname.is_none() { None } else { xa_avl_get(tname, modmap) });
        let expmap = (if mhit.is_none() { None } else { nth(0, tail(mhit)) });
        let opts = if mhit.is_none() {
            None
        } else {
            xa_mod_parse_imp_opts(tail(tail(f)), tname, expmap, None, None, None)
        };
        let ks = if (opts.is_none() || (!(nth(0, opts)).is_none())) {
            None
        } else {
            xa_avl_keys_stk(vec![(if al_truthy(&(nth(2, opts))) { nth(1, opts) } else { expmap })], None)
        };
        xa_mod_import_binds(tail(body), modmap, uses, mname, xa_mod_scope_binds(ks, None, uses, tname, mname, acc))
    }
}

/// Every unqualified name the `(module ...)` bodies of `forms` bind and call, merged into one map
/// `name -> "<what> in module <m>"` for the trait-method capture checks.
pub fn xa_mod_scope_binds_all(forms: Val, modmap: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        let mname = if ((xa_mpm_head(f) == "module") && pairp(tail(f)) && symbolp(nth(1, f))) {
            string_downcase((nth(1, f)).to_string())
        } else {
            None
        };
        let mhit = (if mname.is_none() { None } else { xa_avl_get(mname, modmap) });
        let body = (if mhit.is_none() { None } else { tail(tail(f)) });
        let uses = (if mhit.is_none() { None } else { xa_mod_body_uses(body, None) });
        xa_mod_scope_binds_all(tail(forms), modmap, if uses.is_none() {
            acc
        } else {
            xa_mod_import_binds(body, modmap, uses, mname, xa_mod_scope_binds(xa_avl_keys_stk(vec![nth(1, tail(mhit))], None), xa_mod_own_trait_methods(body, None), uses, None, mname, acc))
        })
    }
}

/// Module-scope bindings of a unit's own modules, collected before macro expansion flattens them so every wave's
/// macro-generated top-level `(trait ...)` is checked against them too (`xa-umac-chk-scope-traits`).
pub fn xa_mod_scope_bind_map(forms: Val, ifm: Val) -> Val {
    let outer_types = xa_mod_ifm_types(ifm, None);
    let seed_mods = xa_mod_ifm_mods(ifm, None);
    let global_types = xa_mod_prescan_types(forms, outer_types);
    let global_decls = xa_mod_put_tdecls(xa_avl_keys_stk(vec![global_types], None), global_types, None);
    let mod_exptyps = xa_mod_prescan_mod_exptyps(
        forms,
        xa_mod_seed_exptyps(xa_avl_keys_stk(vec![seed_mods], None), seed_mods, None)
    );
    let col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps);
    xa_mod_scope_binds_all(forms, nth(0, col), None)
}

/// A trait method visible in a module body (a top-level trait's, or one a sibling interface seeds) may not be called
/// there under a name an unqualified binding of that body takes (a definition, a macro or an unqualified import),
/// exactly as at the top level: the binding would silently capture the call.
pub fn xa_mod_chk_scope_traits(forms: Val, ifm: Val, modmap: Val) -> Val {
    let binds = (if modmap.is_none() { None } else { xa_mod_scope_binds_all(forms, modmap, None) });
    if binds.is_none() {
        true
    } else {
        xa_umac_chk_scope_traits((if ifm.is_none() { forms } else { xa_append_fast(forms, ifm) }), binds)
    }
}

/// Rejects any top-level trait of `forms`, written or emitted by a macro wave, whose method name a module-scope
/// binding of `binds` takes and calls.
pub fn xa_umac_chk_scope_traits(forms: Val, binds: Val) -> Val {
    if binds.is_none() {
        true
    } else {
        let hit = xa_tr_macro_hit(xa_mod_trait_forms(forms, None), binds);
        if hit.is_none() {
            true
        } else {
            panic!("{}", concat("Trait error: method ", concat(head(hit), concat(" of trait ", concat(tail(hit), concat(" collides with ", tail(xa_avl_get(head(hit), binds))))))));
        }
    }
}

/// The top-level `(trait ...)` forms and seeded `__xa_trait_meta` records of `forms`, in order.
pub fn xa_mod_trait_forms(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        reverse(acc)
    } else {
        let hn = xa_mpm_head(head(forms));
        xa_mod_trait_forms(tail(forms), if al_truthy(&(xa_str_in(hn, "trait", "__xa_trait_meta", "__xa_trait_meta2"))) {
            cons(head(forms), acc)
        } else {
            acc
        })
    }
}

/// Union the unit's written module privacy with its authenticated expansion metadata; written ownership wins.
pub fn xa_mod_unit_privmap(forms: Val, ifm: Val, xme: Val) -> Val {
    let own = if al_truthy(&(xa_mod_has_forms_p(forms))) {
        tail(xa_mod_unit_iface(forms, ifm))
    } else {
        None
    };
    if xme.is_none() {
        own
    } else {
        xa_mod_priv_union(xa_avl_keys_stk(vec![xme], None), xme, own)
    }
}

/// Adds the entries of `src` that `dst` does not already own.
pub fn xa_mod_priv_union(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        xa_mod_priv_union(tail(ks), src, if (xa_avl_get(head(ks), dst)).is_none() {
            xa_avl_put(head(ks), tail(xa_avl_get(head(ks), src)), dst)
        } else {
            dst
        })
    }
}

/// Write privacy, optional vector aliases, and optional module interface metas in the authenticated XME payload.
pub fn xa_mod_privmeta_src_ex(privmap: Val, aliases: Val, mod_metas: Val) -> Val {
    if (privmap.is_none() && aliases.is_none() && mod_metas.is_none()) {
        None
    } else {
        let pm = vec![sym("quote"), xa_mod_priv_alist(xa_avl_keys_stk(vec![privmap], None), privmap, None)];
        if (!mod_metas.is_none()) {
            vec![
                sym("__xa_mod_priv_meta"),
                pm,
                vec![sym("quote"), aliases],
                vec![sym("quote"), xa_xao_mod_metas_to_entries(mod_metas, None)]
            ]
        } else if aliases.is_none() {
            vec![sym("__xa_mod_priv_meta"), pm]
        } else {
            vec![sym("__xa_mod_priv_meta"), pm, vec![sym("quote"), aliases]]
        }
    }
}

/// Write privacy and optional vector aliases only in the authenticated XME payload, never ordinary source text.
pub fn xa_mod_privmeta_src(privmap: Val, aliases: Val) -> Val {
    xa_mod_privmeta_src_ex(privmap, aliases, None)
}

/// `((name . owner) ...)` of a privacy map, in canonical key order.
pub fn xa_mod_priv_alist(ks: Val, privmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xa_mod_priv_alist(tail(ks), privmap, cons(cons(head(ks), tail(xa_avl_get(head(ks), privmap))), acc))
    }
}

/// Whether `forms` carry a top-level privacy record.
pub fn xa_mod_has_privmeta_p(forms: Val) -> Val {
    if pairp(forms).is_none() {
        None
    } else if (xa_mpm_head(head(forms)) == "__xa_mod_priv_meta") {
        true
    } else {
        xa_mod_has_privmeta_p(tail(forms))
    }
}

/// Decode authenticated XME records into `(list forms privmap mod-metas)` with shared vector identity restored.
pub fn xa_mod_xao_xme_meta(forms: Val) -> Val {
    if xa_mod_has_privmeta_p(forms).is_none() {
        vec![forms, None, None]
    } else {
        xa_mod_xao_privmeta_loop(forms, None, None, None, None)
    }
}

/// Decode the authenticated XME records, returning `(forms . privmap)` with shared vector identity restored.
pub fn xa_mod_xao_privmeta(forms: Val) -> Val {
    let r = xa_mod_xao_xme_meta(forms);
    cons(nth(0, r), nth(1, r))
}

/// Separate metadata from code before restoring aliases; ordinary compiler entry points reject the record.
pub fn xa_mod_xao_privmeta_loop(forms: Val, pm: Val, aliases: Val, mods: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        vec![xa_xme_restore_aliases(reverse(acc), aliases), pm, mods]
    } else {
        let f = head(forms);
        if (xa_mpm_head(f) == "__xa_mod_priv_meta") {
            let a = xa_list_nth_safe(f, 2);
            let m = xa_list_nth_safe(f, 3);
            let nmods = if (pairp(m) && al_eq(head(m), sym("quote"))) {
                xa_append_fast(mods, xa_xao_read_pre_mods(xa_list_nth_safe(m, 1), None))
            } else {
                mods
            };
            xa_mod_xao_privmeta_loop(tail(forms), xa_mod_priv_from_src(xa_list_nth_safe(f, 1), pm), (if (pairp(a) && al_eq(head(a), sym("quote"))) { xa_list_nth_safe(a, 1) } else { aliases }), nmods, acc)
        } else {
            xa_mod_xao_privmeta_loop(tail(forms), pm, aliases, mods, cons(f, acc))
        }
    }
}

/// Rebuilds a privacy map from the `((name . owner) ...)` alist a printed record carries; entries of any other shape
/// are ignored, and a hand-written record can only make more names private, never fewer.
pub fn xa_mod_priv_from_src(x: Val, pm: Val) -> Val {
    xa_mod_priv_put_alist((if ((xa_mpm_head(x) == "quote") && pairp(tail(x))) { xa_list_nth_safe(x, 1) } else { x }), pm)
}

/// Accumulating half of `xa-mod-priv-from-src`.
pub fn xa_mod_priv_put_alist(al: Val, pm: Val) -> Val {
    if pairp(al).is_none() {
        pm
    } else {
        xa_mod_priv_put_alist(tail(al), {
            let e = head(al);
            if (pairp(e) && stringp(head(e)) && stringp(tail(e))) {
                xa_avl_put(head(e), tail(e), pm)
            } else {
                panic!("{}", "Module error: malformed module privacy record");
            }
        })
    }
}

/// Leading `(module ...)` forms of `forms` and the forms after them: `(mods . rest)`.
pub fn xa_mpp_split(forms: Val, acc: Val) -> Val {
    if (pairp(forms) && (xa_mpm_head(head(forms)) == "module")) {
        xa_mpp_split(tail(forms), cons(head(forms), acc))
    } else {
        cons(reverse(acc), forms)
    }
}

/// True when no form of `forms` is a `(module ...)` declaration.
pub fn xa_mpp_no_mods_p(forms: Val) -> Val {
    if pairp(forms).is_none() {
        true
    } else if (xa_mpm_head(head(forms)) == "module") {
        None
    } else {
        xa_mpp_no_mods_p(tail(forms))
    }
}

/// Body forms of module `mname` without the definitions the reference expansion pruned (`mname/name` absent from
/// `rdefs`, e.g. helpers only its macros called).
pub fn xa_mpp_keep_defs(body: Val, mname: Val, rdefs: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        reverse(acc)
    } else {
        let nm = xa_umac_any_def_name(head(body));
        xa_mpp_keep_defs(tail(body), mname, rdefs, if ((!nm.is_none()) && (xa_avl_get(concat(mname, concat("/", nm)), rdefs)).is_none()) {
            acc
        } else {
            cons(head(body), acc)
        })
    }
}

/// Header clauses with the macro names of `mset` dropped from every `(export ...)`: the expansion consumed the macros.
pub fn xa_mpp_hdrs(hdrs: Val, mset: Val, acc: Val) -> Val {
    if hdrs.is_none() {
        reverse(acc)
    } else {
        let f = head(hdrs);
        xa_mpp_hdrs(tail(hdrs), mset, cons(
            if (xa_mpm_head(f) == "export") {
                cons(head(f), xa_mpp_drop_syms(tail(f), mset, None))
            } else {
                f
            },
            acc
        ))
    }
}

/// Elements of `syms` other than symbols naming a key of `mset`.
pub fn xa_mpp_drop_syms(syms: Val, mset: Val, acc: Val) -> Val {
    if pairp(syms).is_none() {
        reverse(acc)
    } else {
        xa_mpp_drop_syms(tail(syms), mset, if (symbolp(head(syms)) &&
                (!head(syms).is_none()) &&
                (!(xa_avl_get(string_downcase(head(syms).to_string()), mset)).is_none())) {
            acc
        } else {
            cons(head(syms), acc)
        })
    }
}

/// Expands a module body's own macros in isolation, as Tier 1 does (`xa-mpm-body-prep`, the waves, `xa-mpm-body-post`),
/// returning `(t . expanded-body)`, or nil when any step rejects the body.
// !caps: (!try !jit)
pub fn xa_mpp_expand_body(body: Val) -> Val {
    let pr = xa_try(
        (|| {
            xa_mpm_body_prep(body)
        })
    );
    if (!(al_at(pr, 0) == sym("ok"))) {
        None
    } else {
        let res = xa_umac_run_pass_try_mpm(
            body,
            al_at(pr, 1),
            0,
            None,
            xa_umac_total_fuel(),
            None,
            None,
            xa_mpm_sym_set_loop(vec![body], None)
        );
        if head(res).is_none() {
            None
        } else {
            let po = xa_try(
                (|| {
                    xa_mpm_body_post(head(tail(res)), tail(tail(res)))
                })
            );
            if (al_at(po, 0) == sym("ok")) {
                cons(true, al_at(po, 1))
            } else {
                None
            }
        }
    }
}

/// Module form `mf` with its own macros expanded inside its body and the definitions the reference expansion pruned
/// dropped (`xa-mpp-keep-defs`), or nil when its body cannot be expanded on its own.
// !caps: (!try !jit)
pub fn xa_mpp_module(mf: Val, rdefs: Val) -> Val {
    let sp = xa_try(
        (|| {
            xa_mpm_split_body(tail(tail(mf)), None, None)
        })
    );
    if (!(al_at(sp, 0) == sym("ok"))) {
        None
    } else {
        let hdrs = head(al_at(sp, 1));
        let body = tail(al_at(sp, 1));
        let mset = xa_mpm_macro_names(body, None);
        let eb = (if mset.is_none() { cons(true, body) } else { xa_mpp_expand_body(body) });
        if eb.is_none() {
            None
        } else {
            cons(
                sym("module"),
                cons(
                    nth(1, mf),
                    xa_append_fast(
                        xa_mpp_hdrs(hdrs, mset, None),
                        xa_mpp_keep_defs(tail(eb), string_downcase((nth(1, mf)).to_string()), rdefs, None)
                    )
                )
            )
        }
    }
}

/// `xa-mpp-module` of every leading module form, `(t . modules)`, or nil if any of them fails.
// !caps: (!try !jit)
pub fn xa_mpp_modules(mods: Val, rdefs: Val, acc: Val) -> Val {
    if mods.is_none() {
        cons(true, reverse(acc))
    } else {
        let m2 = xa_mpp_module(head(mods), rdefs);
        if m2.is_none() {
            None
        } else {
            xa_mpp_modules(tail(mods), rdefs, cons(m2, acc))
        }
    }
}

/// `(import <mod> :only ())` for each module of `mods`: canonical qualified access with no unqualified binding.
pub fn xa_mpp_imports(mods: Val, acc: Val) -> Val {
    if mods.is_none() {
        reverse(acc)
    } else {
        xa_mpp_imports(tail(mods), cons(vec![sym("import"), nth(1, head(mods)), sym(":only"), None], acc))
    }
}

/// `xs` without its first `n` elements.
pub fn xa_mpp_drop(xs: Val, n: Val) -> Val {
    if ((n <= 0) || pairp(xs).is_none()) {
        xs
    } else {
        xa_mpp_drop(tail(xs), (n - 1))
    }
}

/// Module-preserving source of `forms0` equal (up to gensym numbering) to its flattened reference expansion `ref`, or
/// nil: the leading modules stay `(module ...)` forms (own macros expanded inside, as in Tier 1), the rest comes from
/// `ref`. Flattened text loses the privacy only `__xa_mod_priv_meta` gives struct/data/trait helpers, so a Tier-2
/// cached build of it would export what the direct build keeps private; macro-free programs print the same way, so a
/// Tier-1 pre-expanded bundle and its uncached original give identical `--expand-macros` text.
// !caps: (!try !jit)
pub fn xa_mpp_source(forms0: Val, ref_: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let sp = xa_mpp_split(forms, None);
    let mods = head(sp);
    let mr = if (mods.is_none() || xa_mpp_no_mods_p(tail(sp)).is_none()) {
        None
    } else {
        xa_mpp_modules(mods, xa_mpm_def_names(ref_, None), None)
    };
    let fr = if mr.is_none() {
        None
    } else {
        xa_try(
            (|| {
                xa_mpm_flatten(tail(mr))
            })
        )
    };
    if (fr.is_none() || (!(al_at(fr, 0) == sym("ok")))) {
        None
    } else {
        let cand = xa_append_fast(
            tail(mr),
            xa_append_fast(xa_mpp_imports(mods, None), xa_mpp_drop(ref_, xa_list_len(al_at(fr, 1))))
        );
        let txt = xa_fmt_src_prog_loop(cand, None, xa_std_lparen(), xa_std_rparen());
        let chk = xa_try(
            (|| {
                let back = xa_norm_vec_lits(xa_std_parse_lisp(txt));
                if al_truthy(&(xa_umac_has_defmacro_p(back))) {
                    None
                } else {
                    xa_expand_program(back)
                }
            })
        );
        if ((al_at(chk, 0) == sym("ok")) &&
            (!(al_at(chk, 1)).is_none()) &&
            al_truthy(&(xa_mpm_alpha_eq(xa_norm_vec_lits(ref_), xa_norm_vec_lits(al_at(chk, 1)))))) {
            txt
        } else {
            None
        }
    }
}

/// The private `(name . owning-module)` a lowercase name resolves to in `privmap`, or nil. An impl helper
/// `__xat_impl_*` is as private as the trait it implements, and a specialization or check copy
/// `<mod>/<fn>__xat_<suffix>` as its template `<mod>/<fn>`, so a macro synthesizing such a name reaches nothing
/// the module keeps private.
pub fn xa_mod_priv_hit(low: Val, privmap: Val) -> Val {
    let hit = xa_avl_get(low, privmap);
    if (!hit.is_none()) {
        cons(low, tail(hit))
    } else {
        let tr = xa_tr_helper_trait(low);
        let cut = (if tr.is_none() { xa_tr_last_xat(low, 0, -1) } else { -1 });
        if (!tr.is_none()) {
            if (string_find(tr, "/", 0) < 0) {
                None
            } else {
                xa_mod_priv_hit(tr, privmap)
            }
        } else if ((cut > 0) && (string_find(low, "/", 0) >= 0)) {
            xa_mod_priv_hit((&low[0..cut] /* approximate: byte-string sub, panics off a UTF-8 boundary */), privmap)
        } else {
            None
        }
    }
}

/// Drops the `__xa_trait_meta` / impl records of traits a module keeps private, so a sibling unit never sees (or can
/// name) a trait its owner does not export. A private trait named in a public signature stays visible so that
/// signature keeps typechecking, matched by its full `<module>/<trait>` name: an unrelated public type of the same
/// base name must not republish it.
pub fn xa_xif_pub_trait_metas(metas: Val, privmap: Val, sig_types: Val, acc: Val) -> Val {
    if privmap.is_none() {
        metas
    } else if pairp(metas).is_none() {
        reverse(acc)
    } else {
        let m = head(metas);
        let nm = if (pairp(m) && pairp(tail(m)) && stringp(nth(1, m))) {
            string_downcase(nth(1, m))
        } else {
            None
        };
        let keep = (
            nm.is_none() ||
            ((xa_mod_priv_hit(nm, privmap)).is_none() || (!(xa_sb_has_p(nm, sig_types)).is_none()))
        );
        xa_xif_pub_trait_metas(tail(metas), privmap, sig_types, (if al_truthy(&(keep)) { cons(m, acc) } else { acc }))
    }
}

/// Print the canonical macro expansion for tooling, preserving module structure when possible.
// !caps: (!try !jit)
pub fn xa_expand_program_source(forms0: Val) -> Val {
    xa_expand_program_source_mode(forms0, None)
}

/// Return only the nocache marker when the expansion cannot be safely read back for compilation.
// !caps: (!try !jit)
pub fn xa_expand_program_source_cacheable(forms0: Val) -> Val {
    xa_expand_program_source_mode(forms0, true)
}

/// Share the source printer, but let tooling request text even when flattening loses privacy or vector identity.
// !caps: (!try !jit)
pub fn xa_expand_program_source_mode(forms0: Val, cacheable: Val) -> Val {
    let fp = xa_expand_program_pm(forms0, None);
    let forms = head(fp);
    if forms.is_none() {
        ""
    } else if (al_truthy(&(cacheable)) && al_truthy(&(xa_esq_loop(forms, HashMap::new())))) {
        ";; xa-nocache: shared vector literal\n"
    } else {
        let mp = xa_mpp_source(forms0, forms);
        if stringp(mp) {
            mp
        } else {
            let loses_p = xa_mod_flat_drops_privacy_p(forms, tail(fp));
            if (al_truthy(&(cacheable)) && al_truthy(&(loses_p))) {
                ";; xa-nocache: flattened module privacy\n"
            } else {
                concat((if al_truthy(&(loses_p)) { xa_mod_nocache_marker() } else { "" }), xa_fmt_src_prog_loop(forms, None, xa_std_lparen(), xa_std_rparen()))
            }
        }
    }
}

/// Whether flattening `forms` loses privacy the expansion knew: a definition keeps it as `defun-local`, but a
/// `struct`, `data`, `trait` or `impl` declaration of a module with private names expands into helpers only the
/// privacy map can mark, so text carrying one is not reusable.
pub fn xa_mod_flat_drops_privacy_p(forms: Val, privmap: Val) -> Val {
    if privmap.is_none() {
        None
    } else {
        xa_mod_flat_decl_p(forms, xa_mod_priv_owners(xa_avl_keys_stk(vec![privmap], None), privmap, None))
    }
}

/// The set of modules that own a private name.
pub fn xa_mod_priv_owners(ks: Val, privmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_mod_priv_owners(tail(ks), privmap, xa_avl_put(tail(xa_avl_get(head(ks), privmap)), true, acc))
    }
}

/// Whether any flattened declaration belongs to a module of `owners`.
pub fn xa_mod_flat_decl_p(forms: Val, owners: Val) -> Val {
    if pairp(forms).is_none() {
        None
    } else if al_truthy(&(xa_mod_decl_owner_p(head(forms), owners))) {
        true
    } else {
        xa_mod_flat_decl_p(tail(forms), owners)
    }
}

/// Whether one form declares a `struct`, `data`, `trait` or `impl` owned by a module of `owners`.
pub fn xa_mod_decl_owner_p(f: Val, owners: Val) -> Val {
    let hn = xa_mpm_head(f);
    let hdr = if al_truthy(&(xa_str_in(hn, "struct", "defstruct", "data", "trait", "impl"))) {
        xa_list_nth_safe(f, 1)
    } else {
        None
    };
    let nm0 = (if pairp(hdr) { head(hdr) } else { hdr });
    let nm = (if (symbolp(nm0) && (!nm0.is_none())) { string_downcase(nm0.to_string()) } else { None });
    let sl = (if nm.is_none() { -1 } else { xa_mod_last_slash(nm, 0, -1) });
    (
        (sl > 0) &&
        (!(xa_sb_has_p((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), owners)).is_none())
    )
}

/// Leading comment line marking printed source whose module privacy the flattening dropped: the CLI never caches it.
pub fn xa_mod_nocache_marker() -> Val {
    ";; xa-mod-flat: module privacy is not preserved in this flattened expansion; not cacheable\n"
}

/// Checks a symbol against `privmap` (through `xa-mod-priv-hit`) and raises a privacy error if referenced from
/// outside its owning module.
pub fn xa_mod_priv_fail(low: Val, privmap: Val, ownmod: Val) -> Val {
    let hit = xa_mod_priv_hit(low, privmap);
    if (hit.is_none() || ((!ownmod.is_none()) && (tail(hit) == ownmod))) {
        true
    } else {
        let nm = head(hit);
        let sl = xa_mod_last_slash(nm, 0, -1);
        let mem = if (sl < 0) {
            nm
        } else {
            (&nm[(sl + 1)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        panic!("{}", concat("Module error: symbol ", concat(mem, concat(" is not exported by module ", tail(hit)))));
    }
}

/// Program frontend expansion returning `(forms . privmap)`: the privacy map of this unit's `(module ...)` forms, or
/// the one a cached or cross-unit expansion carried in its `(__xa_mod_priv_meta ...)` record, so the caller can
/// localize the struct, data and trait helpers that `xa-prep-forms-opts` generates after this point.
// !caps: !jit
pub fn xa_expand_program_pm(forms0: Val, ifm: Val) -> Val {
    if al_truthy(&(xa_umac_has_defmacro_p(forms0))) {
        xa_expand_user_macros_pm(forms0, None, ifm)
    } else {
        let forms = xa_norm_vec_lits(forms0);
        let spm = None;
        let _chk = xa_check_no_internal_ops(forms);
        let _chkx = xa_umac_chk_no_xam_defs(forms);
        let _nchk = xa_mod_chk_nested_modimp(forms);
        let hasm = xa_mod_has_forms_p(forms);
        if hasm.is_none() {
            cons(xa_nt_desugar_forms(forms), spm)
        } else {
            let ex = xa_expand_modules_if(xa_nt_desugar_forms(forms), ifm);
            let pm = nth(1, xa_mod_find_privmeta(ex, None, None, None, None));
            cons(xa_mod_enforce_privs(ex), (if pm.is_none() { spm } else { pm }))
        }
    }
}

/// Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
// !caps: !jit
pub fn xa_expand_program_if(forms0: Val, ifm: Val) -> Val {
    head(xa_expand_program_pm(forms0, ifm))
}

/// Rejects a top-level `(trait (Name ...) ...)` that a macro wave produced (or a module macro left in a `__xa_mod_top`
/// wrapper) whose name an unqualified top-level import binds, exactly as module flattening rejects a written one.
pub fn xa_umac_chk_trait_names(forms: Val, unqual: Val) -> Val {
    if (unqual.is_none() || pairp(forms).is_none()) {
        true
    } else {
        let f0 = head(forms);
        let f = if ((xa_mpm_head(f0) == "__xa_mod_top") && pairp(tail(f0)) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let hdr = (if ((xa_mpm_head(f) == "trait") && pairp(tail(f))) { nth(1, f) } else { None });
        let tn = if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none())) {
            string_downcase(head(hdr).to_string())
        } else {
            None
        };
        let hit = (if tn.is_none() { None } else { xa_avl_get(tn, unqual) });
        if hit.is_none() {
            xa_umac_chk_trait_names(tail(forms), unqual)
        } else {
            panic!("{}", concat("Module error: top-level definition of ", concat(tn, concat(" conflicts with imported ", tail(tail(hit))))));
        }
    }
}

/// The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
/// here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64_xme(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_a64_core_fmt(forms, objid, head(u), None, tail(u), None, true)
}

/// `XAO7` sibling of `xa-compile-xao-a64-xme`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_a64_xme(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_a64_core_fmt(forms, objid, head(u), None, tail(u), true, true)
}

/// The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
/// here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64_xme(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_air_x64_core_fmt(forms, objid, head(u), None, tail(u), None, true)
}

/// `XAO7` sibling of `xa-compile-xao-air-x64-xme`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_air_x64_xme(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_air_x64_core_fmt(forms, objid, head(u), None, tail(u), true, true)
}

/// The `.xme` variant of `xa-xao-iface-with`: reads the privacy record of an authenticated macro expansion.
// !caps: (!jit !try)
pub fn xa_xao_iface_with_xme(forms0: Val, extforms: Val) -> Val {
    let _shape = if (extforms.is_none() || (pairp(extforms) && tail(extforms).is_none())) {
        true
    } else {
        panic!("{}", "Malformed XAO extforms")
    };
    let items0 = (if pairp(extforms) { head(extforms) } else { None });
    let _ok = xa_xao_chk_ifitems(items0);
    let items = xa_nte_items(items0);
    let _t18 = xa_tref_chk_items_t18(items, None, None);
    let ifm = xa_xif_pick_item_metas(items, None);
    xa_xao_iface_core(forms0, ifm, xa_xif_pick_dbase_pins(items, None), ifm.is_none(), true)
}

/// The `.xme` variant of `xa-xao-iface`: reads the privacy record of an authenticated macro expansion.
// !caps: (!jit !try)
pub fn xa_xao_iface_xme(forms0: Val) -> Val {
    xa_xao_iface_core(forms0, None, None, true, true)
}

/// Expanded source contains every vector in print order, plus a sparse list of `(use prior)` aliases for source
/// objects seen twice. Do not intern equal contents: they only select a bounded identity-lookup bucket.
pub fn xa_xme_vec_aliases(forms: Val) -> Val {
    xa_xme_alias_scan(vec![forms], HashMap::new(), 0, None)
}

/// Match the source printer's raw and normalized vector forms, including quoted and nested data.
pub fn xa_xme_vec_p(x: Val) -> Val {
    (if vecp(x) { true } else { xa_fmt_src_is_veclit_p(x) })
}

/// Return the vector's elements in source order regardless of its representation.
pub fn xa_xme_vec_elems(x: Val) -> Val {
    if vecp(x) {
        xa_xme_raw_elems(x, al_wrap((x.len() - 1)), None)
    } else {
        tail(x)
    }
}

/// Build the sequence of children without recursion on vector depth.
pub fn xa_xme_raw_elems(x: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_xme_raw_elems(x, al_wrap((i - 1)), cons(al_vec_ref(x, i), acc))
    }
}

/// Search only as far as AIR's identity bucket window, keeping the cost bounded even for identical contents.
pub fn xa_xme_alias_find(entries: Val, x: Val, fuel: Val) -> Val {
    if (entries.is_none() || (fuel == 0)) {
        None
    } else if al_eq(head(head(entries)), x) {
        tail(head(entries))
    } else {
        xa_xme_alias_find(tail(entries), x, al_wrap((fuel - 1)))
    }
}

/// Walk the syntax in the same preorder as the source printer: vector before its children, then left to right.
pub fn xa_xme_alias_scan(stk: Val, seen: Val, i: Val, aliases: Val) -> Val {
    if stk.is_none() {
        reverse(aliases)
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if al_truthy(&(xa_xme_vec_p(x))) {
            let key = xa_esq_key(x);
            let ents = seen.get(key);
            let hit = xa_xme_alias_find(ents, x, 256);
            let kids = xa_append_fast(xa_xme_vec_elems(x), rest);
            if hit.is_none() {
                xa_xme_alias_scan(kids, map_put(seen, key, cons(cons(x, i), ents)), al_wrap((i + 1)), aliases)
            } else {
                xa_xme_alias_scan(kids, seen, al_wrap((i + 1)), cons(vec![i, hit], aliases))
            }
        } else if pairp(x) {
            xa_xme_alias_scan(cons(head(x), cons(tail(x), rest)), seen, i, aliases)
        } else {
            xa_xme_alias_scan(rest, seen, i, aliases)
        }
    }
}

/// Index the sparse alias records and mark their referenced ordinals as canonical values to retain during re-read.
pub fn xa_xme_alias_index(aliases: Val, idx: Val, prev: Val) -> Val {
    if aliases.is_none() {
        idx
    } else {
        let a = (if pairp(aliases) { head(aliases) } else { None });
        if (pairp(a) &&
            pairp(tail(a)) &&
            tail(tail(a)).is_none() &&
            numberp(head(a)) &&
            (!f64p(head(a))) &&
            numberp(nth(1, a)) &&
            (!(f64p(nth(1, a)))) &&
            (head(a) > prev) &&
            (nth(1, a) >= 0) &&
            (nth(1, a) < head(a))) {
            let prior = nth(1, a);
            xa_xme_alias_index(tail(aliases), map_put(map_put(idx, prior, prior), head(a), prior), head(a))
        } else {
            panic!("{}", "Malformed XME vector identity metadata");
        }
    }
}

/// Normalize first: normalizing two shared raw vectors separately would rebuild two distinct literal forms again.
pub fn xa_xme_restore_aliases(forms: Val, aliases: Val) -> Val {
    if aliases.is_none() {
        forms
    } else {
        xa_xme_restore_loop(vec![cons(0, xa_norm_vec_lits(forms))], None, 0, xa_xme_alias_index(aliases, HashMap::new(), -1), HashMap::new())
    }
}

/// Schedule vector children from right to left so the explicit worklist visits them in source order.
pub fn xa_xme_restore_kids(rev: Val, stk: Val) -> Val {
    if rev.is_none() {
        stk
    } else {
        xa_xme_restore_kids(tail(rev), cons(cons(0, head(rev)), stk))
    }
}

/// Rebuild just the paths to aliases, retaining the first vector object for each referenced ordinal.
pub fn xa_xme_restore_loop(stk: Val, vals: Val, i: Val, pending: Val, saved: Val) -> Val {
    if stk.is_none() {
        if (pending.len() == 0) {
            head(vals)
        } else {
            panic!("{}", "Unresolved XME vector identity metadata");
        }
    } else {
        let fr = head(stk);
        let kind = head(fr);
        let x = tail(fr);
        let rest = tail(stk);
        if al_eq(kind, 1) {
            let a = nth(1, vals);
            let d = head(vals);
            xa_xme_restore_loop(rest, cons((if (al_eq(a, head(x)) && al_eq(d, tail(x))) { x } else { cons(a, d) }), tail(tail(vals))), i, pending, saved)
        } else if al_eq(kind, 2) {
            let ord = nth(0, x);
            let orig = nth(1, x);
            let kids = nth(2, x);
            let p = xa_nvl_pop_n(xa_list_len(kids), vals, None);
            let elems = head(p);
            let prior = pending.get(ord);
            if ((!prior.is_none()) && (!(al_eq(ord, prior)))) {
                let v = saved.get(prior);
                if v.is_none() {
                    panic!("{}", "Missing XME vector identity target");
                } else {
                    xa_xme_restore_loop(rest, cons(v, tail(p)), i, map_del(pending, ord), saved)
                }
            } else {
                let v = (if al_truthy(&(xa_nvl_same_p(elems, kids))) { orig } else { (if vecp(orig) { apply(vec, elems) } else { cons(sym("__xa_vec_lit"), elems) }) });
                if prior.is_none() {
                    xa_xme_restore_loop(rest, cons(v, tail(p)), i, pending, saved)
                } else {
                    xa_xme_restore_loop(rest, cons(v, tail(p)), i, map_del(pending, ord), map_put(saved, ord, v))
                }
            }
        } else if al_truthy(&(xa_xme_vec_p(x))) {
            let kids = xa_xme_vec_elems(x);
            let resume = cons(cons(2, vec![i, x, kids]), rest);
            xa_xme_restore_loop(xa_xme_restore_kids(reverse(kids), resume), vals, al_wrap((i + 1)), pending, saved)
        } else if pairp(x) {
            xa_xme_restore_loop(cons(cons(0, head(x)), cons(cons(0, tail(x)), cons(cons(1, x), rest))), vals, i, pending, saved)
        } else {
            xa_xme_restore_loop(rest, cons(x, vals), i, pending, saved)
        }
    }
}

/// Expand one XAO unit. Attach literal aliases alongside privacy metadata, leaving its source readable by the linker.
// !caps: !jit
pub fn xa_xao_expand_unit_xme(unit_forms: Val, prelude_items: Val, unit_idx_str: Val) -> Val {
    let res = xa_xao_expand_unit_core(unit_forms, prelude_items, unit_idx_str);
    let forms = xa_norm_vec_lits(nth(0, res));
    let hdr = concat(";; xao-xme-meta: ", concat(xa_std_format_sexp(vec![nth(1, res), nth(2, res)]), "\n"));
    let meta = xa_mod_privmeta_src_ex(nth(3, res), xa_xme_vec_aliases(forms), nth(4, res));
    let out = (if meta.is_none() { forms } else { xa_append_fast(forms, vec![meta]) });
    let body = if out.is_none() {
        ""
    } else {
        xa_fmt_src_prog_loop(out, None, xa_std_lparen(), xa_std_rparen())
    };
    concat(hdr, body)
}

/// Find identical vector datum `d` in bucket `ents`, returning `'hit`, `'miss`, or `'full` after `lim` entries.
pub fn xa_esq_find(ents: Val, d: Val, lim: Val) -> Val {
    if ents.is_none() {
        sym("miss")
    } else if (lim <= 0) {
        sym("full")
    } else if al_eq(head(ents), d) {
        sym("hit")
    } else {
        xa_esq_find(tail(ents), d, al_wrap((lim - 1)))
    }
}

/// Count the pairs on `x`'s spine (improper tails allowed) for large-vector bucket keys.
pub fn xa_esq_plen(x: Val, n: Val) -> Val {
    if pairp(x) {
        xa_esq_plen(tail(x), al_wrap((n + 1)))
    } else {
        n
    }
}

/// Bucket key for a vector datum: compact printed text when <=128 nodes, else element count or spine length.
pub fn xa_esq_key(d: Val) -> Val {
    if al_truthy(&(xa_air_l_small_sexp_p(d, None, 128))) {
        concat("C:", xa_std_format_sexp(d))
    } else if vecp(d) {
        concat("V:", number_to_string(d.len()))
    } else {
        concat("L:", number_to_string(xa_esq_plen(d, 0)))
    }
}

/// Check whether `d` is a vector datum (raw vector or `(__xa_vec_lit ...)` form).
pub fn xa_esq_vec_p(d: Val) -> Val {
    (vecp(d) || (pairp(d) && (symbolp(head(d)) && (symbol_to_string(head(d)) == "__xa_vec_lit"))))
}

/// Record vector datum `d` in `seen`, failing closed (nil) on a duplicate object or a >256-entry equal-content bucket.
pub fn xa_esq_note(d: Val, seen: Val) -> Val {
    let k = xa_esq_key(d);
    let ents = seen.get(k);
    if al_eq(xa_esq_find(ents, d, 256), sym("miss")) {
        map_put(seen, k, cons(d, ents))
    } else {
        None
    }
}

/// Walk worklist `stk`; t when one quoted or code-position vector datum object is reached from two sites (or hits cap).
pub fn xa_esq_loop(stk: Val, seen: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if vecp(x) {
            let s1 = xa_esq_note(x, seen);
            if s1.is_none() {
                true
            } else {
                xa_esq_loop(rest, s1)
            }
        } else if (!pairp(x)) {
            xa_esq_loop(rest, seen)
        } else if (symbolp(head(x)) && (symbol_to_string(head(x)) == "quote") && pairp(tail(x))) {
            let d = head(tail(x));
            if al_truthy(&(xa_esq_vec_p(d))) {
                let s1 = xa_esq_note(d, seen);
                if s1.is_none() {
                    true
                } else {
                    xa_esq_loop(rest, s1)
                }
            } else {
                xa_esq_loop(rest, seen)
            }
        } else if al_truthy(&(xa_esq_vec_p(x))) {
            let s1 = xa_esq_note(x, seen);
            if s1.is_none() {
                true
            } else {
                xa_esq_loop(rest, s1)
            }
        } else {
            xa_esq_loop(cons(head(x), cons(tail(x), rest)), seen)
        }
    }
}

/// Enforces module privacy on `(__xa_uniq kind expr (quote T))`, checking the type quote only when `chk-types-p` is set.
pub fn xa_mod_chk_priv_uniq(args: Val, rem: Val, privmap: Val, ownmod: Val, chk_types_p: Val) -> Val {
    let _tok = if (al_truthy(&(chk_types_p)) && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
        xa_mod_chk_priv_quote(vec![nth(2, args)], privmap, ownmod)
    } else {
        true
    };
    let next = (if (pairp(args) && pairp(tail(args))) { cons(nth(1, args), rem) } else { rem });
    xa_mod_chk_priv_loop_ex(next, privmap, ownmod, chk_types_p)
}

