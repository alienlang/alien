# [Alien pure view (python) | 28 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

# module macros

# export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*, let-result, let-some, newtype, do-with

# Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists.
# local
def macros__proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return macros__proper_list_p(tail(xs))
    else:
        return None

# Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
# compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
# local
def macros__valid_sym_p(s):
    if ((symbolp(s) is None) or (s is None) or al_eq(s, True)):
        return None
    else:
        low = string_downcase(str(s))
        n = al_len(low)
        if al_num_eq(n, 0):
            return None
        elif al_equal(low, "nil"):
            return None
        elif al_equal(low, "t"):
            return None
        elif al_num_eq(al_at(low, 0), 58):
            return None
        elif al_num_eq(al_at(low, 0), 33):
            return None
        elif al_equal(low, "&rest"):
            return None
        elif al_equal(low, "quote"):
            return None
        elif al_equal(low, "quasiquote"):
            return None
        elif al_equal(low, "unquote"):
            return None
        elif al_equal(low, "unquote-splicing"):
            return None
        elif al_truthy(string_eq_at(low, 0, "__xa_")):
            return None
        elif al_truthy(string_eq_at(low, 0, "__xam_")):
            return None
        elif al_truthy(string_eq_at(low, 0, "xa-std-")):
            return None
        else:
            return True

# Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
# local
def macros__valid_binder_p(s):
    return (al_bool((string_find(str(s), "/", 0) < 0)) if al_truthy(macros__valid_sym_p(s)) else None)

# Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal.
# local
def macros__seq_body(body):
    if (body is None):
        return None
    elif (tail(body) is None):
        return head(body)
    else:
        return cons(sym("progn"), body)

# Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
# local
def macros__check_binding_pair(bnd, who):
    if (pairp(bnd) and
        pairp(tail(bnd)) and
        (tail(tail(bnd)) is None) and
        al_truthy(macros__valid_binder_p(head(bnd)))):
        return True
    else:
        raise RuntimeError((who + ": expected binding (var expr) with a valid variable symbol"))

# Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps.
# local
def macros__valid_step_head_sym_p(s):
    return macros__valid_sym_p(s)

# Inserts the threaded accumulator as the first argument of a bare symbol or call list step.
# local
def macros__thread_step(acc, step, who):
    if symbolp(step):
        if al_truthy(macros__valid_step_head_sym_p(step)):
            return [step, acc]
        else:
            raise RuntimeError((who + (": invalid step " + format_sexp(step))))
    elif (pairp(step) and al_truthy(macros__proper_list_p(step))):
        hd = head(step)
        if (pairp(hd) or al_truthy(macros__valid_step_head_sym_p(hd))):
            return cons(hd, cons(acc, tail(step)))
        else:
            raise RuntimeError((who + (": invalid step head in " + format_sexp(step))))
    else:
        raise RuntimeError((who + (": invalid step " + format_sexp(step))))

# Left-folds threading steps via thread-step to build the nested expansion of ->.
# local
def macros__thread_first_loop(acc, steps):
    if (steps is None):
        return acc
    else:
        return macros__thread_first_loop(macros__thread_step(acc, head(steps), "->"), tail(steps))

# Prepends the reversed steps to the final target form in a single pass.
# local
def macros__doto_body(rev, tail_2):
    if (rev is None):
        return tail_2
    else:
        return macros__doto_body(tail(rev), cons(head(rev), tail_2))

# Rewrites each doto step in source order, then builds the body ending in the shared target.
# local
def macros__doto_steps(vsym, steps, acc):
    if (steps is None):
        return macros__doto_body(acc, [vsym])
    else:
        return macros__doto_steps(vsym, tail(steps), cons(macros__thread_step(vsym, head(steps), "doto"), acc))

