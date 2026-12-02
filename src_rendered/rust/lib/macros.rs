// [Alien pure view (rust) | 17 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error

pub mod macros {
    // export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*

    /// Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists.
    // local
    fn proper_list_p(xs: Val) -> Val {
        if xs.is_none() {
            true
        } else if pairp(xs) {
            proper_list_p(tail(xs))
        } else {
            None
        }
    }

    /// Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
    /// compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
    // local
    fn valid_sym_p(s: Val) -> Val {
        if (symbolp(s).is_none() || s.is_none() || al_eq(s, true)) {
            None
        } else {
            let low = string_downcase(s.to_string());
            let n = low.len();
            if (n == 0) {
                None
            } else if (low == "nil") {
                None
            } else if (low == "t") {
                None
            } else if (al_at(low, 0) == 58) {
                None
            } else if (al_at(low, 0) == 33) {
                None
            } else if (low == "&rest") {
                None
            } else if (low == "quote") {
                None
            } else if (low == "quasiquote") {
                None
            } else if (low == "unquote") {
                None
            } else if (low == "unquote-splicing") {
                None
            } else if ((n >= 5) && ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")) {
                None
            } else if ((n >= 6) && ((&low[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")) {
                None
            } else if ((n >= 7) && ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")) {
                None
            } else {
                true
            }
        }
    }

    /// Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
    // local
    fn valid_binder_p(s: Val) -> Val {
        (if al_truthy(valid_sym_p(s)) { (string_find(s.to_string(), "/", 0) < 0) } else { None })
    }

    /// Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal.
    // local
    fn seq_body(body: Val) -> Val {
        if body.is_none() {
            None
        } else if tail(body).is_none() {
            head(body)
        } else {
            cons(sym("progn"), body)
        }
    }

    /// Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
    // local
    fn check_binding_pair(bnd: Val, who: Val) -> Val {
        if (pairp(bnd) && pairp(tail(bnd)) && tail(tail(bnd)).is_none() && al_truthy(valid_binder_p(head(bnd)))) {
            true
        } else {
            panic!("{}", concat(who, ": expected binding (var expr) with a valid variable symbol"));
        }
    }

    /// Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps.
    // local
    fn valid_step_head_sym_p(s: Val) -> Val {
        valid_sym_p(s)
    }

    /// Inserts the threaded accumulator as the first argument of a bare symbol or call list step.
    // local
    fn thread_step(acc: Val, step: Val, who: Val) -> Val {
        if symbolp(step) {
            if al_truthy(valid_step_head_sym_p(step)) {
                vec![step, acc]
            } else {
                panic!("{}", concat(who, concat(": invalid step ", format_sexp(step))));
            }
        } else if (pairp(step) && al_truthy(proper_list_p(step))) {
            let hd = head(step);
            if (pairp(hd) || al_truthy(valid_step_head_sym_p(hd))) {
                cons(hd, cons(acc, tail(step)))
            } else {
                panic!("{}", concat(who, concat(": invalid step head in ", format_sexp(step))));
            }
        } else {
            panic!("{}", concat(who, concat(": invalid step ", format_sexp(step))));
        }
    }

    /// Left-folds threading steps via thread-step to build the nested expansion of ->.
    // local
    fn thread_first_loop(acc: Val, steps: Val) -> Val {
        if steps.is_none() {
            acc
        } else {
            thread_first_loop(thread_step(acc, head(steps), "->"), tail(steps))
        }
    }

    /// Rewrites each doto step to take the shared target gensym as its first argument in original order.
    // local
    fn doto_steps(vsym: Val, steps: Val, acc: Val) -> Val {
        if steps.is_none() {
            reverse(acc)
        } else {
            doto_steps(vsym, tail(steps), cons(thread_step(vsym, head(steps), "doto"), acc))
        }
    }

    /// Pre-validates every (var expr) entry in a let-ok binding list before expansion.
    // local
    fn check_let_ok_bnds(bnds: Val) -> Val {
        if bnds.is_none() {
            true
        } else {
            let _b = check_binding_pair(head(bnds), "let-ok");
            check_let_ok_bnds(tail(bnds))
        }
    }

    /// Expands let-ok into nested hygienic match forms that short-circuit on err/nil pairs or #(err _)
    /// and unwrap ok/t payloads, raising a runtime error on any unrecognized result shape.
    // local
    fn expand_let_ok(bnds: Val, body: Val, rgs: Val, vgs: Val, idx: Val) -> Val {
        if bnds.is_none() {
            seq_body(body)
        } else {
            let b = head(bnds);
            let var = head(b);
            let expr = nth(1, b);
            let rsym = string_to_symbol(concat(rgs.to_string(), concat("_", idx.to_string())));
            let vsym = string_to_symbol(concat(vgs.to_string(), concat("_", idx.to_string())));
            let rest = expand_let_ok(tail(bnds), body, rgs, vgs, (idx + 1));
            vec![sym("let"), vec![vec![rsym, expr]], vec![sym("if"), vec![sym("match"), rsym, vec![vec![sym("or"), vec![sym("cons"), vec![sym("quote"), sym("err")], sym("_")], vec![sym("cons"), None, sym("_")], vec![sym("vec"), vec![sym("quote"), sym("err")], sym("_")]], vec![sym("quote"), true]], vec![sym("_"), None]], rsym, vec![sym("let"), vec![vec![var, vec![sym("match"), rsym, vec![vec![sym("cons"), vec![sym("quote"), sym("ok")], vsym], vsym], vec![vec![sym("cons"), true, vsym], vsym], vec![vec![sym("vec"), vec![sym("quote"), sym("ok")], vsym], vsym], vec![sym("_"), vec![sym("error"), "let-ok: expected ok/err result"]]]]], rest]]]
        }
    }

    /// Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
    /// and returning the tested value directly when a clause has no body forms.
    // local
    fn expand_cond_let(clauses: Val, tgs: Val, idx: Val) -> Val {
        if clauses.is_none() {
            None
        } else {
            let cl = head(clauses);
            let rem = tail(clauses);
            if (pairp(cl).is_none() || proper_list_p(cl).is_none()) {
                panic!("{}", concat("cond-let: invalid clause ", format_sexp(cl)));
            } else if (symbolp(head(cl)) && (string_downcase(head(cl).to_string()) == "else")) {
                if (!rem.is_none()) {
                    panic!("{}", "cond-let: else clause must be last");
                } else {
                    seq_body(tail(cl))
                }
            } else if pairp(tail(cl)).is_none() {
                panic!("{}", concat("cond-let: clause must be (var expr body...) or (else ...): ", format_sexp(cl)));
            } else {
                let var = head(cl);
                let expr = nth(1, cl);
                let body = tail(tail(cl));
                if valid_binder_p(var).is_none() {
                    panic!("{}", concat("cond-let: invalid binding variable ", format_sexp(var)));
                } else {
                    let tsym = string_to_symbol(concat(tgs.to_string(), concat("_", idx.to_string())));
                    let then_expr = (if body.is_none() { tsym } else { vec![sym("let"), vec![vec![var, tsym]], seq_body(body)] });
                    let else_expr = expand_cond_let(rem, tgs, (idx + 1));
                    vec![sym("let"), vec![vec![tsym, expr]], vec![sym("if"), tsym, then_expr, else_expr]]
                }
            }
        }
    }

    /// Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate.
    // local
    fn expand_some_thread(x: Val, forms: Val, sgs: Val, idx: Val) -> Val {
        if forms.is_none() {
            x
        } else {
            let ssym = string_to_symbol(concat(sgs.to_string(), concat("_", idx.to_string())));
            let step_expr = thread_step(ssym, head(forms), "some->");
            let rest = tail(forms);
            let next_expr = (if rest.is_none() { step_expr } else { expand_some_thread(step_expr, rest, sgs, (idx + 1)) });
            vec![sym("let"), vec![vec![ssym, x]], vec![sym("if"), ssym, next_expr, None]]
        }
    }

    /// Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol.
    // local
    fn as_thread_bindings(name: Val, forms: Val) -> Val {
        if forms.is_none() {
            None
        } else {
            cons(vec![name, head(forms)], as_thread_bindings(name, tail(forms)))
        }
    }

    /// Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts.
    // local
    fn expand_cond_thread(acc: Val, clauses: Val, vgs: Val, idx: Val) -> Val {
        if clauses.is_none() {
            acc
        } else if tail(clauses).is_none() {
            panic!("{}", "cond->: expected an even number of test/form clauses");
        } else {
            let test = head(clauses);
            let step = head(tail(clauses));
            let rest = tail(tail(clauses));
            let step_expr = thread_step(acc, step, "cond->");
            let branch = vec![sym("if"), test, step_expr, acc];
            if rest.is_none() {
                branch
            } else {
                let vsym = string_to_symbol(concat(vgs.to_string(), concat("_", idx.to_string())));
                vec![sym("let"), vec![vec![vsym, branch]], expand_cond_thread(vsym, rest, vgs, (idx + 1))]
            }
        }
    }

    /// Pre-validates every (var expr) entry in an and-let* binding list before expansion.
    // local
    fn check_and_let_bnds(bnds: Val) -> Val {
        if bnds.is_none() {
            true
        } else {
            let _b = check_binding_pair(head(bnds), "and-let*");
            check_and_let_bnds(tail(bnds))
        }
    }

    /// Builds the short-circuiting let/if chain for and-let*, yielding the last bound value when
    /// body is empty or t when both bindings and body are empty.
    // local
    fn expand_and_let(bnds: Val, body: Val, vgs: Val, idx: Val, last_vsym: Val) -> Val {
        if bnds.is_none() {
            if (!body.is_none()) {
                seq_body(body)
            } else if last_vsym.is_none() {
                vec![sym("quote"), true]
            } else {
                last_vsym
            }
        } else {
            let b = head(bnds);
            let var = head(b);
            let expr = nth(1, b);
            let vsym = string_to_symbol(concat(vgs.to_string(), concat("_", idx.to_string())));
            let rem = tail(bnds);
            let rest = expand_and_let(rem, body, vgs, (idx + 1), vsym);
            let then_expr = (if (rem.is_none() && body.is_none()) { vsym } else { vec![sym("let"), vec![vec![var, vsym]], rest] });
            vec![sym("let"), vec![vec![vsym, expr]], vec![sym("if"), vsym, then_expr, None]]
        }
    }

    /// Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
    defmacro(when, None, (if body.is_none() { quasiquote((if al_truthy(unquote(cond)) { None } else { None })) } else { (if tail(body).is_none() { quasiquote((if al_truthy(unquote(cond)) { unquote(head(body)) } else { None })) } else { quasiquote((if al_truthy(unquote(cond)) { unquote_splicing(body) } else { None })) }) }));

    /// Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
    defmacro(unless, None, (if body.is_none() { quasiquote((if al_truthy(unquote(cond)) { None } else { None })) } else { (if tail(body).is_none() { quasiquote((if al_truthy(unquote(cond)) { None } else { unquote(head(body)) })) } else { quasiquote((if al_truthy(unquote(cond)) { None } else { unquote_splicing(body) })) }) }));

    /// Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
    /// or evaluates the optional single else expression (default nil) otherwise.
    defmacro(if_let, bnd(then, _rest, else_), {
        let _ok = check_binding_pair(bnd, "if-let");
        if (pairp(else_) && pairp(tail(else_))) {
            panic!("{}", "if-let: expected at most 1 else expression");
        } else {
            let else_expr = (if else_.is_none() { None } else { head(else_) });
            quasiquote({
        let val_ = unquote(nth(1, bnd));
        if al_truthy(val_) {
            let unquote: Car<Bnd> = val_;
            unquote(then)
        } else {
            unquote(else_expr)
        }
    })
        }
    });

    /// Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
    defmacro(when_let, bnd(_rest, body), {
        let _ok = check_binding_pair(bnd, "when-let");
        if body.is_none() {
            quasiquote({
        let val_ = unquote(nth(1, bnd));
        if al_truthy(val_) {
            None
        } else {
            None
        }
    })
        } else if tail(body).is_none() {
            quasiquote({
        let val_ = unquote(nth(1, bnd));
        if al_truthy(val_) {
            let unquote: Car<Bnd> = val_;
            unquote(head(body))
        } else {
            None
        }
    })
        } else {
            quasiquote({
        let val_ = unquote(nth(1, bnd));
        if al_truthy(val_) {
            let unquote: Car<Bnd> = val_;
            unquote_splicing(body)
        } else {
            None
        }
    })
        }
    });

    /// Thread-first macro: pipes x as the first argument through each successive step form or symbol.
    defmacro(_to_, x(_rest, steps), thread_first_loop(x, steps));

    /// Evaluates expr once, threads it as the first argument into each step, and returns that original value.
    defmacro(doto, expr(_rest, steps), (if steps.is_none() { expr } else { {
        let vs = quasiquote(v_);
        let forms = doto_steps(vs, steps, None);
        quasiquote({
        let unquote: Vs = unquote(expr);
        unquote_splicing(forms);
        unquote(vs)
    })
    } }));

    /// Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
    defmacro(let_ok, bnds(_rest, body), (if proper_list_p(bnds).is_none() { panic!("{}", "let-ok: bindings must be a proper list") } else { {
        let _ok = check_let_ok_bnds(bnds);
        expand_let_ok(bnds, body, quasiquote(r_), quasiquote(v_), 0)
    } }));

    /// Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
    defmacro(cond_let, _rest(clauses), expand_cond_let(clauses, quasiquote(t_), 0));

    /// Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
    defmacro(some_to_, x(_rest, forms), (if proper_list_p(forms).is_none() { panic!("{}", "some->: steps must be a proper list") } else { expand_some_thread(x, forms, quasiquote(s_), 0) }));

    /// Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
    defmacro(as_to_, expr(name, _rest, forms), (if valid_binder_p(name).is_none() { panic!("{}", concat("as->: invalid binding variable ", format_sexp(name))) } else { (if proper_list_p(forms).is_none() { panic!("{}", "as->: forms must be a proper list") } else { (if forms.is_none() { expr } else { quasiquote({
        let unquote: Name = unquote(expr);
        let unquote_splicing = as_thread_bindings(name, forms);
        unquote(name)
    }) }) }) }));

    /// Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
    defmacro(cond_to_, expr(_rest, clauses), (if proper_list_p(clauses).is_none() { panic!("{}", "cond->: clauses must be a proper list") } else { (if clauses.is_none() { expr } else { {
        let vgs = quasiquote(v_);
        let v0 = string_to_symbol(concat(vgs.to_string(), "_0"));
        vec![sym("let"), vec![vec![v0, expr]], expand_cond_thread(v0, clauses, vgs, 1)]
    } }) }));

    /// SRFI-2 style short-circuiting sequential let*.
    /// Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
    /// immediately without evaluating remaining bindings or body.
    /// When all bindings are truthy:
    ///   - non-empty body -> evaluates (progn ,@body)
    ///   - empty body, non-empty bindings -> returns the last bound var's value
    ///   - empty bindings and empty body -> returns t
    defmacro(and_let_star_, bindings(_rest, body), (if proper_list_p(bindings).is_none() { panic!("{}", "and-let*: bindings must be a proper list") } else { (if proper_list_p(body).is_none() { panic!("{}", "and-let*: body must be a proper list") } else { {
        let _ok = check_and_let_bnds(bindings);
        expand_and_let(bindings, body, quasiquote(a_), 0, None)
    } }) }));

}

