# [Alien pure view (python) | 95 fns, 0 structs | 16 effectful]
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Lowercase method names of the `(trait ...)` forms in a module body, as an AVL set.
def xa_mod_own_trait_methods(body, acc):
    if (pairp(body) is None):
        return acc
    else:
        return xa_mod_own_trait_methods(tail(body), (
            xa_mpm_put_syms(xa_mod_spec_heads(xa_list_tail_safe(head(body), 2), None, None), acc)
            if al_equal(xa_mpm_head(head(body)), "trait")
            else acc
        ))

# Method names a trait body declares: a signature names itself by its head, a default method by the name after
# `def`, while a `:super` keyword and the supertrait spec that follows it name no method at all.
def xa_mod_spec_heads(ms, skip, acc):
    if (pairp(ms) is None):
        return acc
    else:
        x = head(ms)
        kw = ((xa_mod_kw_name_p(str(x)) if (not (x is None)) else None) if symbolp(x) else None)
        nm = (None if (al_truthy(skip) or al_truthy(kw)) else xa_mod_trait_elem_name(x))
        return xa_mod_spec_heads(tail(ms), kw, (acc if (nm is None) else cons(nm, acc)))

# Method name of one trait body element, or nil when it declares none.
def xa_mod_trait_elem_name(x):
    if (pairp(x) is None):
        return None
    elif (symbolp(head(x)) is None):
        return None
    elif al_truthy(xa_str_in(string_downcase(str(head(x))), "def", "def-", "defun", "defun-local")):
        return xa_def_hdr_name(xa_list_nth_safe(x, 1))
    elif (string_find(str(head(x)), "/", 0) >= 0):
        return None
    else:
        return head(x)

# Whether a symbol name is a keyword (`:super`).
def xa_mod_kw_name_p(s):
    return (al_bool((al_len(s) > 1)) and al_equal(al_sub(s, 0, 1), ":"))

# Tail of `x` after `n` elements, or nil when the structure runs out (improper lists included).
def xa_list_tail_safe(x, n):
    if (pairp(x) is None):
        return None
    elif (n <= 0):
        return x
    else:
        return xa_list_tail_safe(tail(x), (n - 1))

# Element `n` of `x`, or nil when `x` is shorter or improper.
def xa_list_nth_safe(x, n):
    tl = xa_list_tail_safe(x, n)
    if pairp(tl):
        return head(tl)
    else:
        return None

# Adds the lowercase names a `let`-style binding list binds to `bnd`, typed binders `((name T) init)` included.
def xa_mod_uses_bind_names(bs, bnd):
    if (pairp(bs) is None):
        return bnd
    else:
        return xa_mod_uses_bind_names(tail(bs), xa_mod_uses_bind_one(xa_mod_uses_bind_name(head(bs)), bnd))

# The name one binding pair binds, plain `(name init)` or typed `((name T) init)`, or nil.
def xa_mod_uses_bind_name(b):
    if (pairp(b) is None):
        return None
    else:
        h = head(b)
        if (symbolp(h) and (not (h is None))):
            return h
        elif (pairp(h) and symbolp(head(h)) and (not (head(h) is None))):
            return head(h)
        else:
            return None

# Adds one binder name to `bnd`.
def xa_mod_uses_bind_one(nm, bnd):
    if (nm is None):
        return bnd
    else:
        return xa_avl_put(string_downcase(str(nm)), True, bnd)

# Adds every lowercase symbol of a parameter list or match pattern to `bnd`.
def xa_mod_uses_pat_names(stk, bnd):
    if (stk is None):
        return bnd
    else:
        x = head(stk)
        rem = tail(stk)
        if (symbolp(x) and (not (x is None))):
            return xa_mod_uses_pat_names(rem, xa_avl_put(string_downcase(str(x)), True, bnd))
        elif pairp(x):
            return xa_mod_uses_pat_names(cons(head(x), cons(tail(x), rem)), bnd)
        else:
            return xa_mod_uses_pat_names(rem, bnd)

# Pushes each element of `xs` onto the call-head work stack under binder set `bnd`.
def xa_mod_uses_push(xs, bnd, stk):
    if (pairp(xs) is None):
        return stk
    else:
        return xa_mod_uses_push(tail(xs), bnd, cons(cons(head(xs), bnd), stk))

# Pushes each clause body of a `match` (`patp`: under the pattern's variables, never its constructor head) or of a
# `case` (its keys are data, and bind nothing).
def xa_mod_uses_clauses(cs, bnd, patp, stk):
    if (pairp(cs) is None):
        return stk
    else:
        return xa_mod_uses_clauses(tail(cs), bnd, patp, (
            lambda c:
                (
                    stk
                    if (pairp(c) is None)
                    else xa_mod_uses_push(xa_list_tail_safe(c, 1), (xa_mod_uses_pat_names(xa_mod_pat_vars(head(c)), bnd) if al_truthy(patp) else bnd), (xa_mod_uses_push(xa_mpat_dflt_exprs(head(c)), bnd, stk) if al_truthy(patp) else stk))
                )
        )(head(cs)))

# The variable positions of a match pattern: every element but a constructor head, which names a data variant.
def xa_mod_pat_vars(p):
    if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))):
        return xa_list_tail_safe(p, 1)
    else:
        return [p]