# Classifies each legacy result once, preserving the original error and evaluating each initializer once.
# local
def macros__expand_let_ok(bnds, body, rgs, vgs, idx):
    if (bnds is None):
        return macros__seq_body(body)
    else:
        b = head(bnds)
        rsym = string_to_symbol((str(rgs) + "_" + str(idx)))
        rest = macros__expand_let_ok(tail(bnds), body, rgs, vgs, (idx + 1))
        return [
            sym("let"),
            [[rsym, head(tail(b))]],
            [
                sym("match"),
                rsym,
                [
                    [
                        sym("or"),
                        [sym("cons"), [sym("quote"), sym("ok")], vgs],
                        [sym("cons"), True, vgs],
                        [sym("vec"), [sym("quote"), sym("ok")], vgs]
                    ],
                    [sym("let"), [[head(b), vgs]], rest]
                ],
                [
                    [
                        sym("or"),
                        [sym("cons"), [sym("quote"), sym("err")], sym("_")],
                        [sym("cons"), None, sym("_")],
                        [sym("vec"), [sym("quote"), sym("err")], sym("_")]
                    ],
                    rsym
                ],
                [sym("_"), [sym("error"), "let-ok: expected ok/err result"]]
            ]
        ]

# Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
# and returning the tested value directly when a clause has no body forms.
# local
def macros__expand_cond_let(clauses, tgs, idx):
    if (clauses is None):
        return None
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if ((pairp(cl) is None) or (macros__proper_list_p(cl) is None)):
            raise RuntimeError(("cond-let: invalid clause " + format_sexp(cl)))
        elif (symbolp(head(cl)) and al_equal(string_downcase(str(head(cl))), "else")):
            if (not (rem is None)):
                raise RuntimeError("cond-let: else clause must be last")
            else:
                return macros__seq_body(tail(cl))
        elif (pairp(tail(cl)) is None):
            raise RuntimeError(("cond-let: clause must be (var expr body...) or (else ...): " + format_sexp(cl)))
        else:
            var = head(cl)
            expr = nth(1, cl)
            body = tail(tail(cl))
            if (macros__valid_binder_p(var) is None):
                raise RuntimeError(("cond-let: invalid binding variable " + format_sexp(var)))
            else:
                tsym = string_to_symbol((str(tgs) + ("_" + str(idx))))
                then_expr = (tsym if (body is None) else [sym("let"), [[var, tsym]], macros__seq_body(body)])
                else_expr = macros__expand_cond_let(rem, tgs, (idx + 1))
                return [sym("let"), [[tsym, expr]], [sym("if"), tsym, then_expr, else_expr]]

# Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate.
# local
def macros__expand_some_thread(x, forms, sgs, idx):
    if (forms is None):
        return x
    else:
        ssym = string_to_symbol((str(sgs) + ("_" + str(idx))))
        step_expr = macros__thread_step(ssym, head(forms), "some->")
        rest = tail(forms)
        next_expr = (step_expr if (rest is None) else macros__expand_some_thread(step_expr, rest, sgs, (idx + 1)))
        return [sym("let"), [[ssym, x]], [sym("if"), ssym, next_expr, None]]

# Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol.
# local
def macros__as_thread_bindings(name, forms):
    if (forms is None):
        return None
    else:
        return cons([name, head(forms)], macros__as_thread_bindings(name, tail(forms)))

# Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts.
# local
def macros__expand_cond_thread(acc, clauses, vgs, idx):
    if (clauses is None):
        return acc
    elif (tail(clauses) is None):
        raise RuntimeError("cond->: expected an even number of test/form clauses")
    else:
        test = head(clauses)
        step = head(tail(clauses))
        rest = tail(tail(clauses))
        step_expr = macros__thread_step(acc, step, "cond->")
        branch = [sym("if"), test, step_expr, acc]
        if (rest is None):
            return branch
        else:
            vsym = string_to_symbol((str(vgs) + ("_" + str(idx))))
            return [sym("let"), [[vsym, branch]], macros__expand_cond_thread(vsym, rest, vgs, (idx + 1))]

# Pre-validates every (var expr) entry in a binding list for a named macro before expansion.
# local
def macros__check_bnds_for(bnds, who):
    if (bnds is None):
        return True
    else:
        _b = macros__check_binding_pair(head(bnds), who)
        return macros__check_bnds_for(tail(bnds), who)

# Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors.
# local
def macros__valid_fn_sym_p(s):
    if (macros__valid_sym_p(s) is None):
        return None
    else:
        low = string_downcase(str(s))
        return (
            al_bool((not al_equal(low, "_"))) and
            (
                al_bool((string_find(low, "|", 0) >= 0)) or
                al_bool((string_find(
                    "|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/newtype|macros/do-with|",
                    ("|" + (low + "|")),
                    0
                ) < 0))
            )
        )

# Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
# validating constructor symbols, proper-list bindings, and non-empty body.
# local
def macros__parse_adt_let(arg1, rest, def_c1, def_c2, who):
    hc = (
        pairp(arg1) and
        (
            symbolp(head(arg1)) and
            (pairp(tail(arg1)) and (symbolp(nth(1, arg1)) and al_bool((tail(tail(arg1)) is None))))
        )
    )
    c1 = (head(arg1) if al_truthy(hc) else string_to_symbol(def_c1))
    c2 = (nth(1, arg1) if al_truthy(hc) else string_to_symbol(def_c2))
    bnds = (
        (head(rest) if pairp(rest) else raise_err((who + ": expected bindings and body")))
        if al_truthy(hc)
        else arg1
    )
    body = (tail(rest) if al_truthy(hc) else rest)
    if (al_truthy(hc) and
        (not (al_truthy(macros__valid_fn_sym_p(c1)) and al_truthy(macros__valid_fn_sym_p(c2))))):
        raise RuntimeError((who + ": invalid constructor pair " + format_sexp(arg1)))
    elif (al_truthy(hc) and al_equal(string_downcase(str(c1)), string_downcase(str(c2)))):
        raise RuntimeError((who + ": constructor pair must be distinct " + format_sexp(arg1)))
    elif (macros__proper_list_p(bnds) is None):
        raise RuntimeError((who + ": bindings must be a proper list"))
    elif (macros__proper_list_p(body) is None):
        raise RuntimeError((who + ": body must be a proper list"))
    elif (body is None):
        raise RuntimeError((who + ": expected body"))
    else:
        _ok = macros__check_bnds_for(bnds, who)
        return [c1, c2, bnds, body]

# Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor.
# local
def macros__expand_let_result(bnds, body, rgs, idx, ok_ctor, err_ctor):
    if (bnds is None):
        return macros__seq_body(body)
    else:
        b = head(bnds)
        var = head(b)
        expr = nth(1, b)
        rsym = string_to_symbol((str(rgs) + ("_" + str(idx))))
        rest = macros__expand_let_result(tail(bnds), body, rgs, (idx + 1), ok_ctor, err_ctor)
        return [
            sym("let"),
            [[rsym, expr]],
            [
                sym("match"),
                rsym,
                [[err_ctor, sym("_")], rsym],
                macros__adt_let_success_arm(ok_ctor, var, rsym, rest)
            ]
        ]

# Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor.
# local
def macros__expand_let_some(bnds, body, ogs, idx, some_ctor, none_ctor):
    if (bnds is None):
        return macros__seq_body(body)
    else:
        b = head(bnds)
        var = head(b)
        expr = nth(1, b)
        osym = string_to_symbol((str(ogs) + ("_" + str(idx))))
        rest = macros__expand_let_some(tail(bnds), body, ogs, (idx + 1), some_ctor, none_ctor)
        return [
            sym("let"),
            [[osym, expr]],
            [sym("match"), osym, [[none_ctor], osym], macros__adt_let_success_arm(some_ctor, var, osym, rest)]
        ]

# Expands only the required short-circuit checks. A user binding can be the test itself because nil is
# returned unconditionally on failure. A final body-less initializer is already the result.
# local
def macros__expand_and_let(bnds, body):
    if (bnds is None):
        if (body is None):
            return [sym("quote"), True]
        else:
            return macros__seq_body(body)
    else:
        b = head(bnds)
        rem = tail(bnds)
        var = head(b)
        if ((rem is None) and (body is None)):
            return head(tail(b))
        else:
            return [sym("let"), [b], [sym("if"), var, macros__expand_and_let(rem, body), None]]

