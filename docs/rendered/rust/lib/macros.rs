// [Alien pure view (rust) | 28 fns, 0 structs | 0 effectful]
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

pub mod macros {
    // export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*, let-result, let-some, newtype, do-with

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
            } else if al_truthy(&(string_eq_at(low, 0, "__xa_"))) {
                None
            } else if al_truthy(&(string_eq_at(low, 0, "__xam_"))) {
                None
            } else if al_truthy(&(string_eq_at(low, 0, "xa-std-"))) {
                None
            } else {
                true
            }
        }
    }

    /// Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
    // local
    fn valid_binder_p(s: Val) -> Val {
        (if al_truthy(&(valid_sym_p(s))) { (string_find(s.to_string(), "/", 0) < 0) } else { None })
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
        if (pairp(bnd) &&
            pairp(tail(bnd)) &&
            tail(tail(bnd)).is_none() &&
            al_truthy(&(valid_binder_p(head(bnd))))) {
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
            if al_truthy(&(valid_step_head_sym_p(step))) {
                vec![step, acc]
            } else {
                panic!("{}", concat(who, concat(": invalid step ", format_sexp(step))));
            }
        } else if (pairp(step) && al_truthy(&(proper_list_p(step)))) {
            let hd = head(step);
            if (pairp(hd) || al_truthy(&(valid_step_head_sym_p(hd)))) {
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

    /// Prepends the reversed steps to the final target form in a single pass.
    // local
    fn doto_body(rev: Val, tail_2: Val) -> Val {
        if rev.is_none() {
            tail_2
        } else {
            doto_body(tail(rev), cons(head(rev), tail_2))
        }
    }

    /// Rewrites each doto step in source order, then builds the body ending in the shared target.
    // local
    fn doto_steps(vsym: Val, steps: Val, acc: Val) -> Val {
        if steps.is_none() {
            doto_body(acc, vec![vsym])
        } else {
            doto_steps(vsym, tail(steps), cons(thread_step(vsym, head(steps), "doto"), acc))
        }
    }

    /// Classifies each legacy result once, preserving the original error and evaluating each initializer once.
    // local
    fn expand_let_ok(bnds: Val, body: Val, rgs: Val, vgs: Val, idx: Val) -> Val {
        if bnds.is_none() {
            seq_body(body)
        } else {
            let b = head(bnds);
            let rsym = string_to_symbol(concat(rgs.to_string(), "_", idx.to_string()));
            let rest = expand_let_ok(tail(bnds), body, rgs, vgs, (idx + 1));
            vec![
                sym("let"),
                vec![vec![rsym, head(tail(b))]],
                vec![
                    sym("match"),
                    rsym,
                    vec![
                        vec![
                            sym("or"),
                            vec![sym("cons"), vec![sym("quote"), sym("ok")], vgs],
                            vec![sym("cons"), true, vgs],
                            vec![sym("vec"), vec![sym("quote"), sym("ok")], vgs]
                        ],
                        vec![sym("let"), vec![vec![head(b), vgs]], rest]
                    ],
                    vec![
                        vec![
                            sym("or"),
                            vec![sym("cons"), vec![sym("quote"), sym("err")], sym("_")],
                            vec![sym("cons"), None, sym("_")],
                            vec![sym("vec"), vec![sym("quote"), sym("err")], sym("_")]
                        ],
                        rsym
                    ],
                    vec![sym("_"), vec![sym("error"), "let-ok: expected ok/err result"]]
                ]
            ]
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

    /// Pre-validates every (var expr) entry in a binding list for a named macro before expansion.
    // local
    fn check_bnds_for(bnds: Val, who: Val) -> Val {
        if bnds.is_none() {
            true
        } else {
            let _b = check_binding_pair(head(bnds), who);
            check_bnds_for(tail(bnds), who)
        }
    }

    /// Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors.
    // local
    fn valid_fn_sym_p(s: Val) -> Val {
        if valid_sym_p(s).is_none() {
            None
        } else {
            let low = string_downcase(s.to_string());
            (
                (!(low == "_")) &&
                (
                    (string_find(low, "|", 0) >= 0) ||
                    (string_find(
                        "|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/newtype|macros/do-with|",
                        concat("|", concat(low, "|")),
                        0
                    ) < 0)
                )
            )
        }
    }

    /// Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
    /// validating constructor symbols, proper-list bindings, and non-empty body.
    // local
    fn parse_adt_let(arg1: Val, rest: Val, def_c1: Val, def_c2: Val, who: Val) -> Val {
        let hc = (
            pairp(arg1) &&
            (
                symbolp(head(arg1)) &&
                (pairp(tail(arg1)) && (symbolp(nth(1, arg1)) && tail(tail(arg1)).is_none()))
            )
        );
        let c1 = (if al_truthy(&(hc)) { head(arg1) } else { string_to_symbol(def_c1) });
        let c2 = (if al_truthy(&(hc)) { nth(1, arg1) } else { string_to_symbol(def_c2) });
        let bnds = if al_truthy(&(hc)) {
            if pairp(rest) {
                head(rest)
            } else {
                panic!("{}", concat(who, ": expected bindings and body"))
            }
        } else {
            arg1
        };
        let body = (if al_truthy(&(hc)) { tail(rest) } else { rest });
        if (al_truthy(&(hc)) && (!(al_truthy(&(valid_fn_sym_p(c1))) && al_truthy(&(valid_fn_sym_p(c2)))))) {
            panic!("{}", concat(who, ": invalid constructor pair ", format_sexp(arg1)));
        } else if (al_truthy(&(hc)) && (string_downcase(c1.to_string()) == string_downcase(c2.to_string()))) {
            panic!("{}", concat(who, ": constructor pair must be distinct ", format_sexp(arg1)));
        } else if proper_list_p(bnds).is_none() {
            panic!("{}", concat(who, ": bindings must be a proper list"));
        } else if proper_list_p(body).is_none() {
            panic!("{}", concat(who, ": body must be a proper list"));
        } else if body.is_none() {
            panic!("{}", concat(who, ": expected body"));
        } else {
            let _ok = check_bnds_for(bnds, who);
            vec![c1, c2, bnds, body]
        }
    }

    /// Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor.
    // local
    fn expand_let_result(bnds: Val, body: Val, rgs: Val, idx: Val, ok_ctor: Val, err_ctor: Val) -> Val {
        if bnds.is_none() {
            seq_body(body)
        } else {
            let b = head(bnds);
            let var = head(b);
            let expr = nth(1, b);
            let rsym = string_to_symbol(concat(rgs.to_string(), concat("_", idx.to_string())));
            let rest = expand_let_result(tail(bnds), body, rgs, (idx + 1), ok_ctor, err_ctor);
            vec![
                sym("let"),
                vec![vec![rsym, expr]],
                vec![
                    sym("match"),
                    rsym,
                    vec![vec![err_ctor, sym("_")], rsym],
                    adt_let_success_arm(ok_ctor, var, rsym, rest)
                ]
            ]
        }
    }

    /// Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor.
    // local
    fn expand_let_some(bnds: Val, body: Val, ogs: Val, idx: Val, some_ctor: Val, none_ctor: Val) -> Val {
        if bnds.is_none() {
            seq_body(body)
        } else {
            let b = head(bnds);
            let var = head(b);
            let expr = nth(1, b);
            let osym = string_to_symbol(concat(ogs.to_string(), concat("_", idx.to_string())));
            let rest = expand_let_some(tail(bnds), body, ogs, (idx + 1), some_ctor, none_ctor);
            vec![
                sym("let"),
                vec![vec![osym, expr]],
                vec![
                    sym("match"),
                    osym,
                    vec![vec![none_ctor], osym],
                    adt_let_success_arm(some_ctor, var, osym, rest)
                ]
            ]
        }
    }

    /// Expands only the required short-circuit checks. A user binding can be the test itself because nil is
    /// returned unconditionally on failure. A final body-less initializer is already the result.
    // local
    fn expand_and_let(bnds: Val, body: Val) -> Val {
        if bnds.is_none() {
            if body.is_none() {
                vec![sym("quote"), true]
            } else {
                seq_body(body)
            }
        } else {
            let b = head(bnds);
            let rem = tail(bnds);
            let var = head(b);
            if (rem.is_none() && body.is_none()) {
                head(tail(b))
            } else {
                vec![sym("let"), vec![b], vec![sym("if"), var, expand_and_let(rem, body), None]]
            }
        }
    }

    /// Checks that a symbol is a legal user type or type-parameter name, excluding builtins and '_'.
    // local
    fn valid_type_ident_p(s: Val) -> Val {
        if al_truthy(&(valid_binder_p(s))) {
            {
                let low = string_downcase(s.to_string());
                (
                    (string_find(low, "|", 0) >= 0) ||
                    (string_find(
                        "|any|t|nil|_|?|or|tuple|future|i64|int|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|data|type|module|import|",
                        concat("|", concat(low, "|")),
                        0
                    ) < 0)
                )
            }
        } else {
            None
        }
    }

    /// Validates generic newtype type parameters and rejects duplicates (case-insensitively, including the type name).
    // local
    fn check_newtype_tparams(ps: Val, seen: Val) -> Val {
        if ps.is_none() {
            true
        } else {
            let tp = head(ps);
            let low = if al_truthy(&(valid_type_ident_p(tp))) {
                string_downcase(tp.to_string())
            } else {
                panic!("{}", concat("newtype: invalid type parameter ", format_sexp(tp)))
            };
            if al_truthy(&(member(low, seen))) {
                panic!("{}", concat("newtype: duplicate type parameter ", format_sexp(tp)));
            } else {
                check_newtype_tparams(tail(ps), cons(low, seen))
            }
        }
    }

    /// Validates a newtype header as either a plain type identifier or (Name tp1 ...) with >=1 unique type params.
    // local
    fn check_newtype_hdr(hdr: Val) -> Val {
        if symbolp(hdr) {
            if al_truthy(&(valid_type_ident_p(hdr))) {
                true
            } else {
                panic!("{}", concat("newtype: invalid type name ", format_sexp(hdr)));
            }
        } else if (pairp(hdr) && al_truthy(&(proper_list_p(hdr))) && al_truthy(&(valid_type_ident_p(head(hdr))))) {
            if pairp(tail(hdr)) {
                check_newtype_tparams(tail(hdr), vec![string_downcase(head(hdr).to_string())])
            } else {
                panic!("{}", concat("newtype: generic type header expects at least 1 type parameter ", format_sexp(hdr)));
            }
        } else {
            panic!("{}", concat("newtype: invalid type header ", format_sexp(hdr)));
        }
    }

    /// Permits base type symbols including qualified module types and !-prefixed linear types while rejecting '_'.
    // local
    fn valid_type_sym_p(s: Val) -> Val {
        if symbolp(s) {
            {
                let low = string_downcase(s.to_string());
                let n = low.len();
                if (n > 0) {
                    if (!(low == "_")) {
                        if (!(al_at(low, 0) == 47)) {
                            if (!(al_at(low, (n - 1)) == 47)) {
                                if (al_at(low, 0) == 33) {
                                    if (n > 1) {
                                        {
                                            let base = (&low[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                            let p = try_parse_lisp(base);
                                            if (!(base == "_")) {
                                                if (!(al_at(base, 0) == 47)) {
                                                    if al_eq(al_at(p, 0), sym("ok")) {
                                                        if (al_at(p, 1) == vec![string_to_symbol(base)]) {
                                                            valid_sym_p(string_to_symbol(base))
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
                                    } else {
                                        None
                                    }
                                } else {
                                    valid_sym_p(s)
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
        } else {
            None
        }
    }

    /// Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely.
    // local
    fn do_with_shadowed_p(bf_low: Val, bnds: Val) -> Val {
        if (bnds.is_none() || tail(bnds).is_none()) {
            None
        } else {
            if (string_downcase(head(head(bnds)).to_string()) == bf_low) {
                true
            } else {
                do_with_shadowed_p(bf_low, tail(bnds))
            }
        }
    }

    /// Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards.
    // local
    fn expand_do_with(bf: Val, bnds: Val, body: Val, dgs: Val, idx: Val) -> Val {
        if bnds.is_none() {
            seq_body(body)
        } else {
            let b = head(bnds);
            let var = head(b);
            let p = if (var.to_string() == "_") {
                string_to_symbol(concat(dgs.to_string(), concat("_", idx.to_string())))
            } else {
                var
            };
            let k = vec![sym("lambda"), vec![p], expand_do_with(bf, tail(bnds), body, dgs, (idx + 1))];
            vec![bf, nth(1, b), k]
        }
    }

    /// Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
    // macro
    pub fn when(cond: Val, body: Val) -> Val {
        vec![sym("if"), cond, seq_body(body), None]
    }

    /// Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
    // macro
    pub fn unless(cond: Val, body: Val) -> Val {
        vec![sym("if"), cond, None, seq_body(body)]
    }

    /// Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
    /// or evaluates the optional single else expression (default nil) otherwise.
    // macro
    pub fn if_let(bnd: Val, then: Val, else_: Val) -> Val {
        let _ok = check_binding_pair(bnd, "if-let");
        if (pairp(else_) && pairp(tail(else_))) {
            panic!("{}", "if-let: expected at most 1 else expression");
        } else {
            let else_expr = (if else_.is_none() { None } else { head(else_) });
            vec![sym("let"), vec![vec![sym("val#"), nth(1, bnd)]], vec![sym("if"), sym("val#"), vec![sym("let"), vec![vec![head(bnd), sym("val#")]], then], else_expr]]
        }
    }

    /// Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
    // macro
    pub fn when_let(bnd: Val, body: Val) -> Val {
        let _ok = check_binding_pair(bnd, "when-let");
        let val = sym("val#");
        let then = if body.is_none() {
            None
        } else {
            vec![sym("let"), vec![vec![head(bnd), val]], seq_body(body)]
        };
        vec![sym("let"), vec![vec![val, head(tail(bnd))]], vec![sym("if"), val, then, None]]
    }

    /// Thread-first macro: pipes x as the first argument through each successive step form or symbol.
    // macro
    pub fn _to_(x: Val, steps: Val) -> Val {
        thread_first_loop(x, steps)
    }

    /// Evaluates expr once, threads it as the first argument into each step, and returns that original value.
    // macro
    pub fn doto(expr: Val, steps: Val) -> Val {
        if steps.is_none() {
            expr
        } else {
            let vs = sym("v#");
            let forms = doto_steps(vs, steps, None);
            cons(sym("let"), cons(vec![vec![vs, expr]], forms))
        }
    }

    /// Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
    // macro
    pub fn let_ok(bnds: Val, body: Val) -> Val {
        if proper_list_p(bnds).is_none() {
            panic!("{}", "let-ok: bindings must be a proper list");
        } else {
            let _ok = check_bnds_for(bnds, "let-ok");
            expand_let_ok(bnds, body, sym("r#"), sym("v#"), 0)
        }
    }

    /// Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
    // macro
    pub fn cond_let(clauses: Val) -> Val {
        expand_cond_let(clauses, sym("t#"), 0)
    }

    /// Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
    // macro
    pub fn some_to_(x: Val, forms: Val) -> Val {
        if proper_list_p(forms).is_none() {
            panic!("{}", "some->: steps must be a proper list");
        } else {
            expand_some_thread(x, forms, sym("s#"), 0)
        }
    }

    /// Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
    // macro
    pub fn as_to_(expr: Val, name: Val, forms: Val) -> Val {
        if valid_binder_p(name).is_none() {
            panic!("{}", concat("as->: invalid binding variable ", format_sexp(name)));
        } else if proper_list_p(forms).is_none() {
            panic!("{}", "as->: forms must be a proper list");
        } else if forms.is_none() {
            expr
        } else {
            vec![sym("let*"), vec![vec![name, expr], unquote_splicing(as_thread_bindings(name, forms))], name]
        }
    }

    /// Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
    // macro
    pub fn cond_to_(expr: Val, clauses: Val) -> Val {
        if proper_list_p(clauses).is_none() {
            panic!("{}", "cond->: clauses must be a proper list");
        } else if clauses.is_none() {
            expr
        } else {
            let vgs = sym("v#");
            let v0 = string_to_symbol(concat(vgs.to_string(), "_0"));
            vec![sym("let"), vec![vec![v0, expr]], expand_cond_thread(v0, clauses, vgs, 1)]
        }
    }

    /// SRFI-2 style short-circuiting sequential let*.
    /// Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
    /// immediately without evaluating remaining bindings or body.
    /// When all bindings are truthy:
    ///   - non-empty body -> evaluates (progn ,@body)
    ///   - empty body, non-empty bindings -> returns the last bound var's value
    ///   - empty bindings and empty body -> returns t
    // macro
    pub fn and_let_star_(bindings: Val, body: Val) -> Val {
        if proper_list_p(bindings).is_none() {
            panic!("{}", "and-let*: bindings must be a proper list");
        } else if proper_list_p(body).is_none() {
            panic!("{}", "and-let*: body must be a proper list");
        } else {
            let _ok = check_bnds_for(bindings, "and-let*");
            expand_and_let(bindings, body)
        }
    }

    /// Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
    /// or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
    // macro
    pub fn let_result(arg1: Val, rest: Val) -> Val {
        let p = parse_adt_let(arg1, rest, "result/Ok", "result/Err", "let-result");
        expand_let_result(nth(2, p), nth(3, p), sym("r#"), 0, nth(0, p), nth(1, p))
    }

    /// Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
    /// or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
    // macro
    pub fn let_some(arg1: Val, rest: Val) -> Val {
        let p = parse_adt_let(arg1, rest, "result/Some", "result/None", "let-some");
        expand_let_some(nth(2, p), nth(3, p), sym("o#"), 0, nth(0, p), nth(1, p))
    }

    /// Defines a zero-overhead nominal single-field struct wrapper (top-level only; inside (module ...),
    /// write (struct Name ((field BaseType))) directly since modules expand before user macros).
    // macro
    pub fn newtype(hdr: Val, base_type: Val, rest: Val) -> Val {
        let _h = check_newtype_hdr(hdr);
        let _t = if (al_truthy(&(valid_type_sym_p(base_type))) ||
                (pairp(base_type) &&
                    al_truthy(&(proper_list_p(base_type))) &&
                    al_truthy(&(valid_type_sym_p(head(base_type)))) &&
                    pairp(tail(base_type)))) {
            true
        } else {
            panic!("{}", concat("newtype: invalid base type ", format_sexp(base_type)))
        };
        let field = (if rest.is_none() { sym("val") } else { (if (pairp(rest) && tail(rest).is_none()) { {
            let f = head(rest);
            if (al_truthy(&(valid_binder_p(f))) &&
                (!(f.to_string() == "_")) &&
                (!(string_downcase(f.to_string()) == "p"))) {
                f
            } else {
                panic!("{}", concat("newtype: invalid field name ", format_sexp(f)));
            }
        } } else { panic!("{}", "newtype: expected (newtype Name BaseType [field-name])") }) });
        vec![sym("struct"), hdr, vec![vec![field, base_type]]]
    }

    /// Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
    /// direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
    // macro
    pub fn do_with(bind_fn: Val, bindings: Val, body: Val) -> Val {
        if (!(al_truthy(&(valid_fn_sym_p(bind_fn))) ||
            (pairp(bind_fn) && al_truthy(&(proper_list_p(bind_fn)))))) {
            panic!("{}", concat("do-with: invalid bind function ", format_sexp(bind_fn)));
        } else if proper_list_p(bindings).is_none() {
            panic!("{}", "do-with: bindings must be a proper list");
        } else if proper_list_p(body).is_none() {
            panic!("{}", "do-with: body must be a proper list");
        } else if body.is_none() {
            panic!("{}", "do-with: expected body");
        } else {
            let _bs = check_bnds_for(bindings, "do-with");
            if bindings.is_none() {
                vec![sym("let"), vec![vec![sym("bf#"), bind_fn]], seq_body(body)]
            } else if (symbolp(bind_fn) &&
                (do_with_shadowed_p(string_downcase(bind_fn.to_string()), bindings)).is_none()) {
                expand_do_with(bind_fn, bindings, body, sym("d#"), 0)
            } else {
                let bfsym = sym("bf#");
                vec![sym("let"), vec![vec![bfsym, bind_fn]], expand_do_with(bfsym, bindings, body, sym("d#"), 0)]
            }
        }
    }

    /// Emits the success arm, binding '_' lexically instead of treating it as a match wildcard.
    // local
    fn adt_let_success_arm(ctor: Val, var: Val, scrutinee: Val, rest: Val) -> Val {
        if al_eq(var, sym("_")) {
            let payload = string_to_symbol(concat(scrutinee.to_string(), "_value"));
            vec![vec![ctor, payload], vec![sym("let"), vec![vec![var, payload]], rest]]
        } else {
            vec![vec![ctor, var], rest]
        }
    }

}