# Lowercase names called in head position by the work stack's expressions, as an AVL set. Lexically bound names
# (parameters, `let` / `bind` / `lambda` / `match` binders) and quoted data never count: only a call of a free name
# can be captured by a module-scope binding of that name. Threading steps (`->>`, `->`) name functions in argument
# position, and `quasiquote` templates are code wherever they unquote, so both are scanned.
def xa_mod_uses_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        it = head(stk)
        x = head(it)
        bnd = tail(it)
        rem = tail(stk)
        hn = (xa_mpm_head(x) if pairp(x) else "")
        if (pairp(x) is None):
            return xa_mod_uses_loop(rem, acc)
        elif al_truthy(xa_str_in(hn, "quote", "__xa_vec_lit")):
            return xa_mod_uses_loop(rem, acc)
        elif al_equal(hn, "quasiquote"):
            return xa_mod_uses_loop(xa_mod_uses_push(xa_chk_push_qq_unq_raw([cons(xa_list_nth_safe(x, 1), 0)], None), bnd, rem), acc)
        elif al_truthy(xa_str_in(hn, "let", "let*", "par-let")):
            return xa_mod_uses_loop(xa_mod_uses_let(x, hn, bnd, rem), acc)
        elif al_truthy(xa_str_in(hn, "lambda", "bind", "mv-let")):
            return xa_mod_uses_loop(xa_mod_uses_push(xa_list_tail_safe(x, (2 if al_equal(hn, "lambda") else 3)), xa_mod_uses_pat_names([xa_list_nth_safe(x, 1)], bnd), (rem if al_equal(hn, "lambda") else xa_mod_uses_push([xa_list_nth_safe(x, 2)], bnd, rem))), acc)
        elif al_truthy(xa_str_in(hn, "match", "recv-match")):
            return xa_mod_uses_loop(xa_mod_uses_clauses(xa_list_tail_safe(x, 2), bnd, True, xa_mod_uses_push([xa_list_nth_safe(x, 1)], bnd, rem)), acc)
        elif al_equal(hn, "case"):
            return xa_mod_uses_loop(xa_mod_uses_clauses(xa_list_tail_safe(x, 2), bnd, None, xa_mod_uses_push([xa_list_nth_safe(x, 1)], bnd, rem)), acc)
        elif al_equal(hn, "cond"):
            return xa_mod_uses_loop(xa_mod_uses_cond_clauses(xa_list_tail_safe(x, 1), bnd, rem), acc)
        elif al_truthy(xa_str_in(hn, "->>", "->")):
            return xa_mod_uses_loop(xa_mod_uses_steps(xa_list_tail_safe(x, 1), bnd, rem), acc)
        else:
            h = head(x)
            nm = (string_downcase(str(h)) if (symbolp(h) and (not (h is None))) else None)
            acc2 = (acc if ((nm is None) or (not (xa_sb_has_p(nm, bnd) is None))) else xa_avl_put(nm, True, acc))
            return xa_mod_uses_loop(xa_mod_uses_push((x if pairp(h) else xa_list_tail_safe(x, 1)), bnd, rem), acc2)

# Pushes a `let` family form: the body sees every binder, while a `let*` initializer sees only the binders before
# it and a `let` or `par-let` initializer only the outer ones.
def xa_mod_uses_let(x, hn, bnd, rem):
    bs = xa_list_nth_safe(x, 1)
    nb = xa_mod_uses_bind_names(bs, bnd)
    return xa_mod_uses_let_inits(bs, al_equal(hn, "let*"), bnd, xa_mod_uses_push(xa_list_tail_safe(x, 2), nb, rem))

# Pushes each initializer of a binding list under the binders in scope for it.
def xa_mod_uses_let_inits(bs, seq, bnd, stk):
    if (pairp(bs) is None):
        return stk
    else:
        return xa_mod_uses_let_inits(tail(bs), seq, (xa_mod_uses_bind_one(xa_mod_uses_bind_name(head(bs)), bnd) if al_truthy(seq) else bnd), xa_mod_uses_push(xa_list_tail_safe(head(bs), 1), bnd, stk))

# Pushes the steps of a `->>` / `->` chain: a bare symbol step names the function the chain calls.
def xa_mod_uses_steps(xs, bnd, stk):
    if (pairp(xs) is None):
        return stk
    else:
        return xa_mod_uses_steps(tail(xs), bnd, (
            cons(cons([head(xs)], bnd), stk)
            if (symbolp(head(xs)) and (not (head(xs) is None)))
            else cons(cons(head(xs), bnd), stk)
        ))

# Pushes every element of each `cond` clause: a clause is a test plus body forms, never a call.
def xa_mod_uses_cond_clauses(cs, bnd, stk):
    if (pairp(cs) is None):
        return stk
    else:
        return xa_mod_uses_cond_clauses(tail(cs), bnd, (xa_mod_uses_push(head(cs), bnd, stk) if pairp(head(cs)) else stk))

# Body forms of a definition: the `-> <type>` return annotation and the effect tags that follow it name types and
# effects, not calls, so the scanner starts after them.
def xa_mod_def_body(rest):
    if (pairp(rest) is None):
        return None
    elif (symbolp(head(rest)) and al_equal(str(head(rest)), "->")):
        return xa_mod_def_body(xa_list_tail_safe(rest, 2))
    elif al_truthy(xa_mod_eff_form_p(head(rest))):
        return xa_mod_def_body(tail(rest))
    else:
        return rest

# Whether a form is an effect tag (`!io`) or a list of them.
def xa_mod_eff_form_p(x):
    if (symbolp(x) and (not (x is None))):
        return xa_mod_bang_name_p(str(x))
    elif (pairp(x) and symbolp(head(x)) and (not (head(x) is None))):
        return xa_mod_bang_name_p(str(head(x)))
    else:
        return None

# Whether a symbol name starts with `!`.
def xa_mod_bang_name_p(s):
    return (al_bool((al_len(s) > 1)) and al_equal(al_sub(s, 0, 1), "!"))

# Adds the lowercase parameter names of a definition header's parameter list to `bnd`.
def xa_mod_uses_param_names(ps, bnd):
    if (pairp(ps) is None):
        return bnd
    else:
        return xa_mod_uses_param_names(tail(ps), (
            lambda p:
                (xa_avl_put(string_downcase(str(p)), True, bnd) if (symbolp(p) and (not (p is None))) else (xa_avl_put(string_downcase(str(head(p))), True, bnd) if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))) else bnd))
        )(head(ps)))

# Call heads of one module-body form: a definition's body under its parameter names, an impl block's methods, or a
# top-level expression. A `defmacro` body is walked raw (every symbol of a template can become a call head), and
# declarations and `import` / `export` clauses name nothing the body calls.
def xa_mod_form_uses(f, acc):
    hn = xa_mpm_head(f)
    if al_truthy(xa_str_in(hn, "import", "export", "type")):
        return acc
    elif al_truthy(xa_str_in(hn, "struct", "defstruct")):
        return xa_mod_uses_loop(xa_mod_uses_specs(xa_list_tail_safe(f, 2), None, None), acc)
    elif al_equal(hn, "data"):
        return xa_mod_uses_loop(xa_mod_uses_variant_specs(xa_list_tail_safe(f, 2), None), acc)
    elif al_equal(hn, "trait"):
        return xa_mod_trait_uses(xa_list_tail_safe(f, 2), acc)
    elif (al_equal(hn, "defmacro") and pairp(tail(f))):
        return xa_mpm_sym_set_loop([xa_list_tail_safe(f, 2)], acc)
    elif (al_truthy(xa_str_in(hn, "def", "def-", "defun", "defun-local")) and pairp(tail(f))):
        bnd = xa_mod_uses_param_names(xa_list_nth_safe(f, 2), None)
        return xa_mod_uses_loop(xa_mod_uses_push(xa_mod_def_body(xa_list_tail_safe(f, 3)), bnd, xa_mod_uses_specs(xa_list_nth_safe(f, 2), bnd, None)), acc)
    elif (al_equal(hn, "impl") and pairp(tail(f))):
        return xa_mod_impl_uses(xa_list_tail_safe(f, 2), acc)
    else:
        return xa_mod_uses_loop([cons(f, None)], acc)