# Checks that a symbol is a legal user type or type-parameter name, excluding builtins and '_'.
# local
def macros__valid_type_ident_p(s):
    return (
        (
            lambda low:
                (
                    al_bool((string_find(low, "|", 0) >= 0)) or
                    al_bool((string_find(
                        "|any|t|nil|_|?|or|tuple|future|i64|int|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|data|type|module|import|",
                        ("|" + (low + "|")),
                        0
                    ) < 0))
                )
        )(string_downcase(str(s)))
        if al_truthy(macros__valid_binder_p(s))
        else None
    )

# Validates generic newtype type parameters and rejects duplicates (case-insensitively, including the type name).
# local
def macros__check_newtype_tparams(ps, seen):
    if (ps is None):
        return True
    else:
        tp = head(ps)
        low = (
            string_downcase(str(tp))
            if al_truthy(macros__valid_type_ident_p(tp))
            else raise_err(("newtype: invalid type parameter " + format_sexp(tp)))
        )
        if al_truthy(member(low, seen)):
            raise RuntimeError(("newtype: duplicate type parameter " + format_sexp(tp)))
        else:
            return macros__check_newtype_tparams(tail(ps), cons(low, seen))

# Validates a newtype header as either a plain type identifier or (Name tp1 ...) with >=1 unique type params.
# local
def macros__check_newtype_hdr(hdr):
    if symbolp(hdr):
        if al_truthy(macros__valid_type_ident_p(hdr)):
            return True
        else:
            raise RuntimeError(("newtype: invalid type name " + format_sexp(hdr)))
    elif (pairp(hdr) and
        al_truthy(macros__proper_list_p(hdr)) and
        al_truthy(macros__valid_type_ident_p(head(hdr)))):
        if pairp(tail(hdr)):
            return macros__check_newtype_tparams(tail(hdr), [string_downcase(str(head(hdr)))])
        else:
            raise RuntimeError(("newtype: generic type header expects at least 1 type parameter " + format_sexp(hdr)))
    else:
        raise RuntimeError(("newtype: invalid type header " + format_sexp(hdr)))

# Permits base type symbols including qualified module types and !-prefixed linear types while rejecting '_'.
# local
def macros__valid_type_sym_p(s):
    return (
        (
            lambda low:
                (
                    lambda n:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    lambda base:
                                                        (
                                                            lambda p:
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                macros__valid_sym_p(string_to_symbol(base))
                                                                                if al_equal(al_at(p, 1), [string_to_symbol(base)])
                                                                                else None
                                                                            )
                                                                            if al_eq(al_at(p, 0), sym("ok"))
                                                                            else None
                                                                        )
                                                                        if (not al_num_eq(al_at(base, 0), 47))
                                                                        else None
                                                                    )
                                                                    if (not al_equal(base, "_"))
                                                                    else None
                                                                )
                                                        )(try_parse_lisp(base))
                                                )(al_sub(low, 1, n))
                                                if (n > 1)
                                                else None
                                            )
                                            if al_num_eq(al_at(low, 0), 33)
                                            else macros__valid_sym_p(s)
                                        )
                                        if (not al_num_eq(al_at(low, (n - 1)), 47))
                                        else None
                                    )
                                    if (not al_num_eq(al_at(low, 0), 47))
                                    else None
                                )
                                if (not al_equal(low, "_"))
                                else None
                            )
                            if (n > 0)
                            else None
                        )
                )(al_len(low))
        )(string_downcase(str(s)))
        if symbolp(s)
        else None
    )

# Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely.
# local
def macros__do_with_shadowed_p(bf_low, bnds):
    if ((bnds is None) or (tail(bnds) is None)):
        return None
    else:
        return (
            True
            if al_equal(string_downcase(str(head(head(bnds)))), bf_low)
            else macros__do_with_shadowed_p(bf_low, tail(bnds))
        )

# Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards.
# local
def macros__expand_do_with(bf, bnds, body, dgs, idx):
    if (bnds is None):
        return macros__seq_body(body)
    else:
        b = head(bnds)
        var = head(b)
        p = (string_to_symbol((str(dgs) + ("_" + str(idx)))) if al_equal(str(var), "_") else var)
        k = [sym("lambda"), [p], macros__expand_do_with(bf, tail(bnds), body, dgs, (idx + 1))]
        return [bf, nth(1, b), k]

# Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
# macro
def macros__when(cond, *body):
    return [sym("if"), cond, macros__seq_body(body), None]

# Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
# macro
def macros__unless(cond, *body):
    return [sym("if"), cond, None, macros__seq_body(body)]

# Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
# or evaluates the optional single else expression (default nil) otherwise.
# macro
def macros__if_let(bnd, then, *else_):
    _ok = macros__check_binding_pair(bnd, "if-let")
    if (pairp(else_) and pairp(tail(else_))):
        raise RuntimeError("if-let: expected at most 1 else expression")
    else:
        else_expr = (None if (else_ is None) else head(else_))
        return [sym("let"), [[sym("val#"), nth(1, bnd)]], [sym("if"), sym("val#"), [sym("let"), [[head(bnd), sym("val#")]], then], else_expr]]

# Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
# macro
def macros__when_let(bnd, *body):
    _ok = macros__check_binding_pair(bnd, "when-let")
    val = sym("val#")
    then = (None if (body is None) else [sym("let"), [[head(bnd), val]], macros__seq_body(body)])
    return [sym("let"), [[val, head(tail(bnd))]], [sym("if"), val, then, None]]

# Thread-first macro: pipes x as the first argument through each successive step form or symbol.
# macro
def macros___to_(x, *steps):
    return macros__thread_first_loop(x, steps)

# Evaluates expr once, threads it as the first argument into each step, and returns that original value.
# macro
def macros__doto(expr, *steps):
    if (steps is None):
        return expr
    else:
        vs = sym("v#")
        forms = macros__doto_steps(vs, steps, None)
        return cons(sym("let"), cons([[vs, expr]], forms))

# Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
# macro
def macros__let_ok(bnds, *body):
    if (macros__proper_list_p(bnds) is None):
        raise RuntimeError("let-ok: bindings must be a proper list")
    else:
        _ok = macros__check_bnds_for(bnds, "let-ok")
        return macros__expand_let_ok(bnds, body, sym("r#"), sym("v#"), 0)

# Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
# macro
def macros__cond_let(*clauses):
    return macros__expand_cond_let(clauses, sym("t#"), 0)

# Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
# macro
def macros__some_to_(x, *forms):
    if (macros__proper_list_p(forms) is None):
        raise RuntimeError("some->: steps must be a proper list")
    else:
        return macros__expand_some_thread(x, forms, sym("s#"), 0)

# Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
# macro
def macros__as_to_(expr, name, *forms):
    if (macros__valid_binder_p(name) is None):
        raise RuntimeError(("as->: invalid binding variable " + format_sexp(name)))
    elif (macros__proper_list_p(forms) is None):
        raise RuntimeError("as->: forms must be a proper list")
    elif (forms is None):
        return expr
    else:
        return [sym("let*"), [[name, expr], *(macros__as_thread_bindings(name, forms))], name]

# Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
# macro
def macros__cond_to_(expr, *clauses):
    if (macros__proper_list_p(clauses) is None):
        raise RuntimeError("cond->: clauses must be a proper list")
    elif (clauses is None):
        return expr
    else:
        vgs = sym("v#")
        v0 = string_to_symbol((str(vgs) + "_0"))
        return [sym("let"), [[v0, expr]], macros__expand_cond_thread(v0, clauses, vgs, 1)]

