# [Alien pure view (python) | 17 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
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

# export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*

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
        elif ((n >= 5) and al_equal(al_sub(low, 0, 5), "__xa_")):
            return None
        elif ((n >= 6) and al_equal(al_sub(low, 0, 6), "__xam_")):
            return None
        elif ((n >= 7) and al_equal(al_sub(low, 0, 7), "xa-std-")):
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
    if (pairp(bnd) and pairp(tail(bnd)) and (tail(tail(bnd)) is None) and al_truthy(macros__valid_binder_p(head(bnd)))):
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

# Rewrites each doto step to take the shared target gensym as its first argument in original order.
# local
def macros__doto_steps(vsym, steps, acc):
    if (steps is None):
        return reverse(acc)
    else:
        return macros__doto_steps(vsym, tail(steps), cons(macros__thread_step(vsym, head(steps), "doto"), acc))

# Pre-validates every (var expr) entry in a let-ok binding list before expansion.
# local
def macros__check_let_ok_bnds(bnds):
    if (bnds is None):
        return True
    else:
        _b = macros__check_binding_pair(head(bnds), "let-ok")
        return macros__check_let_ok_bnds(tail(bnds))

# Expands let-ok into nested hygienic match forms that short-circuit on err/nil pairs or #(err _)
# and unwrap ok/t payloads, raising a runtime error on any unrecognized result shape.
# local
def macros__expand_let_ok(bnds, body, rgs, vgs, idx):
    if (bnds is None):
        return macros__seq_body(body)
    else:
        b = head(bnds)
        var = head(b)
        expr = nth(1, b)
        rsym = string_to_symbol((str(rgs) + ("_" + str(idx))))
        vsym = string_to_symbol((str(vgs) + ("_" + str(idx))))
        rest = macros__expand_let_ok(tail(bnds), body, rgs, vgs, (idx + 1))
        return [sym("let"), [[rsym, expr]], [sym("if"), [sym("match"), rsym, [[sym("or"), [sym("cons"), [sym("quote"), sym("err")], sym("_")], [sym("cons"), None, sym("_")], [sym("vec"), [sym("quote"), sym("err")], sym("_")]], [sym("quote"), True]], [sym("_"), None]], rsym, [sym("let"), [[var, [sym("match"), rsym, [[sym("cons"), [sym("quote"), sym("ok")], vsym], vsym], [[sym("cons"), True, vsym], vsym], [[sym("vec"), [sym("quote"), sym("ok")], vsym], vsym], [sym("_"), [sym("error"), "let-ok: expected ok/err result"]]]]], rest]]]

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

# Pre-validates every (var expr) entry in an and-let* binding list before expansion.
# local
def macros__check_and_let_bnds(bnds):
    if (bnds is None):
        return True
    else:
        _b = macros__check_binding_pair(head(bnds), "and-let*")
        return macros__check_and_let_bnds(tail(bnds))

# Builds the short-circuiting let/if chain for and-let*, yielding the last bound value when
# body is empty or t when both bindings and body are empty.
# local
def macros__expand_and_let(bnds, body, vgs, idx, last_vsym):
    if (bnds is None):
        if (not (body is None)):
            return macros__seq_body(body)
        elif (last_vsym is None):
            return [sym("quote"), True]
        else:
            return last_vsym
    else:
        b = head(bnds)
        var = head(b)
        expr = nth(1, b)
        vsym = string_to_symbol((str(vgs) + ("_" + str(idx))))
        rem = tail(bnds)
        rest = macros__expand_and_let(rem, body, vgs, (idx + 1), vsym)
        then_expr = (vsym if ((rem is None) and (body is None)) else [sym("let"), [[var, vsym]], rest])
        return [sym("let"), [[vsym, expr]], [sym("if"), vsym, then_expr, None]]

# Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
defmacro(when, None, (quasiquote((None if al_truthy(unquote(cond)) else None)) if (body is None) else (quasiquote((unquote(head(body)) if al_truthy(unquote(cond)) else None)) if (tail(body) is None) else quasiquote((unquote_splicing(body) if al_truthy(unquote(cond)) else None)))))

# Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
defmacro(unless, None, (quasiquote((None if al_truthy(unquote(cond)) else None)) if (body is None) else (quasiquote((None if al_truthy(unquote(cond)) else unquote(head(body)))) if (tail(body) is None) else quasiquote((None if al_truthy(unquote(cond)) else unquote_splicing(body))))))

# Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
# or evaluates the optional single else expression (default nil) otherwise.
defmacro(if_let, bnd(then, _rest, else_), (lambda _ok: (raise_err("if-let: expected at most 1 else expression") if (pairp(else_) and pairp(tail(else_))) else (lambda else_expr: quasiquote((lambda val_: ((lambda unquote: unquote(then))(val_) if al_truthy(val_) else unquote(else_expr)))(unquote(nth(1, bnd)))))((None if (else_ is None) else head(else_)))))(macros__check_binding_pair(bnd, "if-let")))

# Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
defmacro(when_let, bnd(_rest, body), (lambda _ok: (quasiquote((lambda val_: (None if al_truthy(val_) else None))(unquote(nth(1, bnd)))) if (body is None) else (quasiquote((lambda val_: ((lambda unquote: unquote(head(body)))(val_) if al_truthy(val_) else None))(unquote(nth(1, bnd)))) if (tail(body) is None) else quasiquote((lambda val_: ((lambda unquote: unquote_splicing(body))(val_) if al_truthy(val_) else None))(unquote(nth(1, bnd)))))))(macros__check_binding_pair(bnd, "when-let")))

# Thread-first macro: pipes x as the first argument through each successive step form or symbol.
defmacro(_to_, x(_rest, steps), macros__thread_first_loop(x, steps))

# Evaluates expr once, threads it as the first argument into each step, and returns that original value.
defmacro(doto, expr(_rest, steps), (expr if (steps is None) else (lambda vs: (lambda forms: quasiquote((lambda unquote: (unquote_splicing(forms), unquote(vs))[-1])(unquote(expr))))(macros__doto_steps(vs, steps, None)))(quasiquote(v_))))

# Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
defmacro(let_ok, bnds(_rest, body), (raise_err("let-ok: bindings must be a proper list") if (macros__proper_list_p(bnds) is None) else (lambda _ok: macros__expand_let_ok(bnds, body, quasiquote(r_), quasiquote(v_), 0))(macros__check_let_ok_bnds(bnds))))

# Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
defmacro(cond_let, _rest(clauses), macros__expand_cond_let(clauses, quasiquote(t_), 0))

# Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
defmacro(some_to_, x(_rest, forms), (raise_err("some->: steps must be a proper list") if (macros__proper_list_p(forms) is None) else macros__expand_some_thread(x, forms, quasiquote(s_), 0)))

# Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
defmacro(as_to_, expr(name, _rest, forms), (raise_err(("as->: invalid binding variable " + format_sexp(name))) if (macros__valid_binder_p(name) is None) else (raise_err("as->: forms must be a proper list") if (macros__proper_list_p(forms) is None) else (expr if (forms is None) else quasiquote((lambda unquote: (lambda unquote_splicing: unquote(name))(macros__as_thread_bindings(name, forms)))(unquote(expr)))))))

# Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
defmacro(cond_to_, expr(_rest, clauses), (raise_err("cond->: clauses must be a proper list") if (macros__proper_list_p(clauses) is None) else (expr if (clauses is None) else (lambda vgs: (lambda v0: [sym("let"), [[v0, expr]], macros__expand_cond_thread(v0, clauses, vgs, 1)])(string_to_symbol((str(vgs) + "_0"))))(quasiquote(v_)))))

# SRFI-2 style short-circuiting sequential let*.
# Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
# immediately without evaluating remaining bindings or body.
# When all bindings are truthy:
#   - non-empty body -> evaluates (progn ,@body)
#   - empty body, non-empty bindings -> returns the last bound var's value
#   - empty bindings and empty body -> returns t
defmacro(and_let_star_, bindings(_rest, body), (raise_err("and-let*: bindings must be a proper list") if (macros__proper_list_p(bindings) is None) else (raise_err("and-let*: body must be a proper list") if (macros__proper_list_p(body) is None) else (lambda _ok: macros__expand_and_let(bindings, body, quasiquote(a_), 0, None))(macros__check_and_let_bnds(bindings)))))