# Pushes the refinement predicate of each `(name type pred ...)` spec: a predicate is code, a type is not.
def xa_mod_uses_specs(ps, bnd, stk):
    if (pairp(ps) is None):
        return stk
    else:
        return xa_mod_uses_specs(tail(ps), bnd, (xa_mod_uses_push(xa_list_tail_safe(head(ps), 2), bnd, stk) if pairp(head(ps)) else stk))

# Pushes the refinement predicates of every variant's fields in a `data` declaration.
def xa_mod_uses_variant_specs(vs, stk):
    if (pairp(vs) is None):
        return stk
    else:
        return xa_mod_uses_variant_specs(tail(vs), (xa_mod_uses_specs(xa_list_tail_safe(head(vs), 1), None, stk) if pairp(head(vs)) else stk))

# Call heads of the default method bodies a trait declaration carries; its signatures declare no calls.
def xa_mod_trait_uses(ms, acc):
    if (pairp(ms) is None):
        return acc
    else:
        return xa_mod_trait_uses(tail(ms), (
            xa_mod_form_uses(head(ms), acc)
            if (pairp(head(ms)) and
                symbolp(head(head(ms))) and
                al_truthy(xa_str_in(string_downcase(str(head(head(ms)))), "def", "def-", "defun", "defun-local")))
            else acc
        ))

# Call heads of an impl block's method definitions.
def xa_mod_impl_uses(ms, acc):
    if (pairp(ms) is None):
        return acc
    else:
        return xa_mod_impl_uses(tail(ms), (xa_mod_form_uses(head(ms), acc) if pairp(head(ms)) else acc))

# Call heads of a whole module body.
def xa_mod_body_uses(body, acc):
    if (pairp(body) is None):
        return acc
    else:
        return xa_mod_body_uses(tail(body), xa_mod_form_uses(head(body), acc))

# Adds each name of `ks` the module body calls to `acc` as `name -> "<what> in module <mname>"`, skipping the
# methods of its own traits (`own`), which shadow a top-level trait's method of the same name by design; `pfx` is
# nil for the body's own definitions and macros or the module an unqualified import binds `ks` from.
def xa_mod_scope_binds(ks, own, uses, pfx, mname, acc):
    if (ks is None):
        return acc
    else:
        return xa_mod_scope_binds(tail(ks), own, uses, pfx, mname, (
            acc
            if (al_truthy(xa_sb_has_p(head(ks), own)) or (xa_sb_has_p(head(ks), uses) is None))
            else xa_avl_put(
                head(ks),
                ((
                    ("the definition of " + head(ks))
                    if (pfx is None)
                    else ("imported " + (pfx + ("/" + head(ks))))
                ) + (" in module " + mname)),
                acc
            )
        ))

# Adds the names each unqualified `(import ...)` clause of a module body binds and calls (`:only` names, or every
# export when there is neither `:as` nor `:only`) to `acc` through `xa-mod-scope-binds`.
def xa_mod_import_binds(body, modmap, uses, mname, acc):
    if (pairp(body) is None):
        return acc
    else:
        f = head(body)
        tname = (
            string_downcase(str(nth(1, f)))
            if (al_equal(xa_mpm_head(f), "import") and pairp(tail(f)) and symbolp(nth(1, f)))
            else None
        )
        mhit = (None if (tname is None) else xa_avl_get(tname, modmap))
        expmap = (None if (mhit is None) else nth(0, tail(mhit)))
        opts = (
            None
            if (mhit is None)
            else xa_mod_parse_imp_opts(tail(tail(f)), tname, expmap, None, None, None)
        )
        ks = (
            None
            if ((opts is None) or (not (nth(0, opts) is None)))
            else xa_avl_keys_stk([(nth(1, opts) if al_truthy(nth(2, opts)) else expmap)], None)
        )
        return xa_mod_import_binds(tail(body), modmap, uses, mname, xa_mod_scope_binds(ks, None, uses, tname, mname, acc))

# Every unqualified name the `(module ...)` bodies of `forms` bind and call, merged into one map
# `name -> "<what> in module <m>"` for the trait-method capture checks.
def xa_mod_scope_binds_all(forms, modmap, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        mname = (
            string_downcase(str(nth(1, f)))
            if (al_equal(xa_mpm_head(f), "module") and pairp(tail(f)) and symbolp(nth(1, f)))
            else None
        )
        mhit = (None if (mname is None) else xa_avl_get(mname, modmap))
        body = (None if (mhit is None) else tail(tail(f)))
        uses = (None if (mhit is None) else xa_mod_body_uses(body, None))
        return xa_mod_scope_binds_all(tail(forms), modmap, (
            acc
            if (uses is None)
            else xa_mod_import_binds(body, modmap, uses, mname, xa_mod_scope_binds(xa_avl_keys_stk([nth(1, tail(mhit))], None), xa_mod_own_trait_methods(body, None), uses, None, mname, acc))
        ))

# Module-scope bindings of a unit's own modules, collected before macro expansion flattens them so every wave's
# macro-generated top-level `(trait ...)` is checked against them too (`xa-umac-chk-scope-traits`).
def xa_mod_scope_bind_map(forms, ifm):
    outer_types = xa_mod_ifm_types(ifm, None)
    seed_mods = xa_mod_ifm_mods(ifm, None)
    global_types = xa_mod_prescan_types(forms, outer_types)
    global_decls = xa_mod_put_tdecls(xa_avl_keys_stk([global_types], None), global_types, None)
    mod_exptyps = xa_mod_prescan_mod_exptyps(
        forms,
        xa_mod_seed_exptyps(xa_avl_keys_stk([seed_mods], None), seed_mods, None)
    )
    col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps)
    return xa_mod_scope_binds_all(forms, nth(0, col), None)

# A trait method visible in a module body (a top-level trait's, or one a sibling interface seeds) may not be called
# there under a name an unqualified binding of that body takes (a definition, a macro or an unqualified import),
# exactly as at the top level: the binding would silently capture the call.
def xa_mod_chk_scope_traits(forms, ifm, modmap):
    binds = (None if (modmap is None) else xa_mod_scope_binds_all(forms, modmap, None))
    if (binds is None):
        return True
    else:
        return xa_umac_chk_scope_traits((forms if (ifm is None) else xa_append_fast(forms, ifm)), binds)