# SRFI-2 style short-circuiting sequential let*.
# Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
# immediately without evaluating remaining bindings or body.
# When all bindings are truthy:
#   - non-empty body -> evaluates (progn ,@body)
#   - empty body, non-empty bindings -> returns the last bound var's value
#   - empty bindings and empty body -> returns t
# macro
def macros__and_let_star_(bindings, *body):
    if (macros__proper_list_p(bindings) is None):
        raise RuntimeError("and-let*: bindings must be a proper list")
    elif (macros__proper_list_p(body) is None):
        raise RuntimeError("and-let*: body must be a proper list")
    else:
        _ok = macros__check_bnds_for(bindings, "and-let*")
        return macros__expand_and_let(bindings, body)

# Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
# or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
# macro
def macros__let_result(arg1, *rest):
    p = macros__parse_adt_let(arg1, rest, "result/Ok", "result/Err", "let-result")
    return macros__expand_let_result(nth(2, p), nth(3, p), sym("r#"), 0, nth(0, p), nth(1, p))

# Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
# or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
# macro
def macros__let_some(arg1, *rest):
    p = macros__parse_adt_let(arg1, rest, "result/Some", "result/None", "let-some")
    return macros__expand_let_some(nth(2, p), nth(3, p), sym("o#"), 0, nth(0, p), nth(1, p))

# Defines a zero-overhead nominal single-field struct wrapper (top-level only; inside (module ...),
# write (struct Name ((field BaseType))) directly since modules expand before user macros).
# macro
def macros__newtype(hdr, base_type, *rest):
    _h = macros__check_newtype_hdr(hdr)
    _t = (
        True
        if (al_truthy(macros__valid_type_sym_p(base_type)) or
            (pairp(base_type) and
                al_truthy(macros__proper_list_p(base_type)) and
                al_truthy(macros__valid_type_sym_p(head(base_type))) and
                pairp(tail(base_type))))
        else raise_err(("newtype: invalid base type " + format_sexp(base_type)))
    )
    field = (sym("val") if (rest is None) else ((
        lambda f:
            (
                f
                if (al_truthy(macros__valid_binder_p(f)) and
                    (not al_equal(str(f), "_")) and
                    (not al_equal(string_downcase(str(f)), "p")))
                else raise_err(("newtype: invalid field name " + format_sexp(f)))
            )
    )(head(rest)) if (pairp(rest) and (tail(rest) is None)) else raise_err("newtype: expected (newtype Name BaseType [field-name])")))
    return [sym("struct"), hdr, [[field, base_type]]]

# Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
# direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
# macro
def macros__do_with(bind_fn, bindings, *body):
    if (not (al_truthy(macros__valid_fn_sym_p(bind_fn)) or
        (pairp(bind_fn) and al_truthy(macros__proper_list_p(bind_fn))))):
        raise RuntimeError(("do-with: invalid bind function " + format_sexp(bind_fn)))
    elif (macros__proper_list_p(bindings) is None):
        raise RuntimeError("do-with: bindings must be a proper list")
    elif (macros__proper_list_p(body) is None):
        raise RuntimeError("do-with: body must be a proper list")
    elif (body is None):
        raise RuntimeError("do-with: expected body")
    else:
        _bs = macros__check_bnds_for(bindings, "do-with")
        if (bindings is None):
            return [sym("let"), [[sym("bf#"), bind_fn]], macros__seq_body(body)]
        elif (symbolp(bind_fn) and
            (macros__do_with_shadowed_p(string_downcase(str(bind_fn)), bindings) is None)):
            return macros__expand_do_with(bind_fn, bindings, body, sym("d#"), 0)
        else:
            bfsym = sym("bf#")
            return [sym("let"), [[bfsym, bind_fn]], macros__expand_do_with(bfsym, bindings, body, sym("d#"), 0)]

# Emits the success arm, binding '_' lexically instead of treating it as a match wildcard.
# local
def macros__adt_let_success_arm(ctor, var, scrutinee, rest):
    if al_eq(var, sym("_")):
        payload = string_to_symbol((str(scrutinee) + "_value"))
        return [[ctor, payload], [sym("let"), [[var, payload]], rest]]
    else:
        return [[ctor, var], rest]