# Rejects any top-level trait of `forms`, written or emitted by a macro wave, whose method name a module-scope
# binding of `binds` takes and calls.
def xa_umac_chk_scope_traits(forms, binds):
    if (binds is None):
        return True
    else:
        hit = xa_tr_macro_hit(xa_mod_trait_forms(forms, None), binds)
        if (hit is None):
            return True
        else:
            raise RuntimeError(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with " + tail(xa_avl_get(head(hit), binds))))))))

# The top-level `(trait ...)` forms and seeded `__xa_trait_meta` records of `forms`, in order.
def xa_mod_trait_forms(forms, acc):
    if (pairp(forms) is None):
        return reverse(acc)
    else:
        hn = xa_mpm_head(head(forms))
        return xa_mod_trait_forms(tail(forms), (
            cons(head(forms), acc)
            if al_truthy(xa_str_in(hn, "trait", "__xa_trait_meta", "__xa_trait_meta2"))
            else acc
        ))

# Union the unit's written module privacy with its authenticated expansion metadata; written ownership wins.
def xa_mod_unit_privmap(forms, ifm, xme):
    own = (tail(xa_mod_unit_iface(forms, ifm)) if al_truthy(xa_mod_has_forms_p(forms)) else None)
    if (xme is None):
        return own
    else:
        return xa_mod_priv_union(xa_avl_keys_stk([xme], None), xme, own)

# Adds the entries of `src` that `dst` does not already own.
def xa_mod_priv_union(ks, src, dst):
    if (ks is None):
        return dst
    else:
        return xa_mod_priv_union(tail(ks), src, (
            xa_avl_put(head(ks), tail(xa_avl_get(head(ks), src)), dst)
            if (xa_avl_get(head(ks), dst) is None)
            else dst
        ))

# Write privacy, optional vector aliases, and optional module interface metas in the authenticated XME payload.
def xa_mod_privmeta_src_ex(privmap, aliases, mod_metas):
    if ((privmap is None) and (aliases is None) and (mod_metas is None)):
        return None
    else:
        pm = [sym("quote"), xa_mod_priv_alist(xa_avl_keys_stk([privmap], None), privmap, None)]
        if (not (mod_metas is None)):
            return [
                sym("__xa_mod_priv_meta"),
                pm,
                [sym("quote"), aliases],
                [sym("quote"), xa_xao_mod_metas_to_entries(mod_metas, None)]
            ]
        elif (aliases is None):
            return [sym("__xa_mod_priv_meta"), pm]
        else:
            return [sym("__xa_mod_priv_meta"), pm, [sym("quote"), aliases]]

# Write privacy and optional vector aliases only in the authenticated XME payload, never ordinary source text.
def xa_mod_privmeta_src(privmap, aliases):
    return xa_mod_privmeta_src_ex(privmap, aliases, None)

# `((name . owner) ...)` of a privacy map, in canonical key order.
def xa_mod_priv_alist(ks, privmap, acc):
    if (ks is None):
        return reverse(acc)
    else:
        return xa_mod_priv_alist(tail(ks), privmap, cons(cons(head(ks), tail(xa_avl_get(head(ks), privmap))), acc))

# Whether `forms` carry a top-level privacy record.
def xa_mod_has_privmeta_p(forms):
    if (pairp(forms) is None):
        return None
    elif al_equal(xa_mpm_head(head(forms)), "__xa_mod_priv_meta"):
        return True
    else:
        return xa_mod_has_privmeta_p(tail(forms))

# Decode authenticated XME records into `(list forms privmap mod-metas)` with shared vector identity restored.
def xa_mod_xao_xme_meta(forms):
    if (xa_mod_has_privmeta_p(forms) is None):
        return [forms, None, None]
    else:
        return xa_mod_xao_privmeta_loop(forms, None, None, None, None)

# Decode the authenticated XME records, returning `(forms . privmap)` with shared vector identity restored.
def xa_mod_xao_privmeta(forms):
    r = xa_mod_xao_xme_meta(forms)
    return cons(nth(0, r), nth(1, r))

# Separate metadata from code before restoring aliases; ordinary compiler entry points reject the record.
def xa_mod_xao_privmeta_loop(forms, pm, aliases, mods, acc):
    if (pairp(forms) is None):
        return [xa_xme_restore_aliases(reverse(acc), aliases), pm, mods]
    else:
        f = head(forms)
        if al_equal(xa_mpm_head(f), "__xa_mod_priv_meta"):
            a = xa_list_nth_safe(f, 2)
            m = xa_list_nth_safe(f, 3)
            nmods = (
                xa_append_fast(mods, xa_xao_read_pre_mods(xa_list_nth_safe(m, 1), None))
                if (pairp(m) and al_eq(head(m), sym("quote")))
                else mods
            )
            return xa_mod_xao_privmeta_loop(tail(forms), xa_mod_priv_from_src(xa_list_nth_safe(f, 1), pm), (xa_list_nth_safe(a, 1) if (pairp(a) and al_eq(head(a), sym("quote"))) else aliases), nmods, acc)
        else:
            return xa_mod_xao_privmeta_loop(tail(forms), pm, aliases, mods, cons(f, acc))

# Rebuilds a privacy map from the `((name . owner) ...)` alist a printed record carries; entries of any other shape
# are ignored, and a hand-written record can only make more names private, never fewer.
def xa_mod_priv_from_src(x, pm):
    return xa_mod_priv_put_alist((xa_list_nth_safe(x, 1) if (al_equal(xa_mpm_head(x), "quote") and pairp(tail(x))) else x), pm)

# Accumulating half of `xa-mod-priv-from-src`.
def xa_mod_priv_put_alist(al, pm):
    if (pairp(al) is None):
        return pm
    else:
        return xa_mod_priv_put_alist(tail(al), (
            lambda e:
                (
                    xa_avl_put(head(e), tail(e), pm)
                    if (pairp(e) and stringp(head(e)) and stringp(tail(e)))
                    else raise_err("Module error: malformed module privacy record")
                )
        )(head(al)))

# Leading `(module ...)` forms of `forms` and the forms after them: `(mods . rest)`.
def xa_mpp_split(forms, acc):
    if (pairp(forms) and al_equal(xa_mpm_head(head(forms)), "module")):
        return xa_mpp_split(tail(forms), cons(head(forms), acc))
    else:
        return cons(reverse(acc), forms)

# True when no form of `forms` is a `(module ...)` declaration.
def xa_mpp_no_mods_p(forms):
    if (pairp(forms) is None):
        return True
    elif al_equal(xa_mpm_head(head(forms)), "module"):
        return None
    else:
        return xa_mpp_no_mods_p(tail(forms))

# Body forms of module `mname` without the definitions the reference expansion pruned (`mname/name` absent from
# `rdefs`, e.g. helpers only its macros called).
def xa_mpp_keep_defs(body, mname, rdefs, acc):
    if (pairp(body) is None):
        return reverse(acc)
    else:
        nm = xa_umac_any_def_name(head(body))
        return xa_mpp_keep_defs(tail(body), mname, rdefs, (
            acc
            if ((not (nm is None)) and (xa_avl_get((mname + ("/" + nm)), rdefs) is None))
            else cons(head(body), acc)
        ))

# Header clauses with the macro names of `mset` dropped from every `(export ...)`: the expansion consumed the macros.
def xa_mpp_hdrs(hdrs, mset, acc):
    if (hdrs is None):
        return reverse(acc)
    else:
        f = head(hdrs)
        return xa_mpp_hdrs(tail(hdrs), mset, cons(
            (
                cons(head(f), xa_mpp_drop_syms(tail(f), mset, None))
                if al_equal(xa_mpm_head(f), "export")
                else f
            ),
            acc
        ))

# Elements of `syms` other than symbols naming a key of `mset`.
def xa_mpp_drop_syms(syms, mset, acc):
    if (pairp(syms) is None):
        return reverse(acc)
    else:
        return xa_mpp_drop_syms(tail(syms), mset, (
            acc
            if (symbolp(head(syms)) and
                (not (head(syms) is None)) and
                (not (xa_avl_get(string_downcase(str(head(syms))), mset) is None)))
            else cons(head(syms), acc)
        ))

# Expands a module body's own macros in isolation, as Tier 1 does (`xa-mpm-body-prep`, the waves, `xa-mpm-body-post`),
# returning `(t . expanded-body)`, or nil when any step rejects the body.
# !caps: (!try !jit)
def xa_mpp_expand_body(body):
    pr = xa_try((lambda : xa_mpm_body_prep(body)))
    if (not al_equal(al_at(pr, 0), sym("ok"))):
        return None
    else:
        res = xa_umac_run_pass_try_mpm(
            body,
            al_at(pr, 1),
            0,
            None,
            xa_umac_total_fuel(),
            None,
            None,
            xa_mpm_sym_set_loop([body], None)
        )
        if (head(res) is None):
            return None
        else:
            po = xa_try((lambda : xa_mpm_body_post(head(tail(res)), tail(tail(res)))))
            if al_equal(al_at(po, 0), sym("ok")):
                return cons(True, al_at(po, 1))
            else:
                return None

# Module form `mf` with its own macros expanded inside its body and the definitions the reference expansion pruned
# dropped (`xa-mpp-keep-defs`), or nil when its body cannot be expanded on its own.
# !caps: (!try !jit)
def xa_mpp_module(mf, rdefs):
    sp = xa_try((lambda : xa_mpm_split_body(tail(tail(mf)), None, None)))
    if (not al_equal(al_at(sp, 0), sym("ok"))):
        return None
    else:
        hdrs = head(al_at(sp, 1))
        body = tail(al_at(sp, 1))
        mset = xa_mpm_macro_names(body, None)
        eb = (cons(True, body) if (mset is None) else xa_mpp_expand_body(body))
        if (eb is None):
            return None
        else:
            return cons(
                sym("module"),
                cons(
                    nth(1, mf),
                    xa_append_fast(
                        xa_mpp_hdrs(hdrs, mset, None),
                        xa_mpp_keep_defs(tail(eb), string_downcase(str(nth(1, mf))), rdefs, None)
                    )
                )
            )

# `xa-mpp-module` of every leading module form, `(t . modules)`, or nil if any of them fails.
# !caps: (!try !jit)
def xa_mpp_modules(mods, rdefs, acc):
    if (mods is None):
        return cons(True, reverse(acc))
    else:
        m2 = xa_mpp_module(head(mods), rdefs)
        if (m2 is None):
            return None
        else:
            return xa_mpp_modules(tail(mods), rdefs, cons(m2, acc))

# `(import <mod> :only ())` for each module of `mods`: canonical qualified access with no unqualified binding.
def xa_mpp_imports(mods, acc):
    if (mods is None):
        return reverse(acc)
    else:
        return xa_mpp_imports(tail(mods), cons([sym("import"), nth(1, head(mods)), sym(":only"), None], acc))

# `xs` without its first `n` elements.
def xa_mpp_drop(xs, n):
    if ((n <= 0) or (pairp(xs) is None)):
        return xs
    else:
        return xa_mpp_drop(tail(xs), (n - 1))

# Module-preserving source of `forms0` equal (up to gensym numbering) to its flattened reference expansion `ref`, or
# nil: the leading modules stay `(module ...)` forms (own macros expanded inside, as in Tier 1), the rest comes from
# `ref`. Flattened text loses the privacy only `__xa_mod_priv_meta` gives struct/data/trait helpers, so a Tier-2
# cached build of it would export what the direct build keeps private; macro-free programs print the same way, so a
# Tier-1 pre-expanded bundle and its uncached original give identical `--expand-macros` text.
# !caps: (!try !jit)
def xa_mpp_source(forms0, ref):
    forms = xa_norm_vec_lits(forms0)
    sp = xa_mpp_split(forms, None)
    mods = head(sp)
    mr = (
        None
        if ((mods is None) or (xa_mpp_no_mods_p(tail(sp)) is None))
        else xa_mpp_modules(mods, xa_mpm_def_names(ref, None), None)
    )
    fr = (None if (mr is None) else xa_try((lambda : xa_mpm_flatten(tail(mr)))))
    if ((fr is None) or (not al_equal(al_at(fr, 0), sym("ok")))):
        return None
    else:
        cand = xa_append_fast(
            tail(mr),
            xa_append_fast(xa_mpp_imports(mods, None), xa_mpp_drop(ref, xa_list_len(al_at(fr, 1))))
        )
        txt = xa_fmt_src_prog_loop(cand, None, xa_std_lparen(), xa_std_rparen())
        chk = xa_try(
            (lambda : (
                lambda back:
                    (None if al_truthy(xa_umac_has_defmacro_p(back)) else xa_expand_program(back))
            )(xa_norm_vec_lits(xa_std_parse_lisp(txt))))
        )
        if (al_equal(al_at(chk, 0), sym("ok")) and
            (not (al_at(chk, 1) is None)) and
            al_truthy(xa_mpm_alpha_eq(xa_norm_vec_lits(ref), xa_norm_vec_lits(al_at(chk, 1))))):
            return txt
        else:
            return None

# The private `(name . owning-module)` a lowercase name resolves to in `privmap`, or nil. An impl helper
# `__xat_impl_*` is as private as the trait it implements, and a specialization or check copy
# `<mod>/<fn>__xat_<suffix>` as its template `<mod>/<fn>`, so a macro synthesizing such a name reaches nothing
# the module keeps private.
def xa_mod_priv_hit(low, privmap):
    hit = xa_avl_get(low, privmap)
    if (not (hit is None)):
        return cons(low, tail(hit))
    else:
        tr = xa_tr_helper_trait(low)
        cut = (xa_tr_last_xat(low, 0, -1) if (tr is None) else -1)
        if (not (tr is None)):
            if (string_find(tr, "/", 0) < 0):
                return None
            else:
                return xa_mod_priv_hit(tr, privmap)
        elif ((cut > 0) and (string_find(low, "/", 0) >= 0)):
            return xa_mod_priv_hit(al_sub(low, 0, cut), privmap)
        else:
            return None

# Drops the `__xa_trait_meta` / impl records of traits a module keeps private, so a sibling unit never sees (or can
# name) a trait its owner does not export. A private trait named in a public signature stays visible so that
# signature keeps typechecking, matched by its full `<module>/<trait>` name: an unrelated public type of the same
# base name must not republish it.
def xa_xif_pub_trait_metas(metas, privmap, sig_types, acc):
    if (privmap is None):
        return metas
    elif (pairp(metas) is None):
        return reverse(acc)
    else:
        m = head(metas)
        nm = (string_downcase(nth(1, m)) if (pairp(m) and pairp(tail(m)) and stringp(nth(1, m))) else None)
        keep = (
            al_bool((nm is None)) or
            (
                al_bool((xa_mod_priv_hit(nm, privmap) is None)) or
                al_bool((not (xa_sb_has_p(nm, sig_types) is None)))
            )
        )
        return xa_xif_pub_trait_metas(tail(metas), privmap, sig_types, (cons(m, acc) if al_truthy(keep) else acc))

# Print the canonical macro expansion for tooling, preserving module structure when possible.
# !caps: (!try !jit)
def xa_expand_program_source(forms0):
    return xa_expand_program_source_mode(forms0, None)

# Return only the nocache marker when the expansion cannot be safely read back for compilation.
# !caps: (!try !jit)
def xa_expand_program_source_cacheable(forms0):
    return xa_expand_program_source_mode(forms0, True)

# Share the source printer, but let tooling request text even when flattening loses privacy or vector identity.
# !caps: (!try !jit)
def xa_expand_program_source_mode(forms0, cacheable):
    fp = xa_expand_program_pm(forms0, None)
    forms = head(fp)
    if (forms is None):
        return ""
    elif (al_truthy(cacheable) and al_truthy(xa_esq_loop(forms, {}))):
        return ";; xa-nocache: shared vector literal\n"
    else:
        mp = xa_mpp_source(forms0, forms)
        if stringp(mp):
            return mp
        else:
            loses_p = xa_mod_flat_drops_privacy_p(forms, tail(fp))
            if (al_truthy(cacheable) and al_truthy(loses_p)):
                return ";; xa-nocache: flattened module privacy\n"
            else:
                return ((xa_mod_nocache_marker() if al_truthy(loses_p) else "") + xa_fmt_src_prog_loop(forms, None, xa_std_lparen(), xa_std_rparen()))

# Whether flattening `forms` loses privacy the expansion knew: a definition keeps it as `defun-local`, but a
# `struct`, `data`, `trait` or `impl` declaration of a module with private names expands into helpers only the
# privacy map can mark, so text carrying one is not reusable.
def xa_mod_flat_drops_privacy_p(forms, privmap):
    if (privmap is None):
        return None
    else:
        return xa_mod_flat_decl_p(forms, xa_mod_priv_owners(xa_avl_keys_stk([privmap], None), privmap, None))

# The set of modules that own a private name.
def xa_mod_priv_owners(ks, privmap, acc):
    if (ks is None):
        return acc
    else:
        return xa_mod_priv_owners(tail(ks), privmap, xa_avl_put(tail(xa_avl_get(head(ks), privmap)), True, acc))

# Whether any flattened declaration belongs to a module of `owners`.
def xa_mod_flat_decl_p(forms, owners):
    if (pairp(forms) is None):
        return None
    elif al_truthy(xa_mod_decl_owner_p(head(forms), owners)):
        return True
    else:
        return xa_mod_flat_decl_p(tail(forms), owners)

# Whether one form declares a `struct`, `data`, `trait` or `impl` owned by a module of `owners`.
def xa_mod_decl_owner_p(f, owners):
    hn = xa_mpm_head(f)
    hdr = (
        xa_list_nth_safe(f, 1)
        if al_truthy(xa_str_in(hn, "struct", "defstruct", "data", "trait", "impl"))
        else None
    )
    nm0 = (head(hdr) if pairp(hdr) else hdr)
    nm = (string_downcase(str(nm0)) if (symbolp(nm0) and (not (nm0 is None))) else None)
    sl = (-1 if (nm is None) else xa_mod_last_slash(nm, 0, -1))
    return (al_bool((sl > 0)) and al_bool((not (xa_sb_has_p(al_sub(nm, 0, sl), owners) is None))))

# Leading comment line marking printed source whose module privacy the flattening dropped: the CLI never caches it.
def xa_mod_nocache_marker():
    return ";; xa-mod-flat: module privacy is not preserved in this flattened expansion; not cacheable\n"

# Checks a symbol against `privmap` (through `xa-mod-priv-hit`) and raises a privacy error if referenced from
# outside its owning module.
def xa_mod_priv_fail(low, privmap, ownmod):
    hit = xa_mod_priv_hit(low, privmap)
    if ((hit is None) or ((not (ownmod is None)) and al_equal(tail(hit), ownmod))):
        return True
    else:
        nm = head(hit)
        sl = xa_mod_last_slash(nm, 0, -1)
        mem = (nm if (sl < 0) else al_sub(nm, (sl + 1), al_len(nm)))
        raise RuntimeError(("Module error: symbol " + (mem + (" is not exported by module " + tail(hit)))))

# Program frontend expansion returning `(forms . privmap)`: the privacy map of this unit's `(module ...)` forms, or
# the one a cached or cross-unit expansion carried in its `(__xa_mod_priv_meta ...)` record, so the caller can
# localize the struct, data and trait helpers that `xa-prep-forms-opts` generates after this point.
# !caps: !jit
def xa_expand_program_pm(forms0, ifm):
    if al_truthy(xa_umac_has_defmacro_p(forms0)):
        return xa_expand_user_macros_pm(forms0, None, ifm)
    else:
        forms = xa_norm_vec_lits(forms0)
        spm = None
        _chk = xa_check_no_internal_ops(forms)
        _chkx = xa_umac_chk_no_xam_defs(forms)
        _nchk = xa_mod_chk_nested_modimp(forms)
        hasm = xa_mod_has_forms_p(forms)
        if (hasm is None):
            return cons(xa_nt_desugar_forms(forms), spm)
        else:
            ex = xa_expand_modules_if(xa_nt_desugar_forms(forms), ifm)
            pm = nth(1, xa_mod_find_privmeta(ex, None, None, None, None))
            return cons(xa_mod_enforce_privs(ex), (spm if (pm is None) else pm))

# Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
# !caps: !jit
def xa_expand_program_if(forms0, ifm):
    return head(xa_expand_program_pm(forms0, ifm))

# Rejects a top-level `(trait (Name ...) ...)` that a macro wave produced (or a module macro left in a `__xa_mod_top`
# wrapper) whose name an unqualified top-level import binds, exactly as module flattening rejects a written one.
def xa_umac_chk_trait_names(forms, unqual):
    if ((unqual is None) or (pairp(forms) is None)):
        return True
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (al_equal(xa_mpm_head(f0), "__xa_mod_top") and pairp(tail(f0)) and pairp(tail(tail(f0))))
            else f0
        )
        hdr = (nth(1, f) if (al_equal(xa_mpm_head(f), "trait") and pairp(tail(f))) else None)
        tn = (
            string_downcase(str(head(hdr)))
            if (pairp(hdr) and symbolp(head(hdr)) and (not (head(hdr) is None)))
            else None
        )
        hit = (None if (tn is None) else xa_avl_get(tn, unqual))
        if (hit is None):
            return xa_umac_chk_trait_names(tail(forms), unqual)
        else:
            raise RuntimeError(("Module error: top-level definition of " + (tn + (" conflicts with imported " + tail(tail(hit))))))

# The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
# here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
# !caps: (!jit !io !try)
def xa_compile_xao_a64_xme(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_a64_core_fmt(forms, objid, head(u), None, tail(u), None, True)

# `XAO7` sibling of `xa-compile-xao-a64-xme`.
# !caps: (!jit !io !try)
def xa_compile_xao7_a64_xme(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_a64_core_fmt(forms, objid, head(u), None, tail(u), True, True)

# The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
# here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64_xme(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_air_x64_core_fmt(forms, objid, head(u), None, tail(u), None, True)

# `XAO7` sibling of `xa-compile-xao-air-x64-xme`.
# !caps: (!jit !io !try)
def xa_compile_xao7_air_x64_xme(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_air_x64_core_fmt(forms, objid, head(u), None, tail(u), True, True)

# The `.xme` variant of `xa-xao-iface-with`: reads the privacy record of an authenticated macro expansion.
# !caps: (!jit !try)
def xa_xao_iface_with_xme(forms0, extforms):
    _shape = (
        True
        if ((extforms is None) or (pairp(extforms) and (tail(extforms) is None)))
        else raise_err("Malformed XAO extforms")
    )
    items0 = (head(extforms) if pairp(extforms) else None)
    _ok = xa_xao_chk_ifitems(items0)
    items = xa_nte_items(items0)
    _t18 = xa_tref_chk_items_t18(items, None, None)
    ifm = xa_xif_pick_item_metas(items, None)
    return xa_xao_iface_core(forms0, ifm, xa_xif_pick_dbase_pins(items, None), al_bool((ifm is None)), True)

# The `.xme` variant of `xa-xao-iface`: reads the privacy record of an authenticated macro expansion.
# !caps: (!jit !try)
def xa_xao_iface_xme(forms0):
    return xa_xao_iface_core(forms0, None, None, True, True)

# Expanded source contains every vector in print order, plus a sparse list of `(use prior)` aliases for source
# objects seen twice. Do not intern equal contents: they only select a bounded identity-lookup bucket.
def xa_xme_vec_aliases(forms):
    return xa_xme_alias_scan([forms], {}, 0, None)

# Match the source printer's raw and normalized vector forms, including quoted and nested data.
def xa_xme_vec_p(x):
    return (True if vecp(x) else xa_fmt_src_is_veclit_p(x))

# Return the vector's elements in source order regardless of its representation.
def xa_xme_vec_elems(x):
    if vecp(x):
        return xa_xme_raw_elems(x, al_wrap((al_len(x) - 1)), None)
    else:
        return tail(x)

# Build the sequence of children without recursion on vector depth.
def xa_xme_raw_elems(x, i, acc):
    if (i < 0):
        return acc
    else:
        return xa_xme_raw_elems(x, al_wrap((i - 1)), cons(al_vec_ref(x, i), acc))

# Search only as far as AIR's identity bucket window, keeping the cost bounded even for identical contents.
def xa_xme_alias_find(entries, x, fuel):
    if ((entries is None) or al_num_eq(fuel, 0)):
        return None
    elif al_eq(head(head(entries)), x):
        return tail(head(entries))
    else:
        return xa_xme_alias_find(tail(entries), x, al_wrap((fuel - 1)))

# Walk the syntax in the same preorder as the source printer: vector before its children, then left to right.
def xa_xme_alias_scan(stk, seen, i, aliases):
    if (stk is None):
        return reverse(aliases)
    else:
        x = head(stk)
        rest = tail(stk)
        if al_truthy(xa_xme_vec_p(x)):
            key = xa_esq_key(x)
            ents = seen.get(key)
            hit = xa_xme_alias_find(ents, x, 256)
            kids = xa_append_fast(xa_xme_vec_elems(x), rest)
            if (hit is None):
                return xa_xme_alias_scan(kids, map_put(seen, key, cons(cons(x, i), ents)), al_wrap((i + 1)), aliases)
            else:
                return xa_xme_alias_scan(kids, seen, al_wrap((i + 1)), cons([i, hit], aliases))
        elif pairp(x):
            return xa_xme_alias_scan(cons(head(x), cons(tail(x), rest)), seen, i, aliases)
        else:
            return xa_xme_alias_scan(rest, seen, i, aliases)

# Index the sparse alias records and mark their referenced ordinals as canonical values to retain during re-read.
def xa_xme_alias_index(aliases, idx, prev):
    if (aliases is None):
        return idx
    else:
        a = (head(aliases) if pairp(aliases) else None)
        if (pairp(a) and
            pairp(tail(a)) and
            (tail(tail(a)) is None) and
            numberp(head(a)) and
            (not f64p(head(a))) and
            numberp(nth(1, a)) and
            (not f64p(nth(1, a))) and
            (head(a) > prev) and
            (nth(1, a) >= 0) and
            (nth(1, a) < head(a))):
            prior = nth(1, a)
            return xa_xme_alias_index(tail(aliases), map_put(map_put(idx, prior, prior), head(a), prior), head(a))
        else:
            raise RuntimeError("Malformed XME vector identity metadata")

# Normalize first: normalizing two shared raw vectors separately would rebuild two distinct literal forms again.
def xa_xme_restore_aliases(forms, aliases):
    if (aliases is None):
        return forms
    else:
        return xa_xme_restore_loop([cons(0, xa_norm_vec_lits(forms))], None, 0, xa_xme_alias_index(aliases, {}, -1), {})

# Schedule vector children from right to left so the explicit worklist visits them in source order.
def xa_xme_restore_kids(rev, stk):
    if (rev is None):
        return stk
    else:
        return xa_xme_restore_kids(tail(rev), cons(cons(0, head(rev)), stk))

# Rebuild just the paths to aliases, retaining the first vector object for each referenced ordinal.
def xa_xme_restore_loop(stk, vals, i, pending, saved):
    if (stk is None):
        if al_num_eq(al_len(pending), 0):
            return head(vals)
        else:
            raise RuntimeError("Unresolved XME vector identity metadata")
    else:
        fr = head(stk)
        kind = head(fr)
        x = tail(fr)
        rest = tail(stk)
        if al_eq(kind, 1):
            a = nth(1, vals)
            d = head(vals)
            return xa_xme_restore_loop(rest, cons((x if (al_eq(a, head(x)) and al_eq(d, tail(x))) else cons(a, d)), tail(tail(vals))), i, pending, saved)
        elif al_eq(kind, 2):
            ord = nth(0, x)
            orig = nth(1, x)
            kids = nth(2, x)
            p = xa_nvl_pop_n(xa_list_len(kids), vals, None)
            elems = head(p)
            prior = pending.get(ord)
            if ((not (prior is None)) and (not al_eq(ord, prior))):
                v = saved.get(prior)
                if (v is None):
                    raise RuntimeError("Missing XME vector identity target")
                else:
                    return xa_xme_restore_loop(rest, cons(v, tail(p)), i, map_del(pending, ord), saved)
            else:
                v = (orig if al_truthy(xa_nvl_same_p(elems, kids)) else (vec(*elems) if vecp(orig) else cons(sym("__xa_vec_lit"), elems)))
                if (prior is None):
                    return xa_xme_restore_loop(rest, cons(v, tail(p)), i, pending, saved)
                else:
                    return xa_xme_restore_loop(rest, cons(v, tail(p)), i, map_del(pending, ord), map_put(saved, ord, v))
        elif al_truthy(xa_xme_vec_p(x)):
            kids = xa_xme_vec_elems(x)
            resume = cons(cons(2, [i, x, kids]), rest)
            return xa_xme_restore_loop(xa_xme_restore_kids(reverse(kids), resume), vals, al_wrap((i + 1)), pending, saved)
        elif pairp(x):
            return xa_xme_restore_loop(cons(cons(0, head(x)), cons(cons(0, tail(x)), cons(cons(1, x), rest))), vals, i, pending, saved)
        else:
            return xa_xme_restore_loop(rest, cons(x, vals), i, pending, saved)

# Expand one XAO unit. Attach literal aliases alongside privacy metadata, leaving its source readable by the linker.
# !caps: !jit
def xa_xao_expand_unit_xme(unit_forms, prelude_items, unit_idx_str):
    res = xa_xao_expand_unit_core(unit_forms, prelude_items, unit_idx_str)
    forms = xa_norm_vec_lits(nth(0, res))
    hdr = (";; xao-xme-meta: " + (xa_std_format_sexp([nth(1, res), nth(2, res)]) + "\n"))
    meta = xa_mod_privmeta_src_ex(nth(3, res), xa_xme_vec_aliases(forms), nth(4, res))
    out = (forms if (meta is None) else xa_append_fast(forms, [meta]))
    body = ("" if (out is None) else xa_fmt_src_prog_loop(out, None, xa_std_lparen(), xa_std_rparen()))
    return (hdr + body)

# Find identical vector datum `d` in bucket `ents`, returning `'hit`, `'miss`, or `'full` after `lim` entries.
def xa_esq_find(ents, d, lim):
    if (ents is None):
        return sym("miss")
    elif (lim <= 0):
        return sym("full")
    elif al_eq(head(ents), d):
        return sym("hit")
    else:
        return xa_esq_find(tail(ents), d, al_wrap((lim - 1)))

# Count the pairs on `x`'s spine (improper tails allowed) for large-vector bucket keys.
def xa_esq_plen(x, n):
    if pairp(x):
        return xa_esq_plen(tail(x), al_wrap((n + 1)))
    else:
        return n

# Bucket key for a vector datum: compact printed text when <=128 nodes, else element count or spine length.
def xa_esq_key(d):
    if al_truthy(xa_air_l_small_sexp_p(d, None, 128)):
        return ("C:" + xa_std_format_sexp(d))
    elif vecp(d):
        return ("V:" + number_to_string(al_len(d)))
    else:
        return ("L:" + number_to_string(xa_esq_plen(d, 0)))

# Check whether `d` is a vector datum (raw vector or `(__xa_vec_lit ...)` form).
def xa_esq_vec_p(d):
    return (
        vecp(d) or
        (pairp(d) and (symbolp(head(d)) and al_equal(symbol_to_string(head(d)), "__xa_vec_lit")))
    )

# Record vector datum `d` in `seen`, failing closed (nil) on a duplicate object or a >256-entry equal-content bucket.
def xa_esq_note(d, seen):
    k = xa_esq_key(d)
    ents = seen.get(k)
    if al_eq(xa_esq_find(ents, d, 256), sym("miss")):
        return map_put(seen, k, cons(d, ents))
    else:
        return None

# Walk worklist `stk`; t when one quoted or code-position vector datum object is reached from two sites (or hits cap).
def xa_esq_loop(stk, seen):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rest = tail(stk)
        if vecp(x):
            s1 = xa_esq_note(x, seen)
            if (s1 is None):
                return True
            else:
                return xa_esq_loop(rest, s1)
        elif (not pairp(x)):
            return xa_esq_loop(rest, seen)
        elif (symbolp(head(x)) and al_equal(symbol_to_string(head(x)), "quote") and pairp(tail(x))):
            d = head(tail(x))
            if al_truthy(xa_esq_vec_p(d)):
                s1 = xa_esq_note(d, seen)
                if (s1 is None):
                    return True
                else:
                    return xa_esq_loop(rest, s1)
            else:
                return xa_esq_loop(rest, seen)
        elif al_truthy(xa_esq_vec_p(x)):
            s1 = xa_esq_note(x, seen)
            if (s1 is None):
                return True
            else:
                return xa_esq_loop(rest, s1)
        else:
            return xa_esq_loop(cons(head(x), cons(tail(x), rest)), seen)

# Enforces module privacy on `(__xa_uniq kind expr (quote T))`, checking the type quote only when `chk-types-p` is set.
def xa_mod_chk_priv_uniq(args, rem, privmap, ownmod, chk_types_p):
    _tok = (
        xa_mod_chk_priv_quote([nth(2, args)], privmap, ownmod)
        if (al_truthy(chk_types_p) and pairp(args) and pairp(tail(args)) and pairp(tail(tail(args))))
        else True
    )
    next = (cons(nth(1, args), rem) if (pairp(args) and pairp(tail(args))) else rem)
    return xa_mod_chk_priv_loop_ex(next, privmap, ownmod, chk_types_p)

