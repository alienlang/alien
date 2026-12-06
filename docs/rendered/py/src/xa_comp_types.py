# [Alien pure view (python) | 684 fns, 0 structs | 0 effectful]
from __future__ import annotations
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Builds a list of `n` `0` (`any`) gradual-type tags.
def xa_typ_mk_zeros(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_typ_mk_zeros((n - 1), cons(0, acc))

# Returns the tail (result-producing) expression of a `progn`/`let`/clause body list.
def xa_typ_last_expr(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xa_typ_last_expr(tail(xs))

# Lattice join of two gradual types: ignores unreachable `"__err__"` branches and widens mismatches to `0` (`any`).
def xa_typ_join2(acc, val):
    if al_equal(val, "__err__"):
        return acc
    elif al_equal(val, 0):
        return 0
    elif (acc is None):
        return val
    elif al_equal(acc, val):
        return acc
    else:
        return 0

# Tests whether a mono-pass descriptor is one of the four numeric scalars (`1` is `i64`).
def xa_typ_num_base_mono_p(d):
    return (al_equal(d, 1) or (al_equal(d, "int") or (al_equal(d, "num") or al_equal(d, "f64"))))

# Mono-pass result type of a 2-argument `+`/`-`/`*`/`/`: keeps the legacy `f64 x f64 -> f64` and
# `otherwise gradual` rules untouched, and adds the exact lattice once an `int` or `num` operand appears
# (`i64 x int -> int`, `int x f64 -> num`, `num x anything-numeric -> num`), so an inexact result never
# reaches an `i64`, `int` or `f64` slot unchecked.
def xa_typ_num_res_mono(a, b):
    if (al_equal(a, "f64") and al_equal(b, "f64")):
        return "f64"
    elif ((xa_typ_num_base_mono_p(b) if al_truthy(xa_typ_num_base_mono_p(a)) else None) is None):
        return 0
    elif ((xa_str_in(a, "int", "num") is None) and (xa_str_in(b, "int", "num") is None)):
        return 0
    elif ((al_equal(a, 1) or al_equal(a, "int")) and (al_equal(b, 1) or al_equal(b, "int"))):
        return "int"
    else:
        return "num"

# Mono descriptor of an integer literal in Pass A, matching the generic checker's `xa-gtyp-int-lit-type`: a
# 61-bit fixnum is `i64` (`1`); a BigInt still inside the signed 64-bit range stays gradual (`0`), because raw
# `i64` struct fields, `i64-vec` slots and the 64-bit builtins legitimately take one (the `allowbig` codegen
# path); anything wider is the exact `int`, whose `"int"` runtime guards AIR lowering now emits.
def xa_typ_int_lit_type(x):
    if al_truthy(xa_fixnum_fits(x)):
        return 1
    elif ((x >= -9223372036854775808) and (x <= 9223372036854775807)):
        return 0
    else:
        return "int"

def xa_typ_quote_type(qv):
    if (qv is None):
        return 0
    elif al_eq(qv, True):
        return "bool"
    elif f64p(qv):
        return "f64"
    elif numberp(qv):
        return xa_typ_int_lit_type(qv)
    elif stringp(qv):
        return "str"
    elif symbolp(qv):
        return "sym"
    elif pairp(qv):
        if (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
            return "vec"
        else:
            return "pair"
    elif vecp(qv):
        return "vec"
    else:
        return 0

# Queues short-circuit operands that must have the selected truth value.
def xa_typ_f64_push_tests(tests, truth, stk):
    if pairp(tests):
        return xa_typ_f64_push_tests(tail(tests), truth, cons(cons(head(tests), truth), stk))
    else:
        return stk

# Names the scalar type a 1-argument numeric predicate proves about its argument, or `nil` for every other
# builtin: `f64p` proves `f64`, `integerp` proves the exact `int`, and `fixnump` proves the 61-bit `i64`.
def xa_typ_scalar_pred_target(name):
    if al_equal(name, "f64p"):
        return "f64"
    elif al_equal(name, "integerp"):
        return "int"
    elif al_equal(name, "fixnump"):
        return "i64"
    else:
        return None

# Collects `(local . proved-scalar-type)` facts from unshadowed `f64p` / `integerp` / `fixnump` calls along a test path.
def xa_typ_f64_test_vars(stk, env, funs, mset, acc):
    if (stk is None):
        return acc
    else:
        test = head(head(stk))
        truth = tail(head(stk))
        rem = tail(stk)
        if (pairp(test) and symbolp(head(test))):
            hn = str(head(test))
            args = tail(test)
            if ((al_truthy(truth) and al_equal(hn, "and")) or ((truth is None) and al_equal(hn, "or"))):
                return xa_typ_f64_test_vars(xa_typ_f64_push_tests(args, truth, rem), env, funs, mset, acc)
            elif (pairp(args) and (tail(args) is None)):
                name = xa_bi_name(hn)
                isnot = al_equal(name, "not")
                tgt = (xa_typ_scalar_pred_target(name) if (al_truthy(truth) and symbolp(head(args))) else None)
                if (not (al_truthy(isnot) or al_truthy(tgt))):
                    return xa_typ_f64_test_vars(rem, env, funs, mset, acc)
                elif ((not al_truthy(xa_bi_alias_p(hn))) and
                    (al_truthy(xa_sb_has_p(hn, env)) or al_truthy(xa_sb_has_p(hn, funs)))):
                    return xa_typ_f64_test_vars(rem, env, funs, mset, acc)
                elif al_truthy(isnot):
                    return xa_typ_f64_test_vars(cons(cons(head(args), al_bool((truth is None))), rem), env, funs, mset, acc)
                else:
                    vn = str(head(args))
                    return xa_typ_f64_test_vars(rem, env, funs, mset, (
                        cons(cons(vn, tgt), acc)
                        if (al_truthy(xa_sb_has_p(vn, env)) and (xa_sb_has_p(vn, mset) is None))
                        else acc
                    ))
            else:
                return xa_typ_f64_test_vars(rem, env, funs, mset, acc)
        else:
            return xa_typ_f64_test_vars(rem, env, funs, mset, acc)

# Refined mono descriptor a local of current type `tp` takes once a scalar predicate proving `tgt` holds,
# or `'dead` when no value of `tp` can satisfy the predicate (making the branch unreachable). `fixnump` and
# `integerp` accept any numeric or gradual current type, and both keep the narrower side of the lattice.
# A compound `(or ...)` / `(opt ...)` descriptor is refined, never killed: `(or int str)` under `integerp`
# narrows to its integer member exactly as `(or f64 str)` under `f64p` narrows to `f64`.
def xa_typ_pred_refine_one(tp, tgt):
    if al_equal(tgt, "f64"):
        if (al_equal(tp, 1) or
            (stringp(tp) and
                (not al_truthy(xa_str_in(tp, "f64", "opt:f64", "float", "any", "__err__", "num", "opt:num"))))):
            return sym("dead")
        else:
            return "f64"
    elif al_equal(tgt, "int"):
        if al_equal(tp, 1):
            return 1
        elif ((tp is None) or al_equal(tp, 0)):
            return "int"
        elif (stringp(tp) is None):
            return "int"
        elif al_truthy(xa_str_in(tp, "int", "num", "opt:int", "opt:num", "any", "__err__")):
            return "int"
        else:
            return sym("dead")
    else:
        if al_equal(tp, 1):
            return 1
        elif ((tp is None) or al_equal(tp, 0)):
            return 1
        elif (stringp(tp) is None):
            return 1
        elif al_truthy(xa_str_in(tp, "int", "num", "opt:int", "opt:num", "any", "__err__")):
            return 1
        else:
            return sym("dead")

# Refines immutable locals through `(local . proved-type)` facts and returns nil when one of them makes the
# path unreachable.
def xa_typ_f64_refine(vars, env):
    if (vars is None):
        return cons(True, env)
    else:
        vn = head(head(vars))
        tgt = tail(head(vars))
        nt = xa_typ_pred_refine_one(xa_sb_get_val(vn, env), tgt)
        if al_eq(nt, sym("dead")):
            return None
        else:
            return xa_typ_f64_refine(tail(vars), xa_avl_put(vn, nt, env))

# Extracts `(vnm . struct-name)` from a `match`-generated boxed or raw struct predicate expression, or `nil`.
def xa_struct_match_test_pair(test):
    if (pairp(test) and
        symbolp(head(test)) and
        (al_equal(str(head(test)), "__xa_raw_f64_struct_p") or
            al_equal(str(head(test)), "__xa_raw_i64_struct_p")) and
        al_equal(xa_list_len(tail(test)), 3) and
        symbolp(nth(1, test))):
        qtag = nth(3, test)
        if (pairp(qtag) and
            al_equal(head(qtag), sym("quote")) and
            pairp(tail(qtag)) and
            symbolp(nth(1, qtag))):
            qs = str(nth(1, qtag))
            if ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
                return cons(str(nth(1, test)), al_sub(qs, 9, al_len(qs)))
            else:
                return None
        else:
            return None
    elif (pairp(test) and
        symbolp(head(test)) and
        al_equal(str(head(test)), "and") and
        al_equal(xa_list_len(tail(test)), 2)):
        p1 = nth(1, test)
        p2 = nth(2, test)
        if (pairp(p1) and
            symbolp(head(p1)) and
            (al_equal(str(head(p1)), "__xa_plain_vec_p") or al_equal(str(head(p1)), "__xa_b_vecp")) and
            al_equal(xa_list_len(tail(p1)), 1) and
            symbolp(nth(1, p1)) and
            pairp(p2) and
            symbolp(head(p2)) and
            al_equal(str(head(p2)), "and") and
            al_equal(xa_list_len(tail(p2)), 2)):
            p2b = nth(2, p2)
            if (pairp(p2b) and
                symbolp(head(p2b)) and
                al_equal(str(head(p2b)), "__xa_b_eq") and
                al_equal(xa_list_len(tail(p2b)), 2)):
                qtag = nth(2, p2b)
                if (pairp(qtag) and
                    al_equal(head(qtag), sym("quote")) and
                    pairp(tail(qtag)) and
                    symbolp(nth(1, qtag))):
                    qs = str(nth(1, qtag))
                    if ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
                        return cons(str(nth(1, p1)), al_sub(qs, 9, al_len(qs)))
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None
    else:
        return None

# Tests whether a `match`-generated struct predicate is statically guaranteed true in mono env `env`.
def xa_typ_struct_match_always_true_p(test, env, state):
    pr = xa_struct_match_test_pair(test)
    if (pr is None):
        return None
    else:
        vnm = head(pr)
        sn = tail(pr)
        hit = (None if al_truthy(xa_sb_has_p(vnm, nth(3, state))) else xa_avl_get(vnm, env))
        return (al_bool((not (hit is None))) and al_equal(tail(hit), ("struct:" + sn)))

# Applies float facts to the selected branch of a test, pruning unreachable `else` branches of `match` struct checks.
def xa_typ_f64_test_env(test, truth, env, state):
    if ((truth is None) and al_truthy(xa_typ_struct_match_always_true_p(test, env, state))):
        return None
    else:
        return xa_typ_f64_refine(xa_typ_f64_test_vars([cons(test, truth)], env, nth(5, state), nth(3, state), None), env)

# Looks up a variable's gradual type in the local type environment, defaulting to `0` (`any`).
def xa_typ_env_get(nm, env):
    hit = xa_avl_get(nm, env)
    if (hit is None):
        return 0
    else:
        return tail(hit)

# Binds formal parameters to their declared gradual types in the local type environment (shadowing extras to `0`).
def xa_typ_env_bind_params(params, ptypes, env):
    if (params is None):
        return env
    elif (ptypes is None):
        return xa_typ_env_shadow(params, env)
    else:
        return xa_typ_env_bind_params(tail(params), tail(ptypes), xa_avl_put(str(head(params)), head(ptypes), env))

# Refines dynamic locals without replacing type parameters or unresolved unification variables.
def xa_gtyp_f64_refine(vars, env, subst):
    if (vars is None):
        return cons(True, env)
    else:
        vn = head(head(vars))
        tgt = tail(head(vars))
        tp = xa_gtyp_deref(xa_sb_get_val(vn, head(env)), subst)
        if (not al_equal(tgt, "f64")):
            return xa_gtyp_f64_refine(tail(vars), env, subst)
        elif (pairp(tp) and al_equal(head(tp), "?")):
            in_ = xa_gtyp_deref(nth(1, tp), subst)
            if (pairp(in_) and al_equal(head(in_), "tp")):
                return xa_gtyp_f64_refine(tail(vars), env, subst)
            elif ((in_ is None) or
                al_equal(in_, "f64") or
                al_equal(in_, "float") or
                (pairp(in_) and al_equal(head(in_), "uv"))):
                return xa_gtyp_f64_refine(tail(vars), xa_gtyp_env_put(vn, "f64", env), subst)
            else:
                return None
        elif pairp(tp):
            if (al_equal(head(tp), "g") or
                al_equal(head(tp), "fn") or
                al_equal(head(tp), "h") or
                al_equal(head(tp), "values")):
                return None
            else:
                return xa_gtyp_f64_refine(tail(vars), env, subst)
        elif ((tp is None) or
            al_equal(tp, 0) or
            al_truthy(xa_str_in(tp, "f64", "float", "any", "__err__", "num"))):
            return xa_gtyp_f64_refine(tail(vars), xa_gtyp_env_put(vn, "f64", env), subst)
        else:
            return None

# Tests whether a `match`-generated boxed or raw struct predicate is statically guaranteed true because `v` already holds non-nullable `struct:<name>`.
def xa_gtyp_struct_match_always_true_p(test, env, state, subst):
    pr = xa_struct_match_test_pair(test)
    if (pr is None):
        return None
    else:
        vnm = head(pr)
        sn = tail(pr)
        hit = (None if al_truthy(xa_sb_has_p(vnm, state[4])) else xa_avl_get(vnm, head(env)))
        cur = (None if (hit is None) else xa_gtyp_deref(tail(hit), subst))
        return (
            al_equal(cur, ("struct:" + sn)) or
            (pairp(cur) and (al_equal(head(cur), "g") and al_equal(nth(1, cur), sn)))
        )

# Applies float facts after resolving any substitutions already established by the test, and prunes
# unreachable `else` branches of `match`-generated struct checks when the scrutinee already has that struct type.
def xa_gtyp_f64_test_env(test, truth, env, state, subst):
    if ((truth is None) and al_truthy(xa_gtyp_struct_match_always_true_p(test, env, state, subst))):
        return None
    else:
        return xa_gtyp_f64_refine(xa_typ_f64_test_vars([cons(test, truth)], head(env), state[1], state[4], None), env, subst)

# Shadows a list of newly bound variable names (bare or typed pairs) to `0` (`any`) in the gradual type environment.
def xa_typ_env_shadow(syms, env):
    if (syms is None):
        return env
    else:
        nm = xa_chk_binder_name(head(syms))
        return xa_typ_env_shadow(tail(syms), (env if (nm is None) else xa_avl_put(str(nm), 0, env)))

# Explicit-stack scan collecting `__xa_setq`-mutated variable names so the type inferencer widens them to `0` (`any`).
def xa_typ_scan_mset_loop(stk, mset):
    if (stk is None):
        return mset
    else:
        expr = head(stk)
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_typ_scan_mset_loop(rem, mset)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_typ_scan_mset_loop(xa_rev_prepend(expr, rem), mset)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_typ_scan_mset_loop(rem, mset)
                elif al_equal(hn, "__xa_setq"):
                    nmset = (xa_avl_put(str(head(args)), True, mset) if (pairp(args) and symbolp(head(args))) else mset)
                    return xa_typ_scan_mset_loop((cons(nth(1, args), rem) if pairp(tail(args)) else rem), nmset)
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    return xa_typ_scan_mset_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), mset)
                elif al_equal(hn, "mv-let"):
                    return xa_typ_scan_mset_loop(xa_rev_prepend(tail(args), rem), mset)
                elif al_equal(hn, "lambda"):
                    return xa_typ_scan_mset_loop(xa_rev_prepend(nth(4, xa_parse_lambda_hdr(args)), rem), mset)
                elif al_equal(hn, "case"):
                    return xa_typ_scan_mset_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), mset)
                elif al_equal(hn, "cond"):
                    return xa_typ_scan_mset_loop(xa_leaf_cond_push(args, rem), mset)
                else:
                    return xa_typ_scan_mset_loop(xa_rev_prepend(args, rem), mset)

# Recognizes a `cond` catch-all that codegen also treats as unconditional: `t` unless a local `t` is in scope, or
# `else`/`otherwise` unless bound as a local or a module function (the `xa-air-l-kw-free-p` rule).
def xa_typ_cond_catch_all_p(test, lex, funs):
    if ((test is None) or (symbolp(test) is None)):
        return None
    elif al_equal(test, True):
        return al_bool((xa_avl_get("t", lex) is None))
    else:
        nm = str(test)
        return (
            (al_equal(nm, "else") or al_equal(nm, "otherwise")) and
            (al_bool((xa_avl_get(nm, lex) is None)) and al_bool((xa_sb_has_p(nm, funs) is None)))
        )

# Tests whether a mono gradual type never holds `nil` at runtime (fixnum, `f64`, string, symbol, slice, pid, packed
# vector, `vec`, `pvec`, `map`, `pair`, function, future, tuple or struct/ADT); `any`, `bool`, `list` and `opt:*` may.
def xa_typ_never_nil_p(tp):
    if al_equal(tp, 1):
        return True
    elif al_truthy(xa_norm_or_desc_p(tp)):
        return xa_typ_never_nil_all_p(tail(tp))
    elif (stringp(tp) is None):
        return None
    elif (al_truthy(xa_typ_is_struct_p(tp)) or
        al_truthy(xa_typ_is_tup_p(tp)) or
        al_truthy(xa_typ_is_vecn_p(tp))):
        return True
    else:
        return xa_str_in(
            tp,
            "f64",
            "str",
            "sym",
            "slice",
            "strbuf",
            "pid",
            "vec",
            "pvec",
            "map",
            "pair",
            "fn",
            "future",
            "i64-vec",
            "f64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec"
        )

# Tests whether every member of a closed-union descriptor never holds `nil` at runtime.
def xa_typ_never_nil_all_p(ms):
    if (ms is None):
        return True
    elif al_truthy(xa_typ_never_nil_p(head(ms))):
        return xa_typ_never_nil_all_p(tail(ms))
    else:
        return None

# Recognizes a `cond` test naming an unmutated local whose mono type never holds `nil`, so the clause always runs;
# with `defer` (checking only) an `opt:*` local also qualifies under `?has_gen`, as `xa-gtyp-check-mod` then checks
# its flow-narrowed fallthrough precisely.
def xa_typ_cond_local_never_nil_p(test, env, state, defer):
    if ((test is None) or (symbolp(test) is None)):
        return None
    else:
        nm = str(test)
        hit = xa_avl_get(nm, env)
        stypes = nth(2, state)
        return (
            (
                al_or(
                    xa_typ_never_nil_p(tail(hit)),
                    lambda: (
                        (
                            (xa_sb_has_p(" ?has_gen", stypes) if (not (stypes is None)) else None)
                            if al_truthy(xa_typ_is_opt_p(tail(hit)))
                            else None
                        )
                        if al_truthy(defer)
                        else None
                    )
                )
                if (xa_sb_has_p(nm, nth(3, state)) is None)
                else None
            )
            if (not (hit is None))
            else None
        )

# Collects reachable `cond` arm tails when no path can fall through the last clause: a catch-all ends the scan, while
# a never-`nil` local test (`exh`) closes the fallthrough and later arms still join.
def xa_typ_cond_exprs(cls, env, state, acc, exh):
    if (cls is None):
        if al_truthy(exh):
            return reverse(acc)
        else:
            return None
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            test = head(cl)
            branch = xa_typ_f64_test_env(test, True, env, state)
            next = xa_typ_f64_test_env(test, None, env, state)
            nacc = (cons(cons(xa_typ_last_expr(tail(cl)), tail(branch)), acc) if al_truthy(branch) else acc)
            if ((next is None) or al_truthy(xa_typ_cond_catch_all_p(test, env, nth(5, state)))):
                return reverse(nacc)
            else:
                return xa_typ_cond_exprs(tail(cls), tail(next), state, nacc, (exh if al_truthy(exh) else xa_typ_cond_local_never_nil_p(test, env, state, None)))

# Extracts tail expressions of all `case` branches when an `else`/`t` default arm is present.
def xa_typ_case_exprs(cls, hasdef, acc):
    if (cls is None):
        if al_truthy(hasdef):
            return reverse(acc)
        else:
            return None
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            isdef = (hasdef if al_truthy(hasdef) else xa_case_is_def_head_p(head(cl)))
            return xa_typ_case_exprs(tail(cls), isdef, cons(xa_typ_last_expr(tail(cl)), acc))

# Looks up a struct's 1-based field type directly in the `stypes` table, defaulting to `0`.
def xa_typ_st_field(sname, idx, stypes):
    if (stypes is None):
        return 0
    else:
        rec = xa_sb_get_val(sname, stypes)
        if (rec is None):
            return 0
        elif ((idx < 1) or (idx > head(rec))):
            return 0
        else:
            return nth((idx - 1), tail(rec))

# Checks whether `(quote __struct_<name>)` names a declared struct matching `hn`'s layout (`vec` vs raw f64/i64),
# returning `(list st ftypes)` or `nil`.
def xa_typ_vec_struct_spec(hn, args, stypes):
    if (pairp(args) and
        pairp(head(args)) and
        symbolp(head(head(args))) and
        al_equal(str(head(head(args))), "quote") and
        pairp(tail(head(args))) and
        (tail(tail(head(args))) is None) and
        symbolp(nth(1, head(args)))):
        qs = string_downcase(str(nth(1, head(args))))
        if al_equal(qs, "__pvec"):
            if (al_equal(hn, "vec") and al_equal(xa_list_len(args), 5)):
                return ["pvec", [0, 0, 0, 0]]
            else:
                return None
        elif ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
            st = ("struct:" + al_sub(qs, 9, al_len(qs)))
            rec = xa_sb_get_val(st, stypes)
            if ((not (rec is None)) and (head(rec) >= 0) and al_equal(xa_list_len(tail(args)), head(rec))):
                ftypes = tail(rec)
                isgen = xa_typ_stypes_generic_p(st, stypes)
                israwf64 = (xa_typ_all_f64_fields_p(ftypes) if (isgen is None) else None)
                israwi64 = ((xa_typ_all_i64_fields_p(ftypes) if (isgen is None) else None) if (israwf64 is None) else None)
                repok = ((al_bool((israwf64 is None)) and al_bool((israwi64 is None))) if al_equal(hn, "vec") else (israwf64 if al_equal(hn, "__xa_raw_f64_struct") else israwi64))
                if al_truthy(repok):
                    return [st, ftypes]
                else:
                    return None
            else:
                return None
        else:
            return None
    else:
        return None

# Checks whether `(vec <tagk> ...)` names a declared ADT variant with matching arity, returning `(list dstr ftypes)` or `nil`.
def xa_typ_vec_adt_spec(hn, args, stypes):
    if (al_equal(hn, "vec") and pairp(args) and numberp(head(args))):
        tagk = head(args)
        dstr = xa_sb_get_val(("datatag:" + str(tagk)), stypes)
        if (dstr is None):
            return None
        else:
            tname = al_sub(dstr, 7, al_len(dstr))
            dhit = xa_sb_get_val(("data:" + tname), stypes)
            if (dhit is None):
                return None
            else:
                base = head(dhit)
                vmeta = nth(1, dhit)
                idx = (tagk - base)
                if ((idx >= 0) and (idx < xa_list_len(vmeta))):
                    ftypes = nth(3, nth(idx, vmeta))
                    if al_equal(xa_list_len(tail(args)), xa_list_len(ftypes)):
                        return [dstr, ftypes]
                    else:
                        return None
                else:
                    return None
    else:
        return None

# Gives the generated nullary constructor's singleton literal its declared ADT type without retyping user literals.
def xa_typ_nullary_adt_literal(args, fn, stypes):
    if (pairp(args) and (tail(args) is None) and numberp(head(args)) and (not f64p(head(args)))):
        tag = head(args)
        spec = xa_typ_vec_adt_spec("vec", args, stypes)
        if (spec is None):
            return None
        else:
            ty = head(spec)
            rec = xa_sb_get_val(("data:" + al_sub(ty, 7, al_len(ty))), stypes)
            variant = nth((tag - head(rec)), nth(1, rec))
            if al_equal(fn, str(head(variant))):
                return ty
            else:
                return None
    else:
        return None

# Advances explicit-stack field-type validation for a candidate struct/ADT `(vec tag ...)` constructor call.
def xa_typ_vec_chk_step(st, fb, es, fts, env, kstk, state):
    if (es is None):
        return xa_typ_cont(st, kstk, state)
    else:
        ft = head(fts)
        if ((ft is None) or al_equal(ft, 0) or al_equal(ft, "bool")):
            return xa_typ_vec_chk_step(st, fb, tail(es), tail(fts), env, kstk, state)
        else:
            return xa_typ_eval(head(es), env, cons([12, st, fb, tail(es), tail(fts), env, ft], kstk), state)

# Types `(vec tag ...)` and raw struct constructors as `"struct:<name>"` or `"pvec"` only when arity, layout,
# and every element statically fit the declared fields; otherwise falls back to `"vec"` (or `0` for raw ops).
def xa_typ_eval_vec(hn, args, env, kstk, state):
    stypes = nth(2, state)
    fb = ("vec" if al_equal(hn, "vec") else 0)
    sp0 = xa_typ_vec_struct_spec(hn, args, stypes)
    sp = (sp0 if (not (sp0 is None)) else xa_typ_vec_adt_spec(hn, args, stypes))
    if (sp is None):
        return xa_typ_cont(fb, kstk, state)
    else:
        return xa_typ_vec_chk_step(nth(0, sp), fb, tail(args), nth(1, sp), env, kstk, state)

# Looks up a struct or ADT record in `stypes`, normalizing bare names with the `"struct:"` prefix.
def xa_typ_stypes_rec(sname, stypes):
    if (stypes is None):
        return None
    else:
        hit = xa_sb_get_val(sname, stypes)
        if (not (hit is None)):
            return hit
        elif ((al_len(sname) >= 7) and al_equal(al_sub(sname, 0, 7), "struct:")):
            return None
        else:
            return xa_sb_get_val(("struct:" + string_downcase(sname)), stypes)

# Infers the result type of `vec-set`/`put` on a struct: preserves `"struct:<name>"` only if the updated
# slot's value matches; an ADT target always widens to `"vec"` (its variant, hence field types, is unknown).
def xa_typ_vecset_struct(val, args, env, rem, state):
    rec = xa_typ_stypes_rec(val, nth(2, state))
    if (rec is None):
        return xa_typ_cont(val, rem, state)
    elif (head(rec) < 0):
        return xa_typ_cont("vec", rem, state)
    else:
        nf = head(rec)
        ftypes = tail(rec)
        isgen = xa_typ_stypes_generic_p(val, nth(2, state))
        israwf64 = (
            ((xa_typ_all_f64_fields_p(ftypes) if (nf <= 6) else None) if (nf >= 1) else None)
            if (isgen is None)
            else None
        )
        israwi64 = (
            None
            if al_truthy(israwf64)
            else (
                ((xa_typ_all_i64_fields_p(ftypes) if (nf <= 6) else None) if (nf >= 1) else None)
                if (isgen is None)
                else None
            )
        )
        if (al_equal(xa_list_len(args), 3) and
            numberp(nth(1, args)) and
            (nth(1, args) >= 1) and
            (nth(1, args) <= nf)):
            exp = ("f64" if al_truthy(israwf64) else (1 if al_truthy(israwi64) else nth((nth(1, args) - 1), ftypes)))
            if ((exp is None) or al_equal(exp, 0)):
                return xa_typ_cont(val, rem, state)
            else:
                return xa_typ_eval(nth(2, args), env, cons([13, val, exp], rem), state)
        else:
            return xa_typ_cont("vec", rem, state)

# Detects whether a function body is a single `__xa_raw_i64_ref` accessor (which may return arbitrary i64,
# not guaranteed 61-bit fixnum).
def xa_typ_body_is_raw_i64_ref_p(body):
    if (pairp(body) and (tail(body) is None)):
        e = head(body)
        return (pairp(e) and (symbolp(head(e)) and al_equal(str(head(e)), "__xa_raw_i64_ref")))
    else:
        return None

# Detects whether a function body is a raw-i64 struct constructor or single-field `vec-set` updater.
def xa_typ_body_is_raw_i64_ctor_p(body):
    if (pairp(body) and (tail(body) is None)):
        e = head(body)
        if (pairp(e) and symbolp(head(e))):
            hn = str(head(e))
            if al_equal(hn, "__xa_raw_i64_struct"):
                return True
            elif al_equal(hn, "vec-set"):
                return (
                    al_equal(xa_list_len(tail(e)), 3) and
                    (symbolp(nth(1, e)) and (numberp(nth(2, e)) and symbolp(nth(3, e))))
                )
            else:
                return None
        else:
            return None
    else:
        return None

# Verifies that `fname` was originally a pre-`-O2` generated raw-i64 field accessor (not a user wrapper expanded by `-O2`).
def xa_typ_stypes_has_ri64_ref_p(fname, body, stypes):
    if (xa_typ_body_is_raw_i64_ref_p(body) is None):
        return None
    elif ((not (stypes is None)) and al_truthy(xa_sb_has_p(" ?ri64_tracked", stypes))):
        return al_bool((not (xa_sb_get_val((" ?ri64ref:" + fname), stypes) is None)))
    else:
        return True

# Verifies that `fname` was originally a pre-`-O2` generated raw-i64 constructor/updater (not a user wrapper expanded by `-O2`).
def xa_typ_stypes_has_ri64_ctor_p(fname, body, stypes):
    if (xa_typ_body_is_raw_i64_ctor_p(body) is None):
        return None
    elif ((not (stypes is None)) and al_truthy(xa_sb_has_p(" ?ri64_tracked", stypes))):
        return al_bool((not (xa_sb_get_val((" ?ri64ctor:" + fname), stypes) is None)))
    else:
        return True

# Checks whether a function name is a genuine raw-i64 struct field accessor via `xa-typ-stypes-has-ri64-ref-p`.
def xa_typ_fn_is_raw_i64_p(hn, funs, stypes):
    frec = xa_sb_get_val(hn, funs)
    if (frec is None):
        return None
    else:
        return xa_typ_stypes_has_ri64_ref_p(hn, nth(3, frec), stypes)

# Returns a struct field's gradual type. Under sound/inference modes (`(nth 4 state)` non-nil), only
# unforgeable raw-f64 structs guarantee their field type (`"f64"`); boxed and raw-i64 structs widen to `0`.
def xa_typ_st_field_for(sname, idx, state):
    ft = xa_typ_st_field(sname, idx, nth(2, state))
    if (nth(4, state) is None):
        return ft
    else:
        rec = xa_typ_stypes_rec(sname, nth(2, state))
        if ((not (rec is None)) and
            (xa_typ_stypes_generic_p(sname, nth(2, state)) is None) and
            (head(rec) >= 1) and
            (head(rec) <= 6) and
            al_truthy(xa_typ_all_f64_fields_p(tail(rec))) and
            al_equal(ft, "f64")):
            return "f64"
        else:
            return 0

# Looks up a callee's gradual return type (widening raw-i64 accessors in infer/sound mode and treating
# direct self-calls as `"__err__"` bottom in return-inference mode).
def xa_typ_eval_fn_ret(hn, kstk, state):
    fhit = xa_sb_get_val(hn, nth(1, state))
    rt = (0 if (fhit is None) else tail(fhit))
    if (not al_equal(rt, 0)):
        if ((not (nth(4, state) is None)) and
            al_equal(rt, 1) and
            al_truthy(xa_typ_fn_is_raw_i64_p(hn, nth(5, state), nth(2, state)))):
            return xa_typ_cont(0, kstk, state)
        else:
            return xa_typ_cont(rt, kstk, state)
    elif (al_eq(nth(4, state), True) and al_equal(hn, head(state))):
        return xa_typ_cont("__err__", kstk, state)
    else:
        return xa_typ_cont(0, kstk, state)

# Type-inference call dispatcher handling internal parallel ops, shadowing locals, struct/ADT constructors,
# `vec-ref`/`at`/`put`, and builtins.
def xa_typ_eval_call(hn0, args, env, kstk, state):
    if (al_equal(hn0, "__xa_par_vec") or al_equal(hn0, "__xa_par_run")):
        return xa_typ_cont("vec", kstk, state)
    elif al_equal(hn0, "__xa_par_ref"):
        return xa_typ_cont(0, kstk, state)
    elif al_equal(hn0, "__xa_future"):
        return xa_typ_cont("future", kstk, state)
    elif (not (xa_sb_has_p(hn0, env) is None)):
        return xa_typ_cont(0, kstk, state)
    elif al_truthy(xa_sb_has_p(hn0, nth(5, state))):
        fhit = xa_sb_get_val(hn0, nth(1, state))
        rt = (0 if (fhit is None) else tail(fhit))
        if (al_equal(rt, 0) and
            (nth(4, state) is None) and
            al_truthy(xa_pub_std_name_p(hn0)) and
            (xa_sb_get_val((" ?user_std:" + hn0), nth(2, state)) is None)):
            bt = xa_typ_builtin_ret(hn0, xa_list_len(args))
            if (not al_equal(bt, 0)):
                return xa_typ_cont(bt, kstk, state)
            else:
                return xa_typ_eval_fn_ret(hn0, kstk, state)
        else:
            return xa_typ_eval_fn_ret(hn0, kstk, state)
    else:
        hn = xa_bi_name(hn0)
        argc = xa_list_len(args)
        if (al_equal(hn, "error") or al_equal(hn, "__xa_contract_fail")):
            return xa_typ_cont("__err__", kstk, state)
        elif al_equal(hn, "not"):
            return xa_typ_cont("bool", kstk, state)
        elif al_equal(hn, "cons"):
            return xa_typ_cont(("pair" if al_equal(argc, 2) else 0), kstk, state)
        elif al_equal(hn, "list"):
            return xa_typ_cont(("list" if (argc > 0) else 0), kstk, state)
        elif (al_equal(hn, "vec") or
            al_equal(hn, "__xa_raw_f64_struct") or
            al_equal(hn, "__xa_raw_i64_struct")):
            return xa_typ_eval_vec(hn, args, env, kstk, state)
        elif al_equal(hn, "__xa_raw_f64_ref"):
            return xa_typ_cont("f64", kstk, state)
        elif al_equal(hn, "__xa_raw_i64_ref"):
            return xa_typ_cont(0, kstk, state)
        elif (al_equal(hn, "__xa_plain_vec_p") or
            al_equal(hn, "__xa_raw_f64_struct_p") or
            al_equal(hn, "__xa_raw_i64_struct_p")):
            return xa_typ_cont("bool", kstk, state)
        elif al_equal(hn, "vec-set"):
            if (argc >= 1):
                return xa_typ_eval(head(args), env, cons([5, args, env], kstk), state)
            else:
                return xa_typ_cont("vec", kstk, state)
        elif al_equal(hn, "vec-ref"):
            if (al_equal(argc, 2) and numberp(nth(1, args)) and (nth(1, args) >= 1)):
                return xa_typ_eval(head(args), env, cons([4, nth(1, args)], kstk), state)
            else:
                return xa_typ_cont(0, kstk, state)
        elif (al_equal(hn, "at") and al_equal(argc, 2)):
            return xa_typ_eval(head(args), env, cons([6, nth(1, args)], kstk), state)
        elif (al_equal(hn, "put") and al_equal(argc, 3)):
            return xa_typ_eval(head(args), env, cons([7, args, env], kstk), state)
        elif (al_equal(hn, "int") and al_equal(argc, 1)):
            return xa_typ_eval(head(args), env, cons([8], kstk), state)
        elif (al_equal(argc, 2) and
            (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/"))):
            return xa_typ_eval(head(args), env, cons([9, nth(1, args), env], kstk), state)
        else:
            bt = xa_typ_builtin_ret(hn, argc)
            if (not al_equal(bt, 0)):
                return xa_typ_cont(bt, kstk, state)
            else:
                return xa_typ_eval_fn_ret(hn0, kstk, state)

# Lowercase numeric-tower name the `(quote <T>)` tag of a typed `let`/`let*` binder declares, or nil for every
# other tag. Only `int` and `num` are read here, and only when the module declares no struct or ADT shadowing
# that name: they are the two annotations the generic pass reads back wider than a literal initializer's own
# `i64` or `f64`, so Pass A must honour them or the two passes disagree about the binding's type.
def xa_typ_ann_num_name(tag, state):
    if (pairp(tag) and
        symbolp(head(tag)) and
        al_equal(str(head(tag)), "quote") and
        pairp(tail(tag)) and
        (tail(tail(tag)) is None) and
        symbolp(nth(1, tag)) and
        (not (nth(1, tag) is None))):
        s = string_downcase(str(nth(1, tag)))
        if (not (xa_typ_stypes_rec(s, nth(2, state)) is None)):
            return None
        elif al_equal(s, "int"):
            return "int"
        elif (al_equal(s, "num") or al_equal(s, "number")):
            return "num"
        else:
            return None
    else:
        return None

# Widens a typed binder's initializer type to the `int` or `num` the binder declares, leaving every other
# inferred type exactly as it was: `(let (((x int) 5)) x)` infers `int`, not the literal's `i64`.
def xa_typ_ann_widen(d, val):
    if al_equal(d, "int"):
        if (al_equal(val, 1) or al_equal(val, "int")):
            return "int"
        else:
            return val
    elif al_equal(d, "num"):
        if (al_equal(val, 1) or (stringp(val) and al_truthy(xa_str_in(val, "int", "num", "f64", "float")))):
            return "num"
        else:
            return val
    else:
        return val

# Type-inference step for `let`/`let*`, threading inferred initializer types into the body environment.
def xa_typ_eval_let(isstar, args, env, kstk, state):
    bnds = head(args)
    body = tail(args)
    if (body is None):
        return xa_typ_cont(0, kstk, state)
    else:
        lastb = xa_typ_last_expr(body)
        if (bnds is None):
            return xa_typ_eval(lastb, env, kstk, state)
        else:
            b0 = head(bnds)
            v0 = str(xa_mac_bnd_var(b0))
            fr = ([2, v0, tail(bnds), lastb, env] if al_truthy(isstar) else [1, v0, tail(bnds), lastb, env, env])
            return xa_typ_eval(nth(1, b0), env, cons(fr, kstk), state)

# Core explicit-stack gradual type inferencer computing the static type of an expression under `env` and `state`.
def xa_typ_eval(expr, env, kstk, state):
    if (expr is None):
        return xa_typ_cont("nil", kstk, state)
    elif f64p(expr):
        return xa_typ_cont("f64", kstk, state)
    elif numberp(expr):
        return xa_typ_cont(xa_typ_int_lit_type(expr), kstk, state)
    elif stringp(expr):
        return xa_typ_cont("str", kstk, state)
    elif symbolp(expr):
        nm = str(expr)
        hit = xa_avl_get(nm, env)
        if (al_bool((hit is None)) is None):
            return xa_typ_cont(tail(hit), kstk, state)
        elif al_equal(nm, "t"):
            return xa_typ_cont("bool", kstk, state)
        else:
            return xa_typ_cont(0, kstk, state)
    elif (pairp(expr) is None):
        return xa_typ_cont(0, kstk, state)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_typ_cont(0, kstk, state)
        else:
            hn = str(hd)
            if al_equal(hn, "quote"):
                return xa_typ_cont(xa_typ_quote_type(head(args)), kstk, state)
            elif al_equal(hn, "__xa_vec_lit"):
                return xa_typ_cont(al_or(xa_typ_nullary_adt_literal(args, nth(0, state), nth(2, state)), lambda: "vec"), kstk, state)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                if (args is None):
                    return xa_typ_cont(0, kstk, state)
                else:
                    return xa_typ_eval(xa_typ_last_expr(args), env, kstk, state)
            elif al_equal(hn, "__xa_uniq"):
                if (pairp(tail(args)) and pairp(tail(tail(args))) and al_truthy(xa_cc_copy_tag_p(nth(2, args)))):
                    return xa_typ_eval(nth(1, nth(2, args)), env, kstk, state)
                elif pairp(tail(args)):
                    d = (xa_typ_ann_num_name(nth(2, args), state) if pairp(tail(tail(args))) else None)
                    return xa_typ_eval(nth(1, args), env, (kstk if (d is None) else cons([14, d], kstk)), state)
                else:
                    return xa_typ_cont(0, kstk, state)
            elif al_equal(hn, "let"):
                return xa_typ_eval_let(None, args, env, kstk, state)
            elif al_equal(hn, "let*"):
                return xa_typ_eval_let(True, args, env, kstk, state)
            elif al_equal(hn, "mv-let"):
                body = tail(tail(args))
                if (body is None):
                    return xa_typ_cont(0, kstk, state)
                else:
                    return xa_typ_eval(xa_typ_last_expr(body), xa_typ_env_shadow(head(args), env), kstk, state)
            elif al_equal(hn, "lambda"):
                return xa_typ_cont("fn", kstk, state)
            elif al_equal(hn, "__xa_setq"):
                if pairp(tail(args)):
                    return xa_typ_eval(nth(1, args), env, kstk, state)
                else:
                    return xa_typ_cont(0, kstk, state)
            elif al_equal(hn, "if"):
                if al_equal(xa_list_len(args), 3):
                    yes = xa_typ_f64_test_env(head(args), True, env, state)
                    no = xa_typ_f64_test_env(head(args), None, env, state)
                    if (yes is None):
                        if al_truthy(no):
                            return xa_typ_eval(nth(2, args), tail(no), kstk, state)
                        else:
                            return xa_typ_cont("__err__", kstk, state)
                    elif (no is None):
                        return xa_typ_eval(nth(1, args), tail(yes), kstk, state)
                    else:
                        return xa_typ_eval(nth(1, args), tail(yes), cons([0, None, [nth(2, args)], tail(no)], kstk), state)
                else:
                    return xa_typ_cont(0, kstk, state)
            elif al_equal(hn, "cond"):
                es = xa_typ_cond_exprs(args, env, state, None, None)
                if (es is None):
                    return xa_typ_cont(0, kstk, state)
                else:
                    return xa_typ_eval(head(head(es)), tail(head(es)), cons([11, None, tail(es)], kstk), state)
            elif al_equal(hn, "case"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_typ_cont(0, kstk, state)
                else:
                    es = xa_typ_case_exprs(tail(args), None, None)
                    if (es is None):
                        return xa_typ_cont(0, kstk, state)
                    else:
                        return xa_typ_eval(head(es), env, cons([0, None, tail(es), env], kstk), state)
            elif al_equal(hn, "and"):
                if (args is None):
                    return xa_typ_cont("bool", kstk, state)
                else:
                    return xa_typ_eval(xa_typ_last_expr(args), env, cons([3], kstk), state)
            elif al_equal(hn, "or"):
                if (args is None):
                    return xa_typ_cont(0, kstk, state)
                else:
                    return xa_typ_eval(head(args), env, cons([0, None, tail(args), env], kstk), state)
            elif (al_equal(hn, "__xa_while") or al_equal(hn, "catch-return") or al_equal(hn, "return-val")):
                return xa_typ_cont(0, kstk, state)
            elif al_equal(hn, "values"):
                if (args is None):
                    return xa_typ_cont("nil", kstk, state)
                else:
                    return xa_typ_cont(0, kstk, state)
            else:
                return xa_typ_eval_call(hn, args, env, kstk, state)

# Continuation machine for `xa-typ-eval` handling branch joins, `let`/`let*` bindings, struct
# indexing/updates, `int`, and `+`/`-`/`*`/`/` f64 propagation.
def xa_typ_cont(val, kstk, state):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            nacc = xa_typ_join2(nth(1, fr), val)
            todo = nth(2, fr)
            if al_equal(nacc, 0):
                return xa_typ_cont(0, rem, state)
            elif (todo is None):
                return xa_typ_cont((0 if (nacc is None) else nacc), rem, state)
            else:
                return xa_typ_eval(head(todo), nth(3, fr), cons([0, nacc, tail(todo), nth(3, fr)], rem), state)
        elif al_equal(kind, 11):
            joined = xa_typ_join2(nth(1, fr), val)
            todo = nth(2, fr)
            if (al_equal(joined, 0) or (todo is None)):
                return xa_typ_cont(joined, rem, state)
            else:
                return xa_typ_eval(head(head(todo)), tail(head(todo)), cons([11, joined, tail(todo)], rem), state)
        elif al_equal(kind, 1):
            vn = nth(1, fr)
            btodo = nth(2, fr)
            lastb = nth(3, fr)
            oenv = nth(4, fr)
            cenv = nth(5, fr)
            btyp = (0 if (al_equal(val, "__err__") or (not (xa_sb_has_p(vn, nth(3, state)) is None))) else val)
            nenv = xa_avl_put(vn, btyp, cenv)
            if (btodo is None):
                return xa_typ_eval(lastb, nenv, rem, state)
            else:
                bn = head(btodo)
                nvn = str(xa_mac_bnd_var(bn))
                return xa_typ_eval(nth(1, bn), oenv, cons([1, nvn, tail(btodo), lastb, oenv, nenv], rem), state)
        elif al_equal(kind, 2):
            vn = nth(1, fr)
            btodo = nth(2, fr)
            lastb = nth(3, fr)
            cenv = nth(4, fr)
            btyp = (0 if (al_equal(val, "__err__") or (not (xa_sb_has_p(vn, nth(3, state)) is None))) else val)
            nenv = xa_avl_put(vn, btyp, cenv)
            if (btodo is None):
                return xa_typ_eval(lastb, nenv, rem, state)
            else:
                bn = head(btodo)
                nvn = str(xa_mac_bnd_var(bn))
                return xa_typ_eval(nth(1, bn), nenv, cons([2, nvn, tail(btodo), lastb, nenv], rem), state)
        elif al_equal(kind, 3):
            return xa_typ_cont(("bool" if al_equal(val, "bool") else 0), rem, state)
        elif al_equal(kind, 4):
            if al_truthy(xa_typ_is_struct_p(val)):
                return xa_typ_cont(xa_typ_st_field_for(val, nth(1, fr), state), rem, state)
            else:
                return xa_typ_cont(0, rem, state)
        elif al_equal(kind, 5):
            if al_truthy(xa_typ_is_struct_p(val)):
                return xa_typ_vecset_struct(val, nth(1, fr), nth(2, fr), rem, state)
            else:
                return xa_typ_cont("vec", rem, state)
        elif al_equal(kind, 6):
            if (al_equal(val, "str") or
                al_equal(val, "slice") or
                al_equal(val, "i32-vec") or
                al_equal(val, "u8-vec")):
                return xa_typ_cont(1, rem, state)
            elif (al_equal(val, "f64-vec") or al_equal(val, "f32-vec")):
                return xa_typ_cont("f64", rem, state)
            else:
                arg1 = nth(1, fr)
                if (al_truthy(xa_typ_is_struct_p(val)) and numberp(arg1) and (arg1 >= 1)):
                    return xa_typ_cont(xa_typ_st_field_for(val, arg1, state), rem, state)
                else:
                    return xa_typ_cont(0, rem, state)
        elif al_equal(kind, 7):
            if (al_equal(val, "map") or
                al_equal(val, "vec") or
                al_equal(val, "i64-vec") or
                al_equal(val, "f64-vec") or
                al_equal(val, "f32-vec") or
                al_equal(val, "i32-vec") or
                al_equal(val, "u8-vec")):
                return xa_typ_cont(val, rem, state)
            elif al_truthy(xa_typ_is_struct_p(val)):
                return xa_typ_vecset_struct(val, nth(1, fr), nth(2, fr), rem, state)
            else:
                return xa_typ_cont(0, rem, state)
        elif al_equal(kind, 8):
            return xa_typ_cont((1 if al_equal(val, 1) else ("int" if (al_equal(val, "int") or al_equal(val, "num")) else 0)), rem, state)
        elif al_equal(kind, 9):
            if al_truthy(xa_typ_num_base_mono_p(val)):
                return xa_typ_eval(nth(1, fr), nth(2, fr), cons([10, val], rem), state)
            else:
                return xa_typ_cont(0, rem, state)
        elif al_equal(kind, 10):
            return xa_typ_cont(xa_typ_num_res_mono(nth(1, fr), val), rem, state)
        elif al_equal(kind, 12):
            if al_equal(val, nth(6, fr)):
                return xa_typ_vec_chk_step(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, state)
            else:
                return xa_typ_cont(nth(2, fr), rem, state)
        elif al_equal(kind, 13):
            if al_equal(val, "__err__"):
                return xa_typ_cont("__err__", rem, state)
            else:
                return xa_typ_cont((nth(1, fr) if al_equal(val, nth(2, fr)) else "vec"), rem, state)
        elif al_equal(kind, 14):
            return xa_typ_cont(xa_typ_ann_widen(nth(1, fr), val), rem, state)
        else:
            return xa_typ_cont(0, rem, state)

# Evaluates `xa-typ-eval` and maps unreachable `"__err__"` bottom results back to `0` (`any`).
def xa_typ_infer_val(expr, env, state):
    r = xa_typ_eval(expr, env, None, state)
    if al_equal(r, "__err__"):
        return 0
    else:
        return r

# Merges declared `i64` parameter types with inferred fixparam flags so codegen treats either as proven fixnum.
def xa_typ_merge_fp_flags(ptypes, pflags, acc):
    if (ptypes is None):
        return reverse(acc)
    else:
        pt = head(ptypes)
        pf = (0 if (pflags is None) else head(pflags))
        nf = (1 if (al_equal(pt, 1) or al_equal(pf, 1)) else 0)
        return xa_typ_merge_fp_flags(tail(ptypes), (None if (pflags is None) else tail(pflags)), cons(nf, acc))

# Checks whether a fixparam flag list contains at least one proven fixnum (`1`) parameter.
def xa_typ_has_one_p(xs):
    if (xs is None):
        return None
    elif al_equal(head(xs), 1):
        return True
    else:
        return xa_typ_has_one_p(tail(xs))

# Refines untyped (`0`) parameter slots in `ftypes` to `1` (`i64`) whenever inter-procedural fixparam
# inference proved them fixnum.
def xa_typ_enrich_ptypes(ptypes, pflags, acc):
    if (ptypes is None):
        return reverse(acc)
    else:
        pt = head(ptypes)
        pf = (0 if (pflags is None) else head(pflags))
        nt = (1 if (al_equal(pt, 0) and al_equal(pf, 1)) else pt)
        return xa_typ_enrich_ptypes(tail(ptypes), (None if (pflags is None) else tail(pflags)), cons(nt, acc))

# Converts a fixparam flag list (`1`/`0`) into a gradual parameter-type list for functions lacking explicit
# annotations.
def xa_typ_flags_to_ptypes(pflags, acc):
    if (pflags is None):
        return reverse(acc)
    else:
        return xa_typ_flags_to_ptypes(tail(pflags), cons((1 if al_equal(head(pflags), 1) else 0), acc))

# Synchronizes `ftypes` and `xcmfixparams` bidirectionally across all functions so declared `i64` params
# and inferred fixparams reinforce each other.
def xa_typ_sync_fix_loop(names, funs, ftypes, fixp):
    if (names is None):
        return cons(ftypes, fixp)
    else:
        fn = head(names)
        fhit = xa_sb_get_val(fn, ftypes)
        pflags = xa_sb_get_val(fn, fixp)
        if (not (fhit is None)):
            ptypes = head(fhit)
            ret = tail(fhit)
            mflags = xa_typ_merge_fp_flags(ptypes, pflags, None)
            nfixp = (xa_sb_put(fn, mflags, fixp) if al_truthy(xa_typ_has_one_p(mflags)) else fixp)
            eptypes = (ptypes if (pflags is None) else xa_typ_enrich_ptypes(ptypes, pflags, None))
            nftypes = (ftypes if (pflags is None) else xa_sb_put(fn, cons(eptypes, ret), ftypes))
            return xa_typ_sync_fix_loop(tail(names), funs, nftypes, nfixp)
        elif (not (pflags is None)):
            if al_truthy(xa_typ_has_one_p(pflags)):
                nptypes = xa_typ_flags_to_ptypes(pflags, None)
                return xa_typ_sync_fix_loop(tail(names), funs, xa_sb_put(fn, cons(nptypes, 0), ftypes), fixp)
            else:
                return xa_typ_sync_fix_loop(tail(names), funs, ftypes, fixp)
        else:
            return xa_typ_sync_fix_loop(tail(names), funs, ftypes, fixp)

# Reuse mutability facts across the gradual passes, generic inference, and bottom-flag probes.
def xa_typ_build_msets(names, funs, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        body = nth(3, funs.get(fn))
        ms = (None if (body is None) else xa_typ_scan_mset_loop(body, None))
        return xa_typ_build_msets(tail(names), funs, (acc if (ms is None) else map_put(acc, fn, ms)))

# Runs one inter-procedural gradual return-type inference pass over functions whose return type is still `0` (`any`).
def xa_typ_infer_round(names, funs, ftypes, stypes, msets):
    if (names is None):
        return ftypes
    else:
        fn = head(names)
        fhit = xa_sb_get_val(fn, ftypes)
        ptypes = (None if (fhit is None) else head(fhit))
        ret = (0 if (fhit is None) else tail(fhit))
        if (not al_equal(ret, 0)):
            return xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
        else:
            frec = xa_sb_get_val(fn, funs)
            params = nth(2, frec)
            body = nth(3, frec)
            if (body is None):
                return xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
            else:
                mset = msets.get(fn)
                env0 = xa_typ_env_bind_params(params, ptypes, None)
                state = [fn, ftypes, stypes, mset, True, funs]
                inf = xa_typ_infer_val(xa_typ_last_expr(body), env0, state)
                if (al_equal(inf, 0) or al_equal(inf, "nil")):
                    return xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
                else:
                    nptypes = (xa_typ_mk_zeros(xa_list_len(params), None) if (ptypes is None) else ptypes)
                    return xa_typ_infer_round(tail(names), funs, xa_sb_put(fn, cons(nptypes, inf), ftypes), stypes, msets)

# Expected argument-type table for `f32-vec`, `i32-vec`, and `u8-vec` builtins indexed by call arity and
# argument position.
def xa_typ_builtin_vec3_arg(hn, argc, idx):
    if ((al_equal(argc, 1) and al_truthy(xa_str_in(hn, "f32-vec-len", "f32-vec-sum"))) or
        (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "f32-vec-dot", "f32-vec-add")))):
        return "f32-vec"
    elif (al_equal(argc, 2) and al_equal(hn, "f32-vec-scale")):
        if al_equal(idx, 0):
            return "f32-vec"
        else:
            return 0
    elif ((al_equal(argc, 2) and al_equal(hn, "f32-vec-ref")) or
        (al_equal(argc, 3) and al_equal(hn, "f32-vec-set"))):
        if al_equal(idx, 0):
            return "f32-vec"
        elif al_equal(idx, 1):
            return 1
        else:
            return 0
    elif (al_equal(argc, 2) and al_equal(hn, "f32-vec-make")):
        if al_equal(idx, 0):
            return 1
        else:
            return 0
    elif ((al_equal(argc, 1) and al_truthy(xa_str_in(hn, "i32-vec-len", "i32-vec-sum"))) or
        (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "i32-vec-add", "i32-vec-dot")))):
        return "i32-vec"
    elif ((al_equal(argc, 2) and al_equal(hn, "i32-vec-ref")) or
        (al_equal(argc, 3) and al_equal(hn, "i32-vec-set"))):
        if al_equal(idx, 0):
            return "i32-vec"
        else:
            return 1
    elif (al_equal(argc, 2) and al_equal(hn, "i32-vec-make")):
        return 1
    elif (al_equal(argc, 1) and al_truthy(xa_str_in(hn, "u8-vec-len", "u8-vec-sum"))):
        return "u8-vec"
    elif ((al_equal(argc, 2) and al_equal(hn, "u8-vec-ref")) or
        (al_equal(argc, 3) and al_truthy(xa_str_in(hn, "u8-vec-set", "u8-vec-find")))):
        if al_equal(idx, 0):
            return "u8-vec"
        else:
            return 1
    elif (al_equal(argc, 2) and al_equal(hn, "u8-vec-make")):
        return 1
    elif (al_equal(argc, 3) and al_equal(hn, "u8-vec-copy-str")):
        if al_equal(idx, 0):
            return "u8-vec"
        elif al_equal(idx, 1):
            return 1
        else:
            return "str"
    else:
        return None

# Recognize the arity of each strbuf append for typing and ownership transfer.
def xa_strbuf_update_p(hn, argc):
    return al_or(
        (
            xa_str_in(hn, "strbuf-push-byte!", "strbuf-push-str!", "strbuf-push-i64!")
            if al_equal(argc, 2)
            else None
        ),
        lambda: (
            xa_str_in(hn, "strbuf-push-slice!", "strbuf-push-backref!")
            if al_equal(argc, (3 if al_equal(hn, "strbuf-push-backref!") else 4))
            else None
        )
    )

# Filters builtin signatures by initial byte before checking arity and argument position.
def xa_typ_builtin_arg_type(hn, argc, idx):
    if al_num_eq(al_len(hn), 0):
        return 0
    else:
        __xar_case_k = al_at(hn, 0)
        if al_equal(__xar_case_k, 102):
            if ((al_equal(hn, "fx-") and (al_equal(argc, 1) or al_equal(argc, 2))) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(
                        hn,
                        "fx+",
                        "fx*",
                        "fx/",
                        "fxmod",
                        "fx<",
                        "fx>",
                        "fx<=",
                        "fx>=",
                        "fx=",
                        "fxand",
                        "fxor",
                        "fxxor",
                        "fxshl",
                        "fxshr"
                    )))):
                return 1
            elif ((al_equal(argc, 1) and al_truthy(xa_str_in(hn, "f64sqrt", "f64->int", "f64->str"))) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(hn, "f64+", "f64-", "f64*", "f64/", "f64<", "f64>", "f64=")))):
                return "f64"
            elif ((al_equal(argc, 1) and al_truthy(xa_str_in(hn, "f64-vec-len", "f64-vec-sum"))) or
                (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "f64-vec-dot", "f64-vec-add", "f64-vec-mul")))):
                return "f64-vec"
            elif (al_equal(argc, 2) and al_equal(hn, "f64-vec-scale")):
                if al_equal(idx, 0):
                    return "f64-vec"
                else:
                    return "f64"
            elif (al_equal(argc, 3) and al_equal(hn, "f64-vec-set")):
                if al_equal(idx, 0):
                    return "f64-vec"
                elif al_equal(idx, 1):
                    return 1
                else:
                    return 0
            elif (al_equal(argc, 2) and al_equal(hn, "f64-vec-ref")):
                if al_equal(idx, 0):
                    return "f64-vec"
                else:
                    return 1
            elif (al_equal(argc, 1) and al_equal(hn, "force")):
                return "future"
            else:
                ty = xa_typ_builtin_vec3_arg(hn, argc, idx)
                if (ty is None):
                    return 0
                else:
                    return ty
        elif al_equal(__xar_case_k, 105):
            if (al_equal(argc, 2) and al_equal(hn, "i64-vec-make")):
                return 1
            elif (al_equal(argc, 1) and al_truthy(xa_str_in(hn, "i64-vec-len", "i64-vec-sum"))):
                return "i64-vec"
            elif ((al_equal(argc, 2) and al_equal(hn, "i64-vec-ref")) or
                (al_equal(argc, 3) and al_equal(hn, "i64-vec-set"))):
                if al_equal(idx, 0):
                    return "i64-vec"
                else:
                    return 1
            else:
                ty = xa_typ_builtin_vec3_arg(hn, argc, idx)
                if (ty is None):
                    return 0
                else:
                    return ty
        elif al_equal(__xar_case_k, 117):
            ty = xa_typ_builtin_vec3_arg(hn, argc, idx)
            if (ty is None):
                return 0
            else:
                return ty
        elif al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116):
            if (al_equal(argc, 1) and al_equal(hn, "strbuf-new")):
                return 1
            elif (al_equal(argc, 1) and al_truthy(xa_str_in(hn, "strbuf-to-str", "strbuf-len", "strbuf-clear!"))):
                return "strbuf"
            elif al_truthy(xa_strbuf_update_p(hn, argc)):
                if al_equal(idx, 0):
                    return "strbuf"
                elif al_equal(hn, "strbuf-push-i64!"):
                    return 0
                elif (al_equal(idx, 1) and al_truthy(xa_str_in(hn, "strbuf-push-str!", "strbuf-push-slice!"))):
                    return "str"
                else:
                    return 1
            elif ((al_equal(argc, 4) and al_equal(hn, "bytes-find-byte-in")) or
                (al_equal(argc, 3) and
                    al_truthy(xa_str_in(hn, "bytes-find-json-special", "bytes-skip-json-ws")))):
                if al_equal(idx, 0):
                    return "str"
                else:
                    return 1
            elif (al_equal(argc, 3) and al_equal(hn, "bytes-span-eq")):
                if al_equal(idx, 1):
                    return 1
                else:
                    return "str"
            elif (al_truthy(xa_str_in(hn, "string-append", "cat")) or
                (al_equal(argc, 2) and al_equal(hn, "hmac-sha256")) or
                (al_equal(argc, 1) and
                    al_truthy(xa_str_in(hn, "string-length", "string-downcase", "string-to-symbol", "sha256", "try-parse-lisp")))):
                return "str"
            elif ((al_equal(argc, 2) and al_truthy(xa_str_in(hn, "string-ref", "char-code-at", "byte"))) or
                (al_equal(argc, 3) and al_truthy(xa_str_in(hn, "substring", "sub")))):
                if al_equal(idx, 0):
                    return "str"
                else:
                    return 1
            elif (al_equal(argc, 1) and al_equal(hn, "symbol-to-string")):
                return "sym"
            elif (al_equal(argc, 1) and al_equal(hn, "number-to-string")):
                return "int"
            elif (al_equal(argc, 2) and al_equal(idx, 0) and al_equal(hn, "send")):
                return "pid"
            elif (al_equal(argc, 2) and al_equal(idx, 0) and al_equal(hn, "has")):
                return "map"
            else:
                return 0
        elif al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 103) or al_equal(__xar_case_k, 109):
            if (al_equal(argc, 1) and al_equal(hn, "monitor")):
                return "pid"
            elif (al_equal(argc, 2) and al_equal(hn, "mod")):
                return "int"
            elif ((al_equal(argc, 1) and al_truthy(xa_str_in(hn, "map-len", "map-keys"))) or
                (al_equal(argc, 2) and
                    (al_equal(hn, "map-merge") or
                        (al_equal(idx, 0) and al_truthy(xa_str_in(hn, "map-get", "get", "map-has", "map-del", "del"))))) or
                (al_equal(argc, 3) and
                    al_equal(idx, 0) and
                    al_truthy(xa_str_in(hn, "map-put", "map-get-or", "get-or")))):
                return "map"
            else:
                return 0
        elif al_equal(__xar_case_k, 112):
            if ((al_equal(argc, 1) and al_equal(hn, "pvec-len")) or
                (al_equal(argc, 2) and al_equal(idx, 0) and al_truthy(xa_str_in(hn, "pvec-ref", "pvec-push"))) or
                (al_equal(argc, 3) and al_equal(idx, 0) and al_truthy(xa_str_in(hn, "pvec-set", "pvec-get-or")))):
                return "pvec"
            elif ((al_equal(argc, 2) and al_equal(idx, 1) and al_equal(hn, "pvec-ref")) or
                (al_equal(argc, 3) and al_equal(idx, 1) and al_truthy(xa_str_in(hn, "pvec-set", "pvec-get-or")))):
                return 1
            elif (al_equal(argc, 2) and al_equal(idx, 1) and al_equal(hn, "pmap-vec")):
                return "vec"
            else:
                return 0
        elif al_equal(__xar_case_k, 118):
            if (al_equal(argc, 3) and al_equal(hn, "vec-get-or")):
                if al_equal(idx, 0):
                    return "vec"
                elif al_equal(idx, 1):
                    return 1
                else:
                    return 0
            else:
                return 0
        elif al_equal(__xar_case_k, 97):
            if (al_equal(argc, 2) and al_equal(idx, 1) and al_equal(hn, "at")):
                return 1
            else:
                return 0
        else:
            return 0

# Pushes a sequence of body expressions onto the bidirectional typecheck stack, passing `exp` only to the
# final tail expression.
def xa_typ_chk_push_seq(exprs, env, exp, stk):
    if (exprs is None):
        return stk
    elif (tail(exprs) is None):
        return cons([head(exprs), env, exp], stk)
    else:
        return xa_typ_chk_push_seq(tail(exprs), env, exp, cons([head(exprs), env, 0], stk))

# Checks `let` initializers in outer scope and extends the type environment with inferred types of unmutated bindings.
def xa_typ_chk_let_bnds(bnds, oenv, cenv, state, stk):
    if (bnds is None):
        return cons(cenv, stk)
    else:
        b = head(bnds)
        vn = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        tb = xa_typ_infer_val(rhs, oenv, state)
        tbind = (tb if (xa_sb_has_p(vn, nth(3, state)) is None) else 0)
        return xa_typ_chk_let_bnds(tail(bnds), oenv, xa_avl_put(vn, tbind, cenv), state, cons([rhs, oenv, 0], stk))

# Checks `let*` initializers sequentially while threading each unmutated binding's inferred type into
# subsequent bindings.
def xa_typ_chk_letstar_bnds(bnds, cenv, state, stk):
    if (bnds is None):
        return cons(cenv, stk)
    else:
        b = head(bnds)
        vn = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        tb = xa_typ_infer_val(rhs, cenv, state)
        tbind = (tb if (xa_sb_has_p(vn, nth(3, state)) is None) else 0)
        return xa_typ_chk_letstar_bnds(tail(bnds), xa_avl_put(vn, tbind, cenv), state, cons([rhs, cenv, 0], stk))

# Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
# test's mono type minus `opt:` must be compatible with `exp`; a `nil`-typed test never takes the clause.
def xa_typ_chk_test_only(test, env, exp, state):
    if al_equal(exp, 0):
        return True
    else:
        tr = (
            "bool"
            if al_truthy(xa_typ_cond_catch_all_p(test, env, nth(5, state)))
            else xa_typ_eval(test, env, None, state)
        )
        vt = (xa_typ_opt_inner(tr) if al_truthy(xa_typ_is_opt_p(tr)) else tr)
        if (al_equal(tr, "nil") or al_equal(tr, "__err__")):
            return True
        elif al_truthy(xa_typ_compat_p(vt, exp)):
            return True
        else:
            raise RuntimeError(("Type error in " + (head(state) + (": return expected " + (xa_typ_name(exp) + (", got " + xa_typ_name(vt)))))))

# Checks each reachable `cond` test and body with facts from preceding tests and its own guard, stopping after a
# catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
def xa_typ_chk_cond_cls(cls, env, exp, stk, state, exh):
    if (cls is None):
        if (al_truthy(exh) or al_equal(exp, 0)):
            return stk
        else:
            return cons([None, env, exp], stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_typ_chk_cond_cls(tail(cls), env, exp, stk, state, exh)
        else:
            test = head(cl)
            test_stk = cons([test, env, 0], stk)
            branch = xa_typ_f64_test_env(test, True, env, state)
            next = xa_typ_f64_test_env(test, None, env, state)
            body_stk = (
                (
                    (lambda _ok: test_stk)(xa_typ_chk_test_only(test, env, exp, state))
                    if (tail(cl) is None)
                    else xa_typ_chk_push_seq(tail(cl), tail(branch), exp, test_stk)
                )
                if al_truthy(branch)
                else test_stk
            )
            if ((next is None) or al_truthy(xa_typ_cond_catch_all_p(test, env, nth(5, state)))):
                return body_stk
            else:
                return xa_typ_chk_cond_cls(tail(cls), tail(next), exp, body_stk, state, (exh if al_truthy(exh) else xa_typ_cond_local_never_nil_p(test, env, state, True)))

# Pushes all `case` clause body sequences checked against `exp` onto the typecheck stack,
# checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
def xa_typ_chk_case_cls(cls, hasdef, env, exp, stk):
    if (cls is None):
        if (al_truthy(hasdef) or al_equal(exp, 0)):
            return stk
        else:
            return cons([None, env, exp], stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_typ_chk_case_cls(tail(cls), hasdef, env, exp, stk)
        else:
            nd = (
                hasdef
                if al_truthy(hasdef)
                else (xa_case_is_def_head_p(head(cl)) if pairp(tail(cl)) else None)
            )
            s1 = (
                (stk if al_equal(exp, 0) else cons([None, env, exp], stk))
                if (tail(cl) is None)
                else xa_typ_chk_push_seq(tail(cl), env, exp, stk)
            )
            return xa_typ_chk_case_cls(tail(cls), nd, env, exp, s1)

# Pushes a list of expressions onto the typecheck stack with unconstrained (`0`) expected return type.
def xa_typ_chk_push_all0(exprs, env, stk):
    if (exprs is None):
        return stk
    else:
        return xa_typ_chk_push_all0(tail(exprs), env, cons([head(exprs), env, 0], stk))

# Defers an `opt:*` mismatch against a nil-accepting target to `xa-gtyp-check-mod-lim` when `?has_gen` is set,
# because flow-sensitive nullable narrowing runs in `xa-gtyp-check-mod-lim` rather than the legacy mono pass.
def xa_typ_opt_defer_p(ta, exp, stypes):
    return (
        (
            (xa_sb_has_p(" ?has_gen", stypes) if (not (stypes is None)) else None)
            if al_truthy(al_or(
                xa_typ_opt_like_p(exp),
                lambda: (al_equal(exp, "nil") or (al_equal(exp, "bool") or al_equal(exp, "list")))
            ))
            else None
        )
        if al_truthy(xa_typ_opt_like_p(ta))
        else None
    )

# Recognizes both nullable runtime descriptor forms: the `"opt:<inner>"` string and the `(opt . inner)` pair.
def xa_typ_opt_like_p(tp):
    return al_or(xa_typ_is_opt_p(tp), lambda: (pairp(tp) and al_eq(head(tp), sym("opt"))))

# Verifies every call argument's inferred gradual type is compatible with the callee's declared parameter type.
def xa_typ_chk_fn_args(hn, args, ptypes, env, state):
    if ((args is None) or (ptypes is None)):
        return True
    else:
        tk = head(ptypes)
        if al_equal(tk, 0):
            return xa_typ_chk_fn_args(hn, tail(args), tail(ptypes), env, state)
        else:
            ta = xa_typ_infer_val(head(args), env, state)
            if (al_truthy(xa_typ_compat_p(ta, tk)) or al_truthy(xa_typ_opt_defer_p(ta, tk, nth(2, state)))):
                return xa_typ_chk_fn_args(hn, tail(args), tail(ptypes), env, state)
            else:
                raise RuntimeError(("Type error in " + (head(state) + (": argument to " + (hn + (" expected " + (xa_typ_name(tk) + (", got " + xa_typ_name(ta)))))))))

# Tests whether a non-generic gradual type is statically known to be non-numeric (unwrapping `opt:` for coarse legacy checking).
def xa_typ_non_num_p(ta0):
    ta = (xa_typ_opt_inner(ta0) if al_truthy(xa_typ_is_opt_p(ta0)) else ta0)
    if al_truthy(xa_norm_or_desc_p(ta)):
        return xa_typ_non_num_all_p(tail(ta))
    elif (pairp(ta) and al_eq(head(ta), sym("opt"))):
        return xa_typ_non_num_p(tail(ta))
    else:
        return (
            al_bool((not al_equal(ta, 0))) and
            (
                al_bool((not al_equal(ta, 1))) and
                (
                    al_bool((not al_equal(ta, "int"))) and
                    (
                        al_bool((not al_equal(ta, "num"))) and
                        (al_bool((not al_equal(ta, "f64"))) and al_bool((not al_equal(ta, "__err__"))))
                    )
                )
            )
        )

# Tests whether EVERY member of a closed-union descriptor is non-numeric. The legacy mono pass stays
# permissive on a union that still has a numeric member, because flow-sensitive narrowing
# (`(if (numberp x) (+ x 1) 0)`) is proved by `xa-gtyp-check-mod-lim`, which rejects the un-narrowed call.
def xa_typ_non_num_all_p(ms):
    if (ms is None):
        return None
    elif (xa_typ_non_num_p(head(ms)) is None):
        return None
    elif (tail(ms) is None):
        return True
    else:
        return xa_typ_non_num_all_p(tail(ms))

def xa_typ_non_pair_p(ta0):
    ta = (xa_typ_opt_inner(ta0) if al_truthy(xa_typ_is_opt_p(ta0)) else ta0)
    if al_truthy(xa_norm_or_desc_p(ta)):
        return xa_typ_non_pair_all_p(tail(ta))
    elif (pairp(ta) and al_eq(head(ta), sym("opt"))):
        return xa_typ_non_pair_p(tail(ta))
    else:
        return (
            al_bool((not al_equal(ta, 0))) and
            (
                al_bool((not al_equal(ta, "__err__"))) and
                (
                    al_bool((not al_equal(ta, "nil"))) and
                    (al_bool((not al_equal(ta, "pair"))) and al_bool((not al_equal(ta, "list"))))
                )
            )
        )

# Tests whether EVERY member of a closed-union descriptor is a non-pair type. The legacy mono pass stays
# permissive on a union that still has a pair/list member; `xa-gtyp-check-mod-lim` rejects the
# un-narrowed `car` / `cdr` call and accepts the `pairp`-narrowed one.
def xa_typ_non_pair_all_p(ms):
    if (ms is None):
        return None
    elif (xa_typ_non_pair_p(head(ms)) is None):
        return None
    elif (tail(ms) is None):
        return True
    else:
        return xa_typ_non_pair_all_p(tail(ms))

# Strips one or more leading `"opt:"` prefixes from a mono-pass type string, mapping `"i64"` back to `1`.
def xa_typ_unwrap_opt_str(t0):
    if (stringp(t0) and (al_len(t0) >= 5) and al_equal(al_sub(t0, 0, 4), "opt:")):
        inner = al_sub(t0, 4, al_len(t0))
        if al_equal(inner, "i64"):
            return 1
        else:
            return xa_typ_unwrap_opt_str(inner)
    else:
        return t0

# Unwraps `"opt:..."` on a non-mutated local variable in the else branch of an unshadowed `(null v)` / `(__xa_b_null v)` test.
def xa_typ_null_else_env(test, env, state):
    if (pairp(test) and
        symbolp(head(test)) and
        pairp(tail(test)) and
        (tail(tail(test)) is None) and
        symbolp(nth(1, test))):
        rhn = str(head(test))
        bn = xa_bi_name(rhn)
        unshad = al_or(
            xa_bi_alias_p(rhn),
            lambda: (
                al_bool((xa_sb_has_p(rhn, env) is None)) and
                al_bool((xa_sb_has_p(rhn, nth(5, state)) is None))
            )
        )
        if (al_equal(bn, "null") and al_truthy(unshad)):
            vn = str(nth(1, test))
            mset = nth(4, state)
            cur = (0 if al_truthy(xa_sb_has_p(vn, mset)) else xa_typ_env_get(vn, env))
            if (stringp(cur) and (al_len(cur) >= 5) and al_equal(al_sub(cur, 0, 4), "opt:")):
                return xa_avl_put(vn, xa_typ_unwrap_opt_str(cur), env)
            else:
                return env
        else:
            return env
    else:
        return env

# Refines local variable types to `"pair"` inside truthy branches guarded by unshadowed `(pairp v)` (including `and` conjunctions).
def xa_typ_pairp_env_loop(stk, env, state):
    if (stk is None):
        return env
    else:
        c = head(stk)
        rem = tail(stk)
        if (pairp(c) and symbolp(head(c)) and al_equal(str(head(c)), "and")):
            return xa_typ_pairp_env_loop(xa_rev_prepend(tail(c), rem), env, state)
        elif (pairp(c) and
            symbolp(head(c)) and
            al_equal(xa_bi_name(str(head(c))), "pairp") and
            pairp(tail(c)) and
            (tail(tail(c)) is None) and
            symbolp(nth(1, c))):
            rhn = str(head(c))
            unshad = al_or(
                xa_bi_alias_p(rhn),
                lambda: (
                    al_bool((xa_sb_has_p(rhn, env) is None)) and
                    al_bool((xa_sb_has_p(rhn, nth(5, state)) is None))
                )
            )
            vn = str(nth(1, c))
            mset = nth(4, state)
            cur = xa_typ_env_get(vn, env)
            return xa_typ_pairp_env_loop(rem, (
                env
                if ((unshad is None) or
                    al_truthy(xa_sb_has_p(vn, mset)) or
                    al_equal(cur, "pair") or
                    al_equal(cur, "list"))
                else xa_avl_put(vn, "pair", env)
            ), state)
        else:
            return xa_typ_pairp_env_loop(rem, env, state)

# Verifies every builtin call argument's inferred gradual type matches `xa-typ-bi-argk` (allowing
# `"bool"` for `symbol-to-string` and rejecting known non-numeric / non-pair arguments).
def xa_typ_chk_bi_args(hn, argc, args, idx, env, state):
    if (args is None):
        return True
    else:
        tk = xa_typ_bi_argk(hn, argc, args, idx, env, state)
        if (not al_equal(tk, 0)):
            ta = xa_typ_infer_val(head(args), env, state)
            ok = (
                al_or(xa_typ_compat_p(ta, "sym"), lambda: xa_typ_compat_p(ta, "bool"))
                if (al_equal(hn, "symbol-to-string") and al_equal(argc, 1))
                else xa_typ_compat_p(ta, tk)
            )
            if al_truthy(ok):
                return xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
            else:
                raise RuntimeError(("Type error in " + (head(state) + (": argument to " + (hn + (" expected " + (xa_typ_name(tk) + (", got " + xa_typ_name(ta)))))))))
        elif al_truthy(xa_str_in(hn, "+", "-", "*", "/", "<", "<=", ">", ">=")):
            ta = xa_typ_infer_val(head(args), env, state)
            if al_truthy(xa_typ_non_num_p(ta)):
                raise RuntimeError(("Type error in " + (head(state) + (": argument to " + (hn + (" expected numeric, got " + xa_typ_name(ta)))))))
            else:
                return xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
        elif ((al_equal(hn, "car") or al_equal(hn, "cdr")) and
            al_equal(argc, 1) and
            (not numberp(head(args)))):
            ta = xa_typ_infer_val(head(args), env, state)
            if al_truthy(xa_typ_non_pair_p(ta)):
                raise RuntimeError(("Type error in " + (head(state) + (": argument to " + (hn + (" expected pair/list, got " + xa_typ_name(ta)))))))
            else:
                return xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
        else:
            return xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)

# Verifies an expression's inferred gradual type is compatible with its expected return type `exp`
# (skipping `"__err__"` and deferring `opt:*` narrowing mismatches to `xa-gtyp-check-mod-lim`).
def xa_typ_chk_ret(expr, env, exp, state):
    if al_equal(exp, 0):
        return True
    else:
        tr = xa_typ_eval(expr, env, None, state)
        if al_equal(tr, "__err__"):
            return True
        elif al_truthy(xa_typ_compat_p(tr, exp)):
            return True
        elif al_truthy(xa_typ_opt_defer_p(tr, exp, nth(2, state))):
            return True
        else:
            raise RuntimeError(("Type error in " + (head(state) + (": return expected " + (xa_typ_name(exp) + (", got " + xa_typ_name(tr)))))))

# Bidirectional call-site checker validating return compatibility, callee/builtin argument types, and
# recursively checking arguments.
def xa_typ_chk_call(hn, args, expr, env, exp, rem, state):
    ok1 = (True if al_equal(exp, 0) else xa_typ_chk_ret(expr, env, exp, state))
    ok2 = (
        (
            lambda fhit:
                ((
                    lambda ptypes:
                        (
                            xa_typ_chk_fn_args(hn, args, ptypes, env, state)
                            if (al_equal(xa_list_len(args), xa_list_len(ptypes)) and
                                ((
                                    xa_sb_get((" ?rest:" + hn), nth(2, state))
                                    if al_truthy(xa_rest_any_p(nth(2, state)))
                                    else None
                                ) is None))
                            else True
                        )
                )(head(fhit)) if (not (fhit is None)) else (xa_typ_chk_bi_args(xa_bi_name(hn), xa_list_len(args), args, 0, env, state) if (xa_sb_has_p(hn, nth(5, state)) is None) else True))
        )(xa_sb_get_val(hn, nth(1, state)))
        if (xa_sb_has_p(hn, env) is None)
        else True
    )
    if (al_truthy(ok1) and al_truthy(ok2)):
        return xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
    else:
        return None

# Type-checks `__xa_setq` RHS compatibility against both the target variable's declared type and the
# enclosing expected type.
def xa_typ_chk_setq(args, env, exp, rem, state):
    rhs = (nth(1, args) if pairp(tail(args)) else None)
    trhs = xa_typ_infer_val(rhs, env, state)
    tv = (xa_typ_env_get(str(head(args)), env) if (pairp(args) and symbolp(head(args))) else 0)
    if ((not al_equal(tv, 0)) and (not al_truthy(xa_typ_compat_p(trhs, tv)))):
        raise RuntimeError(("Type error in " + (head(state) + (": setq expected " + (xa_typ_name(tv) + (", got " + xa_typ_name(trhs)))))))
    elif ((not al_equal(exp, 0)) and (not al_truthy(xa_typ_compat_p(trhs, exp)))):
        raise RuntimeError(("Type error in " + (head(state) + (": return expected " + (xa_typ_name(exp) + (", got " + xa_typ_name(trhs)))))))
    else:
        return xa_typ_chk_loop((cons([rhs, env, 0], rem) if pairp(tail(args)) else rem), state)

# Checks short-circuit operands with `f64p` and `(pairp v)` refinements from preceding tests.
def xa_typ_chk_short_circuit(args, truth, env, stk, state):
    if (args is None):
        return stk
    else:
        test = head(args)
        next = xa_typ_f64_test_env(test, truth, env, state)
        s1 = cons([test, env, 0], stk)
        if al_truthy(next):
            nenv = (xa_typ_pairp_env_loop([test], tail(next), state) if al_truthy(truth) else tail(next))
            return xa_typ_chk_short_circuit(tail(args), truth, nenv, s1, state)
        else:
            return s1

# Explicit-stack bidirectional gradual typechecker enforcing declared parameter, builtin, `setq`, and return types.
def xa_typ_chk_loop(stk, state):
    if (stk is None):
        return True
    else:
        item = head(stk)
        rem = tail(stk)
        expr = head(item)
        env = nth(1, item)
        exp = nth(2, item)
        if (pairp(expr) is None):
            if (al_equal(exp, 0) or al_truthy(xa_typ_chk_ret(expr, env, exp, state))):
                return xa_typ_chk_loop(rem, state)
            else:
                return None
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_typ_chk_loop(xa_typ_chk_push_all0(expr, env, rem), state)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    if (al_equal(exp, 0) or al_truthy(xa_typ_chk_ret(expr, env, exp, state))):
                        return xa_typ_chk_loop(rem, state)
                    else:
                        return None
                elif al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("with-arena")):
                    return xa_typ_chk_loop(xa_typ_chk_push_seq(args, env, exp, rem), state)
                elif al_equal(__xar_case_k, sym("let")):
                    res = xa_typ_chk_let_bnds(head(args), env, env, state, rem)
                    return xa_typ_chk_loop(xa_typ_chk_push_seq(tail(args), head(res), exp, tail(res)), state)
                elif al_equal(__xar_case_k, sym("let*")):
                    res = xa_typ_chk_letstar_bnds(head(args), env, state, rem)
                    return xa_typ_chk_loop(xa_typ_chk_push_seq(tail(args), head(res), exp, tail(res)), state)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    s1 = cons([nth(1, args), env, 0], rem)
                    nenv = xa_typ_env_shadow(head(args), env)
                    return xa_typ_chk_loop(xa_typ_chk_push_seq(tail(tail(args)), nenv, exp, s1), state)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if al_truthy(xa_typ_chk_ret(expr, env, exp, state)):
                        lh = xa_parse_lambda_hdr(args)
                        nenv = xa_typ_env_shadow(nth(1, lh), env)
                        return xa_typ_chk_loop(xa_typ_chk_push_all0(nth(4, lh), nenv, rem), state)
                    else:
                        return None
                elif al_equal(__xar_case_k, sym("if")):
                    yes = (xa_typ_f64_test_env(head(args), True, env, state) if pairp(args) else cons(True, env))
                    no = (xa_typ_f64_test_env(head(args), None, env, state) if pairp(args) else cons(True, env))
                    tenv = (xa_typ_pairp_env_loop([head(args)], tail(yes), state) if (al_truthy(yes) and pairp(args)) else (tail(yes) if al_truthy(yes) else env))
                    eenv = (xa_typ_null_else_env(head(args), tail(no), state) if (al_truthy(no) and pairp(args)) else (tail(no) if al_truthy(no) else env))
                    s1 = (
                        cons([(nth(2, args) if pairp(tail(tail(args))) else None), eenv, exp], rem)
                        if al_truthy(no)
                        else rem
                    )
                    s2 = (cons([nth(1, args), tenv, exp], s1) if (al_truthy(yes) and pairp(tail(args))) else s1)
                    s3 = (cons([head(args), env, 0], s2) if pairp(args) else s2)
                    return xa_typ_chk_loop(s3, state)
                elif al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")):
                    if al_truthy(xa_typ_chk_ret(expr, env, exp, state)):
                        return xa_typ_chk_loop(xa_typ_chk_short_circuit(args, al_eq(hd, sym("and")), env, rem, state), state)
                    else:
                        return None
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_typ_chk_loop(xa_typ_chk_cond_cls(args, env, exp, rem, state, None), state)
                elif al_equal(__xar_case_k, sym("case")):
                    s1 = (cons([head(args), env, 0], rem) if pairp(args) else rem)
                    s2 = (xa_typ_chk_case_cls(tail(args), None, env, exp, s1) if pairp(tail(args)) else (s1 if al_equal(exp, 0) else cons([None, env, exp], s1)))
                    return xa_typ_chk_loop(s2, state)
                elif al_equal(__xar_case_k, sym("error")):
                    if ((xa_sb_has_p("error", env) is None) and (xa_sb_has_p("error", nth(5, state)) is None)):
                        return xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
                    else:
                        return xa_typ_chk_call("error", args, expr, env, exp, rem, state)
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            if al_truthy(xa_typ_chk_ret(expr, env, exp, state)):
                                return xa_typ_chk_loop(rem, state)
                            else:
                                return None
                        elif al_equal(hn, "__xa_contract_fail"):
                            return xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
                        elif al_equal(hn, "__xa_uniq"):
                            if (pairp(tail(args)) and pairp(tail(tail(args))) and al_truthy(xa_cc_copy_tag_p(nth(2, args)))):
                                return xa_typ_chk_loop(cons([nth(1, nth(2, args)), env, exp], rem), state)
                            elif pairp(tail(args)):
                                return xa_typ_chk_loop(cons([nth(1, args), env, exp], rem), state)
                            else:
                                return xa_typ_chk_loop(rem, state)
                        elif al_equal(hn, "__xa_setq"):
                            return xa_typ_chk_setq(args, env, exp, rem, state)
                        else:
                            return xa_typ_chk_call(hn, args, expr, env, exp, rem, state)
                    else:
                        return xa_typ_chk_call(hn, args, expr, env, exp, rem, state)

# Normalizes a gradual base type to the generic unifier's representation (`nil` for any,
# `"i64"`/`"f64"`/canonical string, or `("?" inner)` for `"opt:..."`).
def xa_gtyp_norm_base(t0):
    if ((t0 is None) or al_equal(t0, 0)):
        return None
    elif al_equal(t0, 1):
        return "i64"
    elif stringp(t0):
        if al_equal(t0, "any"):
            return None
        elif (al_equal(t0, "i64") or al_equal(t0, "fixnum")):
            return "i64"
        elif al_equal(t0, "int"):
            return "int"
        elif (al_equal(t0, "num") or al_equal(t0, "number")):
            return "num"
        elif al_equal(t0, "float"):
            return "f64"
        elif al_equal(t0, "boolean"):
            return "bool"
        elif al_equal(t0, "string"):
            return "str"
        elif al_equal(t0, "symbol"):
            return "sym"
        elif al_equal(t0, "vector"):
            return "vec"
        elif al_equal(t0, "pvec"):
            return "pvec"
        elif al_equal(t0, "function"):
            return "fn"
        elif al_truthy(xa_typ_is_vecn_p(t0)):
            vk = xa_typ_vecn_kind(t0)
            return xa_gtyp_mk_vn(vk, (None if al_equal(vk, "vec") else xa_vecn_packed_elem(vk)), xa_typ_vecn_len(t0))
        elif al_truthy(xa_typ_is_tup_p(t0)):
            return "vec"
        elif al_truthy(xa_typ_is_opt_p(t0)):
            in_ = xa_typ_opt_inner(t0)
            return xa_gtyp_mk_opt(("i64" if al_equal(in_, 1) else in_))
        else:
            return t0
    elif al_truthy(xa_norm_or_desc_p(t0)):
        return xa_gtyp_mk_or(xa_gtyp_norm_list(tail(t0), None))
    elif (pairp(t0) and al_eq(head(t0), sym("opt")) and al_truthy(xa_norm_or_desc_p(tail(t0)))):
        return xa_gtyp_mk_opt(xa_gtyp_mk_or(xa_gtyp_norm_list(tail(tail(t0)), None)))
    else:
        return None

# Static type of an integer literal in the generic checker: a 61-bit fixnum is `i64`; a BigInt still inside
# the signed 64-bit range stays gradual, because raw `i64` struct fields, `i64-vec` slots and the 64-bit
# builtins legitimately take one (the `allowbig` codegen path); anything wider is the exact `int`.
def xa_gtyp_int_lit_type(x):
    if al_truthy(xa_fixnum_fits(x)):
        return "i64"
    elif ((x >= -9223372036854775808) and (x <= 9223372036854775807)):
        return None
    else:
        return "int"

# Exact-integer and numeric widening lattice shared by unification, container element positions and branch
# joins: `i64 <: int <: num` and `f64 <: num` hold one way only, so narrowing (`int -> i64`, `num -> int`,
# `num -> f64`) stays statically rejected and only a predicate refinement recovers the narrower type.
def xa_gtyp_num_widen_ok_p(t1, t2):
    if al_equal(t2, "num"):
        return xa_str_in(t1, "i64", "int", "f64", "num")
    elif al_equal(t2, "int"):
        return xa_str_in(t1, "i64", "int")
    else:
        return None

# Tests whether a normalized base name is one of the four numeric scalars.
def xa_gtyp_num_base_p(s):
    return xa_str_in(s, "i64", "int", "f64", "num")

# Least upper bound of two numeric scalar bases, or `nil` when the pair has no `int`/`num` member (keeping the
# legacy `i64` vs `f64` join, which widens to gradual `any` rather than collapsing to `num`).
def xa_gtyp_num_join_base(s1, s2):
    if ((xa_gtyp_num_base_p(s2) if al_truthy(xa_gtyp_num_base_p(s1)) else None) is None):
        return None
    elif ((xa_str_in(s1, "int", "num") is None) and (xa_str_in(s2, "int", "num") is None)):
        return None
    elif (al_truthy(xa_str_in(s1, "i64", "int")) and al_truthy(xa_str_in(s2, "i64", "int"))):
        return "int"
    else:
        return "num"

# Constructs a normalized nullable generic type `("?" t0)` (or `("?" t0 'inf)` when `inf` is non-nil for
# inferred branch-join nullability), collapsing `any`, `bool`, `list`, `(list T)`, heterogeneous lists, `nil`, and nested `(? ...)`.
def xa_gtyp_mk_opt_k(t0, inf):
    if (t0 is None):
        return None
    elif al_equal(t0, "__err__"):
        return "nil"
    elif (al_equal(t0, "bool") or al_equal(t0, "list") or al_equal(t0, "nil")):
        return t0
    elif (pairp(t0) and al_equal(head(t0), "?")):
        if (al_truthy(inf) and (not (xa_nth_safe(2, t0) is None))):
            return t0
        else:
            return ["?", nth(1, t0)]
    elif (pairp(t0) and
        (al_equal(head(t0), "g") or al_equal(head(t0), "h")) and
        al_equal(nth(1, t0), "list")):
        return t0
    else:
        if al_truthy(inf):
            return ["?", t0, sym("inf")]
        else:
            return ["?", t0]

# Constructs an explicit normalized nullable generic type `("?" t0)`.
def xa_gtyp_mk_opt(t0):
    return xa_gtyp_mk_opt_k(t0, None)

# Tail-recursive structural membership test deduplicating closed-union members.
def xa_gtyp_or_member_p(m, xs):
    if (xs is None):
        return None
    elif al_equal(head(xs), m):
        return True
    else:
        return xa_gtyp_or_member_p(m, tail(xs))

# Adds one member to a closed-union accumulator `(reversed-members . nullable-flag)`, flattening nested
# `("or" ...)`, extracting `"nil"` / `("?" T)` nullability, dropping bottom and duplicates; a gradual `any`
# member poisons the whole union, recorded as the `'any` accumulator.
def xa_gtyp_or_add(m, acc):
    if al_eq(acc, sym("any")):
        return acc
    elif (m is None):
        return sym("any")
    elif al_equal(m, "__err__"):
        return acc
    elif al_equal(m, "nil"):
        return cons(head(acc), True)
    elif (pairp(m) and al_equal(head(m), "?")):
        return xa_gtyp_or_add(nth(1, m), cons(head(acc), True))
    elif (pairp(m) and al_equal(head(m), "or")):
        return xa_gtyp_or_add_list(nth(1, m), acc)
    elif al_truthy(xa_gtyp_or_member_p(m, head(acc))):
        return acc
    else:
        return cons(cons(m, head(acc)), tail(acc))

# Folds a member list into a closed-union accumulator.
def xa_gtyp_or_add_list(ms, acc):
    if (ms is None):
        return acc
    else:
        return xa_gtyp_or_add_list(tail(ms), xa_gtyp_or_add(head(ms), acc))

# Finalizes canonicalized union members into `T`, `("or" ms)`, or their nullable `("?" ...)` wrapper.
def xa_gtyp_mk_or_fin(rs, optp):
    if (rs is None):
        if al_truthy(optp):
            return "nil"
        else:
            return None
    elif (tail(rs) is None):
        if al_truthy(optp):
            return xa_gtyp_mk_opt(head(rs))
        else:
            return head(rs)
    else:
        u = ["or", rs]
        if al_truthy(optp):
            return xa_gtyp_mk_opt(u)
        else:
            return u

# Maximum member count of one canonical closed union; it bounds the member-by-member search the unifier
# runs for union subtyping.
def xa_gtyp_or_lim():
    return 32

# Constructs the canonical closed-union type of `ms`: flattened, deduplicated, `any`-absorbing, with
# `"nil"` members hoisted into a surrounding `("?" ...)`.
def xa_gtyp_mk_or(ms):
    acc = xa_gtyp_or_add_list(ms, cons(None, None))
    if al_eq(acc, sym("any")):
        return None
    else:
        rs = reverse(head(acc))
        if (xa_list_len(rs) > xa_gtyp_or_lim()):
            raise RuntimeError("Type error: closed union exceeds the member type budget")
        else:
            return xa_gtyp_mk_or_fin(rs, tail(acc))

# Tests whether `nil` is a value of some member of a closed union (`"nil"`, `"bool"`, a `list` of any
# shape, or a nullable `(? T)` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
def xa_gtyp_or_nil_ok_p(ms):
    if (ms is None):
        return None
    elif (al_equal(head(ms), "nil") or
        al_equal(head(ms), "bool") or
        al_equal(head(ms), "list") or
        (pairp(head(ms)) and al_equal(head(head(ms)), "?")) or
        (pairp(head(ms)) and
            (al_equal(head(head(ms)), "g") or al_equal(head(head(ms)), "h")) and
            al_equal(nth(1, head(ms)), "list"))):
        return True
    else:
        return xa_gtyp_or_nil_ok_p(tail(ms))

# Tests whether any member of a closed union is statically known not to be a vector-like value, so an
# un-narrowed union never reaches `vec-ref` / `vec-set`.
def xa_gtyp_or_non_vec_p(ms):
    if (ms is None):
        return None
    elif al_truthy((
        lambda k:
            (al_bool((not (k is None))) and al_bool((xa_str_in(k, "vec", "tuple", "struct") is None)))
    )(xa_gtyp_member_kind(head(ms)))):
        return True
    else:
        return xa_gtyp_or_non_vec_p(tail(ms))

# Tests whether a dereferenced type term carries no length or index at all (`pid`, `future`, `strbuf`, a function
# value), so `len` / `vec-len` / `at` never silently report `i64` for a value that traps at runtime.
def xa_gtyp_no_len_p(t0):
    return (
        True
        if al_equal(t0, "pid")
        else (
            True
            if al_equal(t0, "future")
            else (
                True
                if al_equal(t0, "strbuf")
                else (
                    True
                    if (pairp(t0) and al_equal(head(t0), "fn"))
                    else (
                        (
                            xa_str_in(nth(1, t0), "pid", "future")
                            if (al_equal(head(t0), "g") or al_equal(head(t0), "m"))
                            else None
                        )
                        if pairp(t0)
                        else None
                    )
                )
            )
        )
    )

# Tests whether any member of a closed union carries no length or index, so an un-narrowed union never
# reaches `len` / `at`.
def xa_gtyp_or_non_len_p(ms):
    if (ms is None):
        return None
    elif al_truthy((
        lambda k:
            (
                al_bool((not (k is None))) and
                al_bool((xa_str_in(
                    k,
                    "str",
                    "vec",
                    "tuple",
                    "struct",
                    "map",
                    "pvec",
                    "list",
                    "pair",
                    "slice",
                    "i64-vec",
                    "f64-vec",
                    "f32-vec",
                    "i32-vec",
                    "u8-vec",
                    "nil"
                ) is None))
            )
    )(xa_gtyp_member_kind(head(ms)))):
        return True
    else:
        return xa_gtyp_or_non_len_p(tail(ms))

# Tests whether any member of a closed union is a value the runtime `at` never indexes: besides the members
# `xa-gtyp-or-non-len-p` rejects, a map (`at` traps; use `get`) or a persistent vector (use `pvec-ref`).
def xa_gtyp_or_non_idx_p(ms):
    if (ms is None):
        return None
    elif al_truthy((
        lambda k:
            (
                al_bool((not (k is None))) and
                al_bool((xa_str_in(
                    k,
                    "str",
                    "vec",
                    "tuple",
                    "struct",
                    "list",
                    "pair",
                    "slice",
                    "i64-vec",
                    "f64-vec",
                    "f32-vec",
                    "i32-vec",
                    "u8-vec",
                    "nil"
                ) is None))
            )
    )(xa_gtyp_member_kind(head(ms)))):
        return True
    else:
        return xa_gtyp_or_non_idx_p(tail(ms))

# Recognizes the canonical closed-union generic type term `("or" (m1 m2 ...))`.
def xa_gtyp_or_p(tp):
    return (pairp(tp) and (al_equal(head(tp), "or") and pairp(nth(1, tp))))

# Constructs a 3-elem `("fn" ps r)` when effect is unconstrained (`nil`) or a 4-elem `("fn" ps r eff)` otherwise.
def xa_gtyp_mk_fn(fps, fret, eff):
    if (eff is None):
        return ["fn", fps, fret]
    else:
        return ["fn", fps, fret, eff]

# Returns the optional 4th effect slot `("eff" mask evars)` of a function type term, or `nil` if unconstrained.
def xa_gtyp_fn_eff(ft):
    if (pairp(ft) and al_equal(head(ft), "fn")):
        return xa_nth_safe(3, ft)
    else:
        return None

# Formats a parsed effect `("eff" mask evars)` into readable surface syntax (`()`, `!io`, `!e`, `(!io !e)`).
def xa_gtyp_fmt_eff_items(cs, evs, acc):
    if (not (cs is None)):
        return xa_gtyp_fmt_eff_items(tail(cs), evs, cons(("!" + head(cs)), acc))
    elif (not (evs is None)):
        ev = head(evs)
        return xa_gtyp_fmt_eff_items(None, tail(evs), cons((("!" + ev) if stringp(ev) else "!e?"), acc))
    else:
        return reverse(acc)

# Joins a non-empty list of formatted effect tokens with spaces inside parentheses.
def xa_gtyp_fmt_eff_join(xs, acc):
    if (xs is None):
        return (acc + ")")
    else:
        sep = ("" if al_equal(al_len(acc), 1) else " ")
        return xa_gtyp_fmt_eff_join(tail(xs), (acc + (sep + head(xs))))

# Pretty-prints an effect term `("eff" mask evars)` for type and capability diagnostics (formatting `nil` as `"dynamic"`).
def xa_gtyp_fmt_eff(eff):
    if (eff is None):
        return "dynamic"
    else:
        mask = nth(1, eff)
        evs = nth(2, eff)
        cs = (None if al_equal(mask, 0) else xa_mask_to_caps(mask))
        items = xa_gtyp_fmt_eff_items(cs, evs, None)
        if (items is None):
            return "()"
        elif (tail(items) is None):
            return head(items)
        else:
            return xa_gtyp_fmt_eff_join(items, "(")

# Generic-unifier term of an effect used as a type argument: a concrete capability (or `!pure`) becomes a
# closed `("eff" mask ())`, and an effect variable resolves through `tmap` so an instantiated
# effect-parameterized type substitutes the effect its use site supplied, else it stays rigid.
def xa_gtyp_eff_term(x, tmap):
    if al_truthy(xa_eff_list_targ_p(x)):
        eff = xa_parse_fn_type_eff(x, None, None)
        _chk = xa_gtyp_chk_eff_var_names(nth(2, eff))
        return xa_gtyp_subst_eff(eff, tmap)
    else:
        nm = xa_eff_token_name(x)
        if al_eq(nm, sym("cap")):
            return xa_parse_fn_type_eff(x, None, None)
        else:
            hit = xa_avl_get(("!" + nm), tmap)
            if ((not (hit is None)) and pairp(tail(hit)) and al_equal(head(tail(hit)), "eff")):
                return tail(hit)
            else:
                return ["eff", 0, [nm]]

# Tests whether an effect variable token (string or `("euv" id)`) already appears in `xs`.
def xa_gtyp_eff_var_mem_p(v, xs):
    if (xs is None):
        return None
    elif al_equal(v, head(xs)):
        return True
    else:
        return xa_gtyp_eff_var_mem_p(v, tail(xs))

# Prepends each effect variable of `xs` not already present in `acc`, keeping substituted effect sets duplicate-free.
def xa_gtyp_eff_add_uniq(xs, acc):
    if (xs is None):
        return acc
    elif al_truthy(xa_gtyp_eff_var_mem_p(head(xs), acc)):
        return xa_gtyp_eff_add_uniq(tail(xs), acc)
    else:
        return xa_gtyp_eff_add_uniq(tail(xs), cons(head(xs), acc))

# Substitutes effect parameters bound in `tmap` into a parsed `("eff" mask evars)` term, so a field such as
# `(fn (A) R !e)` of `(Router !io)` is read back with `!io` instead of the formal `!e`.
def xa_gtyp_subst_eff(eff, tmap):
    if ((eff is None) or (tmap is None) or (nth(2, eff) is None)):
        return eff
    else:
        return xa_gtyp_subst_eff_loop(nth(2, eff), tmap, nth(1, eff), None)

# Tail-recursive worker of `xa-gtyp-subst-eff` folding each formal effect variable into the substituted
# capability mask and deduplicated residual effect-variable list.
def xa_gtyp_subst_eff_loop(evs, tmap, mask, acc):
    if (evs is None):
        return ["eff", mask, reverse(acc)]
    else:
        ev = head(evs)
        hit = (xa_avl_get(("!" + ev), tmap) if stringp(ev) else None)
        if ((not (hit is None)) and pairp(tail(hit)) and al_equal(head(tail(hit)), "eff")):
            return xa_gtyp_subst_eff_loop(tail(evs), tmap, (mask | nth(1, tail(hit))), xa_gtyp_eff_add_uniq(nth(2, tail(hit)), acc))
        else:
            return xa_gtyp_subst_eff_loop(tail(evs), tmap, mask, (acc if al_truthy(xa_gtyp_eff_var_mem_p(ev, acc)) else cons(ev, acc)))

# Rejects `!unique` and any other reserved word used as an effect VARIABLE. `!unique` reads as a
# uniqueness annotation everywhere else in the surface syntax, so binding it as an effect parameter
# would make `(Bad !unique)` mean two different things in two different passes.
def xa_gtyp_chk_eff_var_name(nm):
    if al_equal(nm, "unique"):
        raise RuntimeError("Type error: !unique is not a valid effect variable")
    else:
        return True

# Validates every effect variable name in an effect-list type argument against `xa-gtyp-chk-eff-var-name`.
def xa_gtyp_chk_eff_var_names(evs):
    if (evs is None):
        return True
    else:
        _c = xa_gtyp_chk_eff_var_name(head(evs))
        return xa_gtyp_chk_eff_var_names(tail(evs))

# Raises the kind mismatch between a declared type parameter and the argument written at a use site:
# an effect parameter (`!e`) demands an effect argument (`!io`, `!pure`, `!e2`) and a type parameter
# demands a type, because the two live in different kinds and are substituted by different machinery.
def xa_gtyp_kind_err(hs, param, arg, want_eff):
    raise RuntimeError(("Type error: Type " + (hs + ((" expects an effect argument for " if al_truthy(want_eff) else " expects a type argument for ") + (param + (", got " + str(arg)))))))

# Checks every written type argument of a parameterized nominal type against its declared parameter's
# kind. `params` keeps declaration order with effect parameters marked by their `!` prefix; a `nil`
# `params` (a builtin container, or a type whose header is not recorded) admits no effect argument at all.
def xa_gtyp_chk_targ_kinds(hs, params, args):
    if (args is None):
        return True
    else:
        p = (head(params) if pairp(params) else None)
        pstr = (p if stringp(p) else "")
        want_eff = (al_bool((al_len(pstr) > 0)) and al_equal(al_at(pstr, 0), 33))
        got = (sym("cap") if al_truthy(xa_eff_list_targ_p(head(args))) else xa_eff_token_name(head(args)))
        if (al_truthy(want_eff) and (got is None)):
            return xa_gtyp_kind_err(hs, pstr, head(args), True)
        elif ((want_eff is None) and (not (got is None))):
            return xa_gtyp_kind_err(hs, ("this position" if al_equal(pstr, "") else pstr), head(args), None)
        else:
            return xa_gtyp_chk_targ_kinds(hs, (tail(params) if pairp(params) else None), tail(args))

# Primitive or declared type a bare type symbol names in the generic pass. A `num` or `number` the program
# declares a struct, ADT or alias for resolves to that declaration; every other name keeps `xa-norm-sym-type`.
def xa_gtyp_sym_type(low, st0):
    if (al_truthy(xa_num_prim_name_p(low)) and al_truthy(xa_tdecl_any_p(low, st0))):
        return ("struct:" + low)
    else:
        return xa_norm_sym_type(low)

# Explicit-stack evaluator instantiating a raw surface type expression into a generic-unifier term (`"tp"`,
# `"uv"`, `"g"`, `"?"`, `"values"`, `"fn"`, or base string).
def xa_gtyp_raw_eval(rawt, tmap, st0, kstk):
    if ((rawt is None) or al_equal(rawt, 0)):
        return xa_gtyp_raw_cont(None, tmap, st0, kstk)
    elif al_equal(rawt, 1):
        return xa_gtyp_raw_cont("i64", tmap, st0, kstk)
    elif (not (xa_eff_token_name(rawt) is None)):
        _evn = xa_gtyp_chk_eff_var_name(xa_eff_token_name(rawt))
        return xa_gtyp_raw_cont(xa_gtyp_eff_term(rawt, tmap), tmap, st0, kstk)
    elif al_truthy(xa_eff_list_targ_p(rawt)):
        return xa_gtyp_raw_cont(xa_gtyp_eff_term(rawt, tmap), tmap, st0, kstk)
    elif (not (xa_vecn_parse(rawt) is None)):
        pr = xa_vecn_parse(rawt)
        vn = xa_vecn_check_len(pr, rawt)
        vk = nth(0, pr)
        if al_equal(vk, "vec"):
            return xa_gtyp_raw_eval(nth(1, pr), tmap, st0, cons([10, vk, vn], kstk))
        else:
            return xa_gtyp_raw_cont(xa_gtyp_mk_vn(vk, xa_vecn_packed_elem(vk), vn), tmap, st0, kstk)
    elif al_truthy(xa_type_is_unique_p(rawt)):
        ubase = xa_type_unique_base(rawt)
        if (pairp(rawt) and pairp(tail(rawt))):
            args = tail(rawt)
            return xa_gtyp_raw_eval(head(args), tmap, st0, cons([0, ubase, None, tail(args)], kstk))
        else:
            return xa_gtyp_raw_cont(xa_gtyp_norm_base(ubase), tmap, st0, kstk)
    elif stringp(rawt):
        return xa_gtyp_raw_cont(xa_gtyp_norm_base(rawt), tmap, st0, kstk)
    elif symbolp(rawt):
        low = string_downcase(str(rawt))
        thit = xa_avl_get(low, tmap)
        if (not (thit is None)):
            return xa_gtyp_raw_cont(tail(thit), tmap, st0, kstk)
        else:
            alltp = xa_sb_get_val(" ?all_tparams", st0)
            if al_truthy(xa_sb_has_p(low, alltp)):
                return xa_gtyp_raw_cont(["tp", low], tmap, st0, kstk)
            else:
                return xa_gtyp_raw_cont(xa_gtyp_norm_base(xa_gtyp_sym_type(low, st0)), tmap, st0, kstk)
    elif (pairp(rawt) and symbolp(head(rawt))):
        hs = string_downcase(str(head(rawt)))
        tm = xa_sb_get_val((" ?typmeta:" + hs), st0)
        if ((not (tm is None)) and (nth(0, tm) > 0)):
            args = tail(rawt)
            if (args is None):
                return xa_gtyp_raw_cont(("struct:" + hs), tmap, st0, kstk)
            else:
                _kc = xa_gtyp_chk_targ_kinds(hs, nth(1, tm), args)
                return xa_gtyp_raw_eval(head(args), tmap, st0, cons([0, hs, None, tail(args)], kstk))
        elif (al_equal(hs, "vec") or
            al_equal(hs, "list") or
            al_equal(hs, "pvec") or
            al_equal(hs, "map") or
            al_equal(hs, "pair") or
            al_equal(hs, "tuple") or
            al_equal(hs, "pid") or
            al_equal(hs, "future")):
            args = tail(rawt)
            if (args is None):
                return xa_gtyp_raw_cont(hs, tmap, st0, kstk)
            else:
                _kc = xa_gtyp_chk_targ_kinds(hs, None, args)
                return xa_gtyp_raw_eval(head(args), tmap, st0, cons([0, hs, None, tail(args)], kstk))
        elif al_equal(hs, "or"):
            args = xa_or_nil_members_as_type(tail(rawt), None)
            if (args is None):
                return xa_gtyp_raw_cont(None, tmap, st0, kstk)
            elif (tail(args) is None):
                return xa_gtyp_raw_eval(head(args), tmap, st0, kstk)
            else:
                return xa_gtyp_raw_eval(head(args), tmap, st0, cons([5, None, tail(args)], kstk))
        elif al_equal(hs, "?"):
            if pairp(tail(rawt)):
                return xa_gtyp_raw_eval(nth(1, rawt), tmap, st0, cons([4], kstk))
            else:
                return xa_gtyp_raw_cont(None, tmap, st0, kstk)
        elif al_equal(hs, "fn"):
            args = tail(rawt)
            alen = xa_list_len(args)
            if ((al_equal(alen, 2) or al_equal(alen, 3)) and al_truthy(xa_proper_list_p(head(args)))):
                fps = head(args)
                fret = nth(1, args)
                feff = (
                    xa_gtyp_subst_eff(xa_parse_fn_type_eff(nth(2, args), None, None), tmap)
                    if al_equal(alen, 3)
                    else None
                )
                if (fps is None):
                    return xa_gtyp_raw_eval(fret, tmap, st0, cons([2, None, feff], kstk))
                else:
                    return xa_gtyp_raw_eval(head(fps), tmap, st0, cons([1, None, tail(fps), fret, feff], kstk))
            else:
                return xa_gtyp_raw_cont("fn", tmap, st0, kstk)
        elif al_equal(hs, "values"):
            args = tail(rawt)
            if (args is None):
                return xa_gtyp_raw_cont(None, tmap, st0, kstk)
            elif (tail(args) is None):
                return xa_gtyp_raw_eval(head(args), tmap, st0, kstk)
            else:
                return xa_gtyp_raw_eval(head(args), tmap, st0, cons([3, None, tail(args)], kstk))
        elif (al_equal(hs, "struct") and pairp(tail(rawt)) and symbolp(nth(1, rawt))):
            return xa_gtyp_raw_cont(("struct:" + string_downcase(str(nth(1, rawt)))), tmap, st0, kstk)
        else:
            args = tail(rawt)
            if (args is None):
                return xa_gtyp_raw_cont(("struct:" + hs), tmap, st0, kstk)
            else:
                return xa_gtyp_raw_eval(head(args), tmap, st0, cons([0, hs, None, tail(args)], kstk))
    else:
        return xa_gtyp_raw_cont(None, tmap, st0, kstk)

# Continuation step of `xa-gtyp-raw-eval` assembling `("g" ...)`, `("fn" ...)`, `("values" ...)`, and `("?" ...)` terms.
def xa_gtyp_raw_cont(val, tmap, st0, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xa_gtyp_raw_cont(["g", nth(1, fr), reverse(ndone)], tmap, st0, rem)
            else:
                return xa_gtyp_raw_eval(head(todo), tmap, st0, cons([0, nth(1, fr), ndone, tail(todo)], rem))
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_raw_eval(nth(3, fr), tmap, st0, cons([2, reverse(ndone), nth(4, fr)], rem))
            else:
                return xa_gtyp_raw_eval(head(todo), tmap, st0, cons([1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem))
        elif al_equal(kind, 2):
            return xa_gtyp_raw_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_raw_cont(["values", reverse(ndone), True], tmap, st0, rem)
            else:
                return xa_gtyp_raw_eval(head(todo), tmap, st0, cons([3, ndone, tail(todo)], rem))
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_raw_cont(xa_gtyp_mk_or(reverse(ndone)), tmap, st0, rem)
            else:
                return xa_gtyp_raw_eval(head(todo), tmap, st0, cons([5, ndone, tail(todo)], rem))
        elif al_equal(kind, 10):
            return xa_gtyp_raw_cont(xa_gtyp_mk_vn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
        else:
            return xa_gtyp_raw_cont(xa_gtyp_mk_opt(val), tmap, st0, rem)

# Builds a rigid skolem substitution map (`tp -> ("tp" tp)`) for checking a generic function's own body.
def xa_gtyp_skolem_tmap(tps, acc):
    if (tps is None):
        return acc
    else:
        return xa_gtyp_skolem_tmap(tail(tps), xa_avl_put(head(tps), ["tp", head(tps)], acc))

# Instantiates a list of raw surface type expressions under a type-parameter substitution map `tmap`.
def xa_gtyp_raw_list(xs, tmap, st0, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_raw_list(tail(xs), tmap, st0, cons(xa_gtyp_raw_eval(head(xs), tmap, st0, None), acc))

# Zips formal generic type-parameter names with concrete type arguments into an AVL substitution map.
def xa_gtyp_bind_tmap(tps, targs, tmap):
    if ((tps is None) or (targs is None)):
        return tmap
    else:
        return xa_gtyp_bind_tmap(tail(tps), tail(targs), xa_avl_put(head(tps), head(targs), tmap))

# Allocates fresh unification variables `("uv" id)` for every generic type parameter referenced in a signature.
def xa_gtyp_fresh_tmap_loop(stk, alltp, tmap, gid):
    if ((alltp is None) or (stk is None)):
        return cons(tmap, gid)
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            low = string_downcase(str(x))
            if ((not (xa_sb_has_p(low, alltp) is None)) and (xa_sb_has_p(low, tmap) is None)):
                return xa_gtyp_fresh_tmap_loop(rem, alltp, xa_avl_put(low, ["uv", gid], tmap), (gid + 1))
            else:
                return xa_gtyp_fresh_tmap_loop(rem, alltp, tmap, gid)
        elif pairp(x):
            return xa_gtyp_fresh_tmap_loop(cons(head(x), cons(tail(x), rem)), alltp, tmap, gid)
        else:
            return xa_gtyp_fresh_tmap_loop(rem, alltp, tmap, gid)

# Marks type parameters absent from a variant's fields as bottom, so joins can use the other variant's payload type.
def xa_gtyp_variant_bottom(params, used, tmap):
    if (params is None):
        return tmap
    else:
        return xa_gtyp_variant_bottom(tail(params), used, (
            tmap
            if al_truthy(xa_sb_has_p(head(params), used))
            else xa_avl_put(head(params), "__err__", tmap)
        ))

# Refines a variant's return type without constraining any type parameter that its fields actually use.
def xa_gtyp_variant_tmap(params, fields, tmap):
    return xa_gtyp_variant_bottom(params, head(xa_gtyp_fresh_tmap_loop([fields], xa_str_list_to_avl(params, None), None, 0)), tmap)

# Allocates fresh unification variables for an explicit list of generic type-parameter names.
def xa_gtyp_fresh_from_list(tps, tmap, gid):
    if (tps is None):
        return cons(tmap, gid)
    else:
        tp = head(tps)
        if (xa_sb_has_p(tp, tmap) is None):
            return xa_gtyp_fresh_from_list(tail(tps), xa_avl_put(tp, ["uv", gid], tmap), (gid + 1))
        else:
            return xa_gtyp_fresh_from_list(tail(tps), tmap, gid)

# Extracts the ordered list of allocated unification variables corresponding to a type's formal `tps`.
def xa_gtyp_uvs_from_tmap(tps, tmap, acc):
    if (tps is None):
        return reverse(acc)
    else:
        hit = xa_avl_get(head(tps), tmap)
        return xa_gtyp_uvs_from_tmap(tail(tps), tmap, cons((None if (hit is None) else tail(hit)), acc))

# Substitution key of unification variable id `id`: the fixnum itself (hashed and compared without building a
# string), else its printed form as before.
def xa_gtyp_uv_key(id):
    if (numberp(id) and (not f64p(id))):
        return id
    else:
        return str(id)

# Follows unification-variable chains without a presence pair; a stored nil still means `any`.
def xa_gtyp_deref(tp, subst):
    if (al_truthy(subst) and pairp(tp) and al_equal(head(tp), "uv")):
        key = xa_gtyp_uv_key(nth(1, tp))
        val = subst.get(key)
        if al_truthy(val):
            return xa_gtyp_deref(val, subst)
        elif (key in subst):
            return None
        else:
            return tp
    else:
        return tp

# Size budget (term nodes) for one resolved/unified generic type: resolution copies shared sub-terms per occurrence,
# so `(cons v v)` chains and nested generic calls (`(dup (dup ...))`) would otherwise grow exponentially.
def xa_gtyp_size_lim():
    return 4096

# Rejects a generic type operation whose node count `n` passed the budget with a clean compile-time error.
def xa_gtyp_size_chk(n, lim):
    if (n > lim):
        raise RuntimeError("Type error: inferred type exceeds the type size budget")
    else:
        return True

# Module-wide generic inference work budget: 200000 charged type nodes in Tier-1 sandbox compiles (a typed program
# plus the stdlib uses about 20000-60000), else unbounded (nil).
def xa_gtyp_work_lim(mod):
    if al_truthy(xa_cmod_sandbox_p(mod)):
        return 200000
    else:
        return None

# Counts the nodes of generic type terms (dereferencing bound unification variables), stopping once past `lim`.
def xa_gtyp_size_n(stk, subst, n, lim):
    if ((stk is None) or (n > lim)):
        return n
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
            s1 = xa_rev_prepend(nth(2, t0), rem)
            lits = xa_nth_safe(3, t0)
            s2 = (xa_rev_prepend(lits, s1) if pairp(lits) else s1)
            return xa_gtyp_size_n(s2, subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "h")):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_size_n((xa_rev_prepend(lits, rem) if pairp(lits) else rem), subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "values")):
            return xa_gtyp_size_n(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1), lim)
        elif al_truthy(xa_gtyp_or_p(t0)):
            return xa_gtyp_size_n(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "?")):
            return xa_gtyp_size_n(cons(nth(1, t0), rem), subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "fn")):
            return xa_gtyp_size_n(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_size_n(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, (n + 1), lim)
        elif al_truthy(xa_gtyp_vn_p(t0)):
            return xa_gtyp_size_n(cons(nth(2, t0), rem), subst, (n + 1), lim)
        elif (pairp(t0) and al_equal(head(t0), "poly")):
            return xa_gtyp_size_n(cons(nth(2, t0), rem), subst, (n + 1), lim)
        else:
            return xa_gtyp_size_n(rem, subst, (n + 1), lim)

# Checker state slots: fn, funs, ft2, st0, mset, grtbl, isinf, skolem map, wlim, raw-signature index,
# `" ?strict_tc"`, precomputed monomorphic signature index, pre-normalized `ft2` index, `" ?has-user-std"`, and `" ?has-struct-data"`.
def xa_gtyp_make_state(fn, funs, ft2, st0, mset, grtbl, isinf, sktmap, wlim):
    return [
        fn,
        funs,
        ft2,
        st0,
        mset,
        grtbl,
        isinf,
        sktmap,
        wlim,
        xa_sb_get_val(" ?gfn-index", st0),
        (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?strict_tc", st0) is None)))),
        xa_sb_get_val(" ?gfn-mono", st0),
        xa_sb_get_val(" ?ft2-norm", st0),
        (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?has-user-std", st0) is None)))),
        (
            al_bool((not (st0 is None))) and
            al_bool((not (xa_sb_get_val(" ?has-struct-data", st0) is None)))
        )
    ]

# Charges a sub-expression's type size (capped by `xa-gtyp-size-lim`) to the work clock kept in the fresh-id counter
# of `dyn` (ids only stay monotone) whenever `state` carries a budget, failing once the clock passes it.
def xa_gtyp_charge(val, wlim, dyn):
    w = (tail(dyn) + xa_gtyp_size_n([val], head(dyn), 0, xa_gtyp_size_lim()))
    if (w > wlim):
        raise RuntimeError("Type error: type inference exceeds the sandbox work budget")
    else:
        return cons(head(dyn), w)

# Explicit-stack deep substitution replacing all bound unification variables inside `"g"`, `"m"`, `"h"`,
# `"values"`, `"?"`, `"fn"`, and `"u"` types; every visited node counts toward `xa-gtyp-size-lim`.
def xa_gtyp_resolve_eval(tp, subst, kstk):
    if ((kstk is None) and (not pairp(tp))):
        return tp
    else:
        return xa_gtyp_resolve_ev(tp, subst, kstk, 0)

# Worker of `xa-gtyp-resolve-eval` threading the visited-node count `n`.
def xa_gtyp_resolve_ev(tp, subst, kstk, n):
    d = xa_gtyp_deref(tp, subst)
    _c = xa_gtyp_size_chk(n, xa_gtyp_size_lim())
    if (pairp(d) and (al_equal(head(d), "g") or al_equal(head(d), "m")) and pairp(nth(2, d))):
        args = nth(2, d)
        lits = xa_nth_safe(3, d)
        return xa_gtyp_resolve_ev(head(args), subst, cons([0, head(d), nth(1, d), None, tail(args), lits], kstk), (n + 1))
    elif (pairp(d) and al_equal(head(d), "h") and pairp(xa_nth_safe(2, d))):
        lits = nth(2, d)
        return xa_gtyp_resolve_ev(head(lits), subst, cons([8, nth(1, d), None, tail(lits)], kstk), (n + 1))
    elif (pairp(d) and al_equal(head(d), "values") and pairp(nth(1, d))):
        ts = nth(1, d)
        expl = xa_nth_safe(2, d)
        return xa_gtyp_resolve_ev(head(ts), subst, cons([5, None, tail(ts), expl], kstk), (n + 1))
    elif al_truthy(xa_gtyp_or_p(d)):
        ms = nth(1, d)
        return xa_gtyp_resolve_ev(head(ms), subst, cons([9, None, tail(ms)], kstk), (n + 1))
    elif (pairp(d) and al_equal(head(d), "?")):
        return xa_gtyp_resolve_ev(nth(1, d), subst, cons([6, xa_nth_safe(2, d)], kstk), (n + 1))
    elif (pairp(d) and al_equal(head(d), "fn")):
        fps = nth(1, d)
        fret = nth(2, d)
        feff = xa_gtyp_fn_eff(d)
        if (fps is None):
            return xa_gtyp_resolve_ev(fret, subst, cons([2, None, feff], kstk), (n + 1))
        else:
            return xa_gtyp_resolve_ev(head(fps), subst, cons([1, None, tail(fps), fret, feff], kstk), (n + 1))
    elif (pairp(d) and al_equal(head(d), "u")):
        return xa_gtyp_resolve_ev(nth(1, d), subst, cons([3, nth(2, d)], kstk), (n + 1))
    elif al_truthy(xa_gtyp_vn_p(d)):
        return xa_gtyp_resolve_ev(nth(2, d), subst, cons([10, nth(1, d), nth(3, d), xa_nth_safe(4, d)], kstk), (n + 1))
    else:
        return xa_gtyp_resolve_cont(d, subst, kstk, (n + 1))

# Continuation step of `xa-gtyp-resolve-eval` rebuilding resolved `"g"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
def xa_gtyp_resolve_cont(val, subst, kstk, n):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            todo = nth(4, fr)
            lits = nth(5, fr)
            if (todo is None):
                rargs = reverse(ndone)
                if pairp(lits):
                    return xa_gtyp_resolve_ev(head(lits), subst, cons([7, nth(1, fr), nth(2, fr), rargs, None, tail(lits)], rem), n)
                elif (not (lits is None)):
                    return xa_gtyp_resolve_cont([nth(1, fr), nth(2, fr), rargs, lits], subst, rem, n)
                else:
                    return xa_gtyp_resolve_cont([nth(1, fr), nth(2, fr), rargs], subst, rem, n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([0, nth(1, fr), nth(2, fr), ndone, tail(todo), lits], rem), n)
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_resolve_ev(nth(3, fr), subst, cons([2, reverse(ndone), nth(4, fr)], rem), n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), n)
        elif al_equal(kind, 2):
            return xa_gtyp_resolve_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), subst, rem, n)
        elif al_equal(kind, 3):
            return xa_gtyp_resolve_ev(nth(1, fr), subst, cons([4, val], rem), n)
        elif al_equal(kind, 4):
            return xa_gtyp_resolve_cont(["u", nth(1, fr), val], subst, rem, n)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            expl = nth(3, fr)
            if (todo is None):
                return xa_gtyp_resolve_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), subst, rem, n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([5, ndone, tail(todo), expl], rem), n)
        elif al_equal(kind, 6):
            return xa_gtyp_resolve_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), subst, rem, n)
        elif al_equal(kind, 7):
            ndone = cons(val, nth(4, fr))
            todo = nth(5, fr)
            if (todo is None):
                return xa_gtyp_resolve_cont([nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], subst, rem, n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem), n)
        elif al_equal(kind, 9):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_resolve_cont(xa_gtyp_mk_or(reverse(ndone)), subst, rem, n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([9, ndone, tail(todo)], rem), n)
        elif al_equal(kind, 10):
            return xa_gtyp_resolve_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n)
        else:
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xa_gtyp_resolve_cont(["h", nth(1, fr), reverse(ndone)], subst, rem, n)
            else:
                return xa_gtyp_resolve_ev(head(todo), subst, cons([8, nth(1, fr), ndone, tail(todo)], rem), n)

# Deeply resolves every type term in a list under `subst`.
def xa_gtyp_resolve_list(xs, subst, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_resolve_list(tail(xs), subst, cons(xa_gtyp_resolve_eval(head(xs), subst, None), acc))

# Explicit-stack pretty-printer formatting a generic/unifier/function/nullable/values/union type for diagnostics (bounded at 256 visited nodes).
def xa_gtyp_fmt_eval(tp, subst, kstk):
    return xa_gtyp_fmt_eval_n(tp, subst, kstk, 0)

# Worker of `xa-gtyp-fmt-eval` threading visited-node budget `n`, truncating huge DAGs to `"..."` once `n > 256`.
def xa_gtyp_fmt_eval_n(tp, subst, kstk, n):
    if (n > 256):
        return xa_gtyp_fmt_cont_n("...", subst, kstk, n)
    else:
        d = xa_gtyp_deref(tp, subst)
        n1 = al_wrap((n + 1))
        if (d is None):
            return xa_gtyp_fmt_cont_n("any", subst, kstk, n1)
        elif al_equal(d, "__het__"):
            return xa_gtyp_fmt_cont_n("mixed", subst, kstk, n1)
        elif al_equal(d, "__err__"):
            return xa_gtyp_fmt_cont_n("?", subst, kstk, n1)
        elif stringp(d):
            return xa_gtyp_fmt_cont_n(d, subst, kstk, n1)
        elif (pairp(d) and al_equal(head(d), "uv")):
            return xa_gtyp_fmt_cont_n("?", subst, kstk, n1)
        elif (pairp(d) and al_equal(head(d), "tp")):
            return xa_gtyp_fmt_cont_n(nth(1, d), subst, kstk, n1)
        elif (pairp(d) and al_equal(head(d), "h")):
            return xa_gtyp_fmt_cont_n((nth(1, d) + " (heterogeneous)"), subst, kstk, n1)
        elif (pairp(d) and al_equal(head(d), "values")):
            ts = nth(1, d)
            if pairp(ts):
                return xa_gtyp_fmt_eval_n(head(ts), subst, cons([0, "values", "", tail(ts)], kstk), n1)
            else:
                return xa_gtyp_fmt_cont_n("(values)", subst, kstk, n1)
        elif al_truthy(xa_gtyp_or_p(d)):
            ms = nth(1, d)
            return xa_gtyp_fmt_eval_n(head(ms), subst, cons([0, "or", "", tail(ms)], kstk), n1)
        elif (pairp(d) and al_equal(head(d), "?")):
            return xa_gtyp_fmt_eval_n(nth(1, d), subst, cons([5], kstk), n1)
        elif (pairp(d) and
            al_equal(head(d), "g") and
            al_equal(nth(1, d), "vec") and
            pairp(nth(2, d)) and
            (xa_gtyp_deref(head(nth(2, d)), subst) is None) and
            (not (xa_nth_safe(3, d) is None))):
            return xa_gtyp_fmt_cont_n("vec", subst, kstk, n1)
        elif (pairp(d) and (al_equal(head(d), "g") or al_equal(head(d), "m")) and pairp(nth(2, d))):
            args = nth(2, d)
            return xa_gtyp_fmt_eval_n(head(args), subst, cons([0, nth(1, d), "", tail(args)], kstk), n1)
        elif (pairp(d) and al_equal(head(d), "fn")):
            fps = nth(1, d)
            fret = nth(2, d)
            feff = xa_gtyp_fn_eff(d)
            if (fps is None):
                return xa_gtyp_fmt_eval_n(fret, subst, cons([2, "", feff], kstk), n1)
            else:
                return xa_gtyp_fmt_eval_n(head(fps), subst, cons([1, "", tail(fps), fret, feff], kstk), n1)
        elif (pairp(d) and al_equal(head(d), "u")):
            return xa_gtyp_fmt_eval_n(nth(1, d), subst, cons([3, nth(2, d)], kstk), n1)
        elif (pairp(d) and al_equal(head(d), "eff")):
            return xa_gtyp_fmt_cont_n(xa_gtyp_fmt_eff(d), subst, kstk, n1)
        elif al_truthy(xa_gtyp_vn_p(d)):
            if al_equal(nth(1, d), "vec"):
                return xa_gtyp_fmt_eval_n(nth(2, d), subst, cons([6, "vec", str(nth(3, d))], kstk), n1)
            else:
                return xa_gtyp_fmt_cont_n(("(" + (nth(1, d) + (" " + (str(nth(3, d)) + ")")))), subst, kstk, n1)
        else:
            return xa_gtyp_fmt_cont_n("any", subst, kstk, n1)

# Continuation step of `xa-gtyp-fmt-eval-n` formatting `(Name Arg1 Arg2)`, `(? T)`, `(fn (A B) R [eff])`, and `(union A B)`.
def xa_gtyp_fmt_cont_n(val, subst, kstk, n):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if (n > 256):
            return xa_gtyp_fmt_cont_n("...", subst, rem, n)
        elif al_equal(kind, 0):
            nacc = (nth(2, fr) + (" " + val))
            todo = nth(3, fr)
            if (todo is None):
                return xa_gtyp_fmt_cont_n(("(" + (nth(1, fr) + (nacc + ")"))), subst, rem, n)
            else:
                return xa_gtyp_fmt_eval_n(head(todo), subst, cons([0, nth(1, fr), nacc, tail(todo)], rem), n)
        elif al_equal(kind, 1):
            cur = nth(1, fr)
            nacc = (val if al_equal(al_len(cur), 0) else (cur + (" " + val)))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_fmt_eval_n(nth(3, fr), subst, cons([2, nacc, nth(4, fr)], rem), n)
            else:
                return xa_gtyp_fmt_eval_n(head(todo), subst, cons([1, nacc, tail(todo), nth(3, fr), nth(4, fr)], rem), n)
        elif al_equal(kind, 2):
            feff = nth(2, fr)
            if ((feff is None) or (al_equal(nth(1, feff), 0) and (nth(2, feff) is None))):
                return xa_gtyp_fmt_cont_n(("(fn (" + (nth(1, fr) + (") " + (val + ")")))), subst, rem, n)
            else:
                return xa_gtyp_fmt_cont_n(("(fn (" + (nth(1, fr) + (") " + (val + (" " + (xa_gtyp_fmt_eff(feff) + ")")))))), subst, rem, n)
        elif al_equal(kind, 3):
            return xa_gtyp_fmt_eval_n(nth(1, fr), subst, cons([4, val], rem), n)
        elif al_equal(kind, 4):
            return xa_gtyp_fmt_cont_n(("(union " + (nth(1, fr) + (" " + (val + ")")))), subst, rem, n)
        elif al_equal(kind, 6):
            return xa_gtyp_fmt_cont_n(("(" + (nth(1, fr) + (" " + (val + (" " + (nth(2, fr) + ")")))))), subst, rem, n)
        else:
            return xa_gtyp_fmt_cont_n(("(? " + (val + ")")), subst, rem, n)

# Explicit-stack occurs check preventing cyclic/infinite unification bindings (bounded by 4x `xa-gtyp-size-lim` nodes).
def xa_gtyp_occurs_p(uid, stk, subst):
    return xa_gtyp_occurs_n(uid, stk, subst, 0)

# Worker of `xa-gtyp-occurs-p` threading the visited-node count `n`.
def xa_gtyp_occurs_n(uid, stk, subst, n):
    if (stk is None):
        return None
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        n1 = (n + 1)
        _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()))
        if (pairp(t0) and al_equal(head(t0), "uv")):
            if al_equal(nth(1, t0), uid):
                return True
            else:
                return xa_gtyp_occurs_n(uid, rem, subst, n1)
        elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
            s1 = xa_rev_prepend(nth(2, t0), rem)
            lits = xa_nth_safe(3, t0)
            s2 = (xa_rev_prepend(lits, s1) if pairp(lits) else s1)
            return xa_gtyp_occurs_n(uid, s2, subst, n1)
        elif (pairp(t0) and al_equal(head(t0), "h")):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_occurs_n(uid, (xa_rev_prepend(lits, rem) if pairp(lits) else rem), subst, n1)
        elif (pairp(t0) and al_equal(head(t0), "values")):
            return xa_gtyp_occurs_n(uid, xa_rev_prepend(nth(1, t0), rem), subst, n1)
        elif al_truthy(xa_gtyp_or_p(t0)):
            return xa_gtyp_occurs_n(uid, xa_rev_prepend(nth(1, t0), rem), subst, n1)
        elif (pairp(t0) and al_equal(head(t0), "?")):
            return xa_gtyp_occurs_n(uid, cons(nth(1, t0), rem), subst, n1)
        elif (pairp(t0) and al_equal(head(t0), "fn")):
            return xa_gtyp_occurs_n(uid, cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, n1)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_occurs_n(uid, cons(nth(1, t0), cons(nth(2, t0), rem)), subst, n1)
        elif al_truthy(xa_gtyp_vn_p(t0)):
            return xa_gtyp_occurs_n(uid, cons(nth(2, t0), rem), subst, n1)
        else:
            return xa_gtyp_occurs_n(uid, rem, subst, n1)

# Zips two parallel type-argument lists onto the unification constraint stack.
def xa_gtyp_push_pairs[A, B](xs: list[A], ys: list[B], stk: XaCompAnaPairList[A, B]) -> XaCompAnaPairList[A, B]:
    if ((xs is None) or (ys is None)):
        return stk
    else:
        return xa_gtyp_push_pairs(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), stk))

# Tests gradual compatibility between a parameterized container `("g"|"m" ctor args)` and a bare
# container base name (`vec`, `list`/`pair`, `map`, `pvec`, `future`, `tuple`).
def xa_gtyp_gradual_compat_p(g, s: str) -> bool:
    c = nth(1, g)
    if al_equal(c, "vec"):
        return al_equal(s, "vec")
    elif al_equal(c, "tuple"):
        return al_equal(s, "vec")
    elif al_equal(c, "list"):
        return (al_equal(s, "list") or al_equal(s, "pair"))
    elif al_equal(c, "map"):
        return al_equal(s, "map")
    elif al_equal(c, "pair"):
        return (al_equal(s, "pair") or al_equal(s, "list"))
    elif al_equal(c, "pvec"):
        return al_equal(s, "pvec")
    elif al_equal(c, "future"):
        return al_equal(s, "future")
    elif al_equal(c, "pid"):
        return al_equal(s, "pid")
    else:
        return None

# Tests gradual compatibility between a statically heterogeneous container `("h" ctor)` and a bare
# container base string (allowing `"pair"` for `"list"`).
def xa_gtyp_het_compat_str_p(h, s: str) -> bool:
    c = nth(1, h)
    return (al_equal(c, s) or (al_equal(c, "list") and al_equal(s, "pair")))

# Tests whether a statically heterogeneous container `("h" ctor)` may unify with a parameterized type
# `("g" ctor args)`, permitting only unconstrained `any` (`nil`) element slots.
def xa_gtyp_het_compat_g_p(h, g, subst):
    hc = nth(1, h)
    gc = nth(1, g)
    gargs = nth(2, g)
    if (al_equal(hc, gc) and al_equal(xa_list_len(gargs), 1)):
        return al_bool((xa_gtyp_deref(head(gargs), subst) is None))
    elif (al_equal(hc, "list") and al_equal(gc, "pair") and al_equal(xa_list_len(gargs), 2)):
        return (
            al_bool((xa_gtyp_deref(nth(0, gargs), subst) is None)) and
            al_bool((xa_gtyp_deref(nth(1, gargs), subst) is None))
        )
    else:
        return None

# Type of a heterogeneous `(list ...)` literal: `("h" "list" ds)` records its distinct element types `ds` so
# the literal can still flow into a closed-union element type such as `(list (or i64 str))`. It stays the
# element-less `("h" "list")` past `xa-gtyp-or-lim` distinct types or when an element type is not closed
# (`xa-gtyp-het-closed-p`), so `ds` never holds a variable, skolem or function type that the instantiation,
# generalization, erasure and effect-binding walkers would have to rewrite.
def xa_gtyp_mk_het_list(ts, subst):
    ds = xa_gtyp_het_distinct(ts, subst, None, 0)
    if (ds is None):
        return ["h", "list"]
    else:
        return ["h", "list", ds]

# Collects the distinct (`equal`) dereferenced element types of a heterogeneous list literal, or `nil` once
# more than `xa-gtyp-or-lim` of them turn up or one of them is not closed.
def xa_gtyp_het_distinct(ts, subst, acc, n):
    if (ts is None):
        return reverse(acc)
    else:
        d = xa_gtyp_deref(head(ts), subst)
        if al_truthy(xa_gtyp_or_member_p(d, acc)):
            return xa_gtyp_het_distinct(tail(ts), subst, acc, n)
        elif (n >= xa_gtyp_or_lim()):
            return None
        elif (xa_gtyp_het_closed_p([d], subst, 0) is None):
            return None
        else:
            return xa_gtyp_het_distinct(tail(ts), subst, cons(d, acc), (n + 1))

# Explicit-stack test that a type term is closed and first-order within a 64-node budget: no gradual `any`,
# unbound unification variable, rigid skolem, generalized binding or function type (whose effects an
# effect-polymorphic callee would have to bind) at any depth. Bound variables are followed through `subst`.
def xa_gtyp_het_closed_p(stk, subst, n):
    if (stk is None):
        return True
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (n > 64):
            return None
        elif (t0 is None):
            return None
        elif stringp(t0):
            if (al_equal(t0, "fn") or al_equal(t0, "__het__")):
                return None
            else:
                return xa_gtyp_het_closed_p(rem, subst, (n + 1))
        elif (pairp(t0) is None):
            return None
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            s1 = xa_rev_prepend(nth(2, t0), rem)
            lits = xa_nth_safe(3, t0)
            return xa_gtyp_het_closed_p((xa_rev_prepend(lits, s1) if pairp(lits) else s1), subst, (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_het_closed_p((xa_rev_prepend(lits, rem) if pairp(lits) else rem), subst, (n + 1))
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_het_closed_p(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_het_closed_p(cons(nth(1, t0), rem), subst, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_het_closed_p(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, (n + 1))
        else:
            return None

# True when a heterogeneous list type records its element types. Only a literal (`xa-gtyp-mk-het-list`) or a
# branch join of two literals records them; a type-variable binding or a container-literal element join
# strips them (`xa-gtyp-strip-vec-tp`), so a recorded list always covers every element the value can hold.
def xa_gtyp_het_list_elems_p(h):
    return (al_equal(nth(1, h), "list") and pairp(xa_nth_safe(2, h)))

# Tests whether a dereferenced element type is a closed union or a nullable closed union.
def xa_gtyp_or_elem_type_p(d, subst):
    return al_or(
        xa_gtyp_or_p(d),
        lambda: (
            (xa_gtyp_or_p(xa_gtyp_deref(nth(1, d), subst)) if al_equal(head(d), "?") else None)
            if pairp(d)
            else None
        )
    )

# True when a heterogeneous list literal type meets `(list E)` with a closed-union element `E`: the unifier
# then checks every recorded element type against `E` on its own (`(list 1 "a")` into `(list (or i64 str))`).
def xa_gtyp_het_or_elem_p(h, g, subst):
    return (
        (
            (
                xa_gtyp_or_elem_type_p(xa_gtyp_deref(head(nth(2, g)), subst), subst)
                if al_equal(xa_list_len(nth(2, g)), 1)
                else None
            )
            if al_equal(nth(1, g), "list")
            else None
        )
        if al_truthy(xa_gtyp_het_list_elems_p(h))
        else None
    )

# Branch join of two heterogeneous list types: the result records the element types of both sides, or none
# when either side records none.
def xa_gtyp_het_list_join(h1, h2, subst):
    if (al_truthy(xa_gtyp_het_list_elems_p(h1)) and al_truthy(xa_gtyp_het_list_elems_p(h2))):
        return xa_gtyp_mk_het_list(xa_append_fast(nth(2, h1), nth(2, h2)), subst)
    else:
        return ["h", "list"]

# Element types a heterogeneous literal type `("h" ctor elems)` carries (one per literal slot or distinct closed
# set from `xa-gtyp-mk-het-list`), or `nil` when it carries none (an `append` result or non-closed element).
def xa_gtyp_het_elems(h):
    es = xa_nth_safe(2, h)
    if pairp(es):
        return es
    else:
        return None

# Tests whether every rigid effect variable string in `evs1` appears in `evs2`.
def xa_gtyp_evars_subset_p(evs1, evs2):
    if (evs1 is None):
        return True
    elif pairp(head(evs1)):
        return xa_gtyp_evars_subset_p(tail(evs1), evs2)
    elif al_truthy(xa_str_in_list_p(head(evs1), evs2)):
        return xa_gtyp_evars_subset_p(tail(evs1), evs2)
    else:
        return None

# Tests whether an effect variable list contains an instantiated call-site effect unification variable `("euv" ...)`.
def xa_gtyp_evars_has_euv_p(evs):
    if (evs is None):
        return None
    elif (pairp(head(evs)) and al_equal(head(head(evs)), "euv")):
        return True
    else:
        return xa_gtyp_evars_has_euv_p(tail(evs))

# Sub-effecting check: returns `t` when actual effect `eff1` is permitted by expected effect `eff2`
# (an unconstrained `nil` actual effect cannot satisfy an explicit monomorphic effect bound).
def xa_gtyp_eff_sub_p(eff1, eff2):
    if (eff2 is None):
        return True
    elif al_truthy(xa_gtyp_evars_has_euv_p(nth(2, eff2))):
        return True
    elif (eff1 is None):
        return None
    else:
        return (
            xa_gtyp_evars_subset_p(nth(2, eff1), nth(2, eff2))
            if al_equal((nth(1, eff1) & nth(1, eff2)), nth(1, eff1))
            else None
        )

# True when an effect record pins a DEFINITE effect (a capability set, `!pure` or a rigid effect variable) rather
# than `!dyn`, which already admits every effect, or an instantiated call-site placeholder still to be bound.
def xa_gtyp_eff_definite_p(ef):
    return (
        pairp(ef) and
        (
            al_equal(head(ef), "eff") and
            (al_equal((nth(1, ef) & 256), 0) and al_bool((xa_gtyp_evars_has_euv_p(nth(2, ef)) is None)))
        )
    )

# True when type `t0` (bound unification variables followed through `subst`) makes a definite effect claim in a
# POSITIVE position: a nominal effect argument (`(Router !pure)`) or a function type's effect (`(fn (i64) i64 !e)`)
# that is `xa-gtyp-eff-definite-p`, wherever the holder reads a value of the type (the type itself, a function's
# effect and result, a container's elements) or receives one back through a callback (a parameter of a parameter).
# A user nominal whose declared fields make such a claim (`xa-gtyp-nom-claim-p`) and a type parameter a generic
# re-check marks (`xa-gtyp-tp-marked-p`) claim too. A function's own parameters are negative: they only constrain
# what the holder passes in. Effects are erased at runtime, so no value of unknown type may be cast to such a type:
# a `(Router !pure)` forged from `any` would let an effect-tracked call through it run its real effect uncharged.
def xa_gtyp_eff_claim_p(stk, subst, n):
    return xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_pol(stk, True, None), subst, n)

# Pushes each type of `xs` onto worklist `rem` as a `(type . positive-p)` item of polarity `pol`.
def xa_gtyp_claim_push_pol(xs, pol, rem):
    if (pairp(xs) is None):
        return rem
    else:
        return xa_gtyp_claim_push_pol(tail(xs), pol, cons(cons(head(xs), pol), rem))

# Pushes each type argument of a `("g"/"m" name args)` term onto `xa-gtyp-eff-claim-pol-p`'s worklist using
# that parameter's computed variance (`'strict` pushes both polarities, `'contra` flips `pos`).
def xa_gtyp_claim_push_g(name, args, pos, idx, subst, rem):
    if (pairp(args) is None):
        return rem
    else:
        m = xa_gtyp_inv_mode_at(name, xa_gtyp_inv_mode(name), idx, subst)
        a = head(args)
        rem1 = (cons(cons(a, True), cons(cons(a, None), rem)) if al_eq(m, sym("strict")) else (cons(cons(a, al_bool((not al_truthy(pos)))), rem) if al_eq(m, sym("contra")) else cons(cons(a, pos), rem)))
        return xa_gtyp_claim_push_g(name, tail(args), pos, (idx + 1), subst, rem1)

# Worker of `xa-gtyp-eff-claim-p` over `(type . positive-p)` items; a function type's parameters flip polarity,
# and parameterized containers/nominals apply each argument position's computed variance (`xa-gtyp-claim-push-g`).
def xa_gtyp_eff_claim_pol_p(stk, subst, n):
    if (stk is None):
        return None
    else:
        it = head(stk)
        t0 = xa_gtyp_deref(head(it), subst)
        pos = tail(it)
        rem = tail(stk)
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif (pairp(t0) is None):
            if (al_truthy(pos) and stringp(t0) and al_truthy(xa_gtyp_nom_claim_p(t0, subst))):
                return True
            else:
                return xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
        elif al_equal(head(t0), "eff"):
            if (al_truthy(pos) and al_truthy(xa_gtyp_eff_definite_p(t0))):
                return True
            else:
                return xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
        elif al_equal(head(t0), "fn"):
            if (al_truthy(pos) and al_truthy(xa_gtyp_eff_definite_p(xa_gtyp_fn_eff(t0)))):
                return True
            else:
                return xa_gtyp_eff_claim_pol_p(cons(cons(nth(2, t0), pos), xa_gtyp_claim_push_pol(nth(1, t0), al_bool((not al_truthy(pos))), rem)), subst, (n + 1))
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            if (al_truthy(pos) and al_truthy(xa_gtyp_nom_claim_p(t0, subst))):
                return True
            else:
                lits = xa_nth_safe(3, t0)
                return xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_g(nth(1, t0), nth(2, t0), pos, 0, subst, (xa_gtyp_claim_push_pol(lits, pos, rem) if pairp(lits) else rem)), subst, (n + 1))
        elif al_equal(head(t0), "tp"):
            if (al_truthy(pos) and al_truthy(xa_gtyp_tp_marked_p(nth(1, t0), subst))):
                return True
            else:
                return xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_eff_claim_pol_p((xa_gtyp_claim_push_pol(lits, pos, rem) if pairp(lits) else rem), subst, (n + 1))
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_pol(nth(1, t0), pos, rem), subst, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_eff_claim_pol_p(cons(cons(nth(1, t0), pos), rem), subst, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_eff_claim_pol_p(cons(cons(nth(1, t0), pos), cons(cons(nth(2, t0), pos), rem)), subst, (n + 1))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_eff_claim_pol_p(cons(cons(nth(2, t0), pos), rem), subst, (n + 1))
        else:
            return xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))

# True when an unknown actual (`any`, or the bare `fn` / container name standing for every instance) may NOT be
# cast to expected type `t2` because `t2` makes a definite effect claim (`xa-gtyp-eff-claim-p`).
def xa_gtyp_eff_cast_bad_p(t2, subst):
    return (
        (xa_gtyp_claim_bot_p([t2], subst) if (not al_equal(t2, "__err__")) else None)
        if (not (t2 is None))
        else None
    )

# True when a type in `ts` makes a definite effect claim (`xa-gtyp-eff-claim-p`) or holds a bottom slot `"__err__"` in
# a POSITIVE position (bound unification variables followed): a bottom slot claims its values never exist, which no
# unknown or wider value satisfies, so every guard keeping a claiming type against `any` must keep bottom out too.
def xa_gtyp_claim_bot_p(ts, subst):
    return al_or(
        xa_gtyp_eff_claim_p(ts, subst, 0),
        lambda: xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol(ts, True, None), subst, 0, None)
    )

# Worker of `xa-gtyp-claim-bot-p` over `(type . positive-p)` items (a function type's parameters flip polarity, the
# top-level bottom of an item counts only below the root), true on a positive `"__err__"` below the root.
def xa_gtyp_bot_pos_loop(stk, subst, n, seen):
    if (stk is None):
        return None
    else:
        it = head(stk)
        raw = head(it)
        pos = tail(it)
        mk = (
            (str(xa_gtyp_uv_key(nth(1, raw))) + ("+" if al_truthy(pos) else "-"))
            if (pairp(raw) and al_equal(head(raw), "uv") and pairp(tail(raw)))
            else None
        )
        t0 = (
            None
            if ((not (mk is None)) and (not (xa_sb_has_p(mk, seen) is None)))
            else xa_gtyp_deref(raw, subst)
        )
        seen_2 = (seen if (mk is None) else xa_avl_put(mk, True, seen))
        rem = tail(stk)
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif (pairp(t0) is None):
            if (al_truthy(pos) and al_equal(t0, "__err__") and (n > 0)):
                return True
            else:
                return xa_gtyp_bot_pos_loop(rem, subst, (n + 1), seen_2)
        elif al_equal(head(t0), "fn"):
            return xa_gtyp_bot_pos_loop(cons(cons(nth(2, t0), pos), xa_gtyp_claim_push_pol(nth(1, t0), al_bool((not al_truthy(pos))), rem)), subst, (n + 1), seen_2)
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            lits = xa_nth_safe(3, t0)
            return xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_g(nth(1, t0), nth(2, t0), pos, 0, subst, (xa_gtyp_claim_push_pol(lits, pos, rem) if pairp(lits) else rem)), subst, (n + 1), seen_2)
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_bot_pos_loop((xa_gtyp_claim_push_pol(lits, pos, rem) if pairp(lits) else rem), subst, (n + 1), seen_2)
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol(nth(1, t0), pos, rem), subst, (n + 1), seen_2)
        elif al_equal(head(t0), "?"):
            return xa_gtyp_bot_pos_loop(cons(cons(nth(1, t0), pos), rem), subst, (n + 1), seen_2)
        elif al_equal(head(t0), "u"):
            return xa_gtyp_bot_pos_loop(cons(cons(nth(1, t0), pos), cons(cons(nth(2, t0), pos), rem)), subst, (n + 1), seen_2)
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_bot_pos_loop(cons(cons(nth(2, t0), pos), rem), subst, (n + 1), seen_2)
        else:
            return xa_gtyp_bot_pos_loop(rem, subst, (n + 1), seen_2)

# True when unification variable key `key` is RIGID in `subst`: its binding was fixed by a receiver (it flowed into a
# type holding bottom), so its bottom slots must stay empty and are never refilled.
def xa_gtyp_rigid_key_p(key, subst):
    rs = subst.get(" ?rigid")
    return (al_bool((not (rs is None))) and al_bool((not (xa_sb_has_p(key, rs) is None))))

# `subst` with unification variable key `key` marked rigid (`xa-gtyp-rigid-key-p`).
def xa_gtyp_rigid_mark(key, subst):
    return xa_avl_put(" ?rigid", xa_avl_put(key, True, subst.get(" ?rigid")), subst)

# The binding key of the chain end of the raw term `r` when `r` is a bound, non-rigid unification variable whose binding
# holds bottom (`xa-gtyp-has-bot-p`), else nil: such a FLEXIBLE binding only ever took values in, so a further value
# refills its bottom slots (`xa-gtyp-bot-fill`).
def xa_gtyp_flex_bot_key(r, subst):
    if (pairp(r) and
        al_equal(head(r), "uv") and
        pairp(tail(r)) and
        (not (subst.get(xa_gtyp_uv_key(nth(1, r))) is None))):
        key = xa_gtyp_uv_key(nth(1, xa_gtyp_uv_chain_end(r, subst)))
        if ((xa_gtyp_rigid_key_p(key, subst) is None) and
            al_truthy(xa_gtyp_has_bot_p(subst.get(key), subst))):
            return key
        else:
            return None
    else:
        return None

# True when an invariant or contravariant argument of `("g"/"m" name args)` claims in either polarity, so a branch join or bare `let` annotation must keep that contract.
def xa_gtyp_eff_erase_args_bad_p(name, mode, args, idx, subst):
    if (pairp(args) is None):
        return None
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        if ((al_eq(m, sym("strict")) or al_eq(m, sym("contra"))) and
            al_truthy(xa_gtyp_eff_claim_either_p(head(args), subst))):
            return True
        else:
            return xa_gtyp_eff_erase_args_bad_p(name, mode, tail(args), (idx + 1), subst)

# Wrapper testing whether collapsing `t1` (`("g"/"m" name args)`) to a bare type string discards an invariant or
# contravariant definite effect claim.
def xa_gtyp_eff_erase_bad_p(t1, subst):
    return (
        (
            xa_gtyp_eff_erase_args_bad_p(nth(1, t1), xa_gtyp_inv_mode(nth(1, t1)), nth(2, t1), 0, subst)
            if (al_equal(head(t1), "g") or al_equal(head(t1), "m"))
            else None
        )
        if pairp(t1)
        else None
    )

# Binds every unbound unification variable inside expected type `t2` to `any` when an unknown actual meets it,
# as when `(g x)` passes an `any` to the open parameter of `(lambda (y) y)`, or `(pick x r)` of
# `(def (pick A) ((xs (list A)) (d A)) -> A ...)` an `any` or bare-`list` `x`. A variable that absorbed an unknown
# value is `any` from then on, exactly as one meeting a heterogeneous slot is: binding it later to `(Router !pure)`
# (here through `d`) would let every value it types, the unknown one included, pass for a pure router. A variable
# already bound is left alone, except that a flexible binding holding bottom (`xa-gtyp-flex-bot-key`) has its bottom
# slots refilled with `any`: `(pick (None) x)` with an unknown `x` is an `(Opt any)`, never an `(Opt __err__)`.
def xa_gtyp_absorb_unk_deep(t2, subst):
    return xa_gtyp_absorb_deep_loop([t2], subst, 0)

# Worker of `xa-gtyp-absorb-unk-deep` over a worklist of type terms (bounded by 4x `xa-gtyp-size-lim` nodes).
def xa_gtyp_absorb_deep_loop(stk, subst, n):
    if (stk is None):
        return subst
    else:
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        fk = xa_gtyp_flex_bot_key(head(stk), subst)
        subst_2 = (
            subst
            if (fk is None)
            else xa_avl_put(
                fk,
                xa_gtyp_resolve_eval(xa_gtyp_bot_fill(None, subst.get(fk), subst), subst, None),
                subst
            )
        )
        t0 = xa_gtyp_deref(head(stk), subst_2)
        rem = tail(stk)
        if (pairp(t0) is None):
            return xa_gtyp_absorb_deep_loop(rem, subst_2, (n + 1))
        elif al_equal(head(t0), "uv"):
            return xa_gtyp_absorb_deep_loop(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t0)), None, subst_2), (n + 1))
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            lits = xa_nth_safe(3, t0)
            return xa_gtyp_absorb_deep_loop(xa_rev_prepend(nth(2, t0), (xa_rev_prepend(lits, rem) if pairp(lits) else rem)), subst_2, (n + 1))
        elif al_equal(head(t0), "fn"):
            return xa_gtyp_absorb_deep_loop(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst_2, (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_absorb_deep_loop((xa_rev_prepend(lits, rem) if pairp(lits) else rem), subst_2, (n + 1))
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_absorb_deep_loop(xa_rev_prepend(nth(1, t0), rem), subst_2, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_absorb_deep_loop(cons(nth(1, t0), rem), subst_2, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_absorb_deep_loop(cons(nth(1, t0), cons(nth(2, t0), rem)), subst_2, (n + 1))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_absorb_deep_loop(cons(nth(2, t0), rem), subst_2, (n + 1))
        else:
            return xa_gtyp_absorb_deep_loop(rem, subst_2, (n + 1))

# Name of the user nominal a resolved term refers to: the `"struct:<name>"` string a struct or ADT evaluates to
# (`"data:"` / `"adt:"` too) or the head of a `("g" name args)` application; else nil.
def xa_gtyp_claim_nom_name(t0):
    if stringp(t0):
        n = al_len(t0)
        if ((n > 7) and al_truthy(string_eq_at(t0, 0, "struct:"))):
            return al_sub(t0, 7, n)
        elif ((n > 5) and al_truthy(string_eq_at(t0, 0, "data:"))):
            return al_sub(t0, 5, n)
        elif ((n > 4) and al_truthy(string_eq_at(t0, 0, "adt:"))):
            return al_sub(t0, 4, n)
        else:
            return None
    elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m")) and stringp(nth(1, t0))):
        return nth(1, t0)
    else:
        return None

# True when the user nominal `t0` names is in the effect-claim table `xa-gtyp-init-dyn` seeds into `subst` under
# `" ?eclaims"` (`xa-gtyp-claim-noms`): one of its declared fields, such as the `r` of
# `(struct Holder2 (r (Router !pure)))`, makes a definite effect claim no type argument of it covers.
def xa_gtyp_nom_claim_p(t0, subst):
    tbl = (None if (subst is None) else subst.get(" ?eclaims"))
    return (
        (
            lambda nm:
                (al_bool((not (nm is None))) and al_bool((not (tbl.get(nm) is None))))
        )(xa_gtyp_claim_nom_name(t0))
        if (not (tbl is None))
        else None
    )

# True when rigid type parameter `nm` is marked effect-carrying in `subst` (`" ?efftp"`, seeded by `xa-gtyp-init-dyn`
# for the generic re-check `xa-gtyp-eff-tp-recheck` runs once a call instantiates it with a claiming type).
def xa_gtyp_tp_marked_p(nm, subst):
    ms = (None if (subst is None) else subst.get(" ?efftp"))
    return (xa_sb_has_p(nm, ms) if (not (ms is None)) else None)

# Joins two field-use variances in the lattice `'none < ('cov, 'contra) < 'inv` (`'invt`, invariant for type parameters but effect-transparent, normalizes to `'inv` at the parameter).
def xa_gtyp_var_join(v1, v2):
    if al_eq(v1, sym("none")):
        return v2
    elif al_eq(v2, sym("none")):
        return v1
    elif al_eq(v1, v2):
        return v1
    else:
        return sym("inv")

# Composes an enclosing polarity `outer` with a nested parameter variance `inner` (`contra * contra = cov`).
def xa_gtyp_var_compose(outer, inner):
    if (al_eq(outer, sym("none")) or al_eq(inner, sym("none"))):
        return sym("none")
    elif (al_eq(outer, sym("inv")) or
        al_eq(inner, sym("inv")) or
        al_eq(outer, sym("invt")) or
        al_eq(inner, sym("invt"))):
        return sym("inv")
    elif al_eq(outer, sym("cov")):
        return inner
    elif al_eq(inner, sym("cov")):
        return outer
    else:
        return sym("cov")

# Builds a list of `n` `'none` entries as the initial variance vector for a generic struct or ADT.
def xa_gtyp_tvar_init_list(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_gtyp_tvar_init_list((n - 1), cons(sym("none"), acc))

# Collects `(name tparams raw-fields)` records for every generic `" ?typmeta:<name>"` in `st0` and seeds
# `tbl` with all-`'none` variance lists, returning `(decls . tbl)`.
def xa_gtyp_tvar_decls(keys, st0, decls, tbl):
    if (keys is None):
        return cons(decls, tbl)
    else:
        k = head(keys)
        if (stringp(k) and (al_len(k) > 10) and al_truthy(string_eq_at(k, 0, " ?typmeta:"))):
            tm = st0.get(k)
            ntp = nth(0, tm)
            if (numberp(ntp) and (ntp > 0)):
                nm = al_sub(k, 10, al_len(k))
                tps = nth(1, tm)
                raws = (xa_data_vars_raw_types(nth(2, tm), None) if al_truthy(xa_nth_safe(3, tm)) else nth(2, tm))
                return xa_gtyp_tvar_decls(tail(keys), st0, cons([nm, tps, raws], decls), xa_avl_put(nm, xa_gtyp_tvar_init_list(xa_list_len(tps), None), tbl))
            else:
                return xa_gtyp_tvar_decls(tail(keys), st0, decls, tbl)
        else:
            return xa_gtyp_tvar_decls(tail(keys), st0, decls, tbl)

# Seeds a per-declaration parameter->variance AVL map from formal names `tps` and their current variances `vs`.
def xa_gtyp_tvar_vmap_seed(tps, vs, acc):
    if ((tps is None) or (vs is None)):
        return acc
    else:
        return xa_gtyp_tvar_vmap_seed(tail(tps), tail(vs), xa_avl_put(head(tps), head(vs), acc))

# Reads back the ordered variance list for `tps` from `vmap`.
def xa_gtyp_tvar_vmap_read(tps, vmap, acc):
    if (tps is None):
        return reverse(acc)
    else:
        hit = xa_avl_get(head(tps), vmap)
        return xa_gtyp_tvar_vmap_read(tail(tps), vmap, cons((sym("inv") if (hit is None) else tail(hit)), acc))

# Pushes each raw type expression in `xs` onto worklist `rem` with polarity `pol` (skipping `'none`).
def xa_gtyp_tvar_push_pol(xs, pol, rem):
    if ((pairp(xs) is None) or al_eq(pol, sym("none"))):
        return rem
    else:
        return xa_gtyp_tvar_push_pol(tail(xs), pol, cons(cons(head(xs), pol), rem))

# Pushes arguments `args` of a user generic application using its current parameter variances `vs` composed
# with `pol`, skipping positions whose composed variance is `'none`.
def xa_gtyp_tvar_push_nom(args, vs, pol, rem):
    if ((pairp(args) is None) or (pairp(vs) is None)):
        return rem
    else:
        p1 = xa_gtyp_var_compose(pol, head(vs))
        return xa_gtyp_tvar_push_nom(tail(args), tail(vs), pol, (rem if al_eq(p1, sym("none")) else cons(cons(head(args), p1), rem)))

# Marks every parameter in `tps` as `'inv` (fail-closed fallback on worklist budget exhaustion).
def xa_gtyp_tvar_all_inv(tps, acc):
    if (tps is None):
        return acc
    else:
        return xa_gtyp_tvar_all_inv(tail(tps), xa_avl_put(head(tps), sym("inv"), acc))

# Explicit-stack walk over `(raw-type . polarity)` items updating `vmap` for one generic struct or ADT under
# the current module variance table `tbl`. Builtin `pid` and mutable `!vec`/`!map` force `'inv`, `fn` params
# flip polarity, immutable containers preserve polarity, and unknown nominals or budget overflow fail closed.
def xa_gtyp_tvar_walk(stk, tps, tbl, vmap, n):
    if (stk is None):
        return vmap
    elif (n > (4 * xa_gtyp_size_lim())):
        return xa_gtyp_tvar_all_inv(tps, None)
    else:
        it = head(stk)
        x = head(it)
        pol = tail(it)
        rem = tail(stk)
        if ((x is None) or al_eq(pol, sym("none"))):
            return xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
        elif symbolp(x):
            low = string_downcase(str(x))
            hit = xa_avl_get(low, vmap)
            return xa_gtyp_tvar_walk(rem, tps, tbl, (
                vmap
                if (hit is None)
                else xa_avl_put(low, xa_gtyp_var_join(tail(hit), (sym("inv") if al_eq(pol, sym("invt")) else pol)), vmap)
            ), (n + 1))
        elif (pairp(x) is None):
            return xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
        elif al_truthy(xa_eff_list_targ_p(x)):
            return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(x, pol, rem), tps, tbl, vmap, (n + 1))
        elif (al_truthy(xa_proper_list_p(x)) and symbolp(head(x))):
            hs = string_downcase(str(head(x)))
            args = tail(x)
            if al_equal(hs, "fn"):
                fps = xa_nth_safe(0, args)
                fret = xa_nth_safe(1, args)
                feff = xa_nth_safe(2, args)
                r1 = (
                    rem
                    if (feff is None)
                    else cons(cons(feff, (sym("cov") if al_eq(pol, sym("invt")) else pol)), rem)
                )
                r2 = cons(cons(fret, pol), r1)
                r3 = (
                    xa_gtyp_tvar_push_pol(fps, xa_gtyp_var_compose(pol, sym("contra")), r2)
                    if al_truthy(xa_proper_list_p(fps))
                    else r2
                )
                return xa_gtyp_tvar_walk(r3, tps, tbl, vmap, (n + 1))
            elif al_truthy(xa_str_in(hs, "pid", "!vec", "!map")):
                return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1))
            elif al_truthy(xa_str_in(hs, "pair", "tuple", "future")):
                return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("invt"), rem), tps, tbl, vmap, (n + 1))
            elif al_equal(hs, "map"):
                return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_map(args, pol, rem), tps, tbl, vmap, (n + 1))
            elif al_truthy(xa_str_in(hs, "vec", "list", "pvec", "?", "or", "values")):
                return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, pol, rem), tps, tbl, vmap, (n + 1))
            elif al_equal(hs, "struct"):
                return xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
            else:
                hit = xa_avl_get(hs, tbl)
                if ((not (hit is None)) and al_equal(xa_list_len(tail(hit)), xa_list_len(args))):
                    return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_nom(args, tail(hit), pol, rem), tps, tbl, vmap, (n + 1))
                else:
                    return xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1))
        else:
            return xa_gtyp_tvar_walk(cons(cons(head(x), sym("inv")), cons(cons(tail(x), sym("inv")), rem)), tps, tbl, vmap, (n + 1))

# One fixpoint pass over all generic struct/ADT declarations `decls`, returning `(changed-p . updated-tbl)`.
def xa_gtyp_tvar_pass(decls, tbl, changed):
    if (decls is None):
        return cons(changed, tbl)
    else:
        d = head(decls)
        nm = nth(0, d)
        tps = nth(1, d)
        raws = nth(2, d)
        old = tail(xa_avl_get(nm, tbl))
        vmap0 = xa_gtyp_tvar_vmap_seed(tps, old, None)
        vmap1 = xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(raws, sym("cov"), None), tps, tbl, vmap0, 0)
        cur = xa_gtyp_tvar_vmap_read(tps, vmap1, None)
        if al_equal(cur, old):
            return xa_gtyp_tvar_pass(tail(decls), tbl, changed)
        else:
            return xa_gtyp_tvar_pass(tail(decls), xa_avl_put(nm, cur, tbl), True)

# Iterates `xa-gtyp-tvar-pass` to a least fixpoint over the height-2 variance lattice (cycle-safe on recursive
# and mutually recursive generic structs and ADTs).
def xa_gtyp_tvar_fix(decls, tbl):
    r = xa_gtyp_tvar_pass(decls, tbl, None)
    if al_truthy(head(r)):
        return xa_gtyp_tvar_fix(decls, tail(r))
    else:
        return tail(r)

# Computes the field-use variance table (`name -> (v0 v1 ...)`) for all generic structs and ADTs in `st0`,
# or `nil` when none exist.
def xa_gtyp_tvar_noms(keys, st0):
    dt = xa_gtyp_tvar_decls(keys, st0, None, None)
    if (head(dt) is None):
        return None
    else:
        return xa_gtyp_tvar_fix(head(dt), tail(dt))

# Returns `st0` with its generic struct/ADT field-use variance table stored under `" ?tvar"` when non-empty.
def xa_gtyp_with_tvar_noms(keys, st0):
    tbl = xa_gtyp_tvar_noms(keys, st0)
    if (tbl is None):
        return st0
    else:
        return map_put(st0, " ?tvar", tbl)

# `st0` with the effect-claim table of its user nominals (`xa-gtyp-claim-noms` over its `keys`) under
# `" ?eclaims"` when one qualifies.
def xa_gtyp_with_claim_noms(keys, st0):
    tbl = xa_gtyp_claim_noms(keys, st0)
    if (tbl is None):
        return st0
    else:
        return map_put(st0, " ?eclaims", tbl)

# Effect-claim table (`name -> t`) of the user nominals recorded in `st0`, or nil when none qualifies: a struct or
# ADT whose declared field types make a definite effect claim by themselves (`xa-gtyp-eff-claim-p` with its own
# type parameters rigid and its effect parameters standing for `!dyn`, which its type arguments cover), directly
# or through a field of another qualifying nominal; iterated to a fixpoint over the finite set of declarations.
def xa_gtyp_claim_noms(keys, st0):
    decls = xa_gtyp_claim_decls(keys, st0, None)
    tvtbl = xa_sb_get_val(" ?tvar", st0)
    if (decls is None):
        return None
    else:
        return xa_gtyp_claim_fix(decls, None, tvtbl)

# `(name . field-types)` for every user nominal recorded under `" ?typmeta:<name>"` among `keys` of `st0` (an
# ADT's variants flattened), its field types evaluated with `xa-gtyp-claim-tmap`.
def xa_gtyp_claim_decls(keys, st0, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        if (stringp(k) and (al_len(k) > 10) and al_truthy(string_eq_at(k, 0, " ?typmeta:"))):
            tm = st0.get(k)
            raws = (xa_data_vars_raw_types(nth(2, tm), None) if al_truthy(xa_nth_safe(3, tm)) else nth(2, tm))
            fts = xa_gtyp_raw_list(raws, xa_gtyp_claim_tmap(nth(1, tm), None), st0, None)
            return xa_gtyp_claim_decls(tail(keys), st0, (acc if (fts is None) else cons(cons(al_sub(k, 10, al_len(k)), fts), acc)))
        else:
            return xa_gtyp_claim_decls(tail(keys), st0, acc)

# Type-parameter map of `xa-gtyp-claim-decls`: a type parameter stays a rigid `("tp" name)` and an effect
# parameter `"!e"` reads as `!dyn`, so only the claims a declaration pins itself count.
def xa_gtyp_claim_tmap(tps, acc):
    if (pairp(tps) is None):
        return acc
    elif (stringp(head(tps)) and (al_len(head(tps)) > 1) and al_equal(al_at(head(tps), 0), 33)):
        return xa_gtyp_claim_tmap(tail(tps), xa_avl_put(head(tps), ["eff", 256, None], acc))
    elif stringp(head(tps)):
        return xa_gtyp_claim_tmap(tail(tps), xa_avl_put(head(tps), ["tp", head(tps)], acc))
    else:
        return xa_gtyp_claim_tmap(tail(tps), acc)

# Fixpoint of `xa-gtyp-claim-noms`: each pass moves every pending declaration whose fields claim under `tbl` into
# it, and a pass that moves none ends the iteration, so it runs at most one pass per declaration.
def xa_gtyp_claim_fix(decls, tbl, tvtbl):
    r = xa_gtyp_claim_pass(decls, tbl, tvtbl, None, None)
    if al_truthy(nth(0, r)):
        return xa_gtyp_claim_fix(nth(2, r), nth(1, r), tvtbl)
    else:
        return tbl

# One pass of `xa-gtyp-claim-fix`, returning `(moved-p tbl pending)`.
def xa_gtyp_claim_pass(decls, tbl, tvtbl, moved, pend):
    if (decls is None):
        return [moved, tbl, pend]
    else:
        d = head(decls)
        s0 = xa_avl_put(" ?eclaims", tbl, (None if (tvtbl is None) else xa_avl_put(" ?tvar", tvtbl, None)))
        if al_truthy(xa_gtyp_eff_claim_p(tail(d), s0, 0)):
            return xa_gtyp_claim_pass(tail(decls), xa_avl_put(head(d), True, tbl), tvtbl, True, pend)
        else:
            return xa_gtyp_claim_pass(tail(decls), tbl, tvtbl, moved, cons(d, pend))

# Type parameters among `tps` that a generic instantiation `tmap` binds (under `subst`) to a type making a definite
# effect claim.
def xa_gtyp_eff_tp_bound(tps, tmap, subst, acc):
    if (tps is None):
        return acc
    else:
        hit = xa_avl_get(head(tps), tmap)
        hot = (
            (xa_gtyp_eff_claim_p([tail(hit)], subst, 0) if (not (tail(hit) is None)) else None)
            if (not (hit is None))
            else None
        )
        return xa_gtyp_eff_tp_bound(tail(tps), tmap, subst, (cons(head(tps), acc) if al_truthy(hot) else acc))

# Type parameters among `tps` through which a value can flow from the generic back to its caller, judged on the
# generic's raw signature `ghit` (`(params . ret)`): those occurring in the result type, in a parameter of a
# function-typed parameter, or anywhere inside a user nominal or `pid` (whose variance is not tracked). A generic
# declaring no result type returns the type inferred for its body, `grhit` from `grtbl` (`xa-gtyp-inf-ret-tp-out-p`).
# A parameter met only in plain argument positions such as `(xs (list A))` only receives values, so the body, which
# sees it rigid, can never hand a forged one to code trusting its instantiation.
def xa_gtyp_tp_out_filter(tps, ghit, grhit, acc):
    if (tps is None):
        return reverse(acc)
    elif ((ghit is None) or
        al_truthy(xa_gtyp_raw_tp_out_p(head(tps), cons(cons(tail(ghit), sym("pos")), xa_gtyp_raw_pol_push(head(ghit), sym("neg"), None)), 0)) or
        ((tail(ghit) is None) and al_truthy(xa_gtyp_inf_ret_tp_out_p(head(tps), grhit)))):
        return xa_gtyp_tp_out_filter(tail(tps), ghit, grhit, cons(head(tps), acc))
    else:
        return xa_gtyp_tp_out_filter(tail(tps), ghit, grhit, acc)

# True when type parameter `nm` of a generic declaring no result type can flow back through the result inferred for
# its body, `grhit` (rigid parameters read `("tp" nm)`): it occurs there at a positive or invariant position
# (`xa-gtyp-res-tp-out-p`), or the inferred result is missing (`any`) or widened (`xa-gtyp-widened-p`), which fails
# closed. `(def (sneak A) ((x A) (y any)) (mv-let ((r A)) y r))` returns its rigid `A` while declaring nothing.
def xa_gtyp_inf_ret_tp_out_p(nm, grhit):
    return (
        True
        if (grhit is None)
        else al_or(xa_gtyp_widened_p(grhit), lambda: xa_gtyp_res_tp_out_p(nm, [cons(grhit, sym("pos"))], 0))
    )

# `xa-gtyp-raw-tp-out-p` over resolved type terms: true when the rigid parameter `("tp" nm)` occurs at a positive or
# invariant position of the `(term . polarity)` worklist `stk`. A function type flips the polarity of its parameters,
# the builtin immutable containers keep it, any other application (a user nominal, `pid`) is invariant, and an
# unknown form or a budget past 4x `xa-gtyp-size-lim` answers true (fails closed). An unbound variable of an inferred
# result is generalized at every call (`xa-gtyp-fresh-uvs-eval`), so it never carries the parameter.
def xa_gtyp_res_tp_out_p(nm, stk, n):
    if (stk is None):
        return None
    elif (n > (4 * xa_gtyp_size_lim())):
        return True
    else:
        it = head(stk)
        x = head(it)
        pol = tail(it)
        rem = tail(stk)
        if (pairp(x) is None):
            return xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
        elif al_equal(head(x), "tp"):
            if ((not al_eq(pol, sym("neg"))) and al_equal(nth(1, x), nm)):
                return True
            else:
                return xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
        elif al_truthy(xa_str_in(head(x), "uv", "eff")):
            return xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
        elif al_equal(head(x), "fn"):
            return xa_gtyp_res_tp_out_p(nm, cons(cons(nth(2, x), pol), xa_gtyp_raw_pol_push(nth(1, x), xa_gtyp_raw_pol_flip(pol), rem)), (n + 1))
        elif (al_equal(head(x), "g") or al_equal(head(x), "m")):
            lits = xa_nth_safe(3, x)
            p1 = (
                pol
                if al_truthy(xa_str_in(nth(1, x), "list", "vec", "pvec", "pair", "tuple", "map", "future"))
                else sym("both")
            )
            return xa_gtyp_res_tp_out_p(nm, xa_gtyp_raw_pol_push(nth(2, x), p1, (xa_gtyp_raw_pol_push(lits, p1, rem) if pairp(lits) else rem)), (n + 1))
        elif al_equal(head(x), "h"):
            lits = xa_nth_safe(2, x)
            return xa_gtyp_res_tp_out_p(nm, (xa_gtyp_raw_pol_push(lits, pol, rem) if pairp(lits) else rem), (n + 1))
        elif (al_equal(head(x), "or") or al_equal(head(x), "values")):
            return xa_gtyp_res_tp_out_p(nm, xa_gtyp_raw_pol_push(nth(1, x), pol, rem), (n + 1))
        elif al_equal(head(x), "?"):
            return xa_gtyp_res_tp_out_p(nm, cons(cons(nth(1, x), pol), rem), (n + 1))
        elif al_equal(head(x), "u"):
            return xa_gtyp_res_tp_out_p(nm, cons(cons(nth(1, x), pol), cons(cons(nth(2, x), pol), rem)), (n + 1))
        elif al_equal(head(x), "vn"):
            return xa_gtyp_res_tp_out_p(nm, cons(cons(nth(2, x), pol), rem), (n + 1))
        else:
            return True

# Pushes each raw type of `xs` with polarity `pol` (`'pos`, `'neg` or `'both`) onto `rem`.
def xa_gtyp_raw_pol_push(xs, pol, rem):
    if (pairp(xs) is None):
        return rem
    else:
        return xa_gtyp_raw_pol_push(tail(xs), pol, cons(cons(head(xs), pol), rem))

# Flips a raw-type polarity across a function parameter (`'both` stays).
def xa_gtyp_raw_pol_flip(pol):
    if al_eq(pol, sym("pos")):
        return sym("neg")
    elif al_eq(pol, sym("neg")):
        return sym("pos")
    else:
        return sym("both")

# True when type parameter `nm` occurs at a positive or invariant position of the `(raw-type . polarity)`
# worklist `stk`; a budget past 4x `xa-gtyp-size-lim` answers true (fails closed).
def xa_gtyp_raw_tp_out_p(nm, stk, n):
    if (stk is None):
        return None
    elif (n > (4 * xa_gtyp_size_lim())):
        return True
    else:
        it = head(stk)
        x = head(it)
        pol = tail(it)
        rem = tail(stk)
        if symbolp(x):
            if ((not (x is None)) and (not al_eq(pol, sym("neg"))) and al_equal(string_downcase(str(x)), nm)):
                return True
            else:
                return xa_gtyp_raw_tp_out_p(nm, rem, (n + 1))
        elif ((pairp(x) is None) or (xa_proper_list_p(x) is None)):
            return xa_gtyp_raw_tp_out_p(nm, rem, (n + 1))
        elif (symbolp(head(x)) and al_equal(string_downcase(str(head(x))), "fn")):
            ps = xa_nth_safe(1, x)
            return xa_gtyp_raw_tp_out_p(nm, cons(
                cons(xa_nth_safe(2, x), pol),
                (
                    xa_gtyp_raw_pol_push(ps, xa_gtyp_raw_pol_flip(pol), rem)
                    if al_truthy(xa_proper_list_p(ps))
                    else rem
                )
            ), (n + 1))
        elif (symbolp(head(x)) and
            al_truthy(xa_str_in(
                string_downcase(str(head(x))),
                "list",
                "vec",
                "pvec",
                "pair",
                "tuple",
                "?",
                "or",
                "values",
                "map",
                "future"
            ))):
            return xa_gtyp_raw_tp_out_p(nm, xa_gtyp_raw_pol_push(tail(x), pol, rem), (n + 1))
        else:
            return xa_gtyp_raw_tp_out_p(nm, xa_gtyp_raw_pol_push(x, sym("both"), rem), (n + 1))

# True when every type-parameter name in `tps` is in AVL set `done`.
def xa_gtyp_str_list_in_avl_p(tps, done):
    if (tps is None):
        return True
    elif ((done is None) or (xa_sb_has_p(head(tps), done) is None)):
        return None
    else:
        return xa_gtyp_str_list_in_avl_p(tail(tps), done)

# Re-runs the generic checker over the body `frec` of `fn` with the type parameters in AVL set `tpavl` marked as
# claiming (`" ?efftp"`, seeded into the substitution by `xa-gtyp-init-dyn`), so a body casting an unknown value into
# one of them is refused. A generic declaring no result type is checked against the result inferred for its body
# (`grtbl`, its variables renamed apart by `xa-gtyp-fresh-uvs-eval`) unless that result is missing or widened. The set
# is also kept as `" ?efftp-active:<fn>"`, so polymorphic recursion re-checks only when it marks a further parameter
# (at most `|tps|` nested re-checks per function). Returns the sandbox work clock `w`, advanced by the re-check when
# `state` has a budget.
def xa_gtyp_eff_tp_recheck(fn, frec, ghit, tpavl, state, w):
    st0a = state[3]
    funs = state[1]
    grtbl = state[5]
    wlim = state[8]
    st0 = xa_sb_put(" ?efftp", tpavl, xa_sb_put((" ?efftp-active:" + fn), tpavl, st0a))
    rawps = head(ghit)
    fntps = xa_sb_get_val((" ?gfntp:" + fn), st0)
    sktmap = xa_gtyp_ret_only_tmap(fn, rawps, st0, (None if (fntps is None) else xa_gtyp_skolem_tmap(fntps, None)))
    ptypes = xa_rest_fix_ptypes(fn, st0, xa_gtyp_raw_list(rawps, sktmap, st0, None))
    dyni = xa_gtyp_init_dyn(st0, wlim, w)
    gret = (xa_sb_get_val(fn, grtbl) if (tail(ghit) is None) else None)
    gfr = (
        None
        if ((gret is None) or al_truthy(xa_gtyp_widened_p(gret)))
        else xa_gtyp_fresh_uvs_eval(gret, None, None, None, tail(dyni))
    )
    ret = (xa_gtyp_raw_eval(tail(ghit), sktmap, st0, None) if (not (tail(ghit) is None)) else (None if (gfr is None) else nth(0, gfr)))
    env0 = xa_gtyp_env_bind_params(nth(2, frec), ptypes, cons(None, None))
    msets = xa_sb_get_val(" ?gtyp-msets", st0)
    st = xa_gtyp_make_state(fn, funs, state[2], st0, (None if (msets is None) else msets.get(fn)), grtbl, None, sktmap, wlim)
    dyn0 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(nth(3, frec), env0, ret, None), st, (dyni if (gfr is None) else cons(head(dyni), nth(2, gfr))))
    dyn = xa_gtyp_eff_tp_drain(st, dyn0)
    if (wlim is None):
        return w
    else:
        return tail(dyn)

# At an instantiation `tmap` of generic module function `hn` with type parameters `tps`, re-checks the body
# (`xa-gtyp-eff-tp-recheck`) for the parameters a value can flow back through (`xa-gtyp-tp-out-filter`) that the
# instantiation binds to a claiming type (`xa-gtyp-eff-tp-bound`), unless all of them are already active for `hn`. A
# body the module does not hold, as for a generic imported from a separately compiled unit, cannot be re-checked,
# so such an instantiation is refused (fail closed). Skipped while return types are inferred. Returns `dyn`, its
# work clock advanced in a sandbox.
def xa_gtyp_eff_tp_chk_call(hn, tps, tmap, state, dyn):
    if ((tps is None) or (not (state[6] is None))):
        return dyn
    else:
        st0 = state[3]
        ghit = xa_sb_get_val((" ?gfn:" + hn), st0)
        grhit = (None if ((ghit is None) or (not (tail(ghit) is None))) else xa_sb_get_val(hn, state[5]))
        bound = (
            None
            if (ghit is None)
            else xa_gtyp_eff_tp_bound(xa_gtyp_tp_out_filter(tps, ghit, grhit, None), tmap, head(dyn), None)
        )
        funs = state[1]
        frec = (None if (funs is None) else funs.get(hn))
        if (bound is None):
            return dyn
        elif ((frec is None) or (nth(3, frec) is None)):
            raise RuntimeError(("Capability error in " + (state[0] + (": generic " + (hn + (" is defined in a separately compiled unit, so its body cannot be re-checked for the " + "effect-carrying instantiation of its type parameters; compile the units together"))))))
        else:
            prev = xa_sb_get_val((" ?efftp-active:" + hn), st0)
            if al_truthy(xa_gtyp_str_list_in_avl_p(bound, prev)):
                return dyn
            else:
                w = xa_gtyp_eff_tp_recheck(hn, frec, ghit, xa_str_list_to_avl(bound, prev), state, tail(dyn))
                if (state[8] is None):
                    return dyn
                else:
                    return cons(head(dyn), w)

# `dyn` with an instantiation `tmap` of generic `nm` (type parameters `tps`), a direct call or a first-class
# reference, recorded under `" ?efftp-refs"` in its substitution, so `xa-gtyp-eff-tp-drain` re-checks the body
# against the bindings the instantiation has once the enclosing body is fully unified: `(funcall sneak r1 r2)`
# binds `A` only after the reference is typed, and an empty `(vec)` argument may be bound to `(vec (Router !pure))`
# by a later use.
def xa_gtyp_eff_tp_note_ref(nm, tps, tmap, state, dyn):
    if ((tps is None) or (not (state[6] is None))):
        return dyn
    else:
        s0 = head(dyn)
        old = (None if (s0 is None) else s0.get(" ?efftp-refs"))
        return cons(xa_avl_put(" ?efftp-refs", cons([nm, tps, tmap], old), s0), tail(dyn))

# Re-checks every generic instantiation recorded in `dyn` (`xa-gtyp-eff-tp-note-ref`: direct calls and first-class
# references) against the bindings it has at the end of the enclosing body.
def xa_gtyp_eff_tp_drain(state, dyn):
    refs = (None if (head(dyn) is None) else head(dyn).get(" ?efftp-refs"))
    if ((refs is None) or (not (state[6] is None))):
        return dyn
    else:
        return xa_gtyp_eff_tp_drain_loop(refs, state, dyn)

# Worker of `xa-gtyp-eff-tp-drain`.
def xa_gtyp_eff_tp_drain_loop(refs, state, dyn):
    if (refs is None):
        return dyn
    else:
        r = head(refs)
        return xa_gtyp_eff_tp_drain_loop(tail(refs), state, xa_gtyp_eff_tp_chk_call(nth(0, r), nth(1, r), nth(2, r), state, dyn))

# The recorded generic references among `refs` whose instantiation shares a variable of a `let`-polymorphic
# binding (an unbound variable with id >= `bgid`, at any depth: `xa-gtyp-has-uv-ge-deep-p`), which
# `xa-gtyp-bind-val-type` keeps with the binding.
def xa_gtyp_eff_refs_ge(refs, bgid, subst, acc):
    if (refs is None):
        return acc
    else:
        r = head(refs)
        return xa_gtyp_eff_refs_ge(tail(refs), bgid, subst, (
            cons(r, acc)
            if al_truthy(xa_gtyp_has_uv_ge_deep_p(xa_gtyp_tmap_vals(nth(1, r), nth(2, r), None), bgid, subst, 0))
            else acc
        ))

# `xa-gtyp-has-uv-ge-p` over every constructor that can hold a variable, the literal element types of `"g"` and
# `"h"` terms and the element of a length-indexed vector (`(sneak (vec x x) z)` binds `A` to `("vn" "vec" x 2)`)
# included: true when a term of `stk` holds an unbound variable with id >= `min_gid`. A budget past 4x
# `xa-gtyp-size-lim` nodes answers true (fails closed).
def xa_gtyp_has_uv_ge_deep_p(stk, min_gid, subst, n):
    if (stk is None):
        return None
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif (pairp(t0) is None):
            return xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))
        elif al_equal(head(t0), "uv"):
            if (nth(1, t0) >= min_gid):
                return True
            else:
                return xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            lits = xa_nth_safe(3, t0)
            return xa_gtyp_has_uv_ge_deep_p(xa_rev_prepend(nth(2, t0), (xa_rev_prepend(lits, rem) if pairp(lits) else rem)), min_gid, subst, (n + 1))
        elif al_equal(head(t0), "fn"):
            return xa_gtyp_has_uv_ge_deep_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), min_gid, subst, (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_has_uv_ge_deep_p((xa_rev_prepend(lits, rem) if pairp(lits) else rem), min_gid, subst, (n + 1))
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_has_uv_ge_deep_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_has_uv_ge_deep_p(cons(nth(1, t0), rem), min_gid, subst, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_has_uv_ge_deep_p(cons(nth(1, t0), cons(nth(2, t0), rem)), min_gid, subst, (n + 1))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_has_uv_ge_deep_p(cons(nth(2, t0), rem), min_gid, subst, (n + 1))
        else:
            return xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))

# Values of `tmap` for the names `tps`.
def xa_gtyp_tmap_vals(tps, tmap, acc):
    if (tps is None):
        return acc
    else:
        h = xa_avl_get(head(tps), tmap)
        return xa_gtyp_tmap_vals(tail(tps), tmap, (acc if (h is None) else cons(tail(h), acc)))

# Re-records the generic references `refs` a `let`-polymorphic binding kept for one use of it, renaming their
# instantiation variables through `uvmap` to the use's fresh copies.
def xa_gtyp_eff_remap_refs(refs, uvmap, subst, acc):
    if (refs is None):
        return acc
    else:
        r = head(refs)
        tps = nth(1, r)
        ntmap = xa_gtyp_eff_remap_tmap(tps, nth(2, r), uvmap, subst, None)
        return xa_gtyp_eff_remap_refs(tail(refs), uvmap, subst, cons([nth(0, r), tps, ntmap], acc))

# Renames each type parameter's binding in `tmap` through `uvmap` (keys are printed variable ids) at any depth
# (`xa-gtyp-uv-rename`): `(sneak (list x) z)` in a `let`-polymorphic lambda binds `A` to `("g" "list" (x))`, whose
# `x` must become the use's fresh copy too, or the use's bindings never reach the re-check.
def xa_gtyp_eff_remap_tmap(tps, tmap, uvmap, subst, acc):
    if (tps is None):
        return acc
    else:
        k = head(tps)
        h = xa_avl_get(k, tmap)
        nv = (None if (h is None) else xa_gtyp_uv_rename(tail(h), uvmap, subst))
        return xa_gtyp_eff_remap_tmap(tail(tps), tmap, uvmap, subst, xa_avl_put(k, nv, acc))

# Type `t0`, resolved under `subst`, with every unbound unification variable that `uvmap` renames (keys are printed
# variable ids) replaced by its copy wherever it occurs: the renamings are added to `subst` as bindings of the old
# variables (`xa-gtyp-uv-ren-subst`), which `xa-gtyp-resolve-eval` then substitutes through every constructor.
def xa_gtyp_uv_rename(t0, uvmap, subst):
    if (t0 is None):
        return None
    else:
        return xa_gtyp_resolve_eval(t0, xa_gtyp_uv_ren_subst([t0], uvmap, subst, subst, 0), None)

# `ren` (initially `subst`) extended with a binding of each unbound variable reachable from the terms of `stk`
# under `subst` that `uvmap` renames, to its copy (bounded by 4x `xa-gtyp-size-lim` visited nodes).
def xa_gtyp_uv_ren_subst(stk, uvmap, subst, ren, n):
    if (stk is None):
        return ren
    else:
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(t0) is None):
            return xa_gtyp_uv_ren_subst(rem, uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "uv"):
            uh = xa_avl_get(str(nth(1, t0)), uvmap)
            return xa_gtyp_uv_ren_subst(rem, uvmap, subst, (ren if (uh is None) else xa_avl_put(xa_gtyp_uv_key(nth(1, t0)), tail(uh), ren)), (n + 1))
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            lits = xa_nth_safe(3, t0)
            return xa_gtyp_uv_ren_subst(xa_rev_prepend(nth(2, t0), (xa_rev_prepend(lits, rem) if pairp(lits) else rem)), uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "fn"):
            return xa_gtyp_uv_ren_subst(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_uv_ren_subst((xa_rev_prepend(lits, rem) if pairp(lits) else rem), uvmap, subst, ren, (n + 1))
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_uv_ren_subst(xa_rev_prepend(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_uv_ren_subst(cons(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_uv_ren_subst(cons(nth(1, t0), cons(nth(2, t0), rem)), uvmap, subst, ren, (n + 1))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_uv_ren_subst(cons(nth(2, t0), rem), uvmap, subst, ren, (n + 1))
        else:
            return xa_gtyp_uv_ren_subst(rem, uvmap, subst, ren, (n + 1))

# Pushes `(src . target_i)` pairs for every expected slot in `ys`, so one actual element type is checked
# against each slot of a wider expected tuple (`(vec T N)` widening to an N-slot tuple).
def xa_gtyp_push_one_to_all(src, ys, stk):
    if (ys is None):
        return stk
    else:
        return xa_gtyp_push_one_to_all(src, tail(ys), cons(cons(src, head(ys)), stk))

# Pushes `(elem_i . target)` pairs for every element of `xs` onto constraint stack `stk` (used for tuple-to-vec checks).
def xa_gtyp_push_all_to_one(xs, target, stk):
    if (xs is None):
        return stk
    else:
        return xa_gtyp_push_all_to_one(tail(xs), target, cons(cons(head(xs), target), stk))

# Recognizes a rigid type parameter proven to be a vector in the current branch.
def xa_gtyp_vec_tp_p(tp):
    return (pairp(tp) and (al_equal(head(tp), "tp") and al_equal(xa_nth_safe(2, tp), "vec")))

# Tests if a type requires only the outer vector kind and makes no claim about its elements.
def xa_gtyp_vec_any_p(tp, subst):
    return (
        al_equal(tp, "vec") or
        (
            pairp(tp) and
            (
                al_equal(head(tp), "g") and
                (al_equal(nth(1, tp), "vec") and al_bool((xa_gtyp_deref(head(nth(2, tp)), subst) is None)))
            )
        )
    )

# Reports whether a type term contains any flow-refined rigid parameter `("tp" name "vec")` or a
# heterogeneous list type that records its element types.
def xa_gtyp_has_vec_tp_p(stk):
    if (stk is None):
        return None
    else:
        t0 = head(stk)
        rem = tail(stk)
        if (not pairp(t0)):
            return xa_gtyp_has_vec_tp_p(rem)
        elif al_truthy(xa_gtyp_vec_tp_p(t0)):
            return True
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            s1 = xa_rev_prepend(nth(2, t0), rem)
            lits = xa_nth_safe(3, t0)
            s2 = (xa_rev_prepend(lits, s1) if pairp(lits) else s1)
            return xa_gtyp_has_vec_tp_p(s2)
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            if (pairp(lits) is None):
                return xa_gtyp_has_vec_tp_p(rem)
            elif al_equal(nth(1, t0), "list"):
                return True
            else:
                return xa_gtyp_has_vec_tp_p(xa_rev_prepend(lits, rem))
        elif al_equal(head(t0), "values"):
            return xa_gtyp_has_vec_tp_p(xa_rev_prepend(nth(1, t0), rem))
        elif al_equal(head(t0), "or"):
            return xa_gtyp_has_vec_tp_p(xa_rev_prepend(nth(1, t0), rem))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_has_vec_tp_p(cons(nth(1, t0), rem))
        elif al_equal(head(t0), "fn"):
            return xa_gtyp_has_vec_tp_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_has_vec_tp_p(cons(nth(1, t0), cons(nth(2, t0), rem)))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_has_vec_tp_p(cons(nth(2, t0), rem))
        else:
            return xa_gtyp_has_vec_tp_p(rem)

# Explicit-stack worker replacing every `("tp" name "vec")` with `("tp" name)` inside a compound type term and
# dropping the recorded element types of heterogeneous lists, preserving `"fn"` effect annotations, `"?"` /
# `"values"` flags, and `"g"` / `"h"` vector literal slot lists.
def xa_gtyp_strip_vec_tp_ev(t0, kstk):
    if (not pairp(t0)):
        return xa_gtyp_strip_vec_tp_cont(t0, kstk)
    elif al_truthy(xa_gtyp_vec_tp_p(t0)):
        return xa_gtyp_strip_vec_tp_cont(["tp", nth(1, t0)], kstk)
    elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
        as_ = nth(2, t0)
        lits = xa_nth_safe(3, t0)
        if (as_ is None):
            if pairp(lits):
                return xa_gtyp_strip_vec_tp_ev(head(lits), cons([7, head(t0), nth(1, t0), None, None, tail(lits)], kstk))
            else:
                return xa_gtyp_strip_vec_tp_cont(t0, kstk)
        else:
            return xa_gtyp_strip_vec_tp_ev(head(as_), cons([0, head(t0), nth(1, t0), None, tail(as_), lits], kstk))
    elif (al_equal(head(t0), "h") and al_equal(nth(1, t0), "list")):
        return xa_gtyp_strip_vec_tp_cont(["h", "list"], kstk)
    elif (al_equal(head(t0), "h") and pairp(xa_nth_safe(2, t0))):
        lits = nth(2, t0)
        return xa_gtyp_strip_vec_tp_ev(head(lits), cons([8, nth(1, t0), None, tail(lits)], kstk))
    elif (al_equal(head(t0), "values") and pairp(nth(1, t0))):
        ts = nth(1, t0)
        expl = xa_nth_safe(2, t0)
        return xa_gtyp_strip_vec_tp_ev(head(ts), cons([5, None, tail(ts), expl], kstk))
    elif al_truthy(xa_gtyp_or_p(t0)):
        ms = nth(1, t0)
        return xa_gtyp_strip_vec_tp_ev(head(ms), cons([9, None, tail(ms)], kstk))
    elif al_equal(head(t0), "?"):
        return xa_gtyp_strip_vec_tp_ev(nth(1, t0), cons([6, xa_nth_safe(2, t0)], kstk))
    elif al_equal(head(t0), "fn"):
        ps = nth(1, t0)
        rt = nth(2, t0)
        feff = xa_gtyp_fn_eff(t0)
        if (ps is None):
            return xa_gtyp_strip_vec_tp_ev(rt, cons([2, None, feff], kstk))
        else:
            return xa_gtyp_strip_vec_tp_ev(head(ps), cons([1, None, tail(ps), rt, feff], kstk))
    elif al_equal(head(t0), "u"):
        return xa_gtyp_strip_vec_tp_ev(nth(1, t0), cons([3, nth(2, t0)], kstk))
    elif al_equal(head(t0), "vn"):
        return xa_gtyp_strip_vec_tp_ev(nth(2, t0), cons([10, nth(1, t0), nth(3, t0), xa_nth_safe(4, t0)], kstk))
    else:
        return xa_gtyp_strip_vec_tp_cont(t0, kstk)

# Continuation dispatcher for `xa-gtyp-strip-vec-tp-ev`.
def xa_gtyp_strip_vec_tp_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            rest = nth(4, fr)
            lits = nth(5, fr)
            if (rest is None):
                rargs = reverse(ndone)
                if pairp(lits):
                    return xa_gtyp_strip_vec_tp_ev(head(lits), cons([7, nth(1, fr), nth(2, fr), rargs, None, tail(lits)], rem))
                elif (not (lits is None)):
                    return xa_gtyp_strip_vec_tp_cont([nth(1, fr), nth(2, fr), rargs, lits], rem)
                else:
                    return xa_gtyp_strip_vec_tp_cont([nth(1, fr), nth(2, fr), rargs], rem)
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([0, nth(1, fr), nth(2, fr), ndone, tail(rest), lits], rem))
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            if (rest is None):
                return xa_gtyp_strip_vec_tp_ev(nth(3, fr), cons([2, reverse(ndone), nth(4, fr)], rem))
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([1, ndone, tail(rest), nth(3, fr), nth(4, fr)], rem))
        elif al_equal(kind, 2):
            return xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), rem)
        elif al_equal(kind, 3):
            return xa_gtyp_strip_vec_tp_ev(nth(1, fr), cons([4, val], rem))
        elif al_equal(kind, 4):
            return xa_gtyp_strip_vec_tp_cont(["u", nth(1, fr), val], rem)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            expl = nth(3, fr)
            if (rest is None):
                return xa_gtyp_strip_vec_tp_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), rem)
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([5, ndone, tail(rest), expl], rem))
        elif al_equal(kind, 6):
            return xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), rem)
        elif al_equal(kind, 7):
            ndone = cons(val, nth(4, fr))
            rest = nth(5, fr)
            if (rest is None):
                return xa_gtyp_strip_vec_tp_cont([nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], rem)
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(rest)], rem))
        elif al_equal(kind, 9):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            if (rest is None):
                return xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_or(reverse(ndone)), rem)
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([9, ndone, tail(rest)], rem))
        elif al_equal(kind, 10):
            return xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), rem)
        else:
            ndone = cons(val, nth(2, fr))
            rest = nth(3, fr)
            if (rest is None):
                return xa_gtyp_strip_vec_tp_cont(["h", nth(1, fr), reverse(ndone)], rem)
            else:
                return xa_gtyp_strip_vec_tp_ev(head(rest), cons([8, nth(1, fr), ndone, tail(rest)], rem))

# Strips flow-sensitive `"vec"` refinements from rigid `"tp"` parameters before storing into `subst` or containers,
# together with the element types a heterogeneous list literal records: a type variable or container slot
# may later hold other lists, which those element types would not cover.
def xa_gtyp_strip_vec_tp(tp):
    if (not pairp(tp)):
        return tp
    elif (al_equal(head(tp), "h") and al_equal(nth(1, tp), "list")):
        if (tail(tail(tp)) is None):
            return tp
        else:
            return ["h", "list"]
    elif al_truthy(xa_gtyp_vec_tp_p(tp)):
        return ["tp", nth(1, tp)]
    elif al_truthy(xa_gtyp_has_vec_tp_p([tp])):
        return xa_gtyp_strip_vec_tp_ev(tp, None)
    else:
        return tp

# Unifies a length-indexed vector term against its partner, enforcing the one-way widening of the feature:
# `(vec T N)` flows into `(vec T)` / `vec` / an N-element tuple (and a packed `(f64-vec N)` into `f64-vec`),
# an exactly N-element vector literal flows into `(vec T N)`, and every other pairing (reverse widening or a
# mismatched length) is rejected so a length index is never invented or silently dropped.
def xa_gtyp_unify_vn(t1, t2, rem, subst, n):
    if (al_truthy(xa_gtyp_vn_p(t1)) and al_truthy(xa_gtyp_vn_p(t2))):
        if (al_equal(nth(1, t1), nth(1, t2)) and al_equal(nth(3, t1), nth(3, t2))):
            if al_truthy(xa_gtyp_cov_arg_ok_p(nth(2, t1), nth(2, t2), subst)):
                return xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), nth(2, t2)), rem), subst, n)
            else:
                return cons(None, subst)
        else:
            return cons(None, subst)
    elif al_truthy(xa_gtyp_vn_p(t1)):
        if al_equal(t2, nth(1, t1)):
            return xa_gtyp_unify_loop_n(rem, subst, n)
        elif (al_equal(nth(1, t1), "vec") and
            pairp(t2) and
            al_equal(head(t2), "g") and
            al_equal(nth(1, t2), "vec") and
            al_equal(xa_list_len(nth(2, t2)), 1)):
            if al_truthy(xa_gtyp_cov_arg_ok_p(nth(2, t1), head(nth(2, t2)), subst)):
                return xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), head(nth(2, t2))), rem), subst, n)
            else:
                return cons(None, subst)
        elif (al_equal(nth(1, t1), "vec") and
            pairp(t2) and
            al_equal(head(t2), "g") and
            al_equal(nth(1, t2), "tuple") and
            al_equal(xa_list_len(nth(2, t2)), nth(3, t1))):
            return xa_gtyp_unify_loop_n(xa_gtyp_push_one_to_all(nth(2, t1), nth(2, t2), rem), subst, n)
        else:
            return cons(None, subst)
    elif (al_equal(nth(1, t2), "vec") is None):
        return cons(None, subst)
    elif (pairp(t1) and
        al_equal(head(t1), "h") and
        al_equal(nth(1, t1), "vec") and
        al_equal(xa_list_len(xa_nth_safe(2, t1)), nth(3, t2))):
        return xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(xa_nth_safe(2, t1), nth(2, t2), rem), subst, n)
    elif (pairp(t1) and
        al_equal(head(t1), "g") and
        al_equal(nth(1, t1), "tuple") and
        al_equal(xa_list_len(nth(2, t1)), nth(3, t2))):
        return xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), nth(2, t2), rem), subst, n)
    elif (pairp(t1) and
        al_equal(head(t1), "g") and
        al_equal(nth(1, t1), "vec") and
        al_equal(xa_list_len(nth(2, t1)), 1) and
        al_equal(xa_gtyp_vec_lit_len(t1), nth(3, t2))):
        if al_truthy(xa_gtyp_cov_arg_ok_p(head(nth(2, t1)), nth(2, t2), subst)):
            return xa_gtyp_unify_loop_n(cons(cons(head(nth(2, t1)), nth(2, t2)), rem), subst, n)
        else:
            return cons(None, subst)
    else:
        return cons(None, subst)

# Statically known element count of an inferred `(vec ...)` literal term (`'empty` marks the zero-element
# literal), or `nil` when the term carries no literal element list.
def xa_gtyp_vec_lit_len(t0):
    lits = xa_nth_safe(3, t0)
    if pairp(lits):
        return xa_list_len(lits)
    elif al_eq(lits, sym("empty")):
        return 0
    else:
        return None

# Explicit-stack HM + gradual + subtyping unifier (`car` = actual, `cdr` = expected) supporting `any`, `"nil"`,
# nullable `"?"`, `"values"`, `"tuple"`, `"future"`, `"fn"` sub-effecting, `"uv"`, `"tp"`, structs, and `"h"`.
def xa_gtyp_unify_loop(stk, subst):
    return xa_gtyp_unify_loop_n(stk, subst, 0)

# Worker of `xa-gtyp-unify-loop` threading the processed-pair count `n` (bounded by 4x `xa-gtyp-size-lim`); a uv
# unified with a heterogeneous slot `"__het__"` binds to `any`, so the marker never escapes as a type. Gradual
# `any`, bare `fn` and bare container names stay compatible with everything except a definite effect claim. A bound
# uv whose binding has a bottom slot is rebound once a pair puts a type against that slot (`xa-gtyp-bot-rebind-p`), and
# a heterogeneous vector literal type's recorded slots take in only matching slots (`xa-gtyp-unify-het-slots`).
def xa_gtyp_unify_loop_n(stk, subst, n0):
    if (stk is None):
        return cons(True, subst)
    else:
        pr = head(stk)
        rem = tail(stk)
        n = (n0 + 1)
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        t1 = xa_gtyp_deref(head(pr), subst)
        t2 = xa_gtyp_deref(tail(pr), subst)
        if al_eq(t1, sym("xa-gtyp-inv-recheck")):
            if al_truthy(xa_gtyp_inv_args_claim_ok_p(nth(0, t2), nth(1, t2), nth(2, t2), nth(3, t2), subst)):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif al_eq(t1, sym("xa-gtyp-bot-rebind")):
            key = xa_gtyp_uv_key(nth(1, t2))
            nb = xa_gtyp_resolve_eval(xa_gtyp_bot_narrow(nth(2, t2), nth(3, t2), subst), subst, None)
            s1 = xa_avl_put(key, nb, subst)
            return xa_gtyp_unify_loop_n(rem, (xa_gtyp_rigid_mark(key, s1) if al_truthy(xa_gtyp_has_bot_p(nb, s1)) else s1), n)
        elif ((not al_equal(t1, "__err__")) and
            (not (pairp(t1) and al_equal(head(t1), "uv"))) and
            (not (xa_gtyp_flex_bot_key(tail(pr), subst) is None)) and
            (xa_gtyp_occurs_p(nth(1, xa_gtyp_uv_chain_end(tail(pr), subst)), [t1], subst) is None)):
            key = xa_gtyp_flex_bot_key(tail(pr), subst)
            nb = xa_gtyp_resolve_eval(xa_gtyp_bot_fill(t1, t2, subst), subst, None)
            return xa_gtyp_unify_loop_n(cons(cons(t1, nb), rem), xa_avl_put(key, nb, subst), n)
        elif (pairp(tail(pr)) and
            al_equal(head(tail(pr)), "uv") and
            al_truthy(xa_gtyp_rigid_raw_p(tail(pr), subst)) and
            al_truthy(xa_gtyp_bot_sink_bad_p(t1, t2, subst))):
            return cons(None, subst)
        elif al_truthy(xa_gtyp_bot_rebind_p(head(pr), t2, t1, subst)):
            return xa_gtyp_unify_loop_n(cons(cons(t1, t2), xa_gtyp_bot_rebind_push(pr, t1, t2, subst, rem)), subst, n)
        elif al_eq(t1, sym("xa-gtyp-eff-cov")):
            return xa_gtyp_unify_eff_cov(t2, rem, subst, n)
        elif ((t1 is None) and
            (not (t2 is None)) and
            (not (pairp(t2) and al_equal(head(t2), "eff"))) and
            al_truthy(xa_gtyp_eff_cast_bad_p(t2, xa_gtyp_absorb_unk_deep(tail(pr), subst)))):
            return cons(None, subst)
        elif ((t2 is None) and
            pairp(t1) and
            al_equal(head(t1), "eff") and
            (xa_gtyp_evars_has_euv_p(nth(2, t1)) is None)):
            return cons(None, subst)
        elif ((t2 is None) and al_truthy(xa_gtyp_eff_claim_neg_p(t1, subst))):
            return cons(None, subst)
        elif ((t1 is None) and pairp(t2) and (not al_equal(head(t2), "eff"))):
            return xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(tail(pr), subst), n)
        elif (al_equal(t2, "__err__") and pairp(t1) and al_equal(head(t1), "uv")):
            return xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), "__err__", subst), n)
        elif ((t1 is None) or (t2 is None) or al_equal(t1, "__err__") or al_equal(t2, "__err__")):
            return xa_gtyp_unify_loop_n(rem, subst, n)
        elif (pairp(t1) and al_equal(head(t1), "uv")):
            if (pairp(t2) and al_equal(head(t2), "uv") and al_equal(nth(1, t1), nth(1, t2))):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif al_equal(t2, "__het__"):
                return xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), None, subst), n)
            elif al_truthy(xa_gtyp_occurs_p(nth(1, t1), [t2], subst)):
                return cons(None, subst)
            else:
                s1 = xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), xa_gtyp_strip_vec_tp(t2), subst)
                return xa_gtyp_unify_loop_n(rem, (
                    xa_gtyp_rigid_mark(xa_gtyp_uv_key(nth(1, t1)), s1)
                    if al_truthy(xa_gtyp_has_bot_p(t2, subst))
                    else s1
                ), n)
        elif (pairp(t2) and al_equal(head(t2), "uv")):
            if al_equal(t1, "__het__"):
                return xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t2)), None, subst), n)
            elif al_truthy(xa_gtyp_occurs_p(nth(1, t2), [t1], subst)):
                return cons(None, subst)
            else:
                return xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t2)), xa_gtyp_strip_vec_tp(t1), subst), n)
        elif al_equal(t1, "nil"):
            if (al_equal(t2, "nil") or al_equal(t2, "bool") or al_equal(t2, "list")):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif (pairp(t2) and al_equal(head(t2), "?")):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif (pairp(t2) and
                (al_equal(head(t2), "g") or al_equal(head(t2), "h")) and
                al_equal(nth(1, t2), "list")):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif (pairp(t2) and al_equal(head(t2), "u")):
                return xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), cons(cons(t1, nth(2, t2)), rem)), subst, n)
            elif al_truthy(xa_gtyp_or_p(t2)):
                if al_truthy(xa_gtyp_or_nil_ok_p(nth(1, t2))):
                    return xa_gtyp_unify_loop_n(rem, subst, n)
                else:
                    return cons(None, subst)
            else:
                return cons(None, subst)
        elif al_equal(t2, "nil"):
            return cons(None, subst)
        elif (pairp(t2) and al_equal(head(t2), "?")):
            if (pairp(t1) and al_equal(head(t1), "?")):
                return xa_gtyp_unify_loop_n(cons(cons(nth(1, t1), nth(1, t2)), rem), subst, n)
            else:
                return xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), rem), subst, n)
        elif (pairp(t1) and al_equal(head(t1), "?")):
            return cons(None, subst)
        elif al_truthy(xa_gtyp_or_p(t1)):
            if al_truthy(xa_gtyp_or_p(t2)):
                r = xa_gtyp_unify_or_all(nth(1, t1), nth(1, t2), subst, n)
                if al_truthy(head(r)):
                    return xa_gtyp_unify_loop_n(rem, tail(r), n)
                else:
                    return cons(None, subst)
            else:
                r = xa_gtyp_unify_or_every(nth(1, t1), t2, subst, n)
                if al_truthy(head(r)):
                    return xa_gtyp_unify_loop_n(rem, tail(r), n)
                else:
                    return cons(None, subst)
        elif al_truthy(xa_gtyp_or_p(t2)):
            r = xa_gtyp_unify_or_some(t1, nth(1, t2), subst, n)
            if al_truthy(head(r)):
                return xa_gtyp_unify_loop_n(rem, tail(r), n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "eff") and pairp(t2) and al_equal(head(t2), "eff")):
            if (al_truthy(xa_gtyp_eff_sub_p(t1, t2)) and al_truthy(xa_gtyp_eff_sub_p(t2, t1))):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif ((pairp(t1) and al_equal(head(t1), "eff")) or (pairp(t2) and al_equal(head(t2), "eff"))):
            return cons(None, subst)
        elif (al_truthy(xa_gtyp_vn_p(t1)) or al_truthy(xa_gtyp_vn_p(t2))):
            r = xa_gtyp_unify_vn(t1, t2, rem, subst, n)
            if al_truthy(head(r)):
                return r
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "values") and pairp(t2) and al_equal(head(t2), "values")):
            if al_equal(xa_list_len(nth(1, t1)), xa_list_len(nth(1, t2))):
                return xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(nth(1, t1), nth(1, t2), rem), subst, n)
            else:
                return cons(None, subst)
        elif ((pairp(t1) and al_equal(head(t1), "values")) or (pairp(t2) and al_equal(head(t2), "values"))):
            return cons(None, subst)
        elif (stringp(t1) and stringp(t2)):
            if al_equal(t1, t2):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif al_truthy(xa_gtyp_num_widen_ok_p(t1, t2)):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif (al_equal(t1, "vec") and
                al_truthy(xa_typ_is_struct_p(t2)) and
                al_truthy(xa_gtyp_nom_claim_p(t2, subst))):
                return cons(None, subst)
            elif ((al_truthy(xa_typ_is_struct_p(t1)) and al_equal(t2, "vec")) or
                (al_truthy(xa_typ_is_struct_p(t2)) and al_equal(t1, "vec")) or
                (al_equal(t1, "list") and al_equal(t2, "pair")) or
                (al_equal(t1, "pair") and al_equal(t2, "list"))):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "h") and pairp(t2) and al_equal(head(t2), "h")):
            if (al_equal(nth(1, t1), nth(1, t2)) is None):
                return cons(None, subst)
            elif al_truthy(xa_gtyp_het_vec_slots_p(t2)):
                return xa_gtyp_unify_het_slots(xa_nth_safe(2, t1), t2, rem, subst, n)
            elif (xa_gtyp_het_list_elems_p(t2) is None):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            elif al_truthy(xa_gtyp_het_list_elems_p(t1)):
                r = xa_gtyp_unify_or_all(nth(2, t1), nth(2, t2), subst, n)
                if al_truthy(head(r)):
                    return xa_gtyp_unify_loop_n(rem, tail(r), n)
                else:
                    return cons(None, subst)
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "h") and stringp(t2)):
            if al_truthy(xa_gtyp_het_compat_str_p(t1, t2)):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif (stringp(t1) and pairp(t2) and al_equal(head(t2), "h")):
            if (xa_gtyp_het_compat_str_p(t2, t1) is None):
                return cons(None, subst)
            elif al_truthy(xa_gtyp_het_vec_slots_p(t2)):
                return xa_gtyp_unify_het_slots(None, t2, rem, subst, n)
            else:
                return xa_gtyp_unify_loop_n(rem, subst, n)
        elif (pairp(t1) and al_equal(head(t1), "h") and pairp(t2) and al_equal(head(t2), "g")):
            if (al_equal(nth(1, t1), "vec") and al_equal(nth(1, t2), "tuple")):
                lits = xa_nth_safe(2, t1)
                es = nth(2, t2)
                if (pairp(lits) and al_equal(xa_list_len(lits), xa_list_len(es))):
                    return xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(lits, es, rem), subst, n)
                else:
                    return cons(None, subst)
            elif al_truthy(xa_gtyp_het_or_elem_p(t1, t2, subst)):
                return xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), head(nth(2, t2)), rem), subst, n)
            elif al_truthy(xa_gtyp_het_compat_g_p(t1, t2, subst)):
                if pairp(xa_nth_safe(3, t2)):
                    return xa_gtyp_unify_lit_slots(xa_nth_safe(2, t1), nth(3, t2), t2, rem, subst, n)
                else:
                    return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "g") and pairp(t2) and al_equal(head(t2), "h")):
            if (xa_gtyp_het_compat_g_p(t2, t1, subst) is None):
                return cons(None, subst)
            elif al_truthy(xa_gtyp_het_vec_slots_p(t2)):
                return xa_gtyp_unify_het_slots(xa_nth_safe(3, t1), t2, rem, subst, n)
            else:
                return xa_gtyp_unify_loop_n(rem, subst, n)
        elif (pairp(t1) and (al_equal(head(t1), "g") or al_equal(head(t1), "m")) and stringp(t2)):
            if al_truthy(xa_gtyp_gradual_compat_p(t1, t2)):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif (stringp(t1) and pairp(t2) and (al_equal(head(t2), "g") or al_equal(head(t2), "m"))):
            if (al_truthy(xa_gtyp_gradual_compat_p(t2, t1)) and (xa_gtyp_eff_cast_bad_p(t2, subst) is None)):
                return xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and al_equal(head(t1), "u")):
            return xa_gtyp_unify_loop_n(cons(cons(nth(1, t1), t2), cons(cons(nth(2, t1), t2), rem)), subst, n)
        elif (pairp(t2) and al_equal(head(t2), "u")):
            return xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), cons(cons(t1, nth(2, t2)), rem)), subst, n)
        elif (pairp(t1) and al_equal(head(t1), "fn") and al_equal(t2, "fn")):
            if al_truthy(xa_gtyp_eff_claim_neg_p(t1, subst)):
                return cons(None, subst)
            else:
                return xa_gtyp_unify_loop_n(rem, subst, n)
        elif (al_equal(t1, "fn") and pairp(t2) and al_equal(head(t2), "fn")):
            if al_truthy(xa_gtyp_eff_cast_bad_p(t2, subst)):
                return cons(None, subst)
            else:
                return xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
        elif (pairp(t1) and al_equal(head(t1), "fn") and pairp(t2) and al_equal(head(t2), "fn")):
            if (al_equal(xa_list_len(nth(1, t1)), xa_list_len(nth(1, t2))) and
                al_truthy(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(t1), xa_gtyp_fn_eff(t2))) and
                (xa_gtyp_bot_sinks_bad_p(nth(1, t2), nth(1, t1), subst) is None)):
                return xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), nth(2, t2)), xa_gtyp_push_pairs(nth(1, t2), nth(1, t1), rem)), subst, n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and pairp(t2) and al_equal(head(t1), "tp") and al_equal(head(t2), "tp")):
            if al_equal(nth(1, t1), nth(1, t2)):
                return xa_gtyp_unify_loop_n(rem, subst, n)
            else:
                return cons(None, subst)
        elif (pairp(t1) and
            pairp(t2) and
            (al_equal(head(t1), "g") or al_equal(head(t1), "m")) and
            (al_equal(head(t2), "g") or al_equal(head(t2), "m"))):
            if (al_equal(nth(1, t1), nth(1, t2)) and
                al_equal(xa_list_len(nth(2, t1)), xa_list_len(nth(2, t2)))):
                mode = xa_gtyp_inv_mode(nth(1, t1))
                if al_truthy(xa_gtyp_inv_args_claim_ok_p(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst)):
                    if pairp(xa_nth_safe(3, t2)):
                        return xa_gtyp_unify_lit_slots(xa_nth_safe(3, t1), nth(3, t2), t2, xa_gtyp_push_g_args(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, 0, xa_gtyp_inv_recheck_push(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem)), subst, n)
                    else:
                        return xa_gtyp_unify_loop_n(xa_gtyp_push_g_args(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, 0, xa_gtyp_inv_recheck_push(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem)), subst, n)
                else:
                    return cons(None, subst)
            elif (al_equal(nth(1, t1), "vec") and al_equal(nth(1, t2), "tuple")):
                lits = xa_nth_safe(3, t1)
                es = nth(2, t2)
                if (pairp(lits) and al_equal(xa_list_len(lits), xa_list_len(es))):
                    return xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(lits, es, rem), subst, n)
                else:
                    return cons(None, subst)
            elif (al_equal(nth(1, t1), "tuple") and
                al_equal(nth(1, t2), "vec") and
                al_equal(xa_list_len(nth(2, t2)), 1)):
                return xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), head(nth(2, t2)), rem), subst, n)
            elif (al_equal(nth(1, t1), "list") and
                al_equal(xa_list_len(nth(2, t1)), 1) and
                al_equal(nth(1, t2), "pair") and
                al_equal(xa_list_len(nth(2, t2)), 2)):
                return xa_gtyp_unify_loop_n(cons(cons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), cons(cons(t1, nth(1, nth(2, t2))), rem)), subst, n)
            elif (al_equal(nth(1, t2), "list") and
                al_equal(xa_list_len(nth(2, t2)), 1) and
                al_equal(nth(1, t1), "pair") and
                al_equal(xa_list_len(nth(2, t1)), 2)):
                return xa_gtyp_unify_loop_n(cons(cons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), cons(cons(nth(1, nth(2, t1)), t2), rem)), subst, n)
            else:
                return cons(None, subst)
        else:
            return cons(None, subst)

# Wave-T11 covariant-effect arm of `xa-gtyp-unify-loop-n`: a definite effect pair passes when the actual set is a
# subset of the expected one, and anything else falls back to the invariant unify path.
def xa_gtyp_unify_eff_cov(t2, rem, subst, n):
    ea = xa_gtyp_deref(head(t2), subst)
    eb = xa_gtyp_deref(tail(t2), subst)
    if (pairp(ea) and al_equal(head(ea), "eff") and pairp(eb) and al_equal(head(eb), "eff")):
        if al_truthy(xa_gtyp_eff_sub_p(ea, eb)):
            return xa_gtyp_unify_loop_n(rem, subst, n)
        else:
            return cons(None, subst)
    else:
        return xa_gtyp_unify_loop_n(cons(cons(ea, eb), rem), subst, n)

# Unifies an actual vector whose literal slot types are `ls1` (nil when unknown) against the heterogeneous vector
# literal type `t2`, whose recorded slots a tuple check reads as exact claims: equal-length slots pair up, other
# recorded slots fail, and unknown slots pass only when no slot of `t2` makes a definite effect claim
# (`xa-gtyp-eff-cast-bad-p`), binding `t2`'s open variables to `any` like any other unknown actual.
def xa_gtyp_unify_het_slots(ls1, t2, rem, subst, n):
    if (pairp(ls1) and al_equal(xa_list_len(ls1), xa_list_len(nth(2, t2)))):
        return xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(ls1, nth(2, t2), rem), subst, n)
    elif pairp(ls1):
        return cons(None, subst)
    elif al_truthy(xa_gtyp_eff_cast_bad_p(t2, subst)):
        return cons(None, subst)
    else:
        return xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)

# Unifies the recorded literal slot types `ls1` of an actual vector (nil when unknown) against the recorded slots `ls2`
# of an expected `("g" "vec" (E) ls2)` term `t2` (exact per-slot claims a tuple check reads): equal-length slots pair
# up, other recorded slots fail, and unknown slots pass only when no slot makes a claim (`xa-gtyp-claim-bot-p`).
def xa_gtyp_unify_lit_slots(ls1, ls2, t2, rem, subst, n):
    if (pairp(ls1) and al_equal(xa_list_len(ls1), xa_list_len(ls2))):
        return xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(ls1, ls2, rem), subst, n)
    elif pairp(ls1):
        return cons(None, subst)
    elif al_truthy(xa_gtyp_claim_bot_p(ls2, subst)):
        return cons(None, subst)
    else:
        return xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)

# True when the raw term `r` is a bound unification variable whose chain end is rigid (`xa-gtyp-rigid-key-p`).
def xa_gtyp_rigid_raw_p(r, subst):
    return (
        xa_gtyp_rigid_key_p(xa_gtyp_uv_key(nth(1, xa_gtyp_uv_chain_end(r, subst))), subst)
        if (not (subst.get(xa_gtyp_uv_key(nth(1, r))) is None))
        else None
    )

# True when a value of type `a` flowing into a receiver of type `e` would put a value into one of `e`'s bottom slots:
# a `"__err__"` receiver slot met by anything but bottom or an open variable (which binds to it), followed through
# matching constructors, with a function's parameters flowing back the other way. Such a receiver is RIGID (a
# function's parameter, a rigid binding): its body or users assumed the slot empty, so the value must be refused.
# Never inside a bottom-flag probe (`" ?probe"`, `xa-gtyp-probe-body`), whose parameters are bottom by construction.
def xa_gtyp_bot_sink_bad_p(a, e, subst):
    return (
        xa_gtyp_bot_sink_loop([cons(a, e)], subst, 0, None)
        if (subst.get(" ?probe") is None)
        else None
    )

# True when some argument type of `as` would put a value into a bottom slot of the matching receiver type in `es`.
def xa_gtyp_bot_sinks_bad_p(as_, es, subst):
    if ((pairp(as_) is None) or (pairp(es) is None)):
        return None
    elif al_truthy(xa_gtyp_bot_sink_bad_p(head(as_), head(es), subst)):
        return True
    else:
        return xa_gtyp_bot_sinks_bad_p(tail(as_), tail(es), subst)

# Worker of `xa-gtyp-bot-sink-bad-p` over `(source . receiver)` pairs aligned structurally; mismatched shapes stop the
# walk there (the unifier itself decides whether they fit).
def xa_gtyp_bot_sink_loop(stk, subst, n, seen):
    if (stk is None):
        return None
    else:
        ra = head(head(stk))
        re = tail(head(stk))
        mk = (
            (str((nth(1, ra) if pairp(ra) else ra)) + ("|" + str((nth(1, re) if pairp(re) else re))))
            if ((pairp(ra) and al_equal(head(ra), "uv")) or (pairp(re) and al_equal(head(re), "uv")))
            else None
        )
        dup = (al_bool((not (mk is None))) and al_bool((not (xa_sb_has_p(mk, seen) is None))))
        seen_2 = (seen if (mk is None) else xa_avl_put(mk, True, seen))
        a = (None if al_truthy(dup) else xa_gtyp_deref(ra, subst))
        e = ("__ok__" if al_truthy(dup) else xa_gtyp_deref(re, subst))
        rem = tail(stk)
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif al_truthy(dup):
            return xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
        elif al_equal(e, "__err__"):
            if (al_equal(a, "__err__") or (pairp(a) and al_equal(head(a), "uv"))):
                return xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
            else:
                return True
        elif (pairp(e) and
            ((a is None) or (stringp(a) and (not al_equal(a, "nil")) and (not al_equal(a, "__err__")))) and
            al_truthy(xa_gtyp_bot_pos_loop([cons(e, True)], subst, 1, None))):
            return True
        elif ((pairp(a) is None) or (pairp(e) is None)):
            return xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
        elif al_equal(head(e), "?"):
            return xa_gtyp_bot_sink_loop(cons(cons((nth(1, a) if al_equal(head(a), "?") else a), nth(1, e)), rem), subst, (n + 1), seen_2)
        elif ((al_equal(head(a), "g") or al_equal(head(a), "m")) and
            (al_equal(head(e), "g") or al_equal(head(e), "m")) and
            al_equal(nth(1, a), nth(1, e)) and
            al_equal(xa_list_len(nth(2, a)), xa_list_len(nth(2, e)))):
            la = xa_nth_safe(3, a)
            le = xa_nth_safe(3, e)
            r1 = (
                xa_gtyp_push_pairs(la, le, rem)
                if (pairp(la) and pairp(le) and al_equal(xa_list_len(la), xa_list_len(le)))
                else rem
            )
            return xa_gtyp_bot_sink_loop(xa_gtyp_push_g_args(nth(1, a), xa_gtyp_inv_mode(nth(1, a)), nth(2, a), nth(2, e), subst, 0, r1), subst, (n + 1), seen_2)
        elif (al_equal(head(a), "fn") and
            al_equal(head(e), "fn") and
            al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, e)))):
            return xa_gtyp_bot_sink_loop(cons(cons(nth(2, a), nth(2, e)), xa_gtyp_push_pairs(nth(1, e), nth(1, a), rem)), subst, (n + 1), seen_2)
        elif (al_equal(head(a), "values") and
            al_equal(head(e), "values") and
            al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, e)))):
            return xa_gtyp_bot_sink_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, e), rem), subst, (n + 1), seen_2)
        elif (al_truthy(xa_gtyp_vn_p(a)) and al_truthy(xa_gtyp_vn_p(e))):
            return xa_gtyp_bot_sink_loop(cons(cons(nth(2, a), nth(2, e)), rem), subst, (n + 1), seen_2)
        elif (al_equal(head(a), "h") and
            al_equal(head(e), "h") and
            pairp(xa_nth_safe(2, a)) and
            pairp(xa_nth_safe(2, e)) and
            al_equal(xa_list_len(nth(2, a)), xa_list_len(nth(2, e)))):
            return xa_gtyp_bot_sink_loop(xa_gtyp_push_pairs(nth(2, a), nth(2, e), rem), subst, (n + 1), seen_2)
        else:
            return xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)

# Tries to unify actual type `t1` against each member of a closed union until one succeeds, returning
# `(ok . subst)`; failed attempts never leak their bindings because `subst` is persistent, and the shared
# step count `n` bounds the search.
def xa_gtyp_unify_or_some(t1, ms, subst, n):
    if (ms is None):
        return cons(None, subst)
    else:
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        r = xa_gtyp_unify_loop_n([cons(t1, head(ms))], subst, n)
        if al_truthy(head(r)):
            return r
        else:
            return xa_gtyp_unify_or_some(t1, tail(ms), subst, (n + 1))

# Checks that every member of an actual closed union is accepted by some member of the expected union.
def xa_gtyp_unify_or_all(ss, ms, subst, n):
    if (ss is None):
        return cons(True, subst)
    else:
        r = xa_gtyp_unify_or_some(head(ss), ms, subst, n)
        if al_truthy(head(r)):
            return xa_gtyp_unify_or_all(tail(ss), ms, tail(r), (n + 1))
        else:
            return cons(None, subst)

# Upcasts a closed union to one non-union expected type: sound only when every member satisfies it.
def xa_gtyp_unify_or_every(ss, tk, subst, n):
    if (ss is None):
        return cons(True, subst)
    else:
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        r = xa_gtyp_unify_loop_n([cons(head(ss), tk)], subst, n)
        if al_truthy(head(r)):
            return xa_gtyp_unify_or_every(tail(ss), tk, tail(r), (n + 1))
        else:
            return cons(None, subst)

# Tests whether every member of `as` also appears in `bs` (closed unions compare as member sets, so
# source order never matters).
def xa_gtyp_or_subset_p(as_, bs):
    if (as_ is None):
        return True
    elif al_truthy(xa_gtyp_or_member_p(head(as_), bs)):
        return xa_gtyp_or_subset_p(tail(as_), bs)
    else:
        return None

# Set equality of two closed-union member lists.
def xa_gtyp_or_set_eq_p(as_, bs):
    return (xa_gtyp_or_subset_p(as_, bs) if al_equal(xa_list_len(as_), xa_list_len(bs)) else None)

# Tests for an unbound unification variable left by `xa-gtyp-deref`: inference may still bind it to any
# type, a closed union included.
def xa_gtyp_open_uv_p(d):
    return (pairp(d) and al_equal(head(d), "uv"))

# Initial `(subst . next-uid)` state for one generic-checker run in module table `st0` (the uid starts at `w` under a
# sandbox work budget `wlim`, else at 1). `subst` starts out holding `st0` itself under `" ?st0"`, so unifier guards
# (`xa-gtyp-eff-opaque-p`) can resolve nominal struct/ADT field types without extra threading, plus the nominal
# effect-claim table (`" ?eclaims"`) and the type parameters a generic re-check marks (`" ?efftp"`), both read by
# `xa-gtyp-eff-claim-p`. Unification variable ids are fixnums, so the string keys never meet a binding.
def xa_gtyp_init_dyn(st0, wlim, w):
    gid = (1 if (wlim is None) else w)
    if (st0 is None):
        return cons(None, gid)
    else:
        cl = xa_sb_get_val(" ?eclaims", st0)
        tv = xa_sb_get_val(" ?tvar", st0)
        mk = xa_sb_get_val(" ?efftp", st0)
        ec = xa_sb_get_val(" ?effcov", st0)
        s1 = xa_avl_put(" ?st0", st0, None)
        s2 = (s1 if (cl is None) else xa_avl_put(" ?eclaims", cl, s1))
        s3 = (s2 if (tv is None) else xa_avl_put(" ?tvar", tv, s2))
        s4 = (s3 if (ec is None) else xa_avl_put(" ?effcov", ec, s3))
        return cons((s4 if (mk is None) else xa_avl_put(" ?efftp", mk, s4)), gid)

# True when the substitution `subst` of a generic-checker run (`xa-gtyp-init-dyn`) belongs to a `--strict-types`
# compile (`" ?strict_tc"` in the module table it holds under `" ?st0"`).
def xa_gtyp_subst_strict_p(subst):
    st0 = xa_sb_get_val(" ?st0", subst)
    return (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?strict_tc", st0) is None))))

# True when string atom `s` is a known scalar or bare container name carrying no hidden effect parameter or
# function type (`"fn"` and `"__het__"` are excluded, and unknown atoms fail closed).
def xa_gtyp_eff_opaque_atom_ok_p(s):
    return al_or(
        xa_str_in(s, "i64", "f64", "f32", "i32", "u8", "bool", "str", "sym", "nil", "slice", "pid"),
        lambda: al_or(
            xa_str_in(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec"),
            lambda: xa_str_in(s, "vec", "list", "pvec", "map", "pair", "tuple", "future", "__err__")
        )
    )

# Builtin generic container constructors whose type arguments alone determine effect opacity.
def xa_gtyp_eff_opaque_builtin_g_p(nm):
    return xa_str_in(nm, "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future")

# True when a nominal type's formal parameter list `tps` declares any effect parameter (leading `!`).
def xa_gtyp_tparams_has_eff_p(tps):
    if (tps is None):
        return None
    elif (stringp(head(tps)) and (al_len(head(tps)) > 0) and al_equal(al_at(head(tps), 0), 33)):
        return True
    else:
        return xa_gtyp_tparams_has_eff_p(tail(tps))

# Maps every non-effect formal type parameter in `tps` to the effect-free scalar `"i64"` so expanding a generic
# nominal type's body checks only concrete types introduced by its declaration (its actual type arguments are
# checked directly on the worklist).
def xa_gtyp_eff_opaque_tmap(tps, acc):
    if (tps is None):
        return acc
    else:
        return xa_gtyp_eff_opaque_tmap(tail(tps), xa_avl_put(head(tps), "i64", acc))

# Resolves nominal struct/ADT `nm` through `st0`'s `" ?typmeta:"` table for `xa-gtyp-eff-opaque-p`, skipping
# already-visited names (`seen`) to terminate on recursive declarations, failing closed on missing metadata,
# effect-parameterized headers, or unapplied generics, and returning `(opaque . (rem . seen))`.
def xa_gtyp_eff_opaque_nom_expand(nm, targs, has_args, rem, st0, seen):
    if al_truthy(xa_sb_has_p(nm, seen)):
        return cons(None, cons(rem, seen))
    else:
        tm = (None if (st0 is None) else xa_sb_get_val((" ?typmeta:" + nm), st0))
        if (tm is None):
            return cons(True, None)
        elif ((has_args is None) and (nth(0, tm) > 0)):
            return cons(True, None)
        elif al_truthy(xa_gtyp_tparams_has_eff_p(nth(1, tm))):
            return cons(True, None)
        elif (al_truthy(has_args) and (xa_list_len(targs) < nth(0, tm))):
            return cons(True, None)
        else:
            tmap = (xa_gtyp_eff_opaque_tmap(nth(1, tm), None) if al_truthy(has_args) else None)
            rawts = (xa_data_vars_raw_types(nth(2, tm), None) if al_truthy(nth(3, tm)) else nth(2, tm))
            ftys = xa_gtyp_raw_list(rawts, tmap, st0, None)
            seen1 = xa_sb_put(nm, True, seen)
            return cons(None, cons(xa_rev_prepend(ftys, rem), seen1))

# Explicit-stack structural test whether a type term may carry an effect that runtime guards cannot see: a
# function type (bare `"fn"` or `("fn" ...)`), an effect argument (`(Router !io)` and `(Router !pure)` share one
# runtime layout), a type/unification variable, or a nominal `struct`/`data` type whose declared fields/payloads
# transitively reach one (resolved via `st0` with cycle detection `seen`). Walks type-AST constructors explicitly
# (never raw cons tails) and fails closed on unknown forms or budget exhaustion, so closed-union checking stays
# member-order-independent and blocks monomorphic struct/ADT wrappers holding effect-parameterized values.
def xa_gtyp_eff_opaque_p(stk, subst, st0, seen, n):
    if (stk is None):
        return None
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif (t0 is None):
            return xa_gtyp_eff_opaque_p(rem, subst, st0, seen, (n + 1))
        elif stringp(t0):
            if al_truthy(xa_gtyp_eff_opaque_atom_ok_p(t0)):
                return xa_gtyp_eff_opaque_p(rem, subst, st0, seen, (n + 1))
            elif al_truthy(xa_typ_is_struct_p(t0)):
                er = xa_gtyp_eff_opaque_nom_expand(al_sub(t0, 7, al_len(t0)), None, None, rem, st0, seen)
                if al_truthy(head(er)):
                    return True
                else:
                    return xa_gtyp_eff_opaque_p(head(tail(er)), subst, st0, tail(tail(er)), (n + 1))
            else:
                return True
        elif (pairp(t0) is None):
            return True
        elif al_truthy(xa_str_in(head(t0), "eff", "tp", "uv", "fn", "poly")):
            return True
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            nm = nth(1, t0)
            targs = nth(2, t0)
            lits = xa_nth_safe(3, t0)
            s1 = xa_rev_prepend(targs, (xa_rev_prepend(lits, rem) if pairp(lits) else rem))
            if al_truthy(xa_gtyp_eff_opaque_builtin_g_p(nm)):
                return xa_gtyp_eff_opaque_p(s1, subst, st0, seen, (n + 1))
            else:
                er = xa_gtyp_eff_opaque_nom_expand(nm, targs, True, s1, st0, seen)
                if al_truthy(head(er)):
                    return True
                else:
                    return xa_gtyp_eff_opaque_p(head(tail(er)), subst, st0, tail(tail(er)), (n + 1))
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            if pairp(lits):
                return xa_gtyp_eff_opaque_p(xa_rev_prepend(lits, rem), subst, st0, seen, (n + 1))
            else:
                return True
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_eff_opaque_p(xa_rev_prepend(nth(1, t0), rem), subst, st0, seen, (n + 1))
        elif al_equal(head(t0), "?"):
            return xa_gtyp_eff_opaque_p(cons(nth(1, t0), rem), subst, st0, seen, (n + 1))
        elif al_equal(head(t0), "u"):
            return xa_gtyp_eff_opaque_p(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, st0, seen, (n + 1))
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_eff_opaque_p(cons(nth(2, t0), rem), subst, st0, seen, (n + 1))
        else:
            return True

# Gradual `any` (the unifier's `nil`) or an earlier `__err__` against a closed union in a container argument: `any`
# is consistent with every type, a union included, exactly as `(pair sym i64)` meets `(pair sym any)`, unless the
# union holds an effect-opaque member (`xa-gtyp-eff-opaque-p`), which keeps the closed-union guard.
def xa_gtyp_gradual_union_ok_p(da, db, subst):
    st0 = xa_sb_get_val(" ?st0", subst)
    if (((da is None) or al_equal(da, "__err__")) and al_truthy(xa_gtyp_or_p(db))):
        return al_bool((xa_gtyp_eff_opaque_p([db], subst, st0, None, 0) is None))
    elif (((db is None) or al_equal(db, "__err__")) and al_truthy(xa_gtyp_or_p(da))):
        return al_bool((xa_gtyp_eff_opaque_p([da], subst, st0, None, 0) is None))
    else:
        return None

# Invariance guard for a container's type argument: a closed union may only meet an identical union
# there, because `(map (or i64 str) V)` and `(map i64 V)` must stay distinct types. An open type variable
# is the exception: `(get m 1)` instantiates `(map K V)`, and binding `K` to the union itself keeps both
# sides identical, so union-keyed containers reach every generic builtin and user generic. Gradual `any`
# meets an effect-free union in either direction (`xa-gtyp-gradual-union-ok-p`).
def xa_gtyp_inv_arg_ok_p(a, b, subst):
    da = xa_gtyp_deref(a, subst)
    db = xa_gtyp_deref(b, subst)
    if (al_truthy(xa_gtyp_open_uv_p(da)) or al_truthy(xa_gtyp_open_uv_p(db))):
        return True
    elif al_truthy(xa_gtyp_gradual_union_ok_p(da, db, subst)):
        return True
    elif (al_truthy(xa_gtyp_or_p(da)) and al_truthy(xa_gtyp_or_p(db))):
        return xa_gtyp_or_set_eq_p(nth(1, da), nth(1, db))
    elif al_truthy(xa_gtyp_or_p(da)):
        return None
    elif al_truthy(xa_gtyp_or_p(db)):
        return None
    else:
        return True

# Element-position guard for the covariant containers `(list T)`, `(vec T)`, `(pvec T)` and `(map K V)` values:
# a narrower actual element may flow into a wider closed union or a nullable `(? T)` whose inner type accepts it,
# an open type variable binds to an actual union element, and an effect-free union element also flows into gradual
# `any` (`xa-gtyp-gradual-union-ok-p`), while narrowing into a smaller union or concrete non-union element stays rejected.
def xa_gtyp_cov_arg_ok_p(a, b, subst):
    da = xa_gtyp_deref(a, subst)
    db = xa_gtyp_deref(b, subst)
    if al_truthy(xa_gtyp_gradual_union_ok_p(da, db, subst)):
        return True
    elif (pairp(db) and al_equal(head(db), "?")):
        return xa_gtyp_cov_arg_ok_p(da, nth(1, db), subst)
    elif (al_truthy(xa_gtyp_or_p(da)) and al_truthy(xa_gtyp_or_p(db))):
        return xa_gtyp_or_subset_p(nth(1, da), nth(1, db))
    elif (al_truthy(xa_gtyp_or_p(da)) and (xa_gtyp_open_uv_p(db) is None)):
        return None
    else:
        return True

# Order-insensitive equality of two optional effect terms (`nil` or `("eff" mask evars)`), used by invariant
# container comparison (`(pid ...)`) so `(!e1 !e2)` and `(!e2 !e1)` denote the same effect set.
def xa_gtyp_eff_eq_p(e1, e2):
    if ((e1 is None) and (e2 is None)):
        return True
    elif ((e1 is None) or (e2 is None)):
        return None
    else:
        return (xa_gtyp_eff_sub_p(e2, e1) if al_truthy(xa_gtyp_eff_sub_p(e1, e2)) else None)

# Explicit-stack structural equality for invariant container arguments: `(pid M)` admits exactly one `M`,
# so every compound (`(? T)`, `(fn ...)` with its effects, `(tuple ...)`, `(vec ...)`, `(pair ...)`,
# `(list ...)`, `(map ...)`, `(or ...)`, `(pid ...)`, `(future ...)`, structs and ADTs) is compared
# recursively instead of unifying with a wider or nullable partner. Gradual `any`, `__err__` and unbound
# `("uv" ...)` slots stay open so inference can still bind them.
def xa_gtyp_inv_eq_loop(stk, subst):
    if (stk is None):
        return True
    else:
        pr = head(stk)
        rem = tail(stk)
        a = xa_gtyp_deref(head(pr), subst)
        b = xa_gtyp_deref(tail(pr), subst)
        if ((a is None) or (b is None)):
            return xa_gtyp_inv_eq_loop(rem, subst)
        elif (al_equal(a, "__err__") or al_equal(b, "__err__")):
            return xa_gtyp_inv_eq_loop(rem, subst)
        elif ((pairp(a) and al_equal(head(a), "uv")) or (pairp(b) and al_equal(head(b), "uv"))):
            return xa_gtyp_inv_eq_loop(rem, subst)
        elif (stringp(a) and stringp(b)):
            if al_equal(a, b):
                return xa_gtyp_inv_eq_loop(rem, subst)
            else:
                return None
        elif ((pairp(a) is None) or (pairp(b) is None)):
            if al_equal(a, b):
                return xa_gtyp_inv_eq_loop(rem, subst)
            else:
                return None
        elif (al_equal(head(a), head(b)) is None):
            return None
        elif al_truthy(xa_gtyp_or_p(a)):
            if (al_truthy(xa_gtyp_or_p(b)) and al_truthy(xa_gtyp_or_set_eq_p(nth(1, a), nth(1, b)))):
                return xa_gtyp_inv_eq_loop(rem, subst)
            else:
                return None
        elif al_equal(head(a), "?"):
            return xa_gtyp_inv_eq_loop(cons(cons(nth(1, a), nth(1, b)), rem), subst)
        elif al_equal(head(a), "u"):
            return xa_gtyp_inv_eq_loop(cons(cons(nth(1, a), nth(1, b)), cons(cons(nth(2, a), nth(2, b)), rem)), subst)
        elif al_equal(head(a), "tp"):
            if al_equal(nth(1, a), nth(1, b)):
                return xa_gtyp_inv_eq_loop(rem, subst)
            else:
                return None
        elif al_equal(head(a), "eff"):
            if al_truthy(xa_gtyp_eff_eq_p(a, b)):
                return xa_gtyp_inv_eq_loop(rem, subst)
            else:
                return None
        elif al_equal(head(a), "fn"):
            if (al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, b))) and
                al_truthy(xa_gtyp_eff_eq_p(xa_gtyp_fn_eff(a), xa_gtyp_fn_eff(b)))):
                return xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, b), cons(cons(nth(2, a), nth(2, b)), rem)), subst)
            else:
                return None
        elif al_equal(head(a), "values"):
            if al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, b))):
                return xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, b), rem), subst)
            else:
                return None
        elif al_equal(head(a), "vn"):
            if (al_equal(nth(1, a), nth(1, b)) and al_equal(nth(3, a), nth(3, b))):
                return xa_gtyp_inv_eq_loop(cons(cons(nth(2, a), nth(2, b)), rem), subst)
            else:
                return None
        elif (al_equal(head(a), "g") or al_equal(head(a), "m")):
            if (al_equal(nth(1, a), nth(1, b)) and al_equal(xa_list_len(nth(2, a)), xa_list_len(nth(2, b)))):
                return xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(2, a), nth(2, b), rem), subst)
            else:
                return None
        elif al_equal(a, b):
            return xa_gtyp_inv_eq_loop(rem, subst)
        else:
            return None

# True when `tps` declares at least one effect parameter (a `"!e"` entry).
def xa_gtyp_has_effparam_p(tps):
    if (pairp(tps) is None):
        return None
    elif (stringp(head(tps)) and (al_len(head(tps)) > 1) and al_num_eq(al_at(head(tps), 0), 33)):
        return True
    else:
        return xa_gtyp_has_effparam_p(tail(tps))

# `(name tps raw-field-types)` for every user nominal in `st0` declaring an effect parameter, an ADT's
# variant field types flattened, forming the input of the variance fixpoint.
def xa_gtyp_effvar_decls(keys, st0, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        if (stringp(k) and (al_len(k) > 10) and al_truthy(string_eq_at(k, 0, " ?typmeta:"))):
            tm = st0.get(k)
            return xa_gtyp_effvar_decls(tail(keys), st0, (
                cons(
                    [
                        al_sub(k, 10, al_len(k)),
                        nth(1, tm),
                        (xa_data_vars_raw_types(nth(2, tm), None) if al_truthy(xa_nth_safe(3, tm)) else nth(2, tm))
                    ],
                    acc
                )
                if al_truthy(xa_gtyp_has_effparam_p(nth(1, tm)))
                else acc
            ))
        else:
            return xa_gtyp_effvar_decls(tail(keys), st0, acc)

# Flips the polarity of a stored function's parameter position; an invariant position stays invariant.
def xa_gtyp_ev_flip(pol):
    if al_eq(pol, sym("pos")):
        return sym("neg")
    elif al_eq(pol, sym("neg")):
        return sym("pos")
    else:
        return sym("inv")

# Pushes every member of `xs` onto the variance walk stack at polarity `pol`.
def xa_gtyp_ev_push(xs, pol, rem):
    if (pairp(xs) is None):
        return rem
    else:
        return xa_gtyp_ev_push(tail(xs), pol, cons(cons(head(xs), pol), rem))

# Pushes a nominal application's type arguments at the polarity its own variance entry allows: a covariant
# effect slot keeps `pol`, every other slot is invariant.
def xa_gtyp_ev_push_nom(args, flags, pol, rem):
    if (pairp(args) is None):
        return rem
    else:
        return xa_gtyp_ev_push_nom(tail(args), (tail(flags) if pairp(flags) else None), pol, cons(cons(head(args), (pol if (pairp(flags) and al_truthy(head(flags))) else sym("inv"))), rem))

# Explicit-stack walk of one declaration's raw field types collecting, into AVL set `bad`, every effect
# parameter occurring at a non-covariant position.
def xa_gtyp_ev_scan(stk, tbl, bad, n):
    if (stk is None):
        return bad
    else:
        _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()))
        it = head(stk)
        x = head(it)
        pol = tail(it)
        rem = tail(stk)
        n1 = (n + 1)
        if symbolp(x):
            sy = ("" if (x is None) else string_downcase(str(x)))
            return xa_gtyp_ev_scan(rem, tbl, (
                xa_sb_put(sy, True, bad)
                if ((al_len(sy) > 1) and al_num_eq(al_at(sy, 0), 33) and (al_eq(pol, sym("pos")) is None))
                else bad
            ), n1)
        elif ((pairp(x) is None) or (xa_proper_list_p(x) is None)):
            return xa_gtyp_ev_scan(rem, tbl, bad, n1)
        elif al_truthy(xa_eff_list_targ_p(x)):
            return xa_gtyp_ev_scan(xa_gtyp_ev_push(x, pol, rem), tbl, bad, n1)
        elif (symbolp(head(x)) is None):
            return xa_gtyp_ev_scan(xa_gtyp_ev_push(x, sym("inv"), rem), tbl, bad, n1)
        else:
            hs = string_downcase(str(head(x)))
            hit = xa_avl_get(string_downcase(str(head(x))), tbl)
            if al_equal(hs, "fn"):
                ps = xa_nth_safe(1, x)
                return xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(tail(x)), pol, (xa_gtyp_ev_push(ps, xa_gtyp_ev_flip(pol), rem) if al_truthy(xa_proper_list_p(ps)) else rem)), tbl, bad, n1)
            elif al_truthy(xa_str_in(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "future")):
                return xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(x), pol, rem), tbl, bad, n1)
            elif al_equal(hs, "map"):
                return xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(tail(x)), pol, xa_gtyp_ev_push([xa_nth_safe(1, x)], sym("inv"), rem)), tbl, bad, n1)
            elif (not (hit is None)):
                return xa_gtyp_ev_scan(xa_gtyp_ev_push_nom(tail(x), tail(hit), pol, rem), tbl, bad, n1)
            else:
                return xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(x), sym("inv"), rem), tbl, bad, n1)

# Variance flags for one declaration: an effect parameter is covariant (`t`) unless `bad` holds its name,
# and every value type parameter stays invariant (`nil`).
def xa_gtyp_ev_flags(tps, bad, acc):
    if (pairp(tps) is None):
        return reverse(acc)
    else:
        return xa_gtyp_ev_flags(tail(tps), bad, cons(
            (
                stringp(head(tps)) and
                (
                    al_bool((al_len(head(tps)) > 1)) and
                    (
                        al_bool(al_num_eq(al_at(head(tps), 0), 33)) and
                        al_bool((xa_sb_has_p(string_downcase(head(tps)), bad) is None))
                    )
                )
            ),
            acc
        ))

# One fixpoint pass rescanning every declaration under the current table; returns `(changed . tbl)`.
def xa_gtyp_ev_pass(decls, tbl, changed):
    if (decls is None):
        return cons(changed, tbl)
    else:
        d = head(decls)
        nm = nth(0, d)
        nf = xa_gtyp_ev_flags(nth(1, d), xa_gtyp_ev_scan(xa_gtyp_ev_push(nth(2, d), sym("pos"), None), tbl, None, 0), None)
        old = xa_avl_get(nm, tbl)
        if al_equal(tail(old), nf):
            return xa_gtyp_ev_pass(tail(decls), tbl, changed)
        else:
            return xa_gtyp_ev_pass(tail(decls), xa_avl_put(nm, nf, tbl), True)

# Greatest fixpoint of the variance table: each changing pass demotes at least one covariant effect parameter, so `rounds`
# (one per declared effect parameter, plus the confirming pass) suffices; an exhausted budget fails closed with an empty, all-invariant table.
def xa_gtyp_ev_fix(decls, tbl, rounds):
    if (rounds <= 0):
        return None
    else:
        r = xa_gtyp_ev_pass(decls, tbl, None)
        if al_truthy(head(r)):
            return xa_gtyp_ev_fix(decls, tail(r), al_wrap((rounds - 1)))
        else:
            return tail(r)

# Seeds every declaration's effect parameters as covariant before the fixpoint demotes them.
def xa_gtyp_ev_seed(decls, tbl):
    if (decls is None):
        return tbl
    else:
        return xa_gtyp_ev_seed(tail(decls), xa_avl_put(nth(0, head(decls)), xa_gtyp_ev_flags(nth(1, head(decls)), None, None), tbl))

# Effect-parameter variance table for every user nominal in `st0`, keyed by the lowercase declaration name
# and holding one flag per declared type parameter (`t` marks a covariant effect parameter).
def xa_gtyp_effvar_tbl(keys, st0):
    if (st0 is None):
        return None
    else:
        decls = xa_gtyp_effvar_decls(keys, st0, None)
        if (decls is None):
            return None
        else:
            return xa_gtyp_ev_fix(decls, xa_gtyp_ev_seed(decls, None), (xa_gtyp_ev_nparams(decls, 0) + 1))

# True when type-argument position `idx` of user nominal `nm` is an effect parameter proven covariant, so a
# narrower effect set may flow into it and two branches may union there.
def xa_gtyp_eff_cov_at_p(nm, idx, subst):
    tbl = xa_sb_get_val(" ?effcov", subst)
    if (tbl is None):
        return None
    else:
        hit = xa_avl_get(nm, tbl)
        return (al_bool((not (hit is None))) and al_bool((not (xa_nth_safe(idx, tail(hit)) is None))))

# Replaces each covariant effect argument of nominal `name` with the union of both branches' effects, so the
# element-wise branch join widens `(Route !pure)` and `(Route !io)` to `(Route !io)`; every other position
# keeps the value from `xs`.
def xa_gtyp_join_ev_args(name, xs, ys, idx, subst, acc):
    if ((xs is None) or (ys is None)):
        return reverse(acc)
    else:
        da = xa_gtyp_deref(head(xs), subst)
        db = xa_gtyp_deref(head(ys), subst)
        return xa_gtyp_join_ev_args(name, tail(xs), tail(ys), (idx + 1), subst, cons(
            (
                xa_gtyp_join_eff(da, db)
                if (al_truthy(xa_gtyp_eff_cov_at_p(name, idx, subst)) and
                    pairp(da) and
                    al_equal(head(da), "eff") and
                    pairp(db) and
                    al_equal(head(db), "eff"))
                else head(xs)
            ),
            acc
        ))

# Variance of a container's type arguments: `strict` structural equality for `(pid M)` message protocols,
# `cov` for immutable `list`/`vec`/`pvec` elements, and the closed-union guard for every other container.
def xa_gtyp_inv_mode(name):
    if al_equal(name, "pid"):
        return sym("strict")
    elif (al_equal(name, "list") or al_equal(name, "vec") or al_equal(name, "pvec")):
        return sym("cov")
    else:
        return sym("inv")

# Variance mode of one type-argument position: `pid` `'strict`, immutable `list`/`vec`/`pvec` and a `map` value
# `'cov`, every other builtin `'inv` (read like `'strict` by `xa-gtyp-claim-any-args-bad-p`), a user generic its
# `" ?tvar"` variance.
def xa_gtyp_inv_mode_at(name, mode, idx, subst):
    if al_equal(name, "pid"):
        return sym("strict")
    elif al_truthy(xa_str_in(name, "list", "vec", "pvec")):
        return sym("cov")
    elif al_equal(name, "map"):
        if al_equal(idx, 1):
            return sym("cov")
        else:
            return sym("inv")
    elif al_truthy(xa_str_in(name, "pair", "tuple", "future")):
        return sym("inv")
    else:
        tvtbl = (None if (subst is None) else xa_sb_get_val(" ?tvar", subst))
        if (tvtbl is None):
            return mode
        else:
            vs = xa_sb_get_val(name, tvtbl)
            if (vs is None):
                return mode
            else:
                v = xa_nth_safe(idx, vs)
                if al_eq(v, sym("inv")):
                    return sym("strict")
                elif al_eq(v, sym("contra")):
                    return sym("contra")
                elif al_eq(v, sym("cov")):
                    return sym("cov")
                elif al_eq(v, sym("none")):
                    return sym("inv")
                else:
                    return sym("strict")

# Applies the variance `mode` to one container or nominal type-argument position.
def xa_gtyp_inv_arg_mode_ok_p(mode, a, b, subst):
    if al_eq(mode, sym("strict")):
        return xa_gtyp_inv_eq_loop([cons(a, b)], subst)
    elif al_eq(mode, sym("contra")):
        return xa_gtyp_cov_arg_ok_p(b, a, subst)
    elif al_eq(mode, sym("cov")):
        return xa_gtyp_cov_arg_ok_p(a, b, subst)
    else:
        return xa_gtyp_inv_arg_ok_p(a, b, subst)

# Applies the container or nominal's per-position variance across two parallel type-argument lists.
def xa_gtyp_inv_args_ok_p(name, mode, as_, bs, subst, idx):
    if ((as_ is None) or (bs is None)):
        return True
    elif al_truthy(xa_gtyp_inv_arg_mode_ok_p(xa_gtyp_inv_mode_at(name, mode, idx, subst), head(as_), head(bs), subst)):
        return xa_gtyp_inv_args_ok_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))
    else:
        return None

# Tail-recursively pushes unification pairs for two matching `("g"/"m" name args)` applications honoring
# per-position variance: `'cov`/`'inv` push `(a . b)`, `'contra` pushes `(b . a)`, and `'strict` pushes
# both `(a . b)` and `(b . a)` so invariant positions also reject effect-claiming casts to `any`. Nominal
# `("eff" ...)` arguments keep `(a . b)` because `xa-gtyp-unify-loop-n` already enforces exact effect equality
# while allowing generated struct constructors (`(Sink any)` -> `(Sink !e)`) to typecheck.
def xa_gtyp_push_g_args(name, mode, as_, bs, subst, idx, rem):
    if ((as_ is None) or (bs is None)):
        return rem
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        a = head(as_)
        b = head(bs)
        ad = xa_gtyp_deref(a, subst)
        bd = xa_gtyp_deref(b, subst)
        effp = ((pairp(ad) and al_equal(head(ad), "eff")) or (pairp(bd) and al_equal(head(bd), "eff")))
        rem1 = ((
            cons(cons(sym("xa-gtyp-eff-cov"), cons(a, b)), rem)
            if al_truthy(xa_gtyp_eff_cov_at_p(name, idx, subst))
            else cons(cons(a, b), rem)
        ) if al_truthy(effp) else (cons(cons(a, b), cons(cons(b, a), rem)) if al_eq(m, sym("strict")) else (cons(cons(b, a), rem) if al_eq(m, sym("contra")) else cons(cons(a, b), rem))))
        return xa_gtyp_push_g_args(name, mode, tail(as_), tail(bs), subst, (idx + 1), rem1)

# True when any position of `name` requires a post-unification variance re-check (`'strict` always, because
# `xa-gtyp-inv-eq-loop` skips nested open variables; `'inv`/`'contra` when either top-level argument is open).
def xa_gtyp_needs_recheck_p(name, mode, as_, bs, subst, idx):
    if ((as_ is None) or (bs is None)):
        return None
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        if al_eq(m, sym("strict")):
            return True
        elif ((al_eq(m, sym("inv")) or al_eq(m, sym("contra"))) and
            (al_truthy(xa_gtyp_open_uv_p(xa_gtyp_deref(head(as_), subst))) or
                al_truthy(xa_gtyp_open_uv_p(xa_gtyp_deref(head(bs), subst))))):
            return True
        else:
            return xa_gtyp_needs_recheck_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))

# Queues a re-check of an invariant or contravariant container/nominal's arguments under the live substitution,
# below the argument pairs so it runs after them.
def xa_gtyp_inv_recheck_push(name, mode, as_, bs, subst, rem):
    if al_truthy(xa_gtyp_needs_recheck_p(name, mode, as_, bs, subst, 0)):
        return cons(cons(sym("xa-gtyp-inv-recheck"), [name, mode, as_, bs]), rem)
    else:
        return rem

# Tests whether any type in `ts` dereferences to an unbound unification variable.
def xa_gtyp_any_open_uv_p(ts, subst):
    if (ts is None):
        return None
    elif al_truthy(xa_gtyp_open_uv_p(xa_gtyp_deref(head(ts), subst))):
        return True
    else:
        return xa_gtyp_any_open_uv_p(tail(ts), subst)

# True when any invariant (`'strict`) or contravariant (`'contra`) argument position of two same-head generic
# applications disagrees structurally (or pairs gradual `any` with an effect-claiming type), excluding nominal
# `("eff" ...)` arguments so `xa-gtyp-join-eval` keeps raising the direct invariant-effect error on them.
def xa_gtyp_args_split_p(name, mode, as_, bs, subst, idx):
    if ((as_ is None) or (bs is None)):
        return None
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        a = xa_gtyp_deref(head(as_), subst)
        b = xa_gtyp_deref(head(bs), subst)
        effp = (pairp(a) and (al_equal(head(a), "eff") and (pairp(b) and al_equal(head(b), "eff"))))
        if ((al_eq(m, sym("strict")) or al_eq(m, sym("contra"))) and
            (effp is None) and
            ((xa_gtyp_inv_eq_loop([cons(a, b)], subst) is None) or
                al_truthy(xa_gtyp_any_claim_pair_bad_p([cons(a, b)], subst, 0)))):
            return True
        else:
            return xa_gtyp_args_split_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))

# True when a join meets two same-head `(pid M)` or invariant/contravariant user generic values whose
# invariant/contravariant arguments differ. An element-wise join would widen a protocol or sink input, so
# branch and container joins keep both as the closed union `(or d1 d2)` instead.
def xa_gtyp_pid_split_p(d1, d2, subst):
    return (
        (
            (
                (
                    (
                        (
                            xa_gtyp_args_split_p(nth(1, d1), xa_gtyp_inv_mode(nth(1, d1)), nth(2, d1), nth(2, d2), subst, 0)
                            if al_equal(xa_list_len(nth(2, d1)), xa_list_len(nth(2, d2)))
                            else None
                        )
                        if al_equal(nth(1, d1), nth(1, d2))
                        else None
                    )
                    if al_equal(head(d2), "g")
                    else None
                )
                if al_equal(head(d1), "g")
                else None
            )
            if pairp(d2)
            else None
        )
        if pairp(d1)
        else None
    )

# Unifies two generic type terms (`t1` actual against `t2` expected) against `(subst . next-uid)` and returns `(ok . updated-dyn)`;
# an unknown actual fails only against a positively claiming expected type, an unknown expected type only against a negatively claiming actual, and an unknown actual binds the open expected variables to `any`.
def xa_gtyp_unify_one(t1, t2, dyn):
    if ((t1 is None) and al_truthy(xa_gtyp_eff_cast_bad_p(t2, xa_gtyp_absorb_unk_deep(t2, head(dyn))))):
        return cons(None, dyn)
    elif (t1 is None):
        return cons(True, cons(xa_gtyp_absorb_unk_deep(t2, head(dyn)), tail(dyn)))
    elif ((t2 is None) and al_truthy(xa_gtyp_eff_claim_neg_p(t1, head(dyn)))):
        return cons(None, dyn)
    elif ((t2 is None) or
        al_equal(t1, "__err__") or
        al_equal(t2, "__err__") or
        (stringp(t1) and al_equal(t1, t2))):
        return cons(True, dyn)
    else:
        res = xa_gtyp_unify_loop([cons(t1, t2)], head(dyn))
        return cons(head(res), cons(tail(res), tail(dyn)))

# Directionally checks that actual type `ta` satisfies expected type `tk`: allows a `vecp`-refined rigid
# parameter `("tp" a "vec")` to upcast to `"vec"`, `(vec any)`, or `(? vec)` without unifying in reverse.
def xa_gtyp_compat_one(ta, tk, dyn):
    subst = head(dyn)
    da = xa_gtyp_deref(ta, subst)
    dk = xa_gtyp_deref(tk, subst)
    dk0 = (xa_gtyp_deref(nth(1, dk), subst) if (pairp(dk) and al_equal(head(dk), "?")) else dk)
    if (al_truthy(xa_gtyp_vec_tp_p(da)) and al_truthy(xa_gtyp_vec_any_p(dk0, subst))):
        return cons(True, dyn)
    else:
        return xa_gtyp_unify_one(ta, tk, dyn)

# Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0` as written (bound
# unification variables are not followed), visiting at most 4x `xa-gtyp-size-lim` cons cells (past that, `t`).
def xa_gtyp_lit_bot_p(t0):
    return xa_gtyp_lit_bot_loop([t0], 0)

# Worker of `xa-gtyp-lit-bot-p` walking every cons cell of the pending terms `stk`.
def xa_gtyp_lit_bot_loop(stk, n):
    if (stk is None):
        return None
    elif (n > (4 * xa_gtyp_size_lim())):
        return True
    elif pairp(head(stk)):
        return xa_gtyp_lit_bot_loop(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1))
    elif al_equal(head(stk), "__err__"):
        return True
    else:
        return xa_gtyp_lit_bot_loop(tail(stk), (n + 1))

# Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0`, also inside the
# bindings `subst` gives its unification variables (bounded like `xa-gtyp-lit-bot-p`).
def xa_gtyp_has_bot_p(t0, subst):
    return xa_gtyp_has_bot_loop([t0], subst, 0, None)

# Worker of `xa-gtyp-has-bot-p`; a bound `("uv" id)` cell also queues the binding it dereferences to, once per variable
# (`seen`), so a binding shared through an exponential DAG of variables is walked a single time.
def xa_gtyp_has_bot_loop(stk, subst, n, seen):
    if (stk is None):
        return None
    elif (n > (4 * xa_gtyp_size_lim())):
        return True
    elif pairp(head(stk)):
        x = head(stk)
        s1 = cons(head(x), cons(tail(x), tail(stk)))
        uvp = (al_equal(head(x), "uv") and pairp(tail(x)))
        key = (xa_gtyp_uv_key(nth(1, x)) if al_truthy(uvp) else None)
        if (al_truthy(uvp) and (not (xa_sb_has_p(key, seen) is None))):
            return xa_gtyp_has_bot_loop(tail(stk), subst, (n + 1), seen)
        elif al_truthy(uvp):
            d = xa_gtyp_deref(x, subst)
            return xa_gtyp_has_bot_loop((tail(stk) if (pairp(d) and al_equal(head(d), "uv")) else cons(d, tail(stk))), subst, (n + 1), xa_avl_put(key, True, seen))
        else:
            return xa_gtyp_has_bot_loop(s1, subst, (n + 1), seen)
    elif al_equal(head(stk), "__err__"):
        return True
    else:
        return xa_gtyp_has_bot_loop(tail(stk), subst, (n + 1), seen)

# Bottom-filling retention for a check that accepted actual `a` into the expected or accumulated type `e`. The unifier
# lets a bottom slot (`"__err__"`: a phantom `None` payload, a provably empty list) accept any value, so a check that
# keeps `e` keeps it with each bottom slot replaced by `a`'s matching slot; otherwise `car`, `Some-v` and friends
# would read a concrete (say `!io`-carrying) value back as bottom, which every type accepts. Slots `a` does not line
# up with become gradual `any`, and function parameters keep `e`'s (contravariant) types.
def xa_gtyp_bot_fill(a, e, subst):
    return xa_gtyp_bot_fill_ev(a, e, subst, None, 0, None)

# Constraint form of `xa-gtyp-bot-fill` for a value of type `e` (a bound variable's binding) that flowed into `a`: each
# bottom slot takes `a`'s matching slot, so later values for the variable must also fit it, while slots `a` leaves
# unknown or unaligned stay bottom, as `a` constrains nothing there.
def xa_gtyp_bot_narrow(a, e, subst):
    return xa_gtyp_bot_fill_ev(a, e, subst, None, 0, True)

# Worker of `xa-gtyp-bot-fill` / `xa-gtyp-bot-narrow` (`cm`) over the continuation stack `kstk`, counting visited nodes
# in `n`.
def xa_gtyp_bot_fill_ev(a, e, subst, kstk, n, cm):
    n1 = (n + 1)
    _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()))
    de = xa_gtyp_deref(e, subst)
    d0 = xa_gtyp_deref(a, subst)
    da = (None if al_equal(d0, "__het__") else d0)
    if al_equal(de, "__err__"):
        return xa_gtyp_bot_fill_cont(("__err__" if (al_truthy(cm) and (da is None)) else da), subst, kstk, n1, cm)
    elif ((not pairp(de)) or (xa_gtyp_has_bot_p(de, subst) is None)):
        return xa_gtyp_bot_fill_cont(de, subst, kstk, n1, cm)
    elif (al_equal(head(de), "g") or al_equal(head(de), "m")):
        args = nth(2, de)
        dh = xa_gtyp_bot_fill_same_head(de, da, subst)
        as_ = xa_gtyp_bot_fill_align(de, dh, subst)
        if (not pairp(args)):
            return xa_gtyp_bot_fill_cont([head(de), nth(1, de), args], subst, kstk, n1, cm)
        elif (al_truthy(cm) and (as_ is None) and (not (da is None))):
            return xa_gtyp_bot_fill_cont((dh if pairp(dh) else da), subst, kstk, n1, cm)
        else:
            return xa_gtyp_bot_fill_ev(head(as_), head(args), subst, cons(
                [
                    0,
                    head(de),
                    nth(1, de),
                    None,
                    tail(as_),
                    tail(args),
                    xa_nth_safe(3, de),
                    xa_gtyp_bot_fill_alits(de, dh)
                ],
                kstk
            ), n1, cm)
    elif al_equal(head(de), "?"):
        return xa_gtyp_bot_fill_ev((nth(1, da) if (pairp(da) and al_equal(head(da), "?")) else ("__err__" if al_equal(da, "nil") else da)), nth(1, de), subst, cons([1, xa_nth_safe(2, de)], kstk), n1, cm)
    elif al_equal(head(de), "fn"):
        return xa_gtyp_bot_fill_ev((
            nth(2, da)
            if (pairp(da) and
                al_equal(head(da), "fn") and
                al_equal(xa_list_len(nth(1, da)), xa_list_len(nth(1, de))))
            else None
        ), nth(2, de), subst, cons([2, nth(1, de), xa_gtyp_fn_eff(de)], kstk), n1, cm)
    elif (al_equal(head(de), "values") and pairp(nth(1, de))):
        ts = nth(1, de)
        as_ = (
            nth(1, da)
            if (pairp(da) and
                al_equal(head(da), "values") and
                al_equal(xa_list_len(nth(1, da)), xa_list_len(nth(1, de))))
            else None
        )
        return xa_gtyp_bot_fill_ev(head(as_), head(ts), subst, cons([3, None, tail(as_), tail(ts), xa_nth_safe(2, de)], kstk), n1, cm)
    elif al_truthy(xa_gtyp_vn_p(de)):
        return xa_gtyp_bot_fill_ev((nth(2, da) if (al_truthy(xa_gtyp_vn_p(da)) and al_equal(nth(1, da), nth(1, de))) else (head(nth(2, da)) if (pairp(da) and
            al_equal(head(da), "g") and
            al_equal(nth(1, da), "vec") and
            al_equal(xa_list_len(nth(2, da)), 1)) else None)), nth(2, de), subst, cons([4, nth(1, de), nth(3, de), xa_nth_safe(4, de)], kstk), n1, cm)
    elif (al_equal(head(de), "h") and pairp(xa_nth_safe(2, de))):
        ls = nth(2, de)
        as_ = xa_gtyp_bot_fill_hlits(de, da)
        if pairp(as_):
            return xa_gtyp_bot_fill_ev(head(as_), head(ls), subst, cons([5, nth(1, de), None, tail(as_), tail(ls)], kstk), n1, cm)
        elif (al_truthy(cm) and (not (da is None))):
            return xa_gtyp_bot_fill_cont(da, subst, kstk, n1, cm)
        else:
            return xa_gtyp_bot_fill_cont((de if al_truthy(cm) else ["h", nth(1, de)]), subst, kstk, n1, cm)
    elif (al_truthy(cm) and (not (da is None))):
        return xa_gtyp_bot_fill_cont(da, subst, kstk, n1, cm)
    else:
        return xa_gtyp_bot_fill_cont((de if al_truthy(cm) else None), subst, kstk, n1, cm)

# Continuation step of `xa-gtyp-bot-fill-ev` rebuilding `"g"`/`"m"` (arguments, then vector literal slots, which are
# dropped when they hold bottom and `a` has no matching slots, unless `cm`), `"?"`, `"fn"`, `"values"`, `"vn"` and `"h"`
# terms.
def xa_gtyp_bot_fill_cont(val, subst, kstk, n, cm):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            as_ = nth(4, fr)
            es = nth(5, fr)
            lits = nth(6, fr)
            alits = nth(7, fr)
            if pairp(es):
                return xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons([0, nth(1, fr), nth(2, fr), ndone, tail(as_), tail(es), lits, alits], rem), n, cm)
            elif (lits is None):
                return xa_gtyp_bot_fill_cont([nth(1, fr), nth(2, fr), reverse(ndone)], subst, rem, n, cm)
            elif ((not pairp(lits)) or (xa_gtyp_has_bot_p(lits, subst) is None)):
                return xa_gtyp_bot_fill_cont([nth(1, fr), nth(2, fr), reverse(ndone), lits], subst, rem, n, cm)
            elif pairp(alits):
                return xa_gtyp_bot_fill_ev(head(alits), head(lits), subst, cons([6, nth(1, fr), nth(2, fr), reverse(ndone), None, tail(alits), tail(lits)], rem), n, cm)
            elif al_truthy(cm):
                return xa_gtyp_bot_fill_cont([nth(1, fr), nth(2, fr), reverse(ndone), lits], subst, rem, n, cm)
            else:
                return xa_gtyp_bot_fill_cont([nth(1, fr), nth(2, fr), reverse(ndone)], subst, rem, n, cm)
        elif al_equal(kind, 1):
            return xa_gtyp_bot_fill_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), subst, rem, n, cm)
        elif al_equal(kind, 2):
            return xa_gtyp_bot_fill_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), subst, rem, n, cm)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            as_ = nth(2, fr)
            es = nth(3, fr)
            expl = nth(4, fr)
            if pairp(es):
                return xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons([3, ndone, tail(as_), tail(es), expl], rem), n, cm)
            else:
                return xa_gtyp_bot_fill_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), subst, rem, n, cm)
        elif al_equal(kind, 4):
            return xa_gtyp_bot_fill_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n, cm)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(2, fr))
            as_ = nth(3, fr)
            es = nth(4, fr)
            if pairp(es):
                return xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons([5, nth(1, fr), ndone, tail(as_), tail(es)], rem), n, cm)
            else:
                return xa_gtyp_bot_fill_cont(["h", nth(1, fr), reverse(ndone)], subst, rem, n, cm)
        else:
            ndone = cons(val, nth(4, fr))
            as_ = nth(5, fr)
            es = nth(6, fr)
            if pairp(es):
                return xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons([6, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(as_), tail(es)], rem), n, cm)
            else:
                return xa_gtyp_bot_fill_cont([nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], subst, rem, n, cm)

# Slot types of actual `da` lined up with the type arguments of the `"g"`/`"m"` term `de` for `xa-gtyp-bot-fill`: the
# same constructor's arguments, the head of a one-cell `(pair A nil)` for a list element, a list's element and the
# list itself for a pair, or a vector literal's slots for a tuple; nil (every slot unknown) otherwise.
def xa_gtyp_bot_fill_align(de, da, subst):
    args = nth(2, de)
    nm = nth(1, de)
    if (not pairp(da)):
        return None
    elif ((al_equal(head(da), "g") or al_equal(head(da), "m")) and
        al_equal(nth(1, da), nm) and
        al_equal(xa_list_len(nth(2, da)), xa_list_len(args))):
        return nth(2, da)
    elif (al_equal(nm, "list") and
        al_equal(xa_list_len(args), 1) and
        al_equal(head(da), "g") and
        al_equal(nth(1, da), "pair") and
        al_equal(xa_list_len(nth(2, da)), 2) and
        al_equal(xa_gtyp_deref(nth(1, nth(2, da)), subst), "nil")):
        return [nth(0, nth(2, da))]
    elif (al_equal(nm, "pair") and
        al_equal(xa_list_len(args), 2) and
        al_equal(head(da), "g") and
        al_equal(nth(1, da), "list") and
        al_equal(xa_list_len(nth(2, da)), 1)):
        return [head(nth(2, da)), da]
    elif (al_equal(nm, "tuple") and
        al_equal(head(da), "g") and
        al_equal(nth(1, da), "vec") and
        pairp(xa_nth_safe(3, da)) and
        al_equal(xa_list_len(nth(3, da)), xa_list_len(args))):
        return nth(3, da)
    elif (al_equal(nm, "tuple") and
        al_equal(head(da), "h") and
        al_equal(nth(1, da), "vec") and
        pairp(xa_nth_safe(2, da)) and
        al_equal(xa_list_len(nth(2, da)), xa_list_len(args))):
        return nth(2, da)
    else:
        return None

# The part of the other side `da` that lines up with the `"g"`/`"m"` term `de` in `xa-gtyp-bot-fill-ev`: the payload of a
# nullable `(? T)`, the only closed-union member with `de`'s constructor and name (nil when none or several), or `da`.
def xa_gtyp_bot_fill_same_head(de, da, subst):
    if (pairp(da) and al_equal(head(da), "?")):
        return xa_gtyp_bot_fill_same_head(de, xa_gtyp_deref(nth(1, da), subst), subst)
    elif al_truthy(xa_gtyp_or_p(da)):
        return xa_gtyp_bot_fill_or_member(de, nth(1, da), subst, None)
    else:
        return da

# The only member of the closed union `ms` sharing the constructor and name of the `"g"`/`"m"` term `de` (the one met so
# far is `found`), else nil.
def xa_gtyp_bot_fill_or_member(de, ms, subst, found):
    if (ms is None):
        return found
    else:
        m = xa_gtyp_deref(head(ms), subst)
        if (not (pairp(m) and
            (al_equal(head(m), "g") or al_equal(head(m), "m")) and
            al_equal(nth(1, m), nth(1, de)))):
            return xa_gtyp_bot_fill_or_member(de, tail(ms), subst, found)
        elif (found is None):
            return xa_gtyp_bot_fill_or_member(de, tail(ms), subst, m)
        else:
            return None

# Literal slot types of actual `da` lined up with the literal slot list of the `"g"`/`"m"` vector term `de`, else nil.
def xa_gtyp_bot_fill_alits(de, da):
    ls = xa_nth_safe(3, de)
    if ((not pairp(ls)) or (not pairp(da))):
        return None
    elif ((al_equal(head(da), "g") or al_equal(head(da), "m")) and
        pairp(xa_nth_safe(3, da)) and
        al_equal(xa_list_len(nth(3, da)), xa_list_len(ls))):
        return nth(3, da)
    elif (al_equal(head(da), "h") and
        al_equal(nth(1, da), nth(1, de)) and
        pairp(xa_nth_safe(2, da)) and
        al_equal(xa_list_len(nth(2, da)), xa_list_len(ls))):
        return nth(2, da)
    else:
        return None

# Slot types of actual `da` lined up with the recorded slots of the heterogeneous vector term `de`, else nil (a
# heterogeneous list records a set of distinct element types, which has no slots to line up).
def xa_gtyp_bot_fill_hlits(de, da):
    ls = nth(2, de)
    if ((not al_equal(nth(1, de), "vec")) or (not pairp(da))):
        return None
    elif (al_equal(head(da), "h") and
        al_equal(nth(1, da), "vec") and
        pairp(xa_nth_safe(2, da)) and
        al_equal(xa_list_len(nth(2, da)), xa_list_len(ls))):
        return nth(2, da)
    elif ((al_equal(head(da), "g") or al_equal(head(da), "m")) and
        al_equal(nth(1, da), "vec") and
        pairp(xa_nth_safe(3, da)) and
        al_equal(xa_list_len(nth(3, da)), xa_list_len(ls))):
        return nth(3, da)
    elif (al_equal(head(da), "g") and
        al_equal(nth(1, da), "tuple") and
        al_equal(xa_list_len(nth(2, da)), xa_list_len(ls))):
        return nth(2, da)
    else:
        return None

# The expected type a container update checks its value `ta` against: the element, slot, key or value type `tk` with
# its bottom slots filled from `ta` (`xa-gtyp-bot-keep`, `any` for an unknown value), since the update keeps that
# filled type; `tk` itself when it holds no bottom.
def xa_gtyp_bot_exp(ta, tk, subst):
    if al_truthy(xa_gtyp_has_bot_p(tk, subst)):
        return xa_gtyp_bot_keep(ta, tk, subst)
    else:
        return tk

# The type a check keeps after accepting actual `ta` into the expected or accumulated type `tk`: `tk` resolved, with
# its bottom slots filled from `ta` (`xa-gtyp-bot-fill`) when it has any.
def xa_gtyp_bot_keep(ta, tk, subst):
    rk = xa_gtyp_resolve_eval(tk, subst, None)
    if al_truthy(xa_gtyp_lit_bot_p(rk)):
        return xa_gtyp_resolve_eval(xa_gtyp_bot_fill(ta, rk, subst), subst, None)
    else:
        return rk

# Tuple slot types after `vec-set`/`put` stores a value of type `tval` at slot `ridx` (at every slot when `ridx` is
# nil, a non-constant index): each such slot keeps its type with bottom slots filled from `tval` (`xa-gtyp-bot-keep`).
def xa_gtyp_bot_keep_slots(ts, tval, ridx, i, subst, acc):
    if (ts is None):
        return reverse(acc)
    else:
        return xa_gtyp_bot_keep_slots(tail(ts), tval, ridx, (i + 1), subst, cons(
            (xa_gtyp_bot_keep(tval, head(ts), subst) if ((ridx is None) or al_equal(i, ridx)) else head(ts)),
            acc
        ))

# The last unification variable on the binding chain from the bound variable term `tp`: the one bound to a term that
# is not itself a bound variable, whose binding every alias on the chain shares.
def xa_gtyp_uv_chain_end(tp, subst):
    v = subst.get(xa_gtyp_uv_key(nth(1, tp)))
    if (pairp(v) and
        al_equal(head(v), "uv") and
        pairp(tail(v)) and
        (not (subst.get(xa_gtyp_uv_key(nth(1, v))) is None))):
        return xa_gtyp_uv_chain_end(v, subst)
    else:
        return tp

# True when the raw ACTUAL term `r` of a unifier pair is a bound, non-rigid unification variable whose binding `tb`
# holds bottom (`xa-gtyp-has-bot-p`) and its values flow into a known receiver `to` (neither `any`, bottom,
# `"__het__"` nor an open variable): the variable is then narrowed to the receiver's slot types once the pair unifies
# (`xa-gtyp-bot-rebind-push`), so a later value cannot refill a slot a receiver already constrained.
def xa_gtyp_bot_rebind_p(r, to, tb, subst):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (xa_gtyp_has_bot_p(tb, subst) if (not (pairp(tb) and al_equal(head(tb), "uv"))) else None)
                                        if (not (pairp(to) and al_equal(head(to), "uv")))
                                        else None
                                    )
                                    if (not al_equal(to, "__het__"))
                                    else None
                                )
                                if (not al_equal(to, "__err__"))
                                else None
                            )
                            if (not (to is None))
                            else None
                        )
                        if (xa_gtyp_rigid_raw_p(r, subst) is None)
                        else None
                    )
                    if (not (subst.get(xa_gtyp_uv_key(nth(1, r))) is None))
                    else None
                )
                if pairp(tail(r))
                else None
            )
            if al_equal(head(r), "uv")
            else None
        )
        if pairp(r)
        else None
    )

# Queues the `'xa-gtyp-bot-rebind` marker below a pair (it runs once the pair unified) narrowing the actual-side
# variable of `(car pr)` to the receiver `t2` (`xa-gtyp-bot-narrow`), so `(app (None) pf (Some r))` of
# `(def (app A) ((x A) (f (fn (A) i64)) (y A)) ...)` cannot hand an `!io` router to a `pf` typed for `!pure` ones.
def xa_gtyp_bot_rebind_push(pr, t1, t2, subst, rem):
    return cons(
        cons(
            sym("xa-gtyp-bot-rebind"),
            [sym("bot"), nth(1, xa_gtyp_uv_chain_end(head(pr), subst)), t2, t1, True]
        ),
        rem
    )

# True when `h` is a heterogeneous vector literal type recording its per-slot types, which a tuple check reads as
# exact slot claims (so an h-vec may only take in vectors whose slots satisfy them).
def xa_gtyp_het_vec_slots_p(h):
    return (
        pairp(h) and
        (al_equal(head(h), "h") and (al_equal(nth(1, h), "vec") and pairp(xa_nth_safe(2, h))))
    )

# Joins two optional function effect annotations (`nil` if either is unconstrained, else bitwise union of caps and union of evars).
def xa_gtyp_join_eff(e1, e2):
    if ((e1 is None) or (e2 is None)):
        return None
    else:
        return ["eff", (nth(1, e1) | nth(1, e2)), xa_fncap_union_caps(nth(2, e1), nth(2, e2))]

# Joins `"nil"` with a dereferenced type `t0`: preserves `nil`/`bool`/`list`/`(? T)`, widens 1-element
# `("g" "pair" (A "nil"))` to `(list A)`, and produces `(? T)` under `--strict-types` or gradual `any` otherwise.
def xa_gtyp_join_nil_with(t0, strict_p):
    if (al_equal(t0, "nil") or al_equal(t0, "bool") or al_equal(t0, "list")):
        return t0
    elif (pairp(t0) and al_equal(head(t0), "?")):
        return t0
    elif (pairp(t0) and
        (al_equal(head(t0), "g") or al_equal(head(t0), "h")) and
        al_equal(nth(1, t0), "list")):
        return t0
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(nth(1, t0), "pair") and
        al_equal(nth(1, nth(2, t0)), "nil")):
        return ["g", "list", [nth(0, nth(2, t0))]]
    elif al_truthy(strict_p):
        return xa_gtyp_mk_opt(t0)
    else:
        return None

# Reports whether parameter type `ta` is a definite subtype of `tb`, so a contravariant parameter meet can keep the
# stricter side: a non-empty `(pair A (list A))` under `(list A)`, bare `pair` under `list`, and `T` under `(? T)`.
def xa_gtyp_param_sub_p(ta, tb, subst):
    da = xa_gtyp_deref(ta, subst)
    db = xa_gtyp_deref(tb, subst)
    if ((da is None) or (db is None)):
        return None
    elif (pairp(db) and al_equal(head(db), "?")):
        return al_equal(xa_gtyp_resolve_eval(da, subst, None), xa_gtyp_resolve_eval(nth(1, db), subst, None))
    elif (pairp(da) and
        al_equal(head(da), "g") and
        al_equal(nth(1, da), "pair") and
        al_equal(xa_list_len(nth(2, da)), 2) and
        pairp(db) and
        al_equal(head(db), "g") and
        al_equal(nth(1, db), "list") and
        al_equal(xa_list_len(nth(2, db)), 1)):
        return (
            al_equal(xa_gtyp_resolve_eval(nth(0, nth(2, da)), subst, None), xa_gtyp_resolve_eval(head(nth(2, db)), subst, None)) and
            al_equal(xa_gtyp_resolve_eval(nth(1, nth(2, da)), subst, None), xa_gtyp_resolve_eval(db, subst, None))
        )
    elif (al_equal(da, "pair") and al_equal(db, "list")):
        return True
    else:
        return None

# Contravariant meet of a `(list E)` parameter with a non-empty `(pair A B)` one, in either order, as `(type . dyn)`:
# the pair side when it fits the list side (its head into `E` and its tail into `(list E)`, `xa-gtyp-unify-one`),
# so every argument it admits suits both functions; nil for other shapes or when it does not fit, leaving the
# general unification of `xa-gtyp-meet-param-list`. Keeping the pair side unchecked would let
# `(if c f1 f2)` of `f1 ((xs (list (Router !pure))))` and `f2 ((p (pair (Router !io) (list (Router !io)))))` take an
# `!io` router for `f1`, or a `(pair str (list str))` for a `(list i64)`.
def xa_gtyp_meet_list_pair(da, db, dyn):
    if al_truthy(xa_gtyp_list_pair_shapes_p(da, db)):
        return xa_gtyp_meet_pair_fit(db, da, dyn)
    elif al_truthy(xa_gtyp_list_pair_shapes_p(db, da)):
        return xa_gtyp_meet_pair_fit(da, db, dyn)
    else:
        return None

# True when `dl` is a `("g" "list" (E))` term and `dp` a `("g" "pair" (A B))` term.
def xa_gtyp_list_pair_shapes_p(dl, dp):
    return (
        pairp(dl) and
        (
            al_equal(head(dl), "g") and
            (
                al_equal(nth(1, dl), "list") and
                (
                    al_equal(xa_list_len(nth(2, dl)), 1) and
                    (
                        pairp(dp) and
                        (
                            al_equal(head(dp), "g") and
                            (al_equal(nth(1, dp), "pair") and al_equal(xa_list_len(nth(2, dp)), 2))
                        )
                    )
                )
            )
        )
    )

# `(dp . dyn)`, `dp` resolved, when the pair parameter type `dp` unifies into the list parameter type `dl`, else nil.
def xa_gtyp_meet_pair_fit(dp, dl, dyn):
    ur = xa_gtyp_unify_one(dp, dl, dyn)
    if al_truthy(head(ur)):
        return cons(xa_gtyp_resolve_eval(dp, head(tail(ur)), None), tail(ur))
    else:
        return None

# Computes the contravariant parameter meet of two function parameter lists for branch joins, returning `(params . dyn)` or `nil` when incompatible.
def xa_gtyp_meet_param_list(p1, p2, dyn, acc):
    if (p1 is None):
        return cons(reverse(acc), dyn)
    else:
        subst = head(dyn)
        da = xa_gtyp_deref(head(p1), subst)
        db = xa_gtyp_deref(head(p2), subst)
        lp = xa_gtyp_meet_list_pair(da, db, dyn)
        if al_equal(da, db):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(da, acc))
        elif (da is None):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(db, acc))
        elif (db is None):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(da, acc))
        elif al_truthy(xa_gtyp_param_sub_p(da, db, subst)):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(da, acc))
        elif al_truthy(xa_gtyp_param_sub_p(db, da, subst)):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(db, acc))
        elif (stringp(da) and
            pairp(db) and
            (al_equal(head(db), "g") or al_equal(head(db), "m")) and
            al_truthy(xa_gtyp_gradual_compat_p(db, da))):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(db, acc))
        elif (stringp(db) and
            pairp(da) and
            (al_equal(head(da), "g") or al_equal(head(da), "m")) and
            al_truthy(xa_gtyp_gradual_compat_p(da, db))):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn, cons(da, acc))
        elif (not (lp is None)):
            return xa_gtyp_meet_param_list(tail(p1), tail(p2), tail(lp), cons(head(lp), acc))
        else:
            u1 = xa_gtyp_unify_one(da, db, dyn)
            if al_truthy(head(u1)):
                dyn1 = tail(u1)
                return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn1, cons(xa_gtyp_resolve_eval(da, head(dyn1), None), acc))
            else:
                u2 = xa_gtyp_unify_one(db, da, dyn)
                if al_truthy(head(u2)):
                    dyn1 = tail(u2)
                    return xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn1, cons(xa_gtyp_resolve_eval(db, head(dyn1), None), acc))
                else:
                    return None

# Unindexed widening of a length-indexed vector term, used when a branch join cannot keep the length.
def xa_gtyp_vn_wide(d):
    if al_equal(nth(1, d), "vec"):
        return ["g", "vec", [nth(2, d)]]
    else:
        return nth(1, d)

# Joins a length-indexed vector with another type. The join never invents an element type: equal kind,
# element and length keep the index; a differing length keeps the element and drops the index; a differing
# element drops to the bare vector kind (which claims nothing about elements) or to gradual `any`.
def xa_gtyp_join_vn(d1, d2, subst):
    if (al_truthy(xa_gtyp_vn_p(d1)) and al_truthy(xa_gtyp_vn_p(d2))):
        if (al_equal(nth(1, d1), nth(1, d2)) is None):
            return None
        elif (al_equal(nth(2, d1), nth(2, d2)) is None):
            if al_equal(nth(1, d1), "vec"):
                return None
            else:
                return nth(1, d1)
        elif al_equal(nth(3, d1), nth(3, d2)):
            return xa_gtyp_mk_vn_k(
                nth(1, d1),
                nth(2, d1),
                nth(3, d1),
                al_or(xa_nth_safe(4, d1), lambda: xa_nth_safe(4, d2))
            )
        else:
            return xa_gtyp_vn_wide(d1)
    elif al_truthy(xa_gtyp_vn_p(d1)):
        return xa_gtyp_join_vn_one(d1, d2, subst)
    else:
        return xa_gtyp_join_vn_one(d2, d1, subst)

# Element term of a non-indexed vector partner (`(vec T)`), or the marker `'none` when the partner claims
# nothing about its elements, so a join can tell "unknown element" from "different element".
def xa_gtyp_join_vn_other_elem(dother):
    if (pairp(dother) and
        al_equal(head(dother), "g") and
        al_equal(nth(1, dother), "vec") and
        al_equal(xa_list_len(nth(2, dother)), 1)):
        return head(nth(2, dother))
    else:
        return sym("none")

# Joins a length-indexed vector `dv` with a non-indexed partner. A bare vector kind claims nothing at all,
# so the gradual join keeps `dv`'s element and length as an INFERRED index (static index rejection stays
# off, the runtime guard stays on), unless that element makes a definite effect claim (`xa-gtyp-eff-claim-p`
# under `subst`): the bare branch's unknown elements would then pass for `(Router !pure)`, so the join drops to
# the bare kind. A `(vec T)` partner with the same element keeps that element and drops only the length;
# anything else falls back to the common kind, which claims nothing about elements.
def xa_gtyp_join_vn_one(dv, dother, subst):
    oe = xa_gtyp_join_vn_other_elem(dother)
    if (al_equal(dother, nth(1, dv)) and
        al_equal(dother, "vec") and
        al_truthy(xa_gtyp_claim_bot_p([["?", nth(2, dv)]], subst))):
        return "vec"
    elif al_equal(dother, nth(1, dv)):
        return xa_gtyp_mk_vn_k(nth(1, dv), nth(2, dv), nth(3, dv), sym("inf"))
    elif (al_equal(nth(1, dv), "vec") and (not al_eq(oe, sym("none"))) and al_equal(oe, nth(2, dv))):
        return dother
    elif (al_equal(nth(1, dv), "vec") and
        pairp(dother) and
        al_equal(head(dother), "g") and
        al_equal(nth(1, dother), "vec")):
        return "vec"
    elif (al_equal(nth(1, dv), "vec") and
        pairp(dother) and
        al_equal(head(dother), "h") and
        al_equal(nth(1, dother), "vec")):
        return "vec"
    else:
        return None

# Drops the length index from a vector term, leaving the unindexed shape the sequence builtins match on,
# so a term whose length was merely INFERRED (`(i64-vec-from-list (list 1 2))`) is still accepted wherever
# its unindexed kind is; non-indexed terms pass through untouched.
def xa_gtyp_vn_unindex(t0):
    if al_truthy(xa_gtyp_vn_p(t0)):
        return xa_gtyp_vn_wide(t0)
    else:
        return t0

# Explicit-stack gradual join of two types (bounded by 4x `xa-gtyp-size-lim` visited nodes): widens `(any, T)` to `any`,
# preserves explicit `(? T)`, joins `"nil"` via `xa-gtyp-join-nil-with`, joins `"values"`, `"g"`, `"fn"` and same-length
# heterogeneous vector literal slots element-wise, unifies `"uv"`s, rejects two differing nominal effect arguments outright
# (invariant), splits differing `(pid M)` to a closed union (`xa-gtyp-pid-split-p`), merges heterogeneous list literal
# element types (`xa-gtyp-het-list-join`), and otherwise keeps the side the other unifies into, bottom-filled.
def xa_gtyp_join_eval(t1, t2, kstk, dyn, n, strict_p):
    n1 = (n + 1)
    _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()))
    subst = head(dyn)
    d1 = xa_gtyp_deref(t1, subst)
    d2 = xa_gtyp_deref(t2, subst)
    if al_equal(d1, "__err__"):
        return xa_gtyp_join_cont(d2, kstk, dyn, n1, strict_p)
    elif al_equal(d2, "__err__"):
        return xa_gtyp_join_cont(d1, kstk, dyn, n1, strict_p)
    elif ((d1 is None) and pairp(d2) and al_equal(head(d2), "eff")):
        return xa_gtyp_join_cont(d2, kstk, dyn, n1, strict_p)
    elif ((d2 is None) and pairp(d1) and al_equal(head(d1), "eff")):
        return xa_gtyp_join_cont(d1, kstk, dyn, n1, strict_p)
    elif ((d1 is None) or (d2 is None)):
        return xa_gtyp_join_cont(xa_gtyp_join_any_claim(d1, d2, subst), kstk, dyn, n1, strict_p)
    elif al_equal(d1, "nil"):
        return xa_gtyp_join_cont(xa_gtyp_join_nil_with(d2, strict_p), kstk, dyn, n1, strict_p)
    elif al_equal(d2, "nil"):
        return xa_gtyp_join_cont(xa_gtyp_join_nil_with(d1, strict_p), kstk, dyn, n1, strict_p)
    elif (pairp(d1) and al_equal(head(d1), "?") and pairp(d2) and al_equal(head(d2), "?")):
        return xa_gtyp_join_eval(nth(1, d1), nth(1, d2), cons([4, (xa_nth_safe(2, d2) if al_truthy(xa_nth_safe(2, d1)) else None)], kstk), dyn, n1, strict_p)
    elif (pairp(d1) and al_equal(head(d1), "?")):
        return xa_gtyp_join_eval(nth(1, d1), d2, cons([4, xa_nth_safe(2, d1)], kstk), dyn, n1, strict_p)
    elif (pairp(d2) and al_equal(head(d2), "?")):
        return xa_gtyp_join_eval(d1, nth(1, d2), cons([4, xa_nth_safe(2, d2)], kstk), dyn, n1, strict_p)
    elif (pairp(d1) and al_equal(head(d1), "values") and pairp(d2) and al_equal(head(d2), "values")):
        a1 = nth(1, d1)
        a2 = nth(1, d2)
        expl = (al_bool((not (xa_nth_safe(2, d1) is None))) or al_bool((not (xa_nth_safe(2, d2) is None))))
        if ((a1 is None) and (a2 is None)):
            return xa_gtyp_join_cont((["values", None, True] if al_truthy(expl) else ["values", None]), kstk, dyn, n1, strict_p)
        elif (pairp(a1) and al_equal(xa_list_len(a1), xa_list_len(a2))):
            return xa_gtyp_join_eval(head(a1), head(a2), cons([3, None, tail(a1), tail(a2), expl], kstk), dyn, n1, strict_p)
        else:
            return xa_gtyp_join_cont(None, kstk, dyn, n1, strict_p)
    elif ((pairp(d1) and al_equal(head(d1), "values")) or (pairp(d2) and al_equal(head(d2), "values"))):
        return xa_gtyp_join_cont(None, kstk, dyn, n1, strict_p)
    elif ((pairp(d1) and al_equal(head(d1), "uv")) or (pairp(d2) and al_equal(head(d2), "uv"))):
        ur = xa_gtyp_unify_one(d1, d2, dyn)
        if al_truthy(head(ur)):
            return xa_gtyp_join_cont(xa_gtyp_resolve_eval(d1, head(tail(ur)), None), kstk, tail(ur), n1, strict_p)
        else:
            return xa_gtyp_join_cont(None, kstk, dyn, n1, strict_p)
    elif (pairp(d1) and al_equal(head(d1), "eff") and pairp(d2) and al_equal(head(d2), "eff")):
        if al_equal(xa_gtyp_fmt_eff(d1), xa_gtyp_fmt_eff(d2)):
            return xa_gtyp_join_cont(d1, kstk, dyn, n1, strict_p)
        else:
            raise RuntimeError(("Type error: branches disagree on the invariant effect argument " + (xa_gtyp_fmt_eff(d1) + (" vs " + xa_gtyp_fmt_eff(d2)))))
    elif (al_truthy(xa_gtyp_or_p(d1)) or al_truthy(xa_gtyp_or_p(d2))):
        return xa_gtyp_join_cont(xa_gtyp_mk_or([d1, d2]), kstk, dyn, n1, strict_p)
    elif (al_truthy(xa_gtyp_vn_p(d1)) or al_truthy(xa_gtyp_vn_p(d2))):
        return xa_gtyp_join_cont(xa_gtyp_join_vn(d1, d2, subst), kstk, dyn, n1, strict_p)
    elif (stringp(d1) and stringp(d2)):
        s1 = xa_gtyp_norm_base(d1)
        s2 = xa_gtyp_norm_base(d2)
        return xa_gtyp_join_cont((s1 if al_equal(s1, s2) else (xa_gtyp_num_join_base(s1, s2) if (not (xa_gtyp_num_join_base(s1, s2) is None)) else ("list" if ((al_equal(s1, "pair") and al_equal(s2, "list")) or
            (al_equal(s2, "pair") and al_equal(s1, "list"))) else ("vec" if ((al_equal(s1, "vec") and al_truthy(xa_typ_is_struct_p(s2))) or
            (al_equal(s2, "vec") and al_truthy(xa_typ_is_struct_p(s1)))) else None)))), kstk, dyn, n1, strict_p)
    elif (pairp(d1) and pairp(d2) and al_equal(head(d1), "tp") and al_equal(head(d2), "tp")):
        return xa_gtyp_join_cont((None if (not al_equal(nth(1, d1), nth(1, d2))) else (d1 if (al_truthy(xa_gtyp_vec_tp_p(d1)) and al_truthy(xa_gtyp_vec_tp_p(d2))) else ["tp", nth(1, d1)])), kstk, dyn, n1, strict_p)
    elif ((al_truthy(xa_gtyp_vec_tp_p(d1)) and al_truthy(xa_gtyp_vec_any_p(d2, subst))) or
        (al_truthy(xa_gtyp_vec_tp_p(d2)) and al_truthy(xa_gtyp_vec_any_p(d1, subst)))):
        return xa_gtyp_join_cont("vec", kstk, dyn, n1, strict_p)
    elif al_truthy(xa_gtyp_pid_split_p(d1, d2, subst)):
        return xa_gtyp_join_cont(xa_gtyp_mk_or([d1, d2]), kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "g") and
        al_equal(head(d2), "g") and
        al_equal(nth(1, d1), nth(1, d2)) and
        al_equal(xa_list_len(nth(2, d1)), xa_list_len(nth(2, d2))) and
        pairp(nth(2, d1))):
        a1 = xa_gtyp_join_ev_args(nth(1, d1), nth(2, d1), nth(2, d2), 0, subst, None)
        a2 = xa_gtyp_join_ev_args(nth(1, d1), nth(2, d2), nth(2, d1), 0, subst, None)
        return xa_gtyp_join_eval(head(a1), head(a2), cons([0, nth(1, d1), None, tail(a1), tail(a2)], kstk), dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "g") and
        al_equal(head(d2), "g") and
        al_equal(nth(1, d1), "list") and
        al_equal(xa_list_len(nth(2, d1)), 1) and
        al_equal(nth(1, d2), "pair") and
        al_equal(xa_list_len(nth(2, d2)), 2)):
        return xa_gtyp_join_eval(["g", "pair", [head(nth(2, d1)), d1]], d2, kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "g") and
        al_equal(head(d2), "g") and
        al_equal(nth(1, d1), "pair") and
        al_equal(xa_list_len(nth(2, d1)), 2) and
        al_equal(nth(1, d2), "list") and
        al_equal(xa_list_len(nth(2, d2)), 1)):
        return xa_gtyp_join_eval(d1, ["g", "pair", [head(nth(2, d2)), d2]], kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "fn") and
        al_equal(head(d2), "fn") and
        al_equal(xa_list_len(nth(1, d1)), xa_list_len(nth(1, d2)))):
        p1 = nth(1, d1)
        p2 = nth(1, d2)
        je = xa_gtyp_join_eff(xa_gtyp_fn_eff(d1), xa_gtyp_fn_eff(d2))
        mp = xa_gtyp_meet_param_list(p1, p2, dyn, None)
        if (not (mp is None)):
            return xa_gtyp_join_eval(nth(2, d1), nth(2, d2), cons([2, head(mp), je], kstk), tail(mp), n1, strict_p)
        elif al_truthy(xa_gtyp_subst_strict_p(subst)):
            raise RuntimeError(("Strict type error: branches join function types " + (xa_gtyp_fmt_eval(d1, subst, None) + (" and " + (xa_gtyp_fmt_eval(d2, subst, None) + " whose parameter types admit no common argument")))))
        else:
            return xa_gtyp_join_cont("fn", kstk, dyn, n1, strict_p)
    elif (stringp(d2) and
        pairp(d1) and
        (al_equal(head(d1), "g") or al_equal(head(d1), "m")) and
        al_truthy(xa_gtyp_gradual_compat_p(d1, d2))):
        return xa_gtyp_join_cont((xa_gtyp_mk_or([d1, xa_gtyp_norm_base(d2)]) if al_truthy(xa_gtyp_eff_erase_bad_p(d1, subst)) else (d1 if ((not (strict_p is None)) and
            al_eq(xa_gtyp_inv_mode(nth(1, d1)), sym("strict")) and
            (xa_gtyp_claim_bot_p([d1], subst) is None)) else xa_gtyp_norm_base(d2))), kstk, dyn, n1, strict_p)
    elif (stringp(d1) and
        pairp(d2) and
        (al_equal(head(d2), "g") or al_equal(head(d2), "m")) and
        al_truthy(xa_gtyp_gradual_compat_p(d2, d1))):
        return xa_gtyp_join_cont((xa_gtyp_mk_or([xa_gtyp_norm_base(d1), d2]) if al_truthy(xa_gtyp_eff_erase_bad_p(d2, subst)) else (d2 if ((not (strict_p is None)) and
            al_eq(xa_gtyp_inv_mode(nth(1, d2)), sym("strict")) and
            (xa_gtyp_claim_bot_p([d2], subst) is None)) else xa_gtyp_norm_base(d1))), kstk, dyn, n1, strict_p)
    elif (stringp(d2) and
        pairp(d1) and
        al_equal(head(d1), "h") and
        al_truthy(xa_gtyp_het_compat_str_p(d1, d2))):
        return xa_gtyp_join_cont(xa_gtyp_norm_base(d2), kstk, dyn, n1, strict_p)
    elif (stringp(d1) and
        pairp(d2) and
        al_equal(head(d2), "h") and
        al_truthy(xa_gtyp_het_compat_str_p(d2, d1))):
        return xa_gtyp_join_cont(xa_gtyp_norm_base(d1), kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "h") and
        (al_equal(head(d2), "g") or al_equal(head(d2), "m")) and
        al_truthy(xa_gtyp_het_compat_g_p(d1, d2, head(dyn)))):
        return xa_gtyp_join_cont(d2, kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d2), "h") and
        (al_equal(head(d1), "g") or al_equal(head(d1), "m")) and
        al_truthy(xa_gtyp_het_compat_g_p(d2, d1, head(dyn)))):
        return xa_gtyp_join_cont(d1, kstk, dyn, n1, strict_p)
    elif (pairp(d1) and
        pairp(d2) and
        al_equal(head(d1), "h") and
        al_equal(head(d2), "h") and
        al_equal(nth(1, d1), "list") and
        al_equal(nth(1, d2), "list")):
        return xa_gtyp_join_cont(xa_gtyp_het_list_join(d1, d2, subst), kstk, dyn, n1, strict_p)
    elif (al_truthy(xa_gtyp_het_vec_slots_p(d1)) and
        al_truthy(xa_gtyp_het_vec_slots_p(d2)) and
        al_equal(xa_list_len(nth(2, d1)), xa_list_len(nth(2, d2)))):
        l1 = nth(2, d1)
        l2 = nth(2, d2)
        return xa_gtyp_join_eval(head(l1), head(l2), cons([5, None, tail(l1), tail(l2)], kstk), dyn, n1, strict_p)
    else:
        ur = xa_gtyp_unify_one(d1, d2, dyn)
        if al_truthy(head(ur)):
            return xa_gtyp_join_cont(xa_gtyp_bot_keep(d1, d2, head(tail(ur))), kstk, tail(ur), n1, strict_p)
        else:
            ur2 = xa_gtyp_unify_one(d2, d1, dyn)
            if al_truthy(head(ur2)):
                return xa_gtyp_join_cont(xa_gtyp_bot_keep(d2, d1, head(tail(ur2))), kstk, tail(ur2), n1, strict_p)
            else:
                return xa_gtyp_join_cont(None, kstk, dyn, n1, strict_p)

# Continuation step of `xa-gtyp-join-eval` rebuilding joined `"g"`, `"fn"`, `"values"`, heterogeneous vector and `"?"` type
# terms while threading node count `n`.
def xa_gtyp_join_cont(val, kstk, dyn, n, strict_p):
    if (kstk is None):
        return cons(val, dyn)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(2, fr))
            r1 = nth(3, fr)
            r2 = nth(4, fr)
            if (r1 is None):
                return xa_gtyp_join_cont(["g", nth(1, fr), reverse(ndone)], rem, dyn, n, strict_p)
            else:
                return xa_gtyp_join_eval(head(r1), head(r2), cons([0, nth(1, fr), ndone, tail(r1), tail(r2)], rem), dyn, n, strict_p)
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            r1 = nth(2, fr)
            r2 = nth(3, fr)
            if (r1 is None):
                return xa_gtyp_join_eval(nth(4, fr), nth(5, fr), cons([2, reverse(ndone), nth(6, fr)], rem), dyn, n, strict_p)
            else:
                return xa_gtyp_join_eval(head(r1), head(r2), cons([1, ndone, tail(r1), tail(r2), nth(4, fr), nth(5, fr), nth(6, fr)], rem), dyn, n, strict_p)
        elif al_equal(kind, 2):
            return xa_gtyp_join_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), rem, dyn, n, strict_p)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            r1 = nth(2, fr)
            r2 = nth(3, fr)
            expl = nth(4, fr)
            if (r1 is None):
                return xa_gtyp_join_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), rem, dyn, n, strict_p)
            else:
                return xa_gtyp_join_eval(head(r1), head(r2), cons([3, ndone, tail(r1), tail(r2), expl], rem), dyn, n, strict_p)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            r1 = nth(2, fr)
            r2 = nth(3, fr)
            if (r1 is None):
                return xa_gtyp_join_cont(["h", "vec", reverse(ndone)], rem, dyn, n, strict_p)
            else:
                return xa_gtyp_join_eval(head(r1), head(r2), cons([5, ndone, tail(r1), tail(r2)], rem), dyn, n, strict_p)
        else:
            return xa_gtyp_join_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), rem, dyn, n, strict_p)

# Joins two branch types during generic inference: ignores `"__err__"`, unifies UVs, and widens gradual mismatches.
def xa_gtyp_join2(t1, t2, dyn):
    return xa_gtyp_join_eval(t1, t2, None, dyn, 0, None)

# Joins two branch types with explicit strictness flag `strict-p` (`t` promotes `"nil"` + `T` to `(? T)`).
def xa_gtyp_join2_strict(t1, t2, dyn, strict_p):
    return xa_gtyp_join_eval(t1, t2, None, dyn, 0, strict_p)

# Rebinds a local and replaces its variant/alias facts while advancing the binding version.
def xa_gtyp_env_rebind(vn, tp, alias, env):
    tm = xa_avl_put(vn, tp, head(env))
    vt0 = tail(env)
    vkey = (" ?ver:" + vn)
    ver = xa_sb_get_val(vkey, vt0)
    nver = ((ver + 1) if (al_truthy(ver) or al_truthy(xa_sb_has_p(vkey, vt0))) else 1)
    vt1 = xa_avl_put(vn, None, vt0)
    return cons(tm, map_put(map_put(vt1, (" ?al:" + vn), alias), vkey, nver))

# Updates a variable's generic type and invalidates variant facts or aliases from its old binding.
def xa_gtyp_env_put(vn, tp, env):
    return xa_gtyp_env_rebind(vn, tp, None, env)

# Binds `vn` to `tp` and records a version-checked immutable alias to `rhs` when `rhs` is an unmutated local symbol.
def xa_gtyp_env_put_alias(vn, tp, rhs, evalenv, mset, cenv):
    alias = (
        (
            lambda rnm:
                (
                    (
                        lambda evh:
                            cons(rnm, (0 if (evh is None) else tail(evh)))
                    )(xa_sb_get((" ?ver:" + rnm), tail(evalenv)))
                    if ((not al_equal(rnm, vn)) and
                        (xa_sb_has_p(rnm, mset) is None) and
                        al_truthy(xa_sb_has_p(rnm, head(evalenv))))
                    else None
                )
        )(str(rhs))
        if (symbolp(rhs) and (not (rhs is None)) and (xa_sb_has_p(vn, mset) is None))
        else None
    )
    return xa_gtyp_env_rebind(vn, tp, alias, cenv)

# Propagates an ADT variant refinement along version-checked immutable `let` aliases (e.g., `match` scrutinee temps).
def xa_gtyp_refine_alias_chain(cur, rt, vfields, env1, vt1, steps):
    env2 = (env1 if (rt is None) else xa_avl_put(cur, rt, env1))
    vt2 = xa_avl_put(cur, vfields, vt1)
    ahit = (None if (steps <= 0) else xa_avl_get((" ?al:" + cur), vt2))
    if ((ahit is None) or (tail(ahit) is None)):
        return cons(env2, vt2)
    else:
        tgt = head(tail(ahit))
        ever = tail(tail(ahit))
        vh = xa_avl_get((" ?ver:" + tgt), vt2)
        aver = (0 if (vh is None) else tail(vh))
        if al_equal(aver, ever):
            return xa_gtyp_refine_alias_chain(tgt, rt, vfields, env2, vt2, (steps - 1))
        else:
            return cons(env2, vt2)

# Binds formal parameters to their instantiated generic types in the local generic type environment.
def xa_gtyp_env_bind_params(params, ptypes, env):
    if (params is None):
        return env
    else:
        tp = (None if (ptypes is None) else head(ptypes))
        rp = (None if (ptypes is None) else tail(ptypes))
        return xa_gtyp_env_bind_params(tail(params), rp, xa_gtyp_env_put(str(head(params)), tp, env))

# Tests whether union member `m` is an instance of the ADT `dstr` (`"struct:<name>"`) a variant tag belongs to.
def xa_gtyp_adt_of_tag_p(m, dstr):
    return (
        (stringp(m) and al_equal(m, dstr)) or
        (pairp(m) and (al_equal(head(m), "g") and al_equal(("struct:" + nth(1, m)), dstr)))
    )

# Tests whether a closed-union member other than the matched ADT can never pass that ADT's `match` discriminant
# test (a vector holding the variant's tag fixnum in slot 0): non-vectors fail `vecp`, a struct keeps a header symbol
# in slot 0, and another ADT's variants carry other tags. A plain vector or tuple may hold that fixnum and a `pvec` is
# opaque to the test's flat-vector reads (rejected on it), so they (or a member of unknown kind) block narrowing.
def xa_gtyp_adt_tag_other_safe_p(m):
    k = xa_gtyp_member_kind(m)
    return (al_bool((not (k is None))) and al_bool((not al_truthy(xa_str_in(k, "vec", "tuple", "pvec")))))

# Scans a closed union's members for the single instance of ADT `dstr`, returning it when every other member
# is safe per `xa-gtyp-adt-tag-other-safe-p`, else nil.
def xa_gtyp_adt_tag_member_loop(ms, dstr, subst, hit):
    if (ms is None):
        return hit
    else:
        m = xa_gtyp_deref(head(ms), subst)
        if al_truthy(xa_gtyp_adt_of_tag_p(m, dstr)):
            if (hit is None):
                return xa_gtyp_adt_tag_member_loop(tail(ms), dstr, subst, m)
            else:
                return None
        elif al_truthy(xa_gtyp_adt_tag_other_safe_p(m)):
            return xa_gtyp_adt_tag_member_loop(tail(ms), dstr, subst, hit)
        else:
            return None

# Member of a closed-union or nullable scrutinee type `vt` that a passed discriminant test for variant tag
# `tagk` proves the value has (`(? (Opt i64))` or `(or (Opt i64) str)` -> `(Opt i64)`), or nil when `vt`
# is neither or the tag cannot single one member out soundly.
def xa_gtyp_adt_tag_member(vt, tagk, st0, subst):
    dstr = xa_sb_get_val(("datatag:" + str(tagk)), st0)
    isopt = (pairp(vt) and al_equal(head(vt), "?"))
    inner = (xa_gtyp_deref(nth(1, vt), subst) if al_truthy(isopt) else vt)
    if (not stringp(dstr)):
        return None
    elif al_truthy(xa_gtyp_or_p(inner)):
        return xa_gtyp_adt_tag_member_loop(nth(1, inner), dstr, subst, None)
    elif (al_truthy(isopt) and al_truthy(xa_gtyp_adt_of_tag_p(inner, dstr))):
        return inner
    else:
        return None

# Refines a generic or concrete ADT variable's per-field types in `env` for discriminant `tagk` via `__xa_data_meta`.
# A nullable or closed-union variable is first narrowed to the ADT member the passed tag test proves.
def xa_gtyp_refine_adt_var(vnm, tagk, env0, state, dyn):
    vhit = xa_avl_get(vnm, head(env0))
    if (vhit is None):
        return env0
    else:
        vt0 = xa_gtyp_deref(tail(vhit), head(dyn))
        um = xa_gtyp_adt_tag_member(vt0, tagk, state[3], head(dyn))
        vt = (vt0 if (um is None) else um)
        env = (env0 if (um is None) else xa_gtyp_env_put(vnm, um, env0))
        if ((pairp(vt) and al_equal(head(vt), "g")) or (stringp(vt) and al_truthy(xa_typ_is_struct_p(vt)))):
            isgen = (pairp(vt) and al_equal(head(vt), "g"))
            tname = (nth(1, vt) if al_truthy(isgen) else al_sub(vt, 7, al_len(vt)))
            targs = (nth(2, vt) if al_truthy(isgen) else None)
            st0 = state[3]
            dthit = xa_sb_get_val(("datatag:" + str(tagk)), st0)
            if ((not (dthit is None)) and al_equal(dthit, ("struct:" + tname))):
                dhit = xa_sb_get_val(("data:" + tname), st0)
                tm = xa_sb_get_val((" ?typmeta:" + tname), st0)
                if ((not (dhit is None)) and (not (tm is None))):
                    base = head(dhit)
                    idx = (tagk - base)
                    tparams = nth(1, tm)
                    rawvars = nth(2, tm)
                    if ((idx >= 0) and (idx < xa_list_len(rawvars))):
                        rawfields = tail(nth(idx, rawvars))
                        tmap = (xa_gtyp_bind_tmap(tparams, targs, None) if al_truthy(isgen) else None)
                        vfields = xa_gtyp_raw_list(rawfields, tmap, st0, None)
                        rt = (
                            (
                                lambda vtmap:
                                    (lambda ntargs: ["g", tname, ntargs])(xa_gtyp_uvs_from_tmap(tparams, vtmap, None))
                            )(xa_gtyp_variant_tmap(tparams, rawfields, tmap))
                            if al_truthy(isgen)
                            else None
                        )
                        return xa_gtyp_refine_alias_chain(vnm, rt, vfields, head(env), tail(env), 16)
                    else:
                        return env
                else:
                    return env
            else:
                return env
        else:
            return env

# Verifies a builtin operator symbol in a refinement guard is unshadowed (either a `__xa_b_` alias or absent
# from lexical `env` and module `funs`).
def xa_gtyp_unshadowed_bi_p(raw_hn, env, state):
    return al_or(
        xa_bi_alias_p(raw_hn),
        lambda: (
            al_bool((xa_avl_get(raw_hn, head(env)) is None)) and
            al_bool((xa_sb_get(raw_hn, state[1]) is None))
        )
    )

# Extracts `(var-name . tag-int)` from an unshadowed ADT discriminant equality test `(eq|fx=|= (vec-ref v 0) k)`.
def xa_gtyp_tag_eq_pair(condexpr, env, state):
    if (pairp(condexpr) and symbolp(head(condexpr)) and al_equal(xa_list_len(tail(condexpr)), 2)):
        rhn = str(head(condexpr))
        hn = xa_bi_name(rhn)
        if ((al_equal(hn, "eq") or al_equal(hn, "fx=") or al_equal(hn, "=")) and
            al_truthy(xa_gtyp_unshadowed_bi_p(rhn, env, state))):
            a = nth(1, condexpr)
            b = nth(2, condexpr)
            if (pairp(a) and
                symbolp(head(a)) and
                al_equal(xa_bi_name(str(head(a))), "vec-ref") and
                al_truthy(xa_gtyp_unshadowed_bi_p(str(head(a)), env, state)) and
                al_equal(xa_list_len(tail(a)), 2) and
                symbolp(nth(1, a)) and
                al_equal(nth(2, a), 0) and
                numberp(b)):
                return cons(str(nth(1, a)), b)
            elif (pairp(b) and
                symbolp(head(b)) and
                al_equal(xa_bi_name(str(head(b))), "vec-ref") and
                al_truthy(xa_gtyp_unshadowed_bi_p(str(head(b)), env, state)) and
                al_equal(xa_list_len(tail(b)), 2) and
                symbolp(nth(1, b)) and
                al_equal(nth(2, b), 0) and
                numberp(a)):
                return cons(str(nth(1, b)), a)
            else:
                return None
        else:
            return None
    else:
        return None

# Tests whether a type is a function type with at least one parameter (never a valid `xa-try` thunk).
def xa_gtyp_fn_arity_pos_p(tp, dyn):
    d = xa_gtyp_deref(tp, head(dyn))
    return (pairp(d) and (al_equal(head(d), "fn") and (pairp(tail(d)) and pairp(nth(1, d)))))

# A call head still names the builtin (no local binding or module function shadows it), so a type test through it
# may narrow its argument.
def xa_gtyp_builtin_head_p(hs, env, state):
    return (al_bool((xa_sb_has_p(hs, head(env)) is None)) and al_bool((xa_sb_has_p(hs, state[1]) is None)))

# Maps a canonical union member type to the runtime kind name predicate narrowing reasons about, or `nil`
# when the member's runtime kind is not statically known (rigid type parameters, unification variables).
def xa_gtyp_member_kind(m):
    if stringp(m):
        if al_truthy(xa_typ_is_struct_p(m)):
            return "struct"
        else:
            return m
    elif (pairp(m) is None):
        return None
    elif al_equal(head(m), "fn"):
        return "fn"
    elif al_equal(head(m), "vn"):
        return nth(1, m)
    elif (al_equal(head(m), "g") or al_equal(head(m), "m") or al_equal(head(m), "h")):
        c = nth(1, m)
        if al_truthy(xa_str_in(c, "list", "vec", "pvec", "map", "pair", "future", "pid", "tuple")):
            return c
        else:
            return "struct"
    else:
        return None

# Tests whether 1-arg builtin predicate `bn` is GUARANTEED true for every value of runtime kind `k`; the
# conservative gaps (`numberp` vs `f64`, `fixnump` vs a 61..64-bit `allowbig` `i64`, `symbolp` vs `bool`, `pairp`
# vs a `list`/`pair` that may be the empty list, `vecp` vs `pvec`, `__xa_plain_vec_p` vs raw `f64`/`i64` structs)
# are what keeps false-branch union narrowing sound.
def xa_gtyp_pred_kind_must_p(bn, k):
    if (k is None):
        return None
    elif al_equal(bn, "stringp"):
        return al_equal(k, "str")
    elif al_equal(bn, "f64p"):
        return al_equal(k, "f64")
    elif al_equal(bn, "numberp"):
        return (al_equal(k, "i64") or al_equal(k, "int"))
    elif al_equal(bn, "integerp"):
        return (al_equal(k, "i64") or al_equal(k, "int"))
    elif al_equal(bn, "symbolp"):
        return al_equal(k, "sym")
    elif al_equal(bn, "slicep"):
        return al_equal(k, "slice")
    elif al_equal(bn, "strbufp"):
        return al_equal(k, "strbuf")
    elif al_equal(bn, "pidp"):
        return al_equal(k, "pid")
    elif al_equal(bn, "pairp"):
        return None
    elif al_equal(bn, "mapp"):
        return al_equal(k, "map")
    elif al_equal(bn, "pvecp"):
        return al_equal(k, "pvec")
    elif al_equal(bn, "functionp"):
        return al_equal(k, "fn")
    elif al_equal(bn, "futurep"):
        return al_equal(k, "future")
    elif al_equal(bn, "vecp"):
        return xa_str_in(k, "vec", "tuple", "struct")
    elif al_equal(bn, "__xa_plain_vec_p"):
        return xa_str_in(k, "vec", "tuple")
    elif al_truthy(xa_str_in(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp")):
        return al_equal(k, al_sub(bn, 0, (al_len(bn) - 1)))
    else:
        return None

# Tests whether 1-arg builtin predicate `bn` CAN hold for some value of runtime kind `k` (unknown kinds always can).
def xa_gtyp_pred_kind_may_p(bn, k):
    if (k is None):
        return True
    elif al_equal(bn, "numberp"):
        return xa_str_in(k, "i64", "int", "num", "f64")
    elif al_equal(bn, "integerp"):
        return xa_str_in(k, "i64", "int", "num")
    elif al_equal(bn, "fixnump"):
        return xa_str_in(k, "i64", "int", "num")
    elif al_equal(bn, "f64p"):
        return (al_equal(k, "f64") or al_equal(k, "num"))
    elif al_equal(bn, "symbolp"):
        return (al_equal(k, "sym") or al_equal(k, "bool"))
    elif al_equal(bn, "pairp"):
        return (al_equal(k, "pair") or al_equal(k, "list"))
    elif (al_equal(bn, "vecp") or al_equal(bn, "__xa_plain_vec_p")):
        return xa_str_in(k, "vec", "tuple", "struct", "pvec")
    else:
        return xa_gtyp_pred_kind_must_p(bn, k)

# Keeps every union member whose runtime kind can satisfy `bn` (the true-branch partition).
def xa_gtyp_or_filter_may(bn, ms, acc):
    if (ms is None):
        return reverse(acc)
    else:
        return xa_gtyp_or_filter_may(bn, tail(ms), (
            cons(head(ms), acc)
            if al_truthy(xa_gtyp_pred_kind_may_p(bn, xa_gtyp_member_kind(head(ms))))
            else acc
        ))

# Keeps every union member for which `bn` is not guaranteed true (the sound false-branch partition).
def xa_gtyp_or_filter_keep(bn, ms, acc):
    if (ms is None):
        return reverse(acc)
    else:
        return xa_gtyp_or_filter_keep(bn, tail(ms), (
            acc
            if al_truthy(xa_gtyp_pred_kind_must_p(bn, xa_gtyp_member_kind(head(ms))))
            else cons(head(ms), acc)
        ))

# Narrows a closed-union local through a 1-arg builtin predicate, returning `(t . narrowed)` or `nil` when
# the branch learns nothing; `isopt` re-adds `"nil"` on the false branch because no such predicate holds for `nil`.
def xa_gtyp_narrow_or_pred(bn, ms, isopt, truth):
    if al_truthy(truth):
        sel = xa_gtyp_or_filter_may(bn, ms, None)
        if (sel is None):
            return None
        else:
            return cons(True, xa_gtyp_mk_or(sel))
    else:
        sel = xa_gtyp_or_filter_keep(bn, ms, None)
        if al_equal(xa_list_len(sel), xa_list_len(ms)):
            return None
        elif ((sel is None) and (isopt is None)):
            return None
        else:
            return cons(True, xa_gtyp_mk_or((cons("nil", sel) if al_truthy(isopt) else sel)))

# Tests whether a union member is exactly the concrete or generic struct/ADT named `base`.
def xa_gtyp_sp_member_must_p(base, m):
    return (
        al_equal(m, ("struct:" + base)) or
        (pairp(m) and (al_equal(head(m), "g") and al_equal(nth(1, m), base)))
    )

# Tests whether a union member could be the struct/ADT named `base`: an exact match, an unknown runtime
# kind, or (for a BOXED struct only) an anonymous vector-shaped member. A boxed struct is a tagged
# vector, so a `(vec ...)` / `(tuple ...)` member can carry the same length and tag slot and must survive
# the true-branch partition; an unboxed raw all-`i64` / all-`f64` struct is told apart precisely at
# runtime and keeps the sharper narrowing.
def xa_gtyp_sp_member_may_p(base, m, boxed):
    k = xa_gtyp_member_kind(m)
    return al_or(
        xa_gtyp_sp_member_must_p(base, m),
        lambda: (
            al_bool((k is None)) or
            (al_bool((not (boxed is None))) and (al_equal(k, "vec") or al_equal(k, "tuple")))
        )
    )

# Reports whether the struct/ADT named `base` is BOXED (a tagged vector) rather than an unboxed raw
# all-`i64` / all-`f64` struct; unknown names stay boxed, the conservative answer.
def xa_gtyp_struct_boxed_p(base, st0):
    srec = xa_sb_get_val(("struct:" + base), st0)
    if ((srec is None) or (numberp(head(srec)) is None)):
        return True
    else:
        isgen = al_bool((not (xa_sb_get_val((" ?gstruct:" + base), st0) is None)))
        isf64 = (xa_typ_all_f64_fields_p(tail(srec)) if (isgen is None) else None)
        isi64 = (
            (xa_typ_all_i64_fields_p(tail(srec)) if (isf64 is None) else None)
            if (isgen is None)
            else None
        )
        return (al_bool((isf64 is None)) and al_bool((isi64 is None)))

# True-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
def xa_gtyp_or_filter_sp_may(base, ms, boxed, acc):
    if (ms is None):
        return reverse(acc)
    else:
        return xa_gtyp_or_filter_sp_may(base, tail(ms), boxed, (cons(head(ms), acc) if al_truthy(xa_gtyp_sp_member_may_p(base, head(ms), boxed)) else acc))

# False-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
def xa_gtyp_or_filter_sp_keep(base, ms, acc):
    if (ms is None):
        return reverse(acc)
    else:
        return xa_gtyp_or_filter_sp_keep(base, tail(ms), (acc if al_truthy(xa_gtyp_sp_member_must_p(base, head(ms))) else cons(head(ms), acc)))

# Narrows a closed-union local through a compiler-generated struct/ADT predicate; `boxed` says whether
# the struct is a tagged vector, which decides if anonymous vector-shaped members survive the true branch.
def xa_gtyp_narrow_or_sp(base, ms, isopt, truth, boxed):
    if al_truthy(truth):
        sel = xa_gtyp_or_filter_sp_may(base, ms, boxed, None)
        if (sel is None):
            return None
        else:
            return cons(True, xa_gtyp_mk_or(sel))
    else:
        sel = xa_gtyp_or_filter_sp_keep(base, ms, None)
        if al_equal(xa_list_len(sel), xa_list_len(ms)):
            return None
        elif ((sel is None) and (isopt is None)):
            return None
        else:
            return cons(True, xa_gtyp_mk_or((cons("nil", sel) if al_truthy(isopt) else sel)))

# Narrows a local's generic type under a genuine `<Struct>-p` / `<Data>-p` test, covering nullable and closed-union
# locals; `strict` additionally requires the positive narrowing to be admissible (unknown, `vec`, `__err__`, a
# unification variable, or already that struct/ADT), as source-level `<base>-p` tests demand, while the
# compiler-generated raw-struct tests narrow unconditionally. `boxed` marks a tagged-vector layout,
# which an anonymous `(vec ...)` / `(tuple ...)` union member can impersonate. A struct/ADT whose declared fields
# make a definite effect claim (`xa-gtyp-nom-claim-p` under `subst`) is never narrowed INTO: the predicate checks
# only the tag and length, so a forged `(vec '__struct_holder2 io-router)` would pass for a pure one.
def xa_gtyp_narrow_struct_type(base, cur, truth, strict, boxed, subst):
    isopt = (pairp(cur) and al_equal(head(cur), "?"))
    inner = (nth(1, cur) if al_truthy(isopt) else cur)
    if al_truthy(xa_gtyp_or_p(inner)):
        return xa_gtyp_narrow_or_sp(base, nth(1, inner), isopt, truth, boxed)
    elif al_truthy(truth):
        if al_truthy(xa_gtyp_sp_member_must_p(base, inner)):
            return cons(True, inner)
        elif al_truthy(xa_gtyp_nom_claim_p(("struct:" + base), subst)):
            return None
        elif ((strict is None) or
            (inner is None) or
            al_equal(inner, "vec") or
            al_equal(inner, "__err__") or
            (pairp(inner) and (al_equal(head(inner), "uv") or al_equal(head(inner), "u")))):
            return cons(True, ("struct:" + base))
        else:
            return None
    elif (al_truthy(isopt) and al_truthy(xa_gtyp_sp_member_must_p(base, inner))):
        return cons(True, "nil")
    else:
        return None

# Reports whether `inner` is unknown (`any`/`uv`/`u`/`__err__`) or already equal to `target` for safe positive narrowing.
def xa_gtyp_narrow_scalar_ok_p(inner, target):
    return (
        al_bool((inner is None)) or
        (
            al_equal(inner, target) or
            (
                al_equal(inner, "__err__") or
                (pairp(inner) and (al_equal(head(inner), "uv") or al_equal(head(inner), "u")))
            )
        )
    )

# Tests whether 1-arg builtin predicate `bn` is exactly the kind test of a length-indexed vector term, so
# narrowing keeps the length index instead of collapsing to the unindexed kind.
def xa_gtyp_vn_pred_match_p(bn, inner):
    return (
        (
            al_equal(bn, (nth(1, inner) + "p")) or
            (al_equal(nth(1, inner), "vec") and al_equal(bn, "__xa_plain_vec_p"))
        )
        if al_truthy(xa_gtyp_vn_p(inner))
        else None
    )

# Names the 1-argument builtins `xa-gtyp-narrow-pred-type` actually narrows on. Every other builtin
# (`len`, `f64-vec-len`, `vec-len`, ...) only reads its argument, so a truthy result says nothing about
# the argument's type and must never narrow it (least of all to the bottom type `"__err__"`).
def xa_gtyp_narrow_pred_bn_p(bn):
    return (
        True
        if al_equal(bn, "strbufp")
        else al_or(
            xa_str_in(bn, "stringp", "f64p", "numberp", "integerp", "fixnump", "symbolp", "slicep", "pidp"),
            lambda: al_or(
                xa_str_in(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"),
                lambda: al_or(
                    xa_str_in(bn, "pvecp", "mapp", "pairp", "functionp", "futurep"),
                    lambda: xa_str_in(bn, "vecp", "__xa_plain_vec_p")
                )
            )
        )
    )

# Narrows a local variable's type `cur` when a 1-arg builtin predicate `bn` holds (`truth=t`) or fails (`truth=nil` on `(? T)`
# or a closed union), refining rigid `("tp" a)` to `("tp" a "vec")` under positive `vecp` (through a nullable `(? ("tp" a))`
# too) and leaving all other rigid type parameters unchanged. A builtin that is not a type predicate narrows nothing.
def xa_gtyp_narrow_pred_type(bn, cur, truth):
    isopt = (pairp(cur) and al_equal(head(cur), "?"))
    inner = (nth(1, cur) if al_truthy(isopt) else cur)
    if (xa_gtyp_narrow_pred_bn_p(bn) is None):
        return None
    elif al_truthy(xa_gtyp_or_p(inner)):
        return xa_gtyp_narrow_or_pred(bn, nth(1, inner), isopt, truth)
    elif (pairp(inner) and al_equal(head(inner), "tp")):
        if (al_truthy(truth) and al_equal(bn, "vecp")):
            return cons(True, ["tp", nth(1, inner), "vec"])
        else:
            return None
    elif (truth is None):
        if (al_truthy(isopt) and
            ((al_equal(bn, "stringp") and al_equal(inner, "str")) or
                (al_equal(bn, "f64p") and al_equal(inner, "f64")) or
                (al_equal(bn, "numberp") and (al_equal(inner, "i64") or al_equal(inner, "int"))) or
                (al_equal(bn, "integerp") and (al_equal(inner, "i64") or al_equal(inner, "int"))) or
                (al_equal(bn, "fixnump") and al_equal(inner, "i64")) or
                (al_equal(bn, "symbolp") and al_equal(inner, "sym")) or
                (al_equal(bn, "slicep") and al_equal(inner, "slice")) or
                (al_equal(bn, "strbufp") and al_equal(inner, "strbuf")) or
                (al_equal(bn, "pidp") and
                    (al_equal(inner, "pid") or
                        (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "pid")))) or
                al_truthy(xa_gtyp_vn_pred_match_p(bn, inner)) or
                (al_equal(bn, "i64-vecp") and al_equal(inner, "i64-vec")) or
                (al_equal(bn, "f64-vecp") and al_equal(inner, "f64-vec")) or
                (al_equal(bn, "f32-vecp") and al_equal(inner, "f32-vec")) or
                (al_equal(bn, "i32-vecp") and al_equal(inner, "i32-vec")) or
                (al_equal(bn, "u8-vecp") and al_equal(inner, "u8-vec")) or
                (al_equal(bn, "pvecp") and
                    (al_equal(inner, "pvec") or
                        (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "pvec")))) or
                (al_equal(bn, "mapp") and
                    (al_equal(inner, "map") or
                        (pairp(inner) and
                            (al_equal(head(inner), "g") or al_equal(head(inner), "m")) and
                            al_equal(nth(1, inner), "map")))) or
                (al_equal(bn, "pairp") and
                    (al_equal(inner, "pair") or
                        (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "pair")))) or
                (al_equal(bn, "functionp") and
                    (al_equal(inner, "fn") or (pairp(inner) and al_equal(head(inner), "fn")))) or
                (al_equal(bn, "futurep") and
                    (al_equal(inner, "future") or
                        (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "future")))) or
                (al_equal(bn, "vecp") and
                    (al_equal(inner, "vec") or
                        (stringp(inner) and al_truthy(xa_typ_is_struct_p(inner))) or
                        (pairp(inner) and al_equal(head(inner), "h") and al_equal(nth(1, inner), "vec")) or
                        (pairp(inner) and
                            al_equal(head(inner), "g") and
                            (not al_truthy(xa_str_in(nth(1, inner), "list", "pair", "map", "pvec", "future", "pid")))))))):
            return cons(True, "nil")
        else:
            return None
    elif al_truthy(xa_gtyp_vn_p(inner)):
        if al_truthy(xa_gtyp_vn_pred_match_p(bn, inner)):
            return cons(True, inner)
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "stringp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "str")):
            return cons(True, "str")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "f64p"):
        if (al_equal(inner, "num") or al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "f64"))):
            return cons(True, "f64")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "numberp"):
        if al_truthy(xa_str_in(inner, "i64", "int", "num", "f64")):
            return cons(True, inner)
        else:
            return None
    elif al_equal(bn, "integerp"):
        if al_equal(inner, "i64"):
            return cons(True, "i64")
        elif (al_equal(inner, "int") or al_equal(inner, "num")):
            return cons(True, "int")
        elif al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "int")):
            return cons(True, "int")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "fixnump"):
        if (al_truthy(xa_str_in(inner, "i64", "int", "num")) or
            al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "i64"))):
            return cons(True, "i64")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "symbolp"):
        if (al_equal(inner, "bool") or al_equal(inner, "nil")):
            return None
        elif al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "sym")):
            return cons(True, "sym")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "slicep"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "slice")):
            return cons(True, "slice")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "strbufp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "strbuf")):
            return cons(True, "strbuf")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "pidp"):
        if (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "pid")):
            return cons(True, inner)
        elif al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "pid")):
            return cons(True, "pid")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "i64-vecp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "i64-vec")):
            return cons(True, "i64-vec")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "f64-vecp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "f64-vec")):
            return cons(True, "f64-vec")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "f32-vecp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "f32-vec")):
            return cons(True, "f32-vec")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "i32-vecp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "i32-vec")):
            return cons(True, "i32-vec")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "u8-vecp"):
        if al_truthy(xa_gtyp_narrow_scalar_ok_p(inner, "u8-vec")):
            return cons(True, "u8-vec")
        else:
            return cons(True, "__err__")
    elif al_equal(bn, "pvecp"):
        if (al_equal(inner, "pvec") or
            (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "pvec"))):
            return cons(True, inner)
        else:
            return cons(True, "pvec")
    elif al_equal(bn, "mapp"):
        if (al_equal(inner, "map") or
            (pairp(inner) and
                (al_equal(head(inner), "g") or al_equal(head(inner), "m")) and
                al_equal(nth(1, inner), "map"))):
            return cons(True, inner)
        else:
            return cons(True, "map")
    elif al_equal(bn, "pairp"):
        if (al_equal(inner, "pair") or
            al_equal(inner, "list") or
            (pairp(inner) and
                (al_equal(head(inner), "g") or al_equal(head(inner), "h")) and
                (al_equal(nth(1, inner), "pair") or al_equal(nth(1, inner), "list")))):
            return cons(True, inner)
        else:
            return cons(True, "pair")
    elif al_equal(bn, "functionp"):
        if (al_equal(inner, "fn") or (pairp(inner) and al_equal(head(inner), "fn"))):
            return cons(True, inner)
        else:
            return cons(True, "fn")
    elif al_equal(bn, "futurep"):
        if (al_equal(inner, "future") or
            (pairp(inner) and al_equal(head(inner), "g") and al_equal(nth(1, inner), "future"))):
            return cons(True, inner)
        else:
            return cons(True, "future")
    elif (al_equal(bn, "vecp") or al_equal(bn, "__xa_plain_vec_p")):
        if (al_equal(inner, "vec") or
            al_equal(inner, "pvec") or
            (stringp(inner) and al_truthy(xa_typ_is_struct_p(inner))) or
            (pairp(inner) and al_equal(head(inner), "h") and al_equal(nth(1, inner), "vec")) or
            (pairp(inner) and
                al_equal(head(inner), "g") and
                (not al_truthy(xa_str_in(nth(1, inner), "list", "pair", "map", "future", "pid"))))):
            return cons(True, inner)
        else:
            return cons(True, "vec")
    else:
        return None

# Verifies that top-level `<base>-p` is the unmodified compiler-generated struct or ADT predicate (not a user redef).
def xa_gtyp_gen_pred_p(rhn, base, funs, st0):
    frec = xa_sb_get_val(rhn, funs)
    if ((frec is None) or
        (not al_equal(nth(1, frec), 1)) or
        (pairp(nth(3, frec)) is None) or
        (not (tail(nth(3, frec)) is None))):
        return None
    else:
        b0 = head(nth(3, frec))
        srec = xa_sb_get_val(("struct:" + base), st0)
        if ((not (srec is None)) and numberp(head(srec)) and (head(srec) >= 0)):
            nf = head(srec)
            tag = string_to_symbol(("__struct_" + base))
            isgen = al_bool((not (xa_sb_get_val((" ?gstruct:" + base), st0) is None)))
            isf64 = (xa_typ_all_f64_fields_p(tail(srec)) if (isgen is None) else None)
            isi64 = (
                (xa_typ_all_i64_fields_p(tail(srec)) if (isf64 is None) else None)
                if (isgen is None)
                else None
            )
            if al_truthy(isf64):
                return al_equal(b0, [sym("__xa_raw_f64_struct_p"), sym("v"), nf, [sym("quote"), tag]])
            elif al_truthy(isi64):
                return al_equal(b0, [sym("__xa_raw_i64_struct_p"), sym("v"), nf, [sym("quote"), tag]])
            else:
                return (
                    (
                        (
                            (
                                lambda p1, p2:
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        lambda p2a, p2b:
                                                                            (
                                                                                pairp(p2a) and
                                                                                (
                                                                                    symbolp(head(p2a)) and
                                                                                    (
                                                                                        al_equal(xa_bi_name(str(head(p2a))), "fx=") and
                                                                                        (
                                                                                            al_equal(xa_list_len(tail(p2a)), 2) and
                                                                                            (
                                                                                                al_equal(nth(2, p2a), (nf + 1)) and
                                                                                                (
                                                                                                    pairp(nth(1, p2a)) and
                                                                                                    (
                                                                                                        symbolp(head(nth(1, p2a))) and
                                                                                                        (
                                                                                                            al_equal(xa_bi_name(str(head(nth(1, p2a)))), "vec-len") and
                                                                                                            (
                                                                                                                al_equal(xa_list_len(tail(nth(1, p2a))), 1) and
                                                                                                                (
                                                                                                                    al_equal(nth(1, nth(1, p2a)), sym("v")) and
                                                                                                                    (
                                                                                                                        pairp(p2b) and
                                                                                                                        (
                                                                                                                            symbolp(head(p2b)) and
                                                                                                                            (
                                                                                                                                al_equal(xa_bi_name(str(head(p2b))), "eq") and
                                                                                                                                (
                                                                                                                                    al_equal(xa_list_len(tail(p2b)), 2) and
                                                                                                                                    (
                                                                                                                                        al_equal(nth(2, p2b), [sym("quote"), tag]) and
                                                                                                                                        (
                                                                                                                                            pairp(nth(1, p2b)) and
                                                                                                                                            (
                                                                                                                                                symbolp(head(nth(1, p2b))) and
                                                                                                                                                (
                                                                                                                                                    al_equal(xa_bi_name(str(head(nth(1, p2b)))), "vec-ref") and
                                                                                                                                                    (
                                                                                                                                                        al_equal(xa_list_len(tail(nth(1, p2b))), 2) and
                                                                                                                                                        (al_equal(nth(1, nth(1, p2b)), sym("v")) and al_equal(nth(2, nth(1, p2b)), 0))
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                    )(nth(1, p2), nth(2, p2))
                                                                    if al_equal(xa_list_len(tail(p2)), 2)
                                                                    else None
                                                                )
                                                                if al_equal(head(p2), sym("and"))
                                                                else None
                                                            )
                                                            if pairp(p2)
                                                            else None
                                                        )
                                                        if (al_equal(str(head(p1)), "__xa_plain_vec_p") or al_equal(xa_bi_name(str(head(p1))), "vecp"))
                                                        else None
                                                    )
                                                    if al_equal(nth(1, p1), sym("v"))
                                                    else None
                                                )
                                                if al_equal(xa_list_len(tail(p1)), 1)
                                                else None
                                            )
                                            if symbolp(head(p1))
                                            else None
                                        )
                                        if pairp(p1)
                                        else None
                                    )
                            )(nth(1, b0), nth(2, b0))
                            if al_equal(xa_list_len(tail(b0)), 2)
                            else None
                        )
                        if al_equal(head(b0), sym("and"))
                        else None
                    )
                    if pairp(b0)
                    else None
                )
        elif ((not (srec is None)) and
            numberp(head(srec)) and
            al_equal(head(srec), -1) and
            pairp(tail(srec))):
            drec = tail(srec)
            dbase = head(drec)
            dhi = (dbase + xa_list_len(nth(1, drec)))
            return al_equal(b0, [
                sym("if"),
                [sym("vecp"), sym("x")],
                [
                    sym("if"),
                    [sym(">="), [sym("vec-len"), sym("x")], 1],
                    [
                        sym("let"),
                        [[sym("__dt"), [sym("vec-ref"), sym("x"), 0]]],
                        [
                            sym("if"),
                            [sym("numberp"), sym("__dt")],
                            [sym("if"), [sym(">="), sym("__dt"), dbase], [sym("<"), sym("__dt"), dhi], None],
                            None
                        ]
                    ],
                    None
                ],
                None
            ])
        else:
            return None

# Pushes every condition in `xs` paired with polarity `truth` onto narrowing worklist `stk`.
def xa_gtyp_narrow_push(xs, truth, stk):
    if (xs is None):
        return stk
    else:
        return xa_gtyp_narrow_push(tail(xs), truth, cons(cons(head(xs), truth), stk))

# Polarity-aware flow-sensitive type narrowing for `if`, `cond`, `and`, `or` handling nullable vars,
# `(null x)`, `(not c)`, builtin type predicates, genuine `<struct>-p`/`<data>-p` predicates, and ADT tags.
def xa_gtyp_narrow_env_loop(stk, env, state, dyn):
    if (stk is None):
        return env
    else:
        it = head(stk)
        c = head(it)
        truth = tail(it)
        rem = tail(stk)
        mset = state[4]
        if (symbolp(c) and (not (c is None))):
            vnm = str(c)
            hit = (None if al_truthy(xa_sb_has_p(vnm, mset)) else xa_avl_get(vnm, head(env)))
            if (hit is None):
                return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
            else:
                cur = xa_gtyp_deref(tail(hit), head(dyn))
                if (pairp(cur) and al_equal(head(cur), "?")):
                    return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, (nth(1, cur) if al_truthy(truth) else "nil"), env), state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
        elif (not (pairp(c) and symbolp(head(c)))):
            return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
        else:
            hd = head(c)
            args = tail(c)
            __xar_case_k = hd
            if al_equal(__xar_case_k, sym("and")):
                if al_truthy(truth):
                    return xa_gtyp_narrow_env_loop(xa_gtyp_narrow_push(reverse(args), True, rem), env, state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
            elif al_equal(__xar_case_k, sym("or")):
                if (truth is None):
                    return xa_gtyp_narrow_env_loop(xa_gtyp_narrow_push(reverse(args), None, rem), env, state, dyn)
                elif (pairp(args) and (tail(args) is None)):
                    return xa_gtyp_narrow_env_loop(cons(cons(head(args), True), rem), env, state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
            elif al_equal(__xar_case_k, sym("not")):
                if (al_truthy(xa_gtyp_unshadowed_bi_p("not", env, state)) and pairp(args) and (tail(args) is None)):
                    return xa_gtyp_narrow_env_loop(cons(cons(head(args), al_bool((not al_truthy(truth)))), rem), env, state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
            elif al_equal(__xar_case_k, sym("null")):
                if (al_truthy(xa_gtyp_unshadowed_bi_p("null", env, state)) and
                    pairp(args) and
                    (tail(args) is None) and
                    symbolp(head(args)) and
                    (not (head(args) is None))):
                    vnm = str(head(args))
                    hit = (None if al_truthy(xa_sb_has_p(vnm, mset)) else xa_avl_get(vnm, head(env)))
                    if (hit is None):
                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                    else:
                        cur = xa_gtyp_deref(tail(hit), head(dyn))
                        if (al_truthy(truth) and
                            ((cur is None) or
                                al_equal(cur, "nil") or
                                al_equal(cur, "bool") or
                                al_equal(cur, "__err__") or
                                (pairp(cur) and
                                    (al_equal(head(cur), "?") or al_equal(head(cur), "uv") or al_equal(head(cur), "u"))))):
                            return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, "nil", env), state, dyn)
                        elif ((truth is None) and pairp(cur) and al_equal(head(cur), "?")):
                            return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, nth(1, cur), env), state, dyn)
                        else:
                            return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
            else:
                rhn = str(hd)
                bn = xa_bi_name(rhn)
                if (al_equal(bn, "not") and
                    al_truthy(xa_gtyp_unshadowed_bi_p(rhn, env, state)) and
                    pairp(args) and
                    (tail(args) is None)):
                    return xa_gtyp_narrow_env_loop(cons(cons(head(args), al_bool((not al_truthy(truth)))), rem), env, state, dyn)
                elif (al_equal(bn, "null") and
                    al_truthy(xa_gtyp_unshadowed_bi_p(rhn, env, state)) and
                    pairp(args) and
                    (tail(args) is None) and
                    symbolp(head(args)) and
                    (not (head(args) is None))):
                    vnm = str(head(args))
                    hit = (None if al_truthy(xa_sb_has_p(vnm, mset)) else xa_avl_get(vnm, head(env)))
                    if (hit is None):
                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                    else:
                        cur = xa_gtyp_deref(tail(hit), head(dyn))
                        if (al_truthy(truth) and
                            ((cur is None) or
                                al_equal(cur, "nil") or
                                al_equal(cur, "bool") or
                                al_equal(cur, "__err__") or
                                (pairp(cur) and
                                    (al_equal(head(cur), "?") or al_equal(head(cur), "uv") or al_equal(head(cur), "u"))))):
                            return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, "nil", env), state, dyn)
                        elif ((truth is None) and pairp(cur) and al_equal(head(cur), "?")):
                            return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, nth(1, cur), env), state, dyn)
                        else:
                            return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                elif (pairp(args) and (tail(args) is None) and symbolp(head(args)) and (not (head(args) is None))):
                    vnm = str(head(args))
                    hit = (None if al_truthy(xa_sb_has_p(vnm, mset)) else xa_avl_get(vnm, head(env)))
                    if (hit is None):
                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                    else:
                        cur = xa_gtyp_deref(tail(hit), head(dyn))
                        is_std_pvecp = (
                            al_equal(rhn, "pvecp") and
                            (
                                al_bool((xa_avl_get("pvecp", head(env)) is None)) and
                                (al_bool((state[13] is None)) or al_bool((xa_sb_get_val(" ?user_std:pvecp", state[3]) is None)))
                            )
                        )
                        bi_res = (
                            xa_gtyp_narrow_pred_type(bn, cur, truth)
                            if (al_truthy(xa_gtyp_unshadowed_bi_p(rhn, env, state)) or al_truthy(is_std_pvecp))
                            else None
                        )
                        if (not (bi_res is None)):
                            return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(bi_res), env), state, dyn)
                        else:
                            rlen = al_len(rhn)
                            if (al_truthy(state[14]) and
                                (rlen > 2) and
                                al_num_eq(al_at(rhn, al_wrap((rlen - 2))), 45) and
                                (al_num_eq(al_at(rhn, al_wrap((rlen - 1))), 112) or
                                    al_num_eq(al_at(rhn, al_wrap((rlen - 1))), 80)) and
                                (xa_avl_get(rhn, head(env)) is None)):
                                low = string_downcase(rhn)
                                st0 = state[3]
                                base = al_sub(low, 0, al_wrap((rlen - 2)))
                                if ((al_truthy(xa_sb_has_p(("struct:" + base), st0)) or
                                        al_truthy(xa_sb_has_p(("data:" + base), st0))) and
                                    al_truthy(xa_gtyp_gen_pred_p(rhn, base, state[1], st0))):
                                    sres = xa_gtyp_narrow_struct_type(base, cur, truth, True, xa_gtyp_struct_boxed_p(base, st0), head(dyn))
                                    if (sres is None):
                                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                                    else:
                                        return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(sres), env), state, dyn)
                                else:
                                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                            else:
                                return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                elif (al_equal(rhn, "__xa_raw_f64_struct_p") or al_equal(rhn, "__xa_raw_i64_struct_p")):
                    spr = xa_struct_match_test_pair(c)
                    if ((spr is None) or al_truthy(xa_sb_has_p(head(spr), mset))):
                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                    else:
                        vnm = head(spr)
                        base = tail(spr)
                        hit = xa_avl_get(vnm, head(env))
                        if (hit is None):
                            return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                        else:
                            cur = xa_gtyp_deref(tail(hit), head(dyn))
                            sres = xa_gtyp_narrow_struct_type(base, cur, truth, None, None, head(dyn))
                            if (sres is None):
                                return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                            else:
                                return xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(sres), env), state, dyn)
                elif (al_truthy(truth) and al_truthy(state[14])):
                    pr = xa_gtyp_tag_eq_pair(c, env, state)
                    if (pr is None):
                        return xa_gtyp_narrow_env_loop(rem, env, state, dyn)
                    else:
                        return xa_gtyp_narrow_env_loop(rem, xa_gtyp_refine_adt_var(head(pr), tail(pr), env, state, dyn), state, dyn)
                else:
                    return xa_gtyp_narrow_env_loop(rem, env, state, dyn)

# Entry point refining `env` along the truthy branch of `condexpr`.
def xa_gtyp_if_then_env(condexpr, env, state, dyn):
    return xa_gtyp_narrow_env_loop([cons(condexpr, True)], env, state, dyn)

# Entry point refining `env` along the falsy branch of `condexpr` (else-branch of `if`, subsequent `cond` arms, later `or` operands).
def xa_gtyp_if_else_env(condexpr, env, state, dyn):
    return xa_gtyp_narrow_env_loop([cons(condexpr, None)], env, state, dyn)

# Refines a generic or concrete ADT scrutinee's per-field types inside a `case` arm (supporting unshadowed
# `(vec-ref v 0)` and `match`-generated `(if _ (__xa_b_vec-ref v 0) -1)` scrutinees with non-negative tag).
def xa_gtyp_case_arm_env(scrut, cl, env, state, dyn):
    if (pairp(head(cl)) and (tail(head(cl)) is None) and numberp(head(head(cl)))):
        tagk = head(head(cl))
        is_if = (
            pairp(scrut) and
            (
                symbolp(head(scrut)) and
                (al_equal(str(head(scrut)), "if") and al_equal(xa_list_len(tail(scrut)), 3))
            )
        )
        s0 = (
            (nth(2, scrut) if ((tagk >= 0) and al_equal(nth(3, scrut), -1)) else None)
            if al_truthy(is_if)
            else scrut
        )
        rhn = (str(head(s0)) if (pairp(s0) and symbolp(head(s0))) else "")
        shn = xa_bi_name(rhn)
        if (al_equal(shn, "vec-ref") and
            al_truthy(xa_gtyp_unshadowed_bi_p(rhn, env, state)) and
            al_equal(xa_list_len(tail(s0)), 2) and
            symbolp(nth(1, s0)) and
            al_equal(nth(2, s0), 0)):
            return xa_gtyp_refine_adt_var(str(nth(1, s0)), tagk, env, state, dyn)
        else:
            return env
    else:
        return env

# True when any type-argument position `idx .. n-1` of `name` is non-covariant (`'strict`, `'inv`, or `'contra`).
def xa_gtyp_has_noncov_pos_p(name, mode, idx, n, subst):
    if (idx >= n):
        return None
    elif (not al_eq(xa_gtyp_inv_mode_at(name, mode, idx, subst), sym("cov"))):
        return True
    else:
        return xa_gtyp_has_noncov_pos_p(name, mode, (idx + 1), n, subst)

# True when expected type `tk` is an invariant/contravariant container/nominal or function type whose
# argument position may constrain a shared type variable more tightly than an earlier argument.
def xa_gtyp_inv_container_p(tk, subst):
    d = xa_gtyp_deref(tk, subst)
    if (pairp(d) and (al_equal(head(d), "g") or al_equal(head(d), "m")) and stringp(nth(1, d))):
        return xa_gtyp_has_noncov_pos_p(nth(1, d), xa_gtyp_inv_mode(nth(1, d)), 0, xa_list_len(nth(2, d)), subst)
    elif (pairp(d) and al_equal(head(d), "fn")):
        return True
    else:
        return None

# Non-raising pass of `xa-gtyp-chk-arg-pairs`: returns `(-1 . dyn)` when every argument fits its expected
# type (including effect-claim guards and unknown-value absorption), else `(i . dyn)` for the first failing index.
def xa_gtyp_arg_pairs_fit(args, exps, dyn, i):
    if ((args is None) or (exps is None)):
        return cons(-1, dyn)
    else:
        ta = head(args)
        tk = head(exps)
        if al_truthy(xa_gtyp_arg_skip_p(ta, tk, dyn)):
            return xa_gtyp_arg_pairs_fit(tail(args), tail(exps), (cons(xa_gtyp_absorb_unk_deep(tk, head(dyn)), tail(dyn)) if (ta is None) else dyn), (i + 1))
        else:
            ur = xa_gtyp_compat_one(ta, tk, dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_arg_pairs_fit(tail(args), tail(exps), tail(ur), (i + 1))
            else:
                return cons(i, dyn)

# Moves the 0-based element `i` of `xs` to the front while keeping all other elements in their original order.
def xa_gtyp_nth_front(i, xs):
    return xa_gtyp_nth_front_loop(i, xs, None)

# Tail-recursive worker of `xa-gtyp-nth-front`.
def xa_gtyp_nth_front_loop(i, xs, acc):
    if (pairp(xs) is None):
        return xa_rev_prepend(acc, xs)
    elif (i <= 0):
        return cons(head(xs), xa_rev_prepend(acc, tail(xs)))
    else:
        return xa_gtyp_nth_front_loop((i - 1), tail(xs), cons(head(xs), acc))

# Unifies actual call argument types against expected parameter types during generic checking. Arguments unify
# left to right; if a later invariant, contravariant, or function parameter fails to fit a variable already pinned
# more loosely by an earlier argument (e.g. `(two-s (Sink (? i64)) (Sink i64))`), retries once from the original
# substitution with that argument unified first, falling back to the original left-to-right diagnostic on failure.
def xa_gtyp_chk_arg_pairs(hn, args, exps, state, dyn):
    r = xa_gtyp_arg_pairs_fit(args, exps, dyn, 0)
    if (head(r) < 0):
        return tail(r)
    else:
        r2 = (
            xa_gtyp_arg_pairs_fit(xa_gtyp_nth_front(head(r), args), xa_gtyp_nth_front(head(r), exps), dyn, 0)
            if ((head(r) > 0) and al_truthy(xa_gtyp_inv_container_p(nth(head(r), exps), head(tail(r)))))
            else r
        )
        if (head(r2) < 0):
            return tail(r2)
        else:
            return xa_gtyp_chk_arg_pairs_raise(hn, args, exps, state, dyn)

# Raising left-to-right pass of `xa-gtyp-chk-arg-pairs`: raises capability errors on function sub-effect
# mismatches and type errors on all other mismatches.
def xa_gtyp_chk_arg_pairs_raise(hn, args, exps, state, dyn):
    if ((args is None) or (exps is None)):
        return dyn
    else:
        ta = head(args)
        tk = head(exps)
        if al_truthy(xa_gtyp_arg_skip_p(ta, tk, dyn)):
            return xa_gtyp_chk_arg_pairs_raise(hn, tail(args), tail(exps), state, (cons(xa_gtyp_absorb_unk_deep(tk, head(dyn)), tail(dyn)) if (ta is None) else dyn))
        else:
            ur = xa_gtyp_compat_one(ta, tk, dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_chk_arg_pairs_raise(hn, tail(args), tail(exps), state, tail(ur))
            else:
                da = xa_gtyp_deref(ta, head(dyn))
                dk = xa_gtyp_deref(tk, head(dyn))
                if (pairp(da) and
                    al_equal(head(da), "fn") and
                    pairp(dk) and
                    al_equal(head(dk), "fn") and
                    al_equal(xa_list_len(nth(1, da)), xa_list_len(nth(1, dk))) and
                    (not al_truthy(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(da), xa_gtyp_fn_eff(dk))))):
                    raise RuntimeError(("Capability error in " + (state[0] + (": function effect " + (xa_gtyp_fmt_eff(xa_gtyp_fn_eff(da)) + (" exceeds expected " + xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dk))))))))
                else:
                    raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected " + (xa_gtyp_fmt_eval(tk, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(ta, head(dyn), None)))))))))

# Recognizes an unshadowed list/vector literal constructor (`(list ...)`, `(vec ...)`, a quoted proper list or
# vector, or a `#(...)` literal). The type the checker infers for such an expression lists exactly the element
# types it is built from, so a heterogeneous one may be checked element by element against its expected type.
def xa_gtyp_lit_ctor_expr_p(e, env, state):
    return (
        (
            (
                (
                    (
                        lambda hs:
                            (xa_gtyp_builtin_head_p(hs, env, state) if (al_equal(hs, "list") or al_equal(hs, "vec")) else (((xa_proper_list_p(nth(1, e)) if pairp(nth(1, e)) else None) if pairp(tail(e)) else None) if al_equal(hs, "quote") else (True if al_equal(hs, "__xa_vec_lit") else None)))
                    )(string_downcase(str(head(e))))
                    if (not (head(e) is None))
                    else None
                )
                if symbolp(head(e))
                else None
            )
            if al_truthy(xa_proper_list_p(e))
            else None
        )
        if pairp(e)
        else None
    )

# Checks a heterogeneous literal's element types `es` one by one against the element type `u` of its expected
# immutable `(list u)` / `(vec u)` container, returning `(ok . dyn)`.
def xa_gtyp_lit_elems_fit(es, u, dyn):
    if (es is None):
        return cons(True, dyn)
    else:
        ur = xa_gtyp_compat_one(head(es), u, dyn)
        if al_truthy(head(ur)):
            return xa_gtyp_lit_elems_fit(tail(es), u, tail(ur))
        else:
            return cons(None, dyn)

# Accepts the list/vector literal `e`, whose inferred heterogeneous type is `ta`, as the expected `(list U)` /
# `(vec U)` type `tk` of the same constructor when every element fits `U`, so `(list 1 "a")` is a
# `(list (or i64 str))`. Only a literal qualifies: a bound variable's heterogeneous type may come from a join
# that kept one branch's element types. Returns `(ok . dyn)`, `ok` nil when the rule does not apply.
def xa_gtyp_lit_fit(e, ta, tk, env, state, dyn):
    da = xa_gtyp_deref(ta, head(dyn))
    dk = xa_gtyp_deref(tk, head(dyn))
    if (pairp(da) and
        al_equal(head(da), "h") and
        (not (xa_gtyp_het_elems(da) is None)) and
        pairp(dk) and
        al_equal(head(dk), "g") and
        al_equal(nth(1, da), nth(1, dk)) and
        (al_equal(nth(1, da), "list") or
            (al_equal(nth(1, da), "vec") and
                (not (xa_gtyp_het_distinct(xa_gtyp_het_elems(da), head(dyn), None, 0) is None)))) and
        al_equal(xa_list_len(nth(2, dk)), 1) and
        al_truthy(xa_gtyp_lit_ctor_expr_p(e, env, state))):
        return xa_gtyp_lit_elems_fit(xa_gtyp_het_elems(da), head(nth(2, dk)), dyn)
    else:
        return cons(None, dyn)

# Replaces the type of every list/vector literal argument that `xa-gtyp-lit-fit` accepts with its expected type,
# so the ordinary argument check that follows sees a fitting container, and gives an inline `lambda` argument a
# provisional result variable (`xa-gtyp-lam-arg-provisional`); returns `(arg-types . dyn)`.
def xa_gtyp_lit_args(exprs, tas, tks, env, state, dyn, acc):
    if ((pairp(exprs) is None) or (tas is None) or (tks is None)):
        return cons(xa_append_fast(reverse(acc), tas), dyn)
    else:
        fr = xa_gtyp_lit_fit(head(exprs), head(tas), head(tks), env, state, dyn)
        if al_truthy(head(fr)):
            return xa_gtyp_lit_args(tail(exprs), tail(tas), tail(tks), env, state, tail(fr), cons(head(tks), acc))
        else:
            pr = xa_gtyp_lam_arg_provisional(head(exprs), head(tas), head(tks), dyn)
            return xa_gtyp_lit_args(tail(exprs), tail(tas), tail(tks), env, state, tail(pr), cons(head(pr), acc))

# Gives an inline `lambda` argument `e` without a declared return type, whose body's type is still unknown (`nil`),
# a fresh result variable while it meets an expected function type `tk` of its arity: `xa-gtyp-refine-lambda-args`
# re-checks that body against the expected result right after the call's arguments unify, so the provisional `nil`
# must not absorb the expected result's variables into `any` (`xa-gtyp-absorb-unk-deep`) the way a function value
# of unknown result type does. Returns `(type . dyn)`.
def xa_gtyp_lam_arg_provisional(e, ta, tk, dyn):
    da = xa_gtyp_deref(ta, head(dyn))
    dk = xa_gtyp_unwrap_opt(tk, head(dyn))
    if (pairp(e) and
        symbolp(head(e)) and
        al_equal(str(head(e)), "lambda") and
        pairp(tail(e)) and
        pairp(tail(tail(e))) and
        pairp(da) and
        al_equal(head(da), "fn") and
        (nth(2, da) is None) and
        pairp(dk) and
        al_equal(head(dk), "fn") and
        al_equal(xa_list_len(nth(1, e)), xa_list_len(nth(1, dk))) and
        (nth(2, xa_parse_lambda_hdr(tail(e))) is None)):
        gid = tail(dyn)
        return cons(xa_gtyp_mk_fn(nth(1, da), ["uv", gid], xa_gtyp_fn_eff(da)), cons(head(dyn), (gid + 1)))
    else:
        return cons(ta, dyn)

# Unifies builtin call arguments, skipping unconstrained actuals before consulting the signature table.
# `symbol-to-string` also accepts the bool and nil singletons alongside symbols.
def xa_gtyp_chk_bi_args(hn, argc, args, idx, state, dyn):
    if (args is None):
        return dyn
    else:
        ta = head(args)
        tk = (None if (ta is None) else xa_gtyp_norm_base(xa_typ_builtin_arg_type(hn, argc, idx)))
        if ((tk is None) or
            (al_equal(hn, "symbol-to-string") and
                al_equal(argc, 1) and
                al_truthy((lambda da: (al_equal(da, "bool") or al_equal(da, "nil")))(xa_gtyp_deref(ta, head(dyn)))))):
            return xa_gtyp_chk_bi_args(hn, argc, tail(args), (idx + 1), state, dyn)
        else:
            ur = xa_gtyp_compat_one(ta, tk, dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_chk_bi_args(hn, argc, tail(args), (idx + 1), state, tail(ur))
            else:
                raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected " + (xa_gtyp_fmt_eval(tk, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(ta, head(dyn), None)))))))))

# Tests whether a dereferenced type term is any kind of list (`"list"`, `("g" "list" _)`, `("h" "list")`).
def xa_gtyp_is_list_like_p(t0):
    return (
        al_equal(t0, "list") or
        (
            pairp(t0) and
            ((al_equal(head(t0), "g") or al_equal(head(t0), "h")) and al_equal(nth(1, t0), "list"))
        )
    )

# Tests whether a dereferenced type term is any kind of vector (`"vec"`, `("g" "vec"|"tuple" _)`, `("h" "vec" _)`).
def xa_gtyp_is_vec_like_p(t0):
    return (
        al_equal(t0, "vec") or
        (
            (pairp(t0) and (al_equal(head(t0), "h") and al_equal(nth(1, t0), "vec"))) or
            (
                pairp(t0) and
                (al_equal(head(t0), "g") and (al_equal(nth(1, t0), "vec") or al_equal(nth(1, t0), "tuple")))
            )
        )
    )

# Joins a non-empty list of element types under `dyn`, promoting `nil` + `T` to `(? T)`, widening mixed
# list-of-lists / vec-of-vecs to `"list"` / `"vec"`, keeping typed pids of differing protocols apart as their
# closed union, and returning `"__het__"` on unrelated concrete conflicts. A kept element type has its bottom slots
# filled from the other (`xa-gtyp-bot-keep`), so `(list (Some r) (None))` stays `(list (Opt R))`.
def xa_gtyp_join_list_loop(xs, acc, hasany, dyn):
    if (xs is None):
        return cons((None if al_truthy(hasany) else acc), dyn)
    else:
        subst = head(dyn)
        d1 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(acc, subst))
        d2 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(head(xs), subst))
        if al_equal(d2, "__err__"):
            return xa_gtyp_join_list_loop(tail(xs), d1, hasany, dyn)
        elif al_equal(d1, "__err__"):
            return xa_gtyp_join_list_loop(tail(xs), d2, hasany, dyn)
        elif (d2 is None):
            return xa_gtyp_join_list_loop(tail(xs), d1, True, dyn)
        elif (d1 is None):
            return xa_gtyp_join_list_loop(tail(xs), d2, True, dyn)
        elif (al_equal(d1, "nil") and al_equal(d2, "nil")):
            return xa_gtyp_join_list_loop(tail(xs), "nil", hasany, dyn)
        elif al_equal(d1, "nil"):
            return xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_opt_k(d2, True), hasany, dyn)
        elif al_equal(d2, "nil"):
            return xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_opt_k(d1, True), hasany, dyn)
        elif (((pairp(d1) and al_equal(head(d1), "uv")) or (pairp(d2) and al_equal(head(d2), "uv"))) and
            (not al_equal(d1, d2))):
            return xa_gtyp_join_list_loop(tail(xs), d1, True, dyn)
        else:
            ur = xa_gtyp_unify_one(d1, d2, dyn)
            if al_truthy(head(ur)):
                dyn1 = tail(ur)
                return xa_gtyp_join_list_loop(tail(xs), xa_gtyp_bot_keep(d1, d2, head(dyn1)), hasany, dyn1)
            else:
                ur2 = xa_gtyp_unify_one(d2, d1, dyn)
                if al_truthy(head(ur2)):
                    dyn1 = tail(ur2)
                    return xa_gtyp_join_list_loop(tail(xs), xa_gtyp_bot_keep(d2, d1, head(dyn1)), hasany, dyn1)
                elif (al_truthy(xa_gtyp_is_list_like_p(d1)) and al_truthy(xa_gtyp_is_list_like_p(d2))):
                    return xa_gtyp_join_list_loop(tail(xs), "list", hasany, dyn)
                elif (al_truthy(xa_gtyp_is_vec_like_p(d1)) and al_truthy(xa_gtyp_is_vec_like_p(d2))):
                    return xa_gtyp_join_list_loop(tail(xs), "vec", hasany, dyn)
                elif (al_truthy(xa_gtyp_typed_pids_p(d1)) and al_truthy(xa_gtyp_typed_pids_p(d2))):
                    return xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_or([d1, d2]), hasany, dyn)
                else:
                    return cons("__het__", dyn)

# Tests whether a dereferenced type is a typed pid `(pid M)`, a closed union of typed pids, or a nullable one
# (a `nil` element joined first), so a container literal mixing protocols types its elements as their union
# instead of the gradual heterogeneous `any`.
def xa_gtyp_typed_pids_p(d):
    if al_truthy(xa_gtyp_or_p(d)):
        return xa_gtyp_typed_pid_all_p(nth(1, d))
    elif (pairp(d) and al_equal(head(d), "?") and pairp(tail(d))):
        return xa_gtyp_typed_pids_p(nth(1, d))
    else:
        return (pairp(d) and (al_equal(head(d), "g") and al_equal(nth(1, d), "pid")))

# Tests whether every closed-union member is a typed pid `(pid M)`.
def xa_gtyp_typed_pid_all_p(ms):
    if (ms is None):
        return True
    elif (pairp(head(ms)) and al_equal(head(head(ms)), "g") and al_equal(nth(1, head(ms)), "pid")):
        return xa_gtyp_typed_pid_all_p(tail(ms))
    else:
        return None

# Entry point joining element types of a container literal into a single element type, `nil`, or `"__het__"`.
def xa_gtyp_join_list(xs, dyn):
    if (xs is None):
        return cons(None, dyn)
    else:
        d0 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(head(xs), head(dyn)))
        hasany = al_bool((d0 is None))
        return xa_gtyp_join_list_loop(tail(xs), d0, hasany, dyn)

# Infers the container type of an untagged `(vec ...)` call from its element types (`("g" "vec" (T) arg_vals)`
# or `("h" "vec" arg_vals)`), preserving per-slot literal types for fixed-arity `(tuple ...)` checking.
def xa_gtyp_eval_vec_elems(arg_vals, dyn):
    if (arg_vals is None):
        gid = tail(dyn)
        return cons(["g", "vec", [["uv", gid]], sym("empty")], cons(head(dyn), (gid + 1)))
    else:
        jr = xa_gtyp_join_list(arg_vals, dyn)
        jt = head(jr)
        dyn1 = tail(jr)
        if al_equal(jt, "__het__"):
            return cons(["h", "vec", arg_vals], dyn1)
        elif al_equal(jt, "__err__"):
            gid = tail(dyn1)
            return cons(["g", "vec", [["uv", gid]], arg_vals], cons(head(dyn1), (gid + 1)))
        elif (jt is None):
            return cons(["g", "vec", [None], arg_vals], dyn1)
        else:
            return cons(["g", "vec", [jt], arg_vals], dyn1)

# Replaces any unbound unification variables `("uv" ...)` left after constructor argument unification with
# `nil` (`any`) while preserving phantom bottom `"__err__"` slots (e.g. `None`) and concrete types.
def xa_gtyp_erase_unbound_uvs(uvs, subst, acc):
    if (uvs is None):
        return reverse(acc)
    else:
        d = xa_gtyp_deref(head(uvs), subst)
        return xa_gtyp_erase_unbound_uvs(tail(uvs), subst, cons((None if (pairp(d) and al_equal(head(d), "uv")) else d), acc))

# Checks element-wise whether a candidate `(vec tag ...)` argument type list statically satisfies expected
# field types without throwing on mismatch; returns `(ok . updated-dyn)`.
def xa_gtyp_vec_fields_fit_loop(vals, exps, dyn):
    if (vals is None):
        return cons(True, dyn)
    else:
        subst = head(dyn)
        da = xa_gtyp_deref(head(vals), subst)
        dk = xa_gtyp_deref(head(exps), subst)
        if ((dk is None) or al_equal(dk, "bool")):
            return xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), dyn)
        elif (pairp(dk) and al_equal(head(dk), "uv")):
            if (da is None):
                return xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), cons(xa_gtyp_absorb_unk_deep(dk, subst), tail(dyn)))
            else:
                ur = xa_gtyp_unify_one(da, dk, dyn)
                if al_truthy(head(ur)):
                    return xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), tail(ur))
                else:
                    return cons(None, dyn)
        elif ((da is None) or al_equal(da, "__err__")):
            return cons(None, dyn)
        elif (stringp(dk) and stringp(da) and (not al_equal(dk, da))):
            return cons(None, dyn)
        else:
            ur = xa_gtyp_compat_one(da, dk, dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), tail(ur))
            else:
                return cons(None, dyn)

# Verifies length parity and element-wise static type fit for a candidate struct/ADT `(vec ...)` call.
def xa_gtyp_vec_fields_fit_p(vals, exps, dyn):
    if (not al_equal(xa_list_len(vals), xa_list_len(exps))):
        return cons(None, dyn)
    else:
        return xa_gtyp_vec_fields_fit_loop(vals, exps, dyn)

# Infers struct/ADT/`pvec` types for `(vec tag ...)` and raw struct constructors only when arity, layout,
# and every element statically fit declared field types; otherwise infers untagged vector element types.
def xa_gtyp_eval_vec(hn, args_orig, arg_vals, state, dyn):
    st0 = state[3]
    fb = ("vec" if al_equal(hn, "vec") else None)
    if (pairp(args_orig) and
        pairp(head(args_orig)) and
        symbolp(head(head(args_orig))) and
        al_equal(str(head(head(args_orig))), "quote") and
        pairp(tail(head(args_orig))) and
        (tail(tail(head(args_orig))) is None) and
        symbolp(nth(1, head(args_orig)))):
        qs = string_downcase(str(nth(1, head(args_orig))))
        if (al_equal(qs, "__pvec") and al_equal(hn, "vec") and al_equal(xa_list_len(args_orig), 5)):
            return cons("pvec", dyn)
        elif ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
            sname = al_sub(qs, 9, al_len(qs))
            st = ("struct:" + sname)
            rec = xa_sb_get_val(st, st0)
            tm = xa_sb_get_val((" ?typmeta:" + sname), st0)
            if ((rec is None) or (head(rec) < 0) or (tm is None)):
                if al_equal(hn, "vec"):
                    return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                else:
                    return cons(None, dyn)
            else:
                nt = nth(0, tm)
                isgen = al_bool((nt > 0))
                israwf64 = (xa_typ_all_f64_fields_p(tail(rec)) if (isgen is None) else None)
                israwi64 = (
                    (xa_typ_all_i64_fields_p(tail(rec)) if (isgen is None) else None)
                    if (israwf64 is None)
                    else None
                )
                repok = ((al_bool((israwf64 is None)) and al_bool((israwi64 is None))) if al_equal(hn, "vec") else (israwf64 if al_equal(hn, "__xa_raw_f64_struct") else israwi64))
                if (repok is None):
                    if al_equal(hn, "vec"):
                        return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                    else:
                        return cons(None, dyn)
                elif (isgen is None):
                    exps = xa_gtyp_raw_list(nth(2, tm), None, st0, None)
                    fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn)
                    if al_truthy(head(fit)):
                        return cons(st, tail(fit))
                    elif al_equal(hn, "vec"):
                        return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                    else:
                        return cons(None, dyn)
                else:
                    tps = nth(1, tm)
                    fr = xa_gtyp_fresh_from_list(tps, None, tail(dyn))
                    tmap1 = head(fr)
                    dyn1 = cons(head(dyn), tail(fr))
                    uvs = xa_gtyp_uvs_from_tmap(tps, xa_gtyp_variant_tmap(tps, nth(2, tm), tmap1), None)
                    exps = xa_gtyp_raw_list(nth(2, tm), tmap1, st0, None)
                    fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn1)
                    if al_truthy(head(fit)):
                        dyn2 = tail(fit)
                        euvs = xa_gtyp_erase_unbound_uvs(uvs, head(dyn2), None)
                        return cons(xa_gtyp_resolve_eval(["g", sname, euvs], head(dyn2), None), dyn2)
                    elif al_equal(hn, "vec"):
                        return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                    else:
                        return cons(None, dyn)
        else:
            if al_equal(hn, "vec"):
                return xa_gtyp_eval_vec_elems(arg_vals, dyn)
            else:
                return cons(None, dyn)
    elif (al_equal(hn, "vec") and pairp(args_orig) and numberp(head(args_orig))):
        tagk = head(args_orig)
        dstr = xa_sb_get_val(("datatag:" + str(tagk)), st0)
        if (dstr is None):
            return xa_gtyp_eval_vec_elems(arg_vals, dyn)
        else:
            tname = al_sub(dstr, 7, al_len(dstr))
            dhit = xa_sb_get_val(("data:" + tname), st0)
            tm = xa_sb_get_val((" ?typmeta:" + tname), st0)
            if ((dhit is None) or (tm is None)):
                return xa_gtyp_eval_vec_elems(arg_vals, dyn)
            else:
                base = head(dhit)
                vmeta = nth(1, dhit)
                idx = (tagk - base)
                rawvars = nth(2, tm)
                if ((idx < 0) or (idx >= xa_list_len(vmeta)) or (idx >= xa_list_len(rawvars))):
                    return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                else:
                    nt = nth(0, tm)
                    if (nt <= 0):
                        exps = xa_gtyp_raw_list(tail(nth(idx, rawvars)), None, st0, None)
                        fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn)
                        if al_truthy(head(fit)):
                            return cons(dstr, tail(fit))
                        else:
                            return xa_gtyp_eval_vec_elems(arg_vals, dyn)
                    else:
                        tps = nth(1, tm)
                        fr = xa_gtyp_fresh_from_list(tps, None, tail(dyn))
                        tmap1 = head(fr)
                        dyn1 = cons(head(dyn), tail(fr))
                        fields = tail(nth(idx, rawvars))
                        uvs = xa_gtyp_uvs_from_tmap(tps, xa_gtyp_variant_tmap(tps, fields, tmap1), None)
                        exps = xa_gtyp_raw_list(fields, tmap1, st0, None)
                        fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn1)
                        if al_truthy(head(fit)):
                            dyn2 = tail(fit)
                            euvs = xa_gtyp_erase_unbound_uvs(uvs, head(dyn2), None)
                            return cons(xa_gtyp_resolve_eval(["g", tname, euvs], head(dyn2), None), dyn2)
                        else:
                            return xa_gtyp_eval_vec_elems(arg_vals, dyn)
    else:
        if al_equal(hn, "vec"):
            return xa_gtyp_eval_vec_elems(arg_vals, dyn)
        else:
            return cons(fb, dyn)

# Returns the element type (`"i64"` or `"f64"`) for `at`/`vec-ref` on primitive indexable types
# (`str`, `slice`, and packed typed vectors), or `nil` otherwise.
def xa_gtyp_eval_vecref_prim(t0, dyn):
    if (stringp(t0) and
        (al_equal(t0, "str") or
            al_equal(t0, "slice") or
            al_equal(t0, "i64-vec") or
            al_equal(t0, "i32-vec") or
            al_equal(t0, "u8-vec"))):
        return cons("i64", dyn)
    elif (al_equal(t0, "f64-vec") or al_equal(t0, "f32-vec")):
        return cons("f64", dyn)
    else:
        return cons(None, dyn)

# Widens an inferred map-literal builder `("m" "map" (K V))` on `put`/`map-put`, promoting `nil` + `T` to `(? T)`
# and marking concrete mismatches as `"__het__"` so heterogeneous option maps remain valid as `map` / `(map K any)`.
def xa_gtyp_put_inferred_map(margs, tk, tv, dyn):
    mk = nth(0, margs)
    mv = nth(1, margs)
    rk = (
        cons("__het__", dyn)
        if al_equal(mk, "__het__")
        else (
            lambda ur:
                (
                    cons(xa_gtyp_bot_keep(tk, mk, head(tail(ur))), tail(ur))
                    if al_truthy(head(ur))
                    else (
                        lambda jr:
                            (cons("__het__", dyn) if (head(jr) is None) else jr)
                    )(xa_gtyp_join2_strict(tk, mk, dyn, True))
                )
        )(xa_gtyp_unify_one(tk, mk, dyn))
    )
    nk = head(rk)
    dyn1 = tail(rk)
    rv = (
        cons("__het__", dyn1)
        if al_equal(mv, "__het__")
        else (
            lambda ur:
                (
                    cons(xa_gtyp_bot_keep(tv, mv, head(tail(ur))), tail(ur))
                    if al_truthy(head(ur))
                    else (
                        lambda jr:
                            (cons("__het__", dyn1) if (head(jr) is None) else jr)
                    )(xa_gtyp_join2_strict(tv, mv, dyn1, True))
                )
        )(xa_gtyp_unify_one(tv, mv, dyn1))
    )
    nv = head(rv)
    dyn2 = tail(rv)
    return cons(xa_gtyp_resolve_eval(["m", "map", [nk, nv]], head(dyn2), None), dyn2)

# Tests whether a dereferenced type term is bare `"pvec"` or parameterized `("g" "pvec" ...)`.
def xa_gtyp_is_pvec_type_p(t0):
    return (
        al_equal(t0, "pvec") or
        (pairp(t0) and (al_equal(head(t0), "g") and al_equal(nth(1, t0), "pvec")))
    )

# Tests whether a base type string names a packed flat vector (`i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
def xa_gtyp_packed_vec_str_p(t0):
    return (xa_str_in(t0, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec") if stringp(t0) else None)

# Tests whether a base type string names a non-container scalar type rejected by `vec-set`/`put`.
def xa_gtyp_scalar_str_p(t0):
    return (
        xa_str_in(t0, "i64", "f64", "bool", "str", "sym", "slice", "strbuf", "pid", "fn", "future", "nil")
        if stringp(t0)
        else None
    )

# Constant index of an indexing call on a DECLARED length-indexed vector; a length merely inferred from a
# `*-make` call yields `nil` so such a call keeps the runtime trap its `xa-try` callers expect.
def xa_gtyp_vecn_decl_idx(t0, args_orig):
    if al_truthy(xa_gtyp_vn_inferred_p(t0)):
        return None
    else:
        return nth(1, args_orig)

# Rejects a compile-time constant index that provably traps on a length-indexed vector, accepting the
# negative-from-the-end form `-N .. -1` exactly as the runtime does.
def xa_gtyp_chk_vecn_idx(hn, idx, n, state):
    if (numberp(idx) and (f64p(idx) is None) and ((idx < (0 - n)) or (idx >= n))):
        raise RuntimeError(("Type error in " + (state[0] + (": index " + (str(idx) + (" out of bounds for " + (hn + (" on a length-" + str(n) + " vector"))))))))
    else:
        return True

# Names the length-indexed vector kind a packed builtin operates on (`"f64-vec-ref"` -> `"f64-vec"`), or
# `nil` when `hn` is not one of the packed `*-ref` / `*-set` / `*-make` operations at that arity.
def xa_gtyp_packed_bi_kind(hn, argc):
    n = al_len(hn)
    if (al_equal(argc, 2) and (n > 4) and al_equal(al_sub(hn, (n - 4), n), "-ref")):
        return xa_gtyp_packed_kind_or_nil(al_sub(hn, 0, (n - 4)))
    elif (al_equal(argc, 3) and (n > 4) and al_equal(al_sub(hn, (n - 4), n), "-set")):
        return xa_gtyp_packed_kind_or_nil(al_sub(hn, 0, (n - 4)))
    elif (al_equal(argc, 2) and (n > 5) and al_equal(al_sub(hn, (n - 5), n), "-make")):
        return xa_gtyp_packed_kind_or_nil(al_sub(hn, 0, (n - 5)))
    else:
        return None

# Returns `k` when it names a packed flat vector kind, else `nil`.
def xa_gtyp_packed_kind_or_nil(k):
    if al_truthy(xa_vecn_packed_kind_p(k)):
        return k
    else:
        return None

# Names the packed vector kind CONSTRUCTED by a 1-argument `*-from-list` builtin, which is the only way
# `f64-vec` values are built, so `(f64-vec N)` stays an inhabitable type rather than a dead annotation.
def xa_gtyp_packed_fromlist_kind(hn, argc):
    n = al_len(hn)
    if (al_equal(argc, 1) and (n > 10) and al_equal(al_sub(hn, (n - 10), n), "-from-list")):
        return xa_gtyp_packed_kind_or_nil(al_sub(hn, 0, (n - 10)))
    else:
        return None

# Names the packed vector kind of a LENGTH-PRESERVING elementwise builtin (`f64-vec-add`, `f64-vec-mul`,
# `f64-vec-scale`, `f32-vec-add`, `f32-vec-scale`, `i32-vec-add`), whose result has exactly the length of
# its first argument; `*-set` keeps its length through `xa-gtyp-eval-packed-vecn`'s 3-argument path.
def xa_gtyp_packed_keeplen_kind(hn, argc):
    if (not al_equal(argc, 2)):
        return None
    elif al_truthy(xa_str_in(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale")):
        return "f64-vec"
    elif al_truthy(xa_str_in(hn, "f32-vec-add", "f32-vec-scale")):
        return "f32-vec"
    elif al_equal(hn, "i32-vec-add"):
        return "i32-vec"
    else:
        return None

# Reports whether `hn` at arity `argc` is a packed vector operation whose length-indexed behavior
# `xa-gtyp-eval-packed-vecn` refines (`*-ref` / `*-set` / `*-make`, `*-from-list`, length-preserving ops).
def xa_gtyp_packed_bi_p(hn, argc):
    return (
        al_bool((not (xa_gtyp_packed_bi_kind(hn, argc) is None))) or
        (
            al_bool((not (xa_gtyp_packed_fromlist_kind(hn, argc) is None))) or
            al_bool((not (xa_gtyp_packed_keeplen_kind(hn, argc) is None)))
        )
    )

# Length of a literal list argument (`(list e ...)`, `'(e ...)`, `nil`) written at a call site, or `nil`
# when the argument is anything else or `list` is shadowed by a local or user definition.
def xa_gtyp_lit_list_len(x, env, state):
    if (x is None):
        return 0
    elif al_equal(x, [sym("quote"), None]):
        return 0
    elif (pairp(x) is None):
        return None
    elif (symbolp(head(x)) and al_equal(str(head(x)), "quote") and al_equal(xa_list_len(tail(x)), 1)):
        q = nth(1, x)
        if (pairp(q) and al_truthy(xa_proper_list_p(q))):
            return xa_list_len(q)
        else:
            return None
    elif (symbolp(head(x)) and
        al_truthy(xa_proper_list_p(x)) and
        al_equal(xa_bi_name(str(head(x))), "list") and
        al_truthy(xa_gtyp_unshadowed_bi_p(str(head(x)), env, state))):
        return xa_list_len(tail(x))
    else:
        return None

# Refines a packed vector builtin on a length-indexed receiver: `*-make` and `*-from-list` with a literal
# length infer `(f64-vec N)`, an elementwise op keeps its first argument's length, `*-ref` / `*-set` reject
# a provably out-of-range constant index, and `*-set` keeps the length in its result. Returns `nil` when no
# length index is involved so the generic path applies.
def xa_gtyp_eval_packed_vecn(hn, argc, args_orig, arg_vals, env, state, dyn):
    vk = xa_gtyp_packed_bi_kind(hn, argc)
    if (vk is None):
        return xa_gtyp_eval_packed_vecn_ext(hn, argc, args_orig, arg_vals, env, state, dyn)
    elif al_equal(argc, 2):
        if al_equal(al_sub(hn, (al_len(hn) - 5), al_len(hn)), "-make"):
            nlit = head(args_orig)
            dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn)
            if al_truthy(xa_vecn_len_ok_p(nlit)):
                return cons(xa_gtyp_mk_vn_k(vk, xa_vecn_packed_elem(vk), nlit, sym("inf")), dyn1)
            else:
                return cons(vk, dyn1)
        else:
            t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
            if (xa_gtyp_vn_p(t0) is None):
                return None
            else:
                dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn)
                _b = xa_gtyp_chk_vecn_idx(hn, xa_gtyp_vecn_decl_idx(t0, args_orig), nth(3, t0), state)
                return cons(xa_vecn_packed_elem(vk), dyn1)
    else:
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if (xa_gtyp_vn_p(t0) is None):
            return None
        else:
            dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn)
            _b = xa_gtyp_chk_vecn_idx(hn, xa_gtyp_vecn_decl_idx(t0, args_orig), nth(3, t0), state)
            return cons(t0, dyn1)

# Length-index refinement of the packed builtins outside the `*-ref` / `*-set` / `*-make` trio: a
# `*-from-list` of a literal list of length `N` infers `(kind N)`, and an elementwise op inherits the
# length index of its first argument. Lengths inferred here stay marked `'inf`, so they type-check as
# `(f64-vec N)` without ever turning a runtime bounds trap into a compile-time rejection.
def xa_gtyp_eval_packed_vecn_ext(hn, argc, args_orig, arg_vals, env, state, dyn):
    fk = xa_gtyp_packed_fromlist_kind(hn, argc)
    if (not (fk is None)):
        nlit = xa_gtyp_lit_list_len(head(args_orig), env, state)
        dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn)
        if ((not (nlit is None)) and al_truthy(xa_vecn_len_ok_p(nlit))):
            return cons(xa_gtyp_mk_vn_k(fk, xa_vecn_packed_elem(fk), nlit, sym("inf")), dyn1)
        else:
            return cons(fk, dyn1)
    else:
        kk = xa_gtyp_packed_keeplen_kind(hn, argc)
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if ((kk is None) or (xa_gtyp_vn_p(t0) is None) or (al_equal(nth(1, t0), kk) is None)):
            return None
        else:
            dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn)
            return cons(xa_gtyp_mk_vn_k(kk, xa_vecn_packed_elem(kk), nth(3, t0), sym("inf")), dyn1)

# Explicit-stack test for effect information anywhere inside an instantiated type term: a function type
# carrying a non-empty effect annotation, or a bare effect argument. Only such a slot needs the precise
# closed union below; every other slot keeps the gradual `any` the checker already produced, so inference
# elsewhere is untouched.
def xa_gtyp_type_has_eff_p(stk):
    if (stk is None):
        return None
    else:
        t0 = head(stk)
        rem = tail(stk)
        if (pairp(t0) is None):
            return xa_gtyp_type_has_eff_p(rem)
        elif al_equal(head(t0), "eff"):
            return True
        elif (al_equal(head(t0), "fn") and al_truthy(xa_gtyp_eff_nonempty_p(xa_gtyp_fn_eff(t0)))):
            return True
        else:
            return xa_gtyp_type_has_eff_p(cons(head(t0), cons(tail(t0), rem)))

# Reports whether a parsed `("eff" mask evars)` record constrains anything at all (a capability bit or an
# effect variable); `!pure` and a missing annotation both constrain nothing.
def xa_gtyp_eff_nonempty_p(ef):
    return (pairp(ef) and (al_bool((not al_equal(nth(1, ef), 0))) or pairp(nth(2, ef))))

# Slot-`idx` raw field type of every ADT variant, instantiated under `tmap`; `nil` when any variant lacks
# that slot, because then the read says nothing at all about the value.
def xa_gtyp_adt_slot_types(vars, idx, tmap, st0, acc):
    if (vars is None):
        return reverse(acc)
    elif (pairp(head(vars)) is None):
        return None
    elif (xa_list_len(tail(head(vars))) < idx):
        return None
    else:
        return xa_gtyp_adt_slot_types(tail(vars), idx, tmap, st0, cons(xa_gtyp_raw_eval(nth((idx - 1), tail(head(vars))), tmap, st0, None), acc))

# Type of `(at adt idx)` when the variant is not statically known: the closed union of that slot across
# every variant, so a callback read out of an effect-parameterized ADT keeps its effect instead of
# decaying to gradual `any` and smuggling the capability past the checker. Slots that carry no effect at
# all stay `any`, exactly as before, because `match` already refines them far more precisely.
def xa_gtyp_adt_slot_type(vars, idx, tmap, st0):
    ts = xa_gtyp_adt_slot_types(vars, idx, tmap, st0, None)
    if ((ts is None) or (xa_gtyp_type_has_eff_p(ts) is None)):
        return None
    else:
        return xa_gtyp_mk_or(ts)

# Tests whether a dereferenced type can never hold a flat vector, tuple, struct or ADT value (the only values the
# runtime `vec-len` accepts), so the call is rejected statically; unknown and rigid types stay gradual.
def xa_gtyp_nonvec_known_p(t0):
    if stringp(t0):
        return al_bool((not (al_equal(t0, "vec") or
            al_equal(t0, "__err__") or
            al_equal(t0, "__het__") or
            al_truthy(xa_typ_is_struct_p(t0)))))
    elif (pairp(t0) and al_equal(head(t0), "fn")):
        return True
    elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
        return xa_str_in(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid")
    elif (pairp(t0) and al_equal(head(t0), "h")):
        return al_bool((not al_equal(nth(1, t0), "vec")))
    elif al_truthy(xa_gtyp_vn_p(t0)):
        return al_bool((not al_equal(nth(1, t0), "vec")))
    else:
        return None

# Tests whether a dereferenced type (or a nullable type's payload) is a scalar, function, future or pid, or a closed
# union with such a member, which the runtime `len` may reject; strings, slices, lists, maps, vectors and packed
# vectors stay legal.
def xa_gtyp_nolen_known_p(t0):
    if (pairp(t0) and al_equal(head(t0), "?")):
        return xa_gtyp_nolen_known_p(nth(1, t0))
    elif stringp(t0):
        return xa_str_in(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future")
    elif (pairp(t0) and al_equal(head(t0), "fn")):
        return True
    elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
        return xa_str_in(nth(1, t0), "future", "pid")
    elif al_truthy(xa_gtyp_or_p(t0)):
        return xa_gtyp_or_non_len_p(nth(1, t0))
    else:
        return None

# Tests whether a dereferenced type is a scalar, function, future, pid or map, or a closed union with a member the
# runtime `at` never indexes (see `xa-gtyp-or-non-idx-p`); strings, slices, lists, pairs, vectors and packed
# vectors stay legal.
def xa_gtyp_noidx_known_p(t0):
    if stringp(t0):
        return xa_str_in(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future", "map")
    elif (pairp(t0) and al_equal(head(t0), "fn")):
        return True
    elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
        return xa_str_in(nth(1, t0), "map", "future", "pid")
    elif al_truthy(xa_gtyp_or_p(t0)):
        return xa_gtyp_or_non_idx_p(nth(1, t0))
    else:
        return None

# Tests whether the module runs full generic checking (`--strict-types` or any parameterized annotation), where a
# builtin argument of a statically known wrong kind is rejected instead of left to the runtime check; untyped
# modules stay gradual even when inference derives a precise type.
def xa_gtyp_gen_ctx_p(state):
    return al_bool((not (xa_sb_has_p(" ?has_gen", state[3]) is None)))

# Infers element/field types of `vec-ref`/`at`, handling `(tuple T1 ... TN)` constant-index bounds and slot types,
# rejecting nullable `(? T)` and `pvec` (and non-vec targets on `vec-ref`), plus structs/ADTs/containers.
def xa_gtyp_eval_vecref(hn, args_orig, arg_vals, env, state, dyn):
    st0 = state[3]
    arg0 = head(args_orig)
    idx = nth(1, args_orig)
    t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
    if al_equal(t0, "__err__"):
        return cons("__err__", dyn)
    elif al_truthy(xa_gtyp_is_pvec_type_p(t0)):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" does not support pvec (use pvec-ref), got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif (pairp(t0) and al_equal(head(t0), "?")):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected non-nullable container, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif al_truthy(xa_gtyp_vn_p(t0)):
        if (al_equal(hn, "vec-ref") and (al_equal(nth(1, t0), "vec") is None)):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-ref expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        else:
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            _b = xa_gtyp_chk_vecn_idx(hn, (None if al_truthy(xa_gtyp_vn_inferred_p(t0)) else idx), nth(3, t0), state)
            return cons(xa_gtyp_resolve_eval(nth(2, t0), head(dyn1), None), dyn1)
    elif (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "tuple")):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        ts = nth(2, t0)
        n = xa_list_len(ts)
        if (numberp(idx) and (not f64p(idx))):
            ridx = ((n + idx) if (idx < 0) else idx)
            if ((ridx < 0) or (ridx >= n)):
                raise RuntimeError(("Type error in " + (state[0] + (": tuple index " + (str(idx) + (" out of bounds for " + (str(n) + "-tuple")))))))
            else:
                return cons(xa_gtyp_resolve_eval(nth(ridx, ts), head(dyn1), None), dyn1)
        else:
            jr = xa_gtyp_join_list(ts, dyn1)
            if (al_equal(head(jr), "__het__") and al_truthy(xa_gtyp_type_has_eff_p(ts))):
                return cons(xa_gtyp_mk_or(xa_gtyp_resolve_list(ts, head(tail(jr)), None)), tail(jr))
            else:
                return cons((None if al_equal(head(jr), "__het__") else head(jr)), tail(jr))
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(xa_list_len(nth(2, t0)), 1) and
        al_equal(nth(1, t0), "vec")):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        return cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(xa_list_len(nth(2, t0)), 1) and
        al_equal(nth(1, t0), "list")):
        if al_equal(hn, "at"):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-ref expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (pairp(t0) and al_equal(head(t0), "h")):
        if (al_equal(nth(1, t0), "vec") or (al_equal(hn, "at") and al_equal(nth(1, t0), "list"))):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons(None, dyn1)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif (al_equal(hn, "at") and al_equal(t0, "nil")):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        return cons("nil", dyn1)
    elif (al_equal(t0, "vec") or al_truthy(xa_gtyp_vec_tp_p(t0))):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        return cons(None, dyn1)
    elif (pairp(t0) and al_equal(head(t0), "tp")):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + ((" expected indexable, got " if al_equal(hn, "at") else " expected vec, got ") + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif (al_equal(hn, "at") and
        ((pairp(t0) and al_equal(head(t0), "fn")) or
            al_truthy(xa_gtyp_no_len_p(t0)) or
            (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_or_non_len_p(nth(1, t0)))) or
            (al_truthy(xa_gtyp_noidx_known_p(t0)) and al_truthy(xa_gtyp_gen_ctx_p(state))))):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to at expected str, list, vec, typed vec, or slice, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (al_equal(hn, "vec-ref") and
        ((pairp(t0) and al_equal(head(t0), "fn")) or
            (pairp(t0) and
                (al_equal(head(t0), "g") or al_equal(head(t0), "m")) and
                al_truthy(xa_str_in(nth(1, t0), "map", "pair", "future", "pid"))) or
            (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_or_non_vec_p(nth(1, t0)))) or
            (stringp(t0) and (not al_truthy(xa_typ_is_struct_p(t0)))))):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-ref expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (numberp(idx) and (idx >= 1)):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        vhit = (xa_avl_get(str(arg0), tail(env)) if (symbolp(arg0) and (not (tail(env) is None))) else None)
        if ((not (vhit is None)) and (idx <= xa_list_len(tail(vhit)))):
            return cons(nth((idx - 1), tail(vhit)), dyn1)
        elif (pairp(t0) and al_equal(head(t0), "g")):
            tm = xa_sb_get_val((" ?typmeta:" + nth(1, t0)), st0)
            if (tm is None):
                return cons(None, dyn1)
            elif (nth(3, tm) is None):
                rawfields = nth(2, tm)
                if (idx <= xa_list_len(rawfields)):
                    tmap = xa_gtyp_bind_tmap(nth(1, tm), nth(2, t0), None)
                    return cons(xa_gtyp_raw_eval(nth((idx - 1), rawfields), tmap, st0, None), dyn1)
                else:
                    return cons(None, dyn1)
            else:
                tmap = xa_gtyp_bind_tmap(nth(1, tm), nth(2, t0), None)
                return cons(xa_gtyp_adt_slot_type(nth(2, tm), idx, tmap, st0), dyn1)
        elif (stringp(t0) and al_truthy(xa_typ_is_struct_p(t0))):
            tm = xa_sb_get_val((" ?typmeta:" + al_sub(t0, 7, al_len(t0))), st0)
            if ((not (tm is None)) and (nth(3, tm) is None) and (idx <= xa_list_len(nth(2, tm)))):
                return cons(xa_gtyp_raw_eval(nth((idx - 1), nth(2, tm)), None, st0, None), dyn1)
            else:
                return cons(xa_gtyp_norm_base(xa_typ_st_field(t0, idx, st0)), dyn1)
        else:
            return xa_gtyp_eval_vecref_prim(t0, dyn1)
    else:
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
        return xa_gtyp_eval_vecref_prim(t0, dyn1)

# Preserves a nominal struct only for a literal, in-bounds data slot and a value compatible with its field.
# `vec any` carries no nominal type or field information, including for ADTs whose variant is unknown, and is also
# the result when the field's type has a bottom slot (a phantom type argument) the stored value may fill.
def xa_gtyp_eval_vecset_struct(hn, tp, name, targs, idx, tidx, tval, state, dyn):
    st0 = state[3]
    tm = xa_sb_get_val((" ?typmeta:" + name), st0)
    dyn1 = xa_gtyp_chk_arg_pairs(hn, [tidx], ["i64"], state, dyn)
    wide = ["g", "vec", [None]]
    if ((not (tm is None)) and
        (nth(3, tm) is None) and
        numberp(idx) and
        al_truthy(xa_fixnum_fits(idx)) and
        (idx >= 1) and
        (idx <= xa_list_len(nth(2, tm)))):
        tmap = xa_gtyp_bind_tmap(nth(1, tm), targs, None)
        expf = xa_gtyp_raw_eval(nth((idx - 1), nth(2, tm)), tmap, st0, None)
        if ((not (xa_gtyp_deref(expf, head(dyn1)) is None)) and (xa_gtyp_deref(tval, head(dyn1)) is None)):
            return cons(wide, dyn1)
        else:
            dyn2 = xa_gtyp_chk_arg_pairs(hn, [tval], [expf], state, dyn1)
            return cons(
                (
                    wide
                    if al_truthy(xa_gtyp_has_bot_p(expf, head(dyn2)))
                    else xa_gtyp_resolve_eval(tp, head(dyn2), None)
                ),
                dyn2
            )
    else:
        return cons(wide, dyn1)

# Explicit-stack strict-fit check for variable-index tuple updates: ensures `tval` does not rely on gradual `any` or
# unparameterized container wildcards (`vec`, `list`, `fn`, `(vec any)`, etc.) to satisfy a more specific slot type.
def xa_gtyp_slot_strict_fit_p(stk, subst):
    if (stk is None):
        return True
    else:
        pr = head(stk)
        rem = tail(stk)
        a = xa_gtyp_deref(head(pr), subst)
        b = xa_gtyp_deref(tail(pr), subst)
        if ((b is None) or al_equal(b, "__err__") or al_equal(a, "__err__")):
            return xa_gtyp_slot_strict_fit_p(rem, subst)
        elif (a is None):
            return None
        elif (pairp(a) and al_equal(head(a), "uv")):
            return xa_gtyp_slot_strict_fit_p(rem, subst)
        elif (pairp(b) and al_equal(head(b), "uv")):
            return xa_gtyp_slot_strict_fit_p(rem, subst)
        elif (pairp(a) and al_equal(head(a), "u")):
            return xa_gtyp_slot_strict_fit_p(cons(cons(nth(1, a), b), cons(cons(nth(2, a), b), rem)), subst)
        elif (pairp(b) and al_equal(head(b), "u")):
            return xa_gtyp_slot_strict_fit_p(cons(cons(a, nth(1, b)), cons(cons(a, nth(2, b)), rem)), subst)
        elif (pairp(b) and al_equal(head(b), "?")):
            if al_equal(a, "nil"):
                return xa_gtyp_slot_strict_fit_p(rem, subst)
            elif (pairp(a) and al_equal(head(a), "?")):
                return xa_gtyp_slot_strict_fit_p(cons(cons(nth(1, a), nth(1, b)), rem), subst)
            else:
                return xa_gtyp_slot_strict_fit_p(cons(cons(a, nth(1, b)), rem), subst)
        elif (pairp(a) and al_equal(head(a), "?")):
            return None
        elif (stringp(a) and
            pairp(b) and
            (al_equal(head(b), "g") or al_equal(head(b), "m") or al_equal(head(b), "fn"))):
            if (al_equal(a, "nil") and al_equal(head(b), "g") and al_equal(nth(1, b), "list")):
                return xa_gtyp_slot_strict_fit_p(rem, subst)
            elif (al_truthy(xa_typ_is_struct_p(a)) and
                al_equal(head(b), "g") and
                al_equal(nth(1, b), "vec") and
                al_equal(xa_list_len(nth(2, b)), 1) and
                (xa_gtyp_deref(head(nth(2, b)), subst) is None)):
                return xa_gtyp_slot_strict_fit_p(rem, subst)
            else:
                return None
        elif (pairp(a) and al_equal(head(a), "h") and pairp(b) and al_equal(head(b), "g")):
            if (al_equal(nth(1, a), "vec") and al_equal(nth(1, b), "tuple")):
                lits = xa_nth_safe(2, a)
                es = nth(2, b)
                if (pairp(lits) and al_equal(xa_list_len(lits), xa_list_len(es))):
                    return xa_gtyp_slot_strict_fit_p(xa_gtyp_push_pairs(lits, es, rem), subst)
                else:
                    return None
            elif (al_equal(nth(1, a), nth(1, b)) and
                al_equal(xa_list_len(nth(2, b)), 1) and
                (xa_gtyp_deref(head(nth(2, b)), subst) is None)):
                return xa_gtyp_slot_strict_fit_p(rem, subst)
            else:
                return None
        elif (pairp(a) and al_equal(head(a), "fn") and pairp(b) and al_equal(head(b), "fn")):
            if al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, b))):
                return xa_gtyp_slot_strict_fit_p(cons(cons(nth(2, a), nth(2, b)), xa_gtyp_push_pairs(nth(1, b), nth(1, a), rem)), subst)
            else:
                return None
        elif (pairp(a) and
            pairp(b) and
            (al_equal(head(a), "g") or al_equal(head(a), "m")) and
            (al_equal(head(b), "g") or al_equal(head(b), "m"))):
            if (al_equal(nth(1, a), nth(1, b)) and al_equal(xa_list_len(nth(2, a)), xa_list_len(nth(2, b)))):
                return xa_gtyp_slot_strict_fit_p(xa_gtyp_push_g_args(nth(1, a), xa_gtyp_inv_mode(nth(1, a)), nth(2, a), nth(2, b), subst, 0, rem), subst)
            elif (al_equal(nth(1, a), "vec") and al_equal(nth(1, b), "tuple")):
                lits = xa_nth_safe(3, a)
                es = nth(2, b)
                if (pairp(lits) and al_equal(xa_list_len(lits), xa_list_len(es))):
                    return xa_gtyp_slot_strict_fit_p(xa_gtyp_push_pairs(lits, es, rem), subst)
                else:
                    return None
            elif (al_equal(nth(1, a), "tuple") and
                al_equal(nth(1, b), "vec") and
                al_equal(xa_list_len(nth(2, b)), 1)):
                return xa_gtyp_slot_strict_fit_p(xa_gtyp_push_all_to_one(nth(2, a), head(nth(2, b)), rem), subst)
            elif (al_equal(nth(1, a), "pair") and
                al_equal(xa_list_len(nth(2, a)), 2) and
                al_equal(nth(1, b), "list") and
                al_equal(xa_list_len(nth(2, b)), 1)):
                return xa_gtyp_slot_strict_fit_p(cons(cons(nth(0, nth(2, a)), nth(0, nth(2, b))), cons(cons(nth(1, nth(2, a)), b), rem)), subst)
            else:
                return None
        else:
            return xa_gtyp_slot_strict_fit_p(rem, subst)

# Non-constant-index `vec-set`/`put` on a tuple: `(t . dyn')` when the value strictly fits every slot type without
# gradual wildcard downcasting (so no slot can be silently retyped), else `(nil . dyn)` to widen to `(vec any)`.
def xa_gtyp_fits_all_slots(ts, tval, dyn):
    if (ts is None):
        return cons(True, dyn)
    elif (xa_gtyp_slot_strict_fit_p([cons(tval, head(ts))], head(dyn)) is None):
        return cons(None, dyn)
    else:
        ur = xa_gtyp_compat_one(tval, xa_gtyp_bot_exp(tval, head(ts), head(dyn)), dyn)
        if al_truthy(head(ur)):
            return xa_gtyp_fits_all_slots(tail(ts), tval, tail(ur))
        else:
            return cons(None, dyn)

# Types `vec-set`/`put` updates by collection kind, checking parameterized element types and struct fields; an updated
# element, slot, key or value type keeps its bottom slots filled from the stored value (`xa-gtyp-bot-keep`).
def xa_gtyp_eval_vecset(hn, args_orig, arg_vals, state, dyn):
    t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
    idx = nth(1, args_orig)
    t1 = nth(1, arg_vals)
    tval = nth(2, arg_vals)
    if al_equal(t0, "__err__"):
        return cons("__err__", dyn)
    elif al_truthy(xa_gtyp_is_pvec_type_p(t0)):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" does not support pvec (use pvec-set), got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif (pairp(t0) and al_equal(head(t0), "?")):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected non-nullable container, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif al_truthy(xa_gtyp_vn_p(t0)):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [t1], ["i64"], state, dyn)
        _b = xa_gtyp_chk_vecn_idx(hn, (None if al_truthy(xa_gtyp_vn_inferred_p(t0)) else idx), nth(3, t0), state)
        dyn2 = xa_gtyp_chk_arg_pairs(hn, [tval], [xa_gtyp_bot_exp(tval, nth(2, t0), head(dyn1))], state, dyn1)
        if (al_equal(hn, "vec-set") and (al_equal(nth(1, t0), "vec") is None)):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-set expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        else:
            return cons(
                xa_gtyp_resolve_eval(xa_gtyp_mk_vn_k(
                    nth(1, t0),
                    xa_gtyp_bot_keep(tval, nth(2, t0), head(dyn2)),
                    nth(3, t0),
                    xa_nth_safe(4, t0)
                ), head(dyn2), None),
                dyn2
            )
    elif (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "tuple")):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, [t1], ["i64"], state, dyn)
        ts = nth(2, t0)
        n = xa_list_len(ts)
        if (numberp(idx) and (not f64p(idx))):
            ridx = ((n + idx) if (idx < 0) else idx)
            if ((ridx < 0) or (ridx >= n)):
                raise RuntimeError(("Type error in " + (state[0] + (": tuple index " + (str(idx) + (" out of bounds for " + (str(n) + "-tuple")))))))
            else:
                dyn2 = xa_gtyp_chk_arg_pairs(hn, [tval], [xa_gtyp_bot_exp(tval, nth(ridx, ts), head(dyn1))], state, dyn1)
                return cons(
                    xa_gtyp_resolve_eval(["g", "tuple", xa_gtyp_bot_keep_slots(ts, tval, ridx, 0, head(dyn2), None)], head(dyn2), None),
                    dyn2
                )
        else:
            fr = xa_gtyp_fits_all_slots(ts, tval, dyn1)
            if al_truthy(head(fr)):
                return cons(
                    xa_gtyp_resolve_eval(["g", "tuple", xa_gtyp_bot_keep_slots(ts, tval, None, 0, head(tail(fr)), None)], head(tail(fr)), None),
                    tail(fr)
                )
            else:
                return cons(["g", "vec", [None]], dyn1)
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(xa_list_len(nth(2, t0)), 1) and
        al_equal(nth(1, t0), "vec")):
        dyn2 = xa_gtyp_chk_arg_pairs(hn, [t1, tval], ["i64", xa_gtyp_bot_exp(tval, head(nth(2, t0)), head(dyn))], state, dyn)
        return cons(["g", "vec", [xa_gtyp_bot_keep(tval, head(nth(2, t0)), head(dyn2))]], dyn2)
    elif (al_equal(t0, "vec") or
        al_truthy(xa_gtyp_vec_tp_p(t0)) or
        (pairp(t0) and al_equal(head(t0), "h") and al_equal(nth(1, t0), "vec"))):
        dyn2 = xa_gtyp_chk_arg_pairs(hn, [t1], ["i64"], state, dyn)
        return cons((["g", "vec", [None]] if al_truthy(xa_gtyp_vec_tp_p(t0)) else "vec"), dyn2)
    elif (pairp(t0) and
        al_equal(head(t0), "m") and
        al_equal(nth(1, t0), "map") and
        al_equal(xa_list_len(nth(2, t0)), 2)):
        if al_equal(hn, "put"):
            return xa_gtyp_put_inferred_map(nth(2, t0), t1, tval, dyn)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-set expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(nth(1, t0), "map") and
        al_equal(xa_list_len(nth(2, t0)), 2)):
        if al_equal(hn, "put"):
            dyn2 = xa_gtyp_chk_arg_pairs(hn, [t1, tval], [
                xa_gtyp_bot_exp(t1, nth(0, nth(2, t0)), head(dyn)),
                xa_gtyp_bot_exp(tval, nth(1, nth(2, t0)), head(dyn))
            ], state, dyn)
            return cons(
                [
                    "g",
                    "map",
                    [
                        xa_gtyp_bot_keep(t1, nth(0, nth(2, t0)), head(dyn2)),
                        xa_gtyp_bot_keep(tval, nth(1, nth(2, t0)), head(dyn2))
                    ]
                ],
                dyn2
            )
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-set expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif al_equal(t0, "map"):
        if al_equal(hn, "put"):
            return cons("map", dyn)
        else:
            raise RuntimeError(("Type error in " + (state[0] + ": argument to vec-set expected vec, got map")))
    elif (al_equal(t0, "list") or
        al_equal(t0, "pair") or
        (pairp(t0) and al_equal(head(t0), "tp")) or
        (pairp(t0) and al_equal(head(t0), "fn")) or
        (pairp(t0) and al_equal(head(t0), "h") and al_equal(nth(1, t0), "list")) or
        (pairp(t0) and
            al_equal(head(t0), "g") and
            al_truthy(xa_str_in(nth(1, t0), "list", "pair", "future", "pid"))) or
        (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_or_non_vec_p(nth(1, t0)))) or
        al_truthy(xa_gtyp_scalar_str_p(t0))):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + ((" expected vec/map/packed-vec, got " if al_equal(hn, "put") else " expected vec, got ") + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
    elif al_truthy(xa_gtyp_packed_vec_str_p(t0)):
        if al_equal(hn, "put"):
            el = ("f64" if (al_equal(t0, "f64-vec") or al_equal(t0, "f32-vec")) else "i64")
            dyn2 = xa_gtyp_chk_arg_pairs(hn, [t1, tval], ["i64", el], state, dyn)
            return cons(t0, dyn2)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-set expected vec, got " + t0))))
    elif (pairp(t0) and al_equal(head(t0), "g")):
        return xa_gtyp_eval_vecset_struct(hn, t0, nth(1, t0), nth(2, t0), idx, t1, tval, state, dyn)
    elif al_truthy(xa_typ_is_struct_p(t0)):
        return xa_gtyp_eval_vecset_struct(hn, t0, al_sub(t0, 7, al_len(t0)), None, idx, t1, tval, state, dyn)
    else:
        return cons(("vec" if al_equal(hn, "vec-set") else t0), dyn)

# Maps a non-pair, non-vector quoted atom to its static type tag (`nil` for non-fixnum bignums or unknown atoms).
def xa_gtyp_quote_atom_type(x):
    if (x is None):
        return "nil"
    elif al_eq(x, True):
        return "bool"
    elif f64p(x):
        return "f64"
    elif numberp(x):
        return xa_gtyp_int_lit_type(x)
    elif stringp(x):
        return "str"
    elif symbolp(x):
        return "sym"
    else:
        return None

# Single-pass zero-frame type inference for a quoted proper list of atoms; returns `'fallback` if any element is
# compound (`pairp`/`vecp`) or the list is improper.
def xa_gtyp_quote_flat_list(cur, acc, hasany, hds):
    if (cur is None):
        if al_equal(acc, "__het__"):
            if al_eq(hds, sym("bad")):
                return ["h", "list"]
            else:
                return ["h", "list", reverse(hds)]
        elif al_truthy(hasany):
            return "list"
        else:
            return ["g", "list", [acc]]
    elif (not pairp(cur)):
        return sym("fallback")
    else:
        el = head(cur)
        if (pairp(el) or vecp(el)):
            return sym("fallback")
        else:
            t1 = xa_gtyp_quote_atom_type(el)
            nhds = (sym("bad") if al_eq(hds, sym("bad")) else (sym("bad") if (t1 is None) else (hds if al_truthy(xa_str_in_list_p(t1, hds)) else cons(t1, hds))))
            if al_eq(acc, sym("init")):
                return xa_gtyp_quote_flat_list(tail(cur), t1, al_bool((t1 is None)), nhds)
            elif al_equal(acc, "__het__"):
                return xa_gtyp_quote_flat_list(tail(cur), "__het__", hasany, nhds)
            elif (t1 is None):
                return xa_gtyp_quote_flat_list(tail(cur), acc, True, nhds)
            elif (acc is None):
                return xa_gtyp_quote_flat_list(tail(cur), t1, True, nhds)
            elif al_equal(acc, t1):
                return xa_gtyp_quote_flat_list(tail(cur), acc, hasany, nhds)
            elif al_equal(acc, "nil"):
                return xa_gtyp_quote_flat_list(tail(cur), xa_gtyp_mk_opt_k(t1, True), hasany, nhds)
            elif al_equal(t1, "nil"):
                return xa_gtyp_quote_flat_list(tail(cur), xa_gtyp_mk_opt_k(acc, True), hasany, nhds)
            elif (pairp(acc) and al_equal(head(acc), "?") and al_equal(nth(1, acc), t1)):
                return xa_gtyp_quote_flat_list(tail(cur), acc, hasany, nhds)
            else:
                return xa_gtyp_quote_flat_list(tail(cur), "__het__", hasany, nhds)

# Incrementally tracks distinct closed element types for heterogeneous quoted lists up to `xa-gtyp-or-lim`.
def xa_gtyp_quote_add_hds(val, subst, hds, hn):
    if al_eq(hds, sym("bad")):
        return cons(sym("bad"), hn)
    else:
        d = (val if (subst is None) else xa_gtyp_deref(val, subst))
        if (d is None):
            return cons(sym("bad"), hn)
        elif al_truthy(xa_gtyp_or_member_p(d, hds)):
            return cons(hds, hn)
        elif (hn >= xa_gtyp_or_lim()):
            return cons(sym("bad"), hn)
        elif ((not stringp(d)) and (xa_gtyp_het_closed_p([d], subst, 0) is None)):
            return cons(sym("bad"), hn)
        else:
            return cons(cons(d, hds), al_wrap((hn + 1)))

# One incremental join step matching `xa-gtyp-join-list-loop` for a quoted proper list element; returns `(nacc nhasany ndyn)`.
def xa_gtyp_quote_join1(acc, hasany, val, dyn):
    subst = head(dyn)
    d2 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(val, subst))
    if al_eq(acc, sym("init")):
        return [d2, al_bool((d2 is None)), dyn]
    elif al_equal(acc, "__het__"):
        return ["__het__", hasany, dyn]
    elif al_equal(d2, "__err__"):
        return [acc, hasany, dyn]
    elif al_equal(acc, "__err__"):
        return [d2, hasany, dyn]
    elif (d2 is None):
        return [acc, True, dyn]
    elif (acc is None):
        return [d2, True, dyn]
    else:
        d1 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(acc, subst))
        if (al_equal(d1, "nil") and al_equal(d2, "nil")):
            return ["nil", hasany, dyn]
        elif al_equal(d1, "nil"):
            return [xa_gtyp_mk_opt_k(d2, True), hasany, dyn]
        elif al_equal(d2, "nil"):
            return [xa_gtyp_mk_opt_k(d1, True), hasany, dyn]
        elif (((pairp(d1) and al_equal(head(d1), "uv")) or (pairp(d2) and al_equal(head(d2), "uv"))) and
            (not al_equal(d1, d2))):
            return [d1, True, dyn]
        elif al_equal(d1, d2):
            return [d1, hasany, dyn]
        else:
            ur = xa_gtyp_unify_one(d1, d2, dyn)
            if al_truthy(head(ur)):
                dyn1 = tail(ur)
                return [xa_gtyp_resolve_eval(d2, head(dyn1), None), hasany, dyn1]
            else:
                ur2 = xa_gtyp_unify_one(d2, d1, dyn)
                if al_truthy(head(ur2)):
                    dyn1 = tail(ur2)
                    return [xa_gtyp_resolve_eval(d1, head(dyn1), None), hasany, dyn1]
                elif (al_truthy(xa_gtyp_is_list_like_p(d1)) and al_truthy(xa_gtyp_is_list_like_p(d2))):
                    return ["list", hasany, dyn]
                elif (al_truthy(xa_gtyp_is_vec_like_p(d1)) and al_truthy(xa_gtyp_is_vec_like_p(d2))):
                    return ["vec", hasany, dyn]
                elif (al_truthy(xa_gtyp_typed_pids_p(d1)) and al_truthy(xa_gtyp_typed_pids_p(d2))):
                    return [xa_gtyp_mk_or([d1, d2]), hasany, dyn]
                else:
                    return ["__het__", hasany, dyn]

# Explicit-stack type evaluator for quoted data literals (`'(...)`, `#(...)`, dotted pairs, atoms),
# inferring parameterized `(list T)`/`(vec T)`/`(pair A B)` or heterogeneous `("h" C)` types with exact vector slots.
def xa_gtyp_quote_eval(qv, kstk, dyn):
    if (qv is None):
        return xa_gtyp_quote_cont("nil", kstk, dyn)
    elif al_eq(qv, True):
        return xa_gtyp_quote_cont("bool", kstk, dyn)
    elif f64p(qv):
        return xa_gtyp_quote_cont("f64", kstk, dyn)
    elif numberp(qv):
        return xa_gtyp_quote_cont(xa_gtyp_int_lit_type(qv), kstk, dyn)
    elif stringp(qv):
        return xa_gtyp_quote_cont("str", kstk, dyn)
    elif symbolp(qv):
        return xa_gtyp_quote_cont("sym", kstk, dyn)
    elif pairp(qv):
        if (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
            elems = tail(qv)
            if (elems is None):
                gid = tail(dyn)
                return xa_gtyp_quote_cont(["g", "vec", [["uv", gid]], sym("empty")], kstk, cons(head(dyn), (gid + 1)))
            else:
                return xa_gtyp_quote_eval(head(elems), cons([0, "vec", None, tail(elems)], kstk), dyn)
        else:
            flat = xa_gtyp_quote_flat_list(qv, sym("init"), None, None)
            if (not al_eq(flat, sym("fallback"))):
                return xa_gtyp_quote_cont(flat, kstk, dyn)
            elif al_truthy(xa_proper_list_p(qv)):
                return xa_gtyp_quote_eval(head(qv), cons([3, sym("init"), None, None, 0, tail(qv)], kstk), dyn)
            else:
                return xa_gtyp_quote_eval(head(qv), cons([1, tail(qv)], kstk), dyn)
    elif vecp(qv):
        return xa_gtyp_quote_cont("vec", kstk, dyn)
    else:
        return xa_gtyp_quote_cont(None, kstk, dyn)

# Lazily tracks up to `xa-gtyp-or-lim` distinct element types of a quoted list without calling `xa-gtyp-het-closed-p`
# until a conflict actually produces `"__het__"`.
def xa_gtyp_quote_add_hds_raw(val, subst, hds, hn):
    if al_eq(hds, sym("bad")):
        return cons(sym("bad"), hn)
    else:
        d = xa_gtyp_deref(val, subst)
        if (d is None):
            return cons(sym("bad"), hn)
        elif al_truthy(xa_gtyp_or_member_p(d, hds)):
            return cons(hds, hn)
        elif (hn >= xa_gtyp_or_lim()):
            return cons(sym("bad"), hn)
        else:
            return cons(cons(d, hds), al_wrap((hn + 1)))

# Validates every lazily collected distinct element type with `xa-gtyp-het-closed-p` once a quoted list turns `"__het__"`.
def xa_gtyp_quote_close_hds(xs, subst):
    if (xs is None):
        return True
    elif (xa_gtyp_het_closed_p([head(xs)], subst, 0) is None):
        return None
    else:
        return xa_gtyp_quote_close_hds(tail(xs), subst)

# Continuation step for `xa-gtyp-quote-eval` joining quoted list/vector elements and assembling pair types.
def xa_gtyp_quote_cont(val, kstk, dyn):
    if (kstk is None):
        return cons(val, dyn)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 3):
            acc = nth(1, fr)
            hasany = nth(2, fr)
            hds = nth(3, fr)
            hn = nth(4, fr)
            todo = nth(5, fr)
            sval = (
                None
                if (al_eq(acc, sym("init")) or al_equal(acc, "__het__") or (val is None))
                else xa_gtyp_strip_vec_tp(val)
            )
            if ((not (sval is None)) and al_equal(sval, acc)):
                hr = (
                    cons(hds, hn)
                    if (al_eq(hds, sym("bad")) or al_truthy(xa_gtyp_or_member_p(val, hds)))
                    else xa_gtyp_quote_add_hds_raw(val, head(dyn), hds, hn)
                )
                nhds = head(hr)
                nhn = tail(hr)
                if (todo is None):
                    return xa_gtyp_quote_cont((["g", "list", [["uv", tail(dyn)]]] if al_equal(acc, "__err__") else ("list" if (al_truthy(hasany) or (acc is None)) else ["g", "list", [acc]])), rem, (cons(head(dyn), (tail(dyn) + 1)) if al_equal(acc, "__err__") else dyn))
                else:
                    return xa_gtyp_quote_eval(head(todo), cons([3, acc, hasany, nhds, nhn, tail(todo)], rem), dyn)
            else:
                was_het = al_equal(acc, "__het__")
                jr = xa_gtyp_quote_join1(acc, hasany, val, dyn)
                nacc = nth(0, jr)
                nhasany = nth(1, jr)
                dyn1 = nth(2, jr)
                hr = (
                    (
                        lambda h0:
                            xa_gtyp_quote_add_hds(val, head(dyn1), h0, hn)
                    )((
                            hds
                            if (al_truthy(was_het) or
                                al_eq(hds, sym("bad")) or
                                al_truthy(xa_gtyp_quote_close_hds(hds, head(dyn1))))
                            else sym("bad")
                        ))
                    if al_equal(nacc, "__het__")
                    else xa_gtyp_quote_add_hds_raw(val, head(dyn1), hds, hn)
                )
                nhds = head(hr)
                nhn = tail(hr)
                if (al_equal(nacc, "__het__") and al_eq(nhds, sym("bad"))):
                    return xa_gtyp_quote_cont(["h", "list"], rem, dyn1)
                elif (todo is None):
                    if al_equal(nacc, "__het__"):
                        return xa_gtyp_quote_cont(["h", "list", reverse(nhds)], rem, dyn1)
                    elif al_equal(nacc, "__err__"):
                        gid = tail(dyn1)
                        return xa_gtyp_quote_cont(["g", "list", [["uv", gid]]], rem, cons(head(dyn1), (gid + 1)))
                    elif (al_truthy(nhasany) or (nacc is None)):
                        return xa_gtyp_quote_cont("list", rem, dyn1)
                    else:
                        return xa_gtyp_quote_cont(["g", "list", [nacc]], rem, dyn1)
                else:
                    return xa_gtyp_quote_eval(head(todo), cons([3, nacc, nhasany, nhds, nhn, tail(todo)], rem), dyn1)
        elif al_equal(kind, 0):
            ctor = nth(1, fr)
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                elems = reverse(ndone)
                jr = xa_gtyp_join_list(elems, dyn)
                jt = head(jr)
                dyn1 = tail(jr)
                if al_equal(jt, "__het__"):
                    return xa_gtyp_quote_cont((["h", ctor, elems] if al_equal(ctor, "vec") else xa_gtyp_mk_het_list(elems, head(dyn1))), rem, dyn1)
                elif al_equal(jt, "__err__"):
                    gid = tail(dyn1)
                    return xa_gtyp_quote_cont((["g", ctor, [["uv", gid]], elems] if al_equal(ctor, "vec") else ["g", ctor, [["uv", gid]]]), rem, cons(head(dyn1), (gid + 1)))
                elif (jt is None):
                    return xa_gtyp_quote_cont((["g", ctor, [None], elems] if al_equal(ctor, "vec") else ctor), rem, dyn1)
                else:
                    return xa_gtyp_quote_cont((["g", ctor, [jt], elems] if al_equal(ctor, "vec") else ["g", ctor, [jt]]), rem, dyn1)
            else:
                return xa_gtyp_quote_eval(head(todo), cons([0, ctor, ndone, tail(todo)], rem), dyn)
        elif al_equal(kind, 1):
            return xa_gtyp_quote_eval(nth(1, fr), cons([2, val], rem), dyn)
        else:
            return xa_gtyp_quote_cont(["g", "pair", [nth(1, fr), val]], rem, dyn)

# Predicate returning `t` when every element in a raw parameter type list is `nil` (unannotated).
def xa_gtyp_all_nil_p(xs):
    if (xs is None):
        return True
    elif (not (head(xs) is None)):
        return None
    else:
        return xa_gtyp_all_nil_p(tail(xs))

# Tests whether a recorded `" ?gfn:"` raw signature has no declared parameter or return type annotations.
def xa_gtyp_rawsig_untyped_p(ghit):
    return (True if (ghit is None) else (xa_gtyp_all_nil_p(head(ghit)) if (tail(ghit) is None) else None))

# Erases a freshly allocated unification variable `("uv" gid)` to `nil` (`any`) when it remained unconstrained.
def xa_gtyp_own_uv_or_nil(rt, gid):
    if (pairp(rt) and al_equal(head(rt), "uv") and al_equal(nth(1, rt), gid)):
        return None
    else:
        return rt

# Unifies each `append` argument against `("g" "list" (elem-uv))`, returning `(nil . dyn)` on element mismatch
# or heterogeneous list input.
def xa_gtyp_eval_append_loop(xs, elem_uv, dyn):
    if (xs is None):
        return cons(True, dyn)
    else:
        a0 = head(xs)
        d0 = xa_gtyp_deref(a0, head(dyn))
        if (pairp(d0) and al_equal(head(d0), "h")):
            return cons(None, dyn)
        else:
            ur = xa_gtyp_unify_one(a0, ["g", "list", [elem_uv]], dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_eval_append_loop(tail(xs), elem_uv, tail(ur))
            else:
                return cons(None, dyn)

# Infers the result type of `(append ...)`, returning `("g" "list" (T))` when homogeneous, `"list"` if
# unconstrained, or `("h" "list")` when operand element types conflict.
def xa_gtyp_eval_append(arg_vals, dyn):
    if (arg_vals is None):
        return cons(None, dyn)
    else:
        gid = tail(dyn)
        uv = ["uv", gid]
        dyn1 = cons(head(dyn), (gid + 1))
        res = xa_gtyp_eval_append_loop(arg_vals, uv, dyn1)
        if (head(res) is None):
            return cons(["h", "list"], dyn)
        else:
            dyn2 = tail(res)
            rt = xa_gtyp_resolve_eval(uv, head(dyn2), None)
            if ((rt is None) or (xa_gtyp_own_uv_or_nil(rt, gid) is None)):
                return cons("list", dyn2)
            else:
                return cons(["g", "list", [rt]], dyn2)

def xa_gtyp_non_pair_loop(stk):
    if (stk is None):
        return True
    else:
        t0 = head(stk)
        rem = tail(stk)
        if ((t0 is None) or
            al_equal(t0, "__err__") or
            al_equal(t0, "nil") or
            al_equal(t0, "pair") or
            al_equal(t0, "list")):
            return None
        elif (pairp(t0) and al_equal(head(t0), "uv")):
            return None
        elif (pairp(t0) and al_equal(head(t0), "?") and pairp(tail(t0))):
            return xa_gtyp_non_pair_loop(cons(nth(1, t0), rem))
        elif (pairp(t0) and al_equal(head(t0), "h")):
            if (al_equal(nth(1, t0), "list") or al_equal(nth(1, t0), "pair")):
                return None
            else:
                return xa_gtyp_non_pair_loop(rem)
        elif (pairp(t0) and al_equal(head(t0), "g")):
            if (al_equal(nth(1, t0), "list") or al_equal(nth(1, t0), "pair")):
                return None
            else:
                return xa_gtyp_non_pair_loop(rem)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_non_pair_loop(cons(nth(1, t0), cons(nth(2, t0), rem)))
        elif al_truthy(xa_gtyp_or_p(t0)):
            if al_truthy(xa_gtyp_non_pair_any_p(nth(1, t0))):
                return True
            else:
                return xa_gtyp_non_pair_loop(rem)
        else:
            return xa_gtyp_non_pair_loop(rem)

# Tests whether any member of a closed union is statically known not to be a pair or list, so an
# un-narrowed union never reaches `car` / `cdr`.
def xa_gtyp_non_pair_any_p(ms):
    if (ms is None):
        return None
    elif al_truthy(xa_gtyp_non_pair_p(head(ms))):
        return True
    else:
        return xa_gtyp_non_pair_any_p(tail(ms))

# Tests whether a dereferenced generic type term is statically known not to be a pair or list.
def xa_gtyp_non_pair_p(t0):
    return xa_gtyp_non_pair_loop([t0])

# Unwraps outer `("?" ...)` nullable wrappers through `subst`, returning `(inner . was-opt-p)`.
def xa_gtyp_unwrap_opt_loop(t0, subst, optp):
    d = xa_gtyp_deref(t0, subst)
    if (pairp(d) and al_equal(head(d), "?") and pairp(tail(d))):
        return xa_gtyp_unwrap_opt_loop(nth(1, d), subst, True)
    else:
        return cons(d, optp)

# Wraps a `car`/`cdr`/`cadr`/`cddr` element type with `nil` when its pair/list receiver was nullable (`optp`).
def xa_gtyp_opt_res(res, optp, subst):
    if al_truthy(optp):
        return xa_gtyp_join_nil_with(xa_gtyp_deref(res, subst), True)
    else:
        return res

# Tail-recursive explicit-stack helper testing whether any branch of a union/type term is statically non-numeric.
def xa_gtyp_non_num_loop(stk):
    if (stk is None):
        return None
    else:
        t0 = head(stk)
        rem = tail(stk)
        if ((t0 is None) or
            al_equal(t0, "__err__") or
            al_equal(t0, "i64") or
            al_equal(t0, "f64") or
            al_equal(t0, "int") or
            al_equal(t0, "num")):
            return xa_gtyp_non_num_loop(rem)
        elif (pairp(t0) and al_equal(head(t0), "uv")):
            return xa_gtyp_non_num_loop(rem)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_non_num_loop(cons(nth(1, t0), cons(nth(2, t0), rem)))
        elif al_truthy(xa_gtyp_or_p(t0)):
            if al_truthy(xa_gtyp_non_num_all_p(nth(1, t0))):
                return True
            else:
                return xa_gtyp_non_num_loop(rem)
        else:
            return True

# Tests whether any member of a closed union is statically known to be non-numeric, so an un-narrowed
# union never reaches an arithmetic builtin.
def xa_gtyp_non_num_all_p(ms):
    if (ms is None):
        return None
    elif al_truthy(xa_gtyp_non_num_p(head(ms))):
        return True
    else:
        return xa_gtyp_non_num_all_p(tail(ms))

# Tests whether a dereferenced generic type term is statically known to be non-numeric.
def xa_gtyp_non_num_p(t0):
    return xa_gtyp_non_num_loop([t0])

# Rejects any known non-numeric argument (including rigid `"tp"` vars) to `+`/`-`/`*`/`/`/`<`/`<=`/`>`/`>=`.
def xa_gtyp_chk_num_args(hn, args, state, dyn):
    if (args is None):
        return dyn
    else:
        t0 = xa_gtyp_deref(head(args), head(dyn))
        if al_truthy(xa_gtyp_non_num_p(t0)):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected numeric, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))))
        else:
            return xa_gtyp_chk_num_args(hn, tail(args), state, dyn)

# Least upper bound of two numeric scalar result types; `i64` and `f64` keep their legacy `f64` join (f64
# wins on `+`/`-`/`*`/`/`), while any `int`/`num` operand mixed with `f64` widens to the exact-or-float `num`.
def xa_gtyp_num_res_join(a, b):
    if al_equal(a, b):
        return a
    elif al_truthy(xa_gtyp_num_widen_ok_p(a, b)):
        return b
    elif al_truthy(xa_gtyp_num_widen_ok_p(b, a)):
        return a
    elif ((al_equal(a, "i64") and al_equal(b, "f64")) or (al_equal(a, "f64") and al_equal(b, "i64"))):
        return "f64"
    else:
        return "num"

# Infers the numeric result type by folding `xa-gtyp-num-res-join` over the argument types, starting from the
# carried accumulator (`"i64"` for an empty argument list); any non-numeric argument makes the result gradual.
def xa_gtyp_num_res_type(args, subst, acc):
    if (args is None):
        return acc
    else:
        t0 = xa_gtyp_deref(head(args), subst)
        if al_truthy(xa_gtyp_num_base_p(t0)):
            return xa_gtyp_num_res_type(tail(args), subst, xa_gtyp_num_res_join(acc, t0))
        else:
            return None

# Identifies stdlib helpers with built-in polymorphic signatures, avoiding unrelated name comparisons.
def xa_gtyp_std_poly_p(hn):
    if (al_len(hn) < 5):
        return None
    else:
        __xar_case_k = al_at(hn, 0)
        if al_equal(__xar_case_k, 112):
            return xa_str_in(hn, "pvec-empty", "pvecp", "pvec-len", "pvec-ref", "pvec-set", "pvec-push", "pvec-get-or")
        elif al_equal(__xar_case_k, 109):
            return al_equal(hn, "map-get-or")
        elif al_equal(__xar_case_k, 103):
            return al_equal(hn, "get-or")
        elif al_equal(__xar_case_k, 118):
            return al_equal(hn, "vec-get-or")
        elif al_equal(__xar_case_k, 108):
            return al_equal(hn, "list-head-or")
        elif al_equal(__xar_case_k, 116):
            return al_equal(hn, "try-parse-lisp")
        else:
            return None

# Helper for `*-get-or` / `list-head-or`: checks whether container `t0` had a concrete element type (or was an
# empty literal `nil` / fresh-uv container) vs a gradual `any`/bare/container-of-`any` whose return stays `any`.
def xa_gtyp_getor_elem_any_p(t0, uv, subst0, subst1):
    d1 = xa_gtyp_deref(uv, subst1)
    return (
        pairp(d1) and
        (
            al_equal(head(d1), "uv") and
            (
                al_equal(nth(1, d1), nth(1, uv)) and
                (
                    al_bool((not al_equal(t0, "nil"))) and
                    al_bool((not (pairp(t0) and
                        al_equal(head(t0), "g") and
                        pairp(nth(2, t0)) and
                        al_truthy((lambda e0: (pairp(e0) and al_equal(head(e0), "uv")))(xa_gtyp_deref(head(nth(2, t0)), subst0))))))
                )
            )
        )
    )

# Checks the fallback argument of `*-get-or` / `list-head-or` against container element type `ev`:
# a `nil` fallback yields nullable `(? ev)` (via `xa-gtyp-join-nil-with`), while any other fallback
# must unify with `ev` (preserving type-mismatch diagnostics), and the result keeps `ev` with its bottom slots
# filled from the fallback (`xa-gtyp-bot-keep`), which the call returns when the element is missing.
def xa_gtyp_chk_getor_def(hn, tdef, ev, own_gid, state, dyn):
    ddef = xa_gtyp_deref(tdef, head(dyn))
    dev = (None if (ev is None) else xa_gtyp_deref(ev, head(dyn)))
    if (al_equal(ddef, "nil") and
        (not (dev is None)) and
        (not (pairp(dev) and al_equal(head(dev), "uv")))):
        return cons(xa_gtyp_join_nil_with(xa_gtyp_resolve_eval(dev, head(dyn), None), True), dyn)
    else:
        dyn2 = xa_gtyp_chk_arg_pairs(hn, [tdef], [xa_gtyp_bot_exp(tdef, ev, head(dyn))], state, dyn)
        rt = (None if (ev is None) else xa_gtyp_bot_keep(tdef, ev, head(dyn2)))
        return cons((rt if (own_gid is None) else xa_gtyp_own_uv_or_nil(rt, own_gid)), dyn2)

# Types an in-bounds constant-index tuple `vec-get-or` as the exact slot type `tk`: the exact-length tuple guard means
# the default is never returned, but a non-`nil` default must still be compatible with `tk` (else a type error).
def xa_gtyp_tuple_getor_slot(hn, tdef, tk, state, dyn):
    if al_equal(xa_gtyp_deref(tdef, head(dyn)), "nil"):
        return cons(xa_gtyp_resolve_eval(tk, head(dyn), None), dyn)
    else:
        dyn2 = xa_gtyp_chk_arg_pairs(hn, [tdef], [tk], state, dyn)
        return cons(xa_gtyp_resolve_eval(tk, head(dyn2), None), dyn2)

# Polymorphic type inference and checking for embedded stdlib container helpers (`pvec-*`, `*-get-or`,
# `list-head-or`, `try-parse-lisp`) when not shadowed by user code.
def xa_gtyp_eval_std_poly(hn, argc, args_orig, arg_vals, state, dyn):
    if (al_equal(hn, "pvec-empty") and al_equal(argc, 0)):
        gid = tail(dyn)
        return cons(["g", "pvec", [["uv", gid]]], cons(head(dyn), (gid + 1)))
    elif (al_equal(hn, "pvecp") and al_equal(argc, 1)):
        return cons("bool", dyn)
    elif (al_equal(hn, "pvec-len") and al_equal(argc, 1)):
        gid = tail(dyn)
        uv = ["uv", gid]
        __th_1 = cons(head(dyn), (gid + 1))
        __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [["g", "pvec", [uv]]], state, __th_1)
        return cons("i64", __th_2)
    elif (al_equal(hn, "pvec-push") and al_equal(argc, 2)):
        gid = tail(dyn)
        uv = ["uv", gid]
        pexp = ["g", "pvec", [uv]]
        dyn1 = cons(head(dyn), (gid + 1))
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [pexp, uv], state, dyn1)
        return cons(xa_gtyp_resolve_eval(pexp, head(dyn2), None), dyn2)
    elif (al_equal(hn, "pvec-ref") and al_equal(argc, 2)):
        gid = tail(dyn)
        uv = ["uv", gid]
        pexp = ["g", "pvec", [uv]]
        dyn1 = cons(head(dyn), (gid + 1))
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [pexp, "i64"], state, dyn1)
        rt = xa_gtyp_resolve_eval(uv, head(dyn2), None)
        return cons(xa_gtyp_own_uv_or_nil(rt, gid), dyn2)
    elif (al_equal(hn, "pvec-set") and al_equal(argc, 3)):
        gid = tail(dyn)
        uv = ["uv", gid]
        pexp = ["g", "pvec", [uv]]
        dyn1 = cons(head(dyn), (gid + 1))
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [pexp, "i64", uv], state, dyn1)
        return cons(xa_gtyp_resolve_eval(pexp, head(dyn2), None), dyn2)
    elif ((al_equal(hn, "map-get-or") or al_equal(hn, "get-or")) and al_equal(argc, 3)):
        tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(tm) and
            (al_equal(head(tm), "m") or al_equal(head(tm), "g")) and
            al_equal(nth(1, tm), "map") and
            al_equal(xa_list_len(nth(2, tm)), 2)):
            mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn))
            mv0 = xa_gtyp_deref(nth(1, nth(2, tm)), head(dyn))
            ek = (None if al_equal(mk0, "__het__") else mk0)
            ev = (None if al_equal(mv0, "__het__") else mv0)
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], [ek], state, dyn)
            return xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), ev, None, state, dyn1)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            dyn1 = cons(head(dyn), (gid + 2))
            dyn1a = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals), nth(1, arg_vals)], [mexp, uk], state, dyn1)
            if al_truthy(xa_gtyp_getor_elem_any_p(tm, uv, head(dyn), head(dyn1a))):
                return cons(None, dyn1a)
            else:
                return xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, (gid + 1), state, dyn1a)
    elif (al_equal(hn, "vec-get-or") and al_equal(argc, 3)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "tuple")):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            ts = nth(2, t0)
            n = xa_list_len(ts)
            idx = nth(1, args_orig)
            tdef = nth(2, arg_vals)
            if (numberp(idx) and (not f64p(idx))):
                ridx = ((n + idx) if (idx < 0) else idx)
                if ((ridx < 0) or (ridx >= n)):
                    return cons(xa_gtyp_resolve_eval(tdef, head(dyn1), None), dyn1)
                else:
                    return xa_gtyp_tuple_getor_slot(hn, tdef, nth(ridx, ts), state, dyn1)
            else:
                return cons(None, dyn1)
        else:
            gid = tail(dyn)
            uv = ["uv", gid]
            vexp = ["g", "vec", [uv]]
            dyn1 = cons(head(dyn), (gid + 1))
            dyn1a = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals), nth(1, arg_vals)], [vexp, "i64"], state, dyn1)
            if al_truthy(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn), head(dyn1a))):
                return cons(None, dyn1a)
            else:
                return xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
    elif (al_equal(hn, "pvec-get-or") and al_equal(argc, 3)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        gid = tail(dyn)
        uv = ["uv", gid]
        pexp = ["g", "pvec", [uv]]
        dyn1 = cons(head(dyn), (gid + 1))
        dyn1a = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals), nth(1, arg_vals)], [pexp, "i64"], state, dyn1)
        if al_truthy(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn), head(dyn1a))):
            return cons(None, dyn1a)
        else:
            return xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
    elif (al_equal(hn, "list-head-or") and al_equal(argc, 2)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(t0) and
            al_equal(head(t0), "g") and
            al_equal(nth(1, t0), "pair") and
            al_equal(xa_list_len(nth(2, t0)), 2)):
            return xa_gtyp_chk_getor_def(hn, nth(1, arg_vals), nth(0, nth(2, t0)), None, state, dyn)
        else:
            gid = tail(dyn)
            uv = ["uv", gid]
            lexp = ["g", "list", [uv]]
            dyn1 = cons(head(dyn), (gid + 1))
            dyn1a = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], [lexp], state, dyn1)
            if al_truthy(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn), head(dyn1a))):
                return cons(None, dyn1a)
            else:
                return xa_gtyp_chk_getor_def(hn, nth(1, arg_vals), uv, gid, state, dyn1a)
    elif (al_equal(hn, "try-parse-lisp") and al_equal(argc, 1)):
        dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, ["str"], state, dyn)
        return cons("vec", dyn1)
    else:
        return cons(None, dyn)

# Tests whether an AST expression is a literal empty list (`nil`, `'()`, or `(list)`).
def xa_gtyp_lit_nil_p(e):
    return (
        al_bool((e is None)) or
        (
            (
                pairp(e) and
                (al_equal(head(e), sym("quote")) and (pairp(tail(e)) and al_bool((nth(1, e) is None))))
            ) or
            (pairp(e) and (al_equal(head(e), sym("list")) and al_bool((tail(e) is None))))
        )
    )

# Tests whether every member of a closed union is a pid (bare or typed), so `send` / `monitor` accept it.
def xa_gtyp_all_pid_p(ms):
    if (ms is None):
        return True
    elif (al_equal(head(ms), "pid") or
        (pairp(head(ms)) and al_equal(head(head(ms)), "g") and al_equal(nth(1, head(ms)), "pid"))):
        return xa_gtyp_all_pid_p(tail(ms))
    else:
        return None

# Checks a sent message against the message type of every typed pid member of a union target.
def xa_gtyp_send_or_msg(ms, msg, state, dyn):
    if (ms is None):
        return dyn
    elif (pairp(head(ms)) and
        al_equal(head(head(ms)), "g") and
        al_equal(nth(1, head(ms)), "pid") and
        al_equal(xa_list_len(nth(2, head(ms))), 1)):
        return xa_gtyp_send_or_msg(tail(ms), msg, state, xa_gtyp_chk_arg_pairs("send", [msg], [head(nth(2, head(ms)))], state, dyn))
    else:
        return xa_gtyp_send_or_msg(tail(ms), msg, state, dyn)

# Polymorphic type inference and checking for built-in length, list, pair, and map primitives (`vec-len`, `len`,
# `list`, `cons`, `car`/`cdr`/`cadr`/`cddr`, `nth`/`elt`, `reverse`, `append`, `make-map`/`map-*`); returns `nil` if unhandled.
def xa_gtyp_eval_bi_poly(hn, argc, args_orig, arg_vals, state, dyn):
    if (al_equal(hn, "vec-len") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if (pairp(t0) and al_equal(head(t0), "?")):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-len expected non-nullable vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        elif al_truthy(xa_gtyp_is_pvec_type_p(t0)):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-len expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        elif (al_truthy(xa_gtyp_no_len_p(t0)) or
            (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_or_non_vec_p(nth(1, t0))))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-len expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        elif (al_truthy(xa_gtyp_vec_tp_p(t0)) or
            al_equal(t0, "__err__") or
            (pairp(t0) and
                al_equal(head(t0), "g") and
                (not al_truthy(xa_str_in(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid"))))):
            return cons("i64", dyn)
        elif (pairp(t0) and al_equal(head(t0), "tp")):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, ["vec"], state, dyn)
            return cons("i64", dyn1)
        elif (al_truthy(xa_gtyp_nonvec_known_p(t0)) and al_truthy(xa_gtyp_gen_ctx_p(state))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to vec-len expected vec, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        else:
            return cons("i64", dyn)
    elif (al_equal(hn, "len") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if (al_truthy(xa_gtyp_no_len_p(t0)) or
            (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_or_non_len_p(nth(1, t0)))) or
            (al_truthy(xa_gtyp_nolen_known_p(t0)) and al_truthy(xa_gtyp_gen_ctx_p(state)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to len expected str, vec, map, slice, or list, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        else:
            return cons("i64", dyn)
    elif (al_equal(hn, "force") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if ((t0 is None) or al_equal(t0, "__err__") or al_equal(t0, "future")):
            return cons(None, dyn)
        elif (pairp(t0) and
            al_equal(head(t0), "g") and
            al_equal(nth(1, t0), "future") and
            al_equal(xa_list_len(nth(2, t0)), 1)):
            return cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn), None), dyn)
        elif (pairp(t0) and al_equal(head(t0), "uv")):
            gid = tail(dyn)
            uv = ["uv", gid]
            dyn1 = cons(head(dyn), (gid + 1))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [["g", "future", [uv]]], state, dyn1)
            return cons(xa_gtyp_resolve_eval(uv, head(dyn2), None), dyn2)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to force expected future, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (al_equal(hn, "send") and al_equal(argc, 2)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if ((t0 is None) or al_equal(t0, "__err__") or al_equal(t0, "pid")):
            return cons(None, dyn)
        elif (pairp(t0) and al_equal(head(t0), "uv")):
            gid = tail(dyn)
            uv = ["uv", gid]
            __th_1 = cons(head(dyn), (gid + 1))
            __th_2 = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], [["g", "pid", [uv]]], state, __th_1)
            __th_3 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], [uv], state, __th_2)
            return cons(None, __th_3)
        elif (pairp(t0) and
            al_equal(head(t0), "g") and
            al_equal(nth(1, t0), "pid") and
            al_equal(xa_list_len(nth(2, t0)), 1)):
            return cons(None, xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], [head(nth(2, t0))], state, dyn))
        elif (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_all_pid_p(nth(1, t0)))):
            return cons(None, xa_gtyp_send_or_msg(nth(1, t0), nth(1, arg_vals), state, dyn))
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to send expected pid, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif (al_equal(hn, "monitor") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if ((t0 is None) or al_equal(t0, "__err__") or al_equal(t0, "pid")):
            return cons(None, dyn)
        elif (pairp(t0) and al_equal(head(t0), "uv")):
            return cons(None, dyn)
        elif (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "pid")):
            return cons(None, dyn)
        elif (al_truthy(xa_gtyp_or_p(t0)) and al_truthy(xa_gtyp_all_pid_p(nth(1, t0)))):
            return cons(None, dyn)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": argument to monitor expected pid, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
    elif al_equal(hn, "list"):
        if (arg_vals is None):
            return cons("nil", dyn)
        else:
            jr = xa_gtyp_join_list(arg_vals, dyn)
            jt = head(jr)
            dyn1 = tail(jr)
            if al_equal(jt, "__het__"):
                return cons(xa_gtyp_mk_het_list(arg_vals, head(dyn1)), dyn1)
            elif al_equal(jt, "__err__"):
                gid = tail(dyn1)
                return cons(["g", "list", [["uv", gid]]], cons(head(dyn1), (gid + 1)))
            elif (jt is None):
                return cons("list", dyn1)
            else:
                return cons(["g", "list", [jt]], dyn1)
    elif (al_equal(hn, "cons") and al_equal(argc, 2)):
        ta0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        ta = xa_gtyp_strip_vec_tp(ta0)
        tb = xa_gtyp_deref(nth(1, arg_vals), head(dyn))
        if (al_truthy(xa_gtyp_lit_nil_p(nth(1, args_orig))) or al_equal(tb, "nil")):
            if ((ta is None) or al_equal(ta, "__err__")):
                return cons("pair", dyn)
            else:
                return cons(["g", "pair", [ta, "nil"]], dyn)
        elif (pairp(tb) and
            al_equal(head(tb), "g") and
            al_equal(nth(1, tb), "list") and
            al_equal(xa_list_len(nth(2, tb)), 1)):
            ur = xa_gtyp_compat_one(ta0, xa_gtyp_bot_exp(ta, head(nth(2, tb)), head(dyn)), dyn)
            if al_truthy(head(ur)):
                dyn1 = tail(ur)
                rt = xa_gtyp_resolve_eval(tb, head(dyn1), None)
                return cons(
                    (
                        ["g", "list", [xa_gtyp_bot_keep(ta, head(nth(2, rt)), head(dyn1))]]
                        if al_truthy(xa_gtyp_lit_bot_p(rt))
                        else rt
                    ),
                    dyn1
                )
            else:
                return cons(["g", "pair", [ta, tb]], dyn)
        else:
            return cons(["g", "pair", [ta, tb]], dyn)
    elif (al_equal(hn, "car") and al_equal(argc, 1)):
        subst = head(dyn)
        t0 = xa_gtyp_deref(head(arg_vals), subst)
        uw = xa_gtyp_unwrap_opt_loop(t0, subst, None)
        base = head(uw)
        optp = tail(uw)
        if al_equal(base, "nil"):
            return cons("nil", dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "pair") and
            al_equal(xa_list_len(nth(2, base)), 2)):
            return cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "list") and
            al_equal(xa_list_len(nth(2, base)), 1)):
            return cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn)
        elif (al_truthy(xa_gtyp_non_pair_p(base)) and
            ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                (not (xa_sb_get_val(state[0], state[2]) is None)) or
                (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to car expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
        else:
            return cons(None, dyn)
    elif (al_equal(hn, "cdr") and al_equal(argc, 1)):
        subst = head(dyn)
        t0 = xa_gtyp_deref(head(arg_vals), subst)
        uw = xa_gtyp_unwrap_opt_loop(t0, subst, None)
        base = head(uw)
        optp = tail(uw)
        if al_equal(base, "nil"):
            return cons("nil", dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "pair") and
            al_equal(xa_list_len(nth(2, base)), 2)):
            return cons(xa_gtyp_opt_res(nth(1, nth(2, base)), optp, subst), dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "list") and
            al_equal(xa_list_len(nth(2, base)), 1)):
            return cons(xa_gtyp_opt_res(base, optp, subst), dyn)
        elif (al_truthy(xa_gtyp_non_pair_p(base)) and
            ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                (not (xa_sb_get_val(state[0], state[2]) is None)) or
                (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to cdr expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
        else:
            return cons(None, dyn)
    elif (al_equal(hn, "cadr") and al_equal(argc, 1)):
        subst = head(dyn)
        t0 = xa_gtyp_deref(head(arg_vals), subst)
        uw = xa_gtyp_unwrap_opt_loop(t0, subst, None)
        base = head(uw)
        optp = tail(uw)
        if al_equal(base, "nil"):
            return cons("nil", dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "list") and
            al_equal(xa_list_len(nth(2, base)), 1)):
            return cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "pair") and
            al_equal(xa_list_len(nth(2, base)), 2)):
            bw = xa_gtyp_unwrap_opt_loop(nth(1, nth(2, base)), subst, optp)
            tb = head(bw)
            opt2 = tail(bw)
            if al_equal(tb, "nil"):
                return cons("nil", dyn)
            elif (pairp(tb) and
                al_equal(head(tb), "g") and
                al_equal(nth(1, tb), "pair") and
                al_equal(xa_list_len(nth(2, tb)), 2)):
                return cons(xa_gtyp_opt_res(nth(0, nth(2, tb)), opt2, subst), dyn)
            elif (pairp(tb) and
                al_equal(head(tb), "g") and
                al_equal(nth(1, tb), "list") and
                al_equal(xa_list_len(nth(2, tb)), 1)):
                return cons(xa_gtyp_opt_res(nth(0, nth(2, tb)), opt2, subst), dyn)
            elif (al_truthy(xa_gtyp_non_pair_p(tb)) and
                ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                    (not (xa_sb_get_val(state[0], state[2]) is None)) or
                    (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
                raise RuntimeError(("Type error in " + (state[0] + (": argument to cadr expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
            else:
                return cons(None, dyn)
        elif (al_truthy(xa_gtyp_non_pair_p(base)) and
            ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                (not (xa_sb_get_val(state[0], state[2]) is None)) or
                (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to cadr expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
        else:
            return cons(None, dyn)
    elif (al_equal(hn, "cddr") and al_equal(argc, 1)):
        subst = head(dyn)
        t0 = xa_gtyp_deref(head(arg_vals), subst)
        uw = xa_gtyp_unwrap_opt_loop(t0, subst, None)
        base = head(uw)
        optp = tail(uw)
        if al_equal(base, "nil"):
            return cons("nil", dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "list") and
            al_equal(xa_list_len(nth(2, base)), 1)):
            return cons(xa_gtyp_opt_res(base, optp, subst), dyn)
        elif (pairp(base) and
            al_equal(head(base), "g") and
            al_equal(nth(1, base), "pair") and
            al_equal(xa_list_len(nth(2, base)), 2)):
            bw = xa_gtyp_unwrap_opt_loop(nth(1, nth(2, base)), subst, optp)
            tb = head(bw)
            opt2 = tail(bw)
            if al_equal(tb, "nil"):
                return cons("nil", dyn)
            elif (pairp(tb) and
                al_equal(head(tb), "g") and
                al_equal(nth(1, tb), "pair") and
                al_equal(xa_list_len(nth(2, tb)), 2)):
                return cons(xa_gtyp_opt_res(nth(1, nth(2, tb)), opt2, subst), dyn)
            elif (pairp(tb) and
                al_equal(head(tb), "g") and
                al_equal(nth(1, tb), "list") and
                al_equal(xa_list_len(nth(2, tb)), 1)):
                return cons(xa_gtyp_opt_res(tb, opt2, subst), dyn)
            elif (al_truthy(xa_gtyp_non_pair_p(tb)) and
                ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                    (not (xa_sb_get_val(state[0], state[2]) is None)) or
                    (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
                raise RuntimeError(("Type error in " + (state[0] + (": argument to cddr expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
            else:
                return cons(None, dyn)
        elif (al_truthy(xa_gtyp_non_pair_p(base)) and
            ((not (xa_sb_has_p(" ?has_gen", state[3]) is None)) or
                (not (xa_sb_get_val(state[0], state[2]) is None)) or
                (not (xa_sb_get_val((" ?gfn:" + state[0]), state[3]) is None)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to cddr expected pair/list, got " + xa_gtyp_fmt_eval(t0, subst, None)))))
        else:
            return cons(None, dyn)
    elif (al_equal(hn, "nth") and al_equal(argc, 2)):
        t1 = xa_gtyp_deref(nth(1, arg_vals), head(dyn))
        if (pairp(t1) and
            al_equal(head(t1), "g") and
            al_equal(nth(1, t1), "list") and
            al_equal(xa_list_len(nth(2, t1)), 1)):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], ["i64"], state, dyn)
            return cons(xa_gtyp_resolve_eval(head(nth(2, t1)), head(dyn1), None), dyn1)
        elif (pairp(t1) and
            al_equal(head(t1), "g") and
            al_equal(nth(1, t1), "pair") and
            al_equal(xa_list_len(nth(2, t1)), 2)):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], ["i64"], state, dyn)
            idx = head(args_orig)
            ta = nth(0, nth(2, t1))
            tb = xa_gtyp_deref(nth(1, nth(2, t1)), head(dyn1))
            if al_equal(idx, 0):
                return cons(xa_gtyp_resolve_eval(ta, head(dyn1), None), dyn1)
            elif (numberp(idx) and (not f64p(idx)) and (idx > 0)):
                if (pairp(tb) and
                    al_equal(head(tb), "g") and
                    al_equal(nth(1, tb), "list") and
                    al_equal(xa_list_len(nth(2, tb)), 1)):
                    return cons(xa_gtyp_resolve_eval(head(nth(2, tb)), head(dyn1), None), dyn1)
                elif (al_equal(idx, 1) and
                    pairp(tb) and
                    al_equal(head(tb), "g") and
                    al_equal(nth(1, tb), "pair") and
                    al_equal(xa_list_len(nth(2, tb)), 2)):
                    return cons(xa_gtyp_resolve_eval(nth(0, nth(2, tb)), head(dyn1), None), dyn1)
                else:
                    return cons(None, dyn1)
            else:
                return cons(None, dyn1)
        elif al_equal(t1, "nil"):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], ["i64"], state, dyn)
            return cons("nil", dyn1)
        elif (pairp(t1) and al_equal(head(t1), "h") and al_equal(nth(1, t1), "list")):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(0, arg_vals)], ["i64"], state, dyn)
            return cons(None, dyn1)
        else:
            gid = tail(dyn)
            uv = ["uv", gid]
            dyn1 = cons(head(dyn), (gid + 1))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, ["i64", ["g", "list", [uv]]], state, dyn1)
            rt = xa_gtyp_resolve_eval(uv, head(dyn2), None)
            return cons(xa_gtyp_own_uv_or_nil(rt, gid), dyn2)
    elif (al_equal(hn, "elt") and al_equal(argc, 2)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(t0) and
            al_equal(head(t0), "g") and
            al_equal(xa_list_len(nth(2, t0)), 1) and
            (al_equal(nth(1, t0), "list") or al_equal(nth(1, t0), "vec"))):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
        elif (pairp(t0) and
            al_equal(head(t0), "h") and
            (al_equal(nth(1, t0), "list") or al_equal(nth(1, t0), "vec"))):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons(None, dyn1)
        elif al_equal(t0, "str"):
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons("str", dyn1)
        elif (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "tuple")):
            return xa_gtyp_eval_vecref("at", args_orig, arg_vals, cons(None, None), state, dyn)
        elif (pairp(t0) and al_equal(head(t0), "?")):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to elt expected non-nullable sequence, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        elif (al_truthy(xa_gtyp_is_pvec_type_p(t0)) or
            al_equal(t0, "map") or
            (al_truthy(xa_gtyp_scalar_str_p(t0)) and
                (not al_equal(t0, "str")) and
                (not al_equal(t0, "nil"))) or
            (pairp(t0) and al_equal(head(t0), "fn")) or
            (pairp(t0) and al_equal(head(t0), "tp") and (not al_truthy(xa_gtyp_vec_tp_p(t0)))) or
            (pairp(t0) and
                (al_equal(head(t0), "g") or al_equal(head(t0), "m")) and
                (al_equal(nth(1, t0), "map") or al_equal(nth(1, t0), "future")))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to elt expected sequence, got " + xa_gtyp_fmt_eval(t0, head(dyn), None)))))
        else:
            dyn1 = xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], ["i64"], state, dyn)
            return cons(None, dyn1)
    elif (al_equal(hn, "reverse") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if (pairp(t0) and
            al_equal(head(t0), "g") and
            al_equal(nth(1, t0), "list") and
            al_equal(xa_list_len(nth(2, t0)), 1)):
            return cons(t0, dyn)
        elif (pairp(t0) and al_equal(head(t0), "h") and al_equal(nth(1, t0), "list")):
            return cons(t0, dyn)
        else:
            return cons(None, dyn)
    elif al_equal(hn, "append"):
        return xa_gtyp_eval_append(arg_vals, dyn)
    elif ((al_equal(hn, "make-map") or al_equal(hn, "map")) and al_equal(argc, 0)):
        gid = tail(dyn)
        return cons(["m", "map", [["uv", gid], ["uv", (gid + 1)]]], cons(head(dyn), (gid + 2)))
    elif (al_equal(hn, "map-put") and al_equal(argc, 3)):
        tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if ((tm is None) or al_equal(tm, "map")):
            return cons("map", dyn)
        elif (pairp(tm) and
            al_equal(head(tm), "m") and
            al_equal(nth(1, tm), "map") and
            al_equal(xa_list_len(nth(2, tm)), 2)):
            return xa_gtyp_put_inferred_map(nth(2, tm), nth(1, arg_vals), nth(2, arg_vals), dyn)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            dyn1 = cons(head(dyn), (gid + 2))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp, uk, uv], state, dyn1)
            return cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
    elif ((al_equal(hn, "map-get") or al_equal(hn, "get")) and al_equal(argc, 2)):
        tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(tm) and
            al_equal(head(tm), "m") and
            al_equal(nth(1, tm), "map") and
            al_equal(xa_list_len(nth(2, tm)), 2)):
            mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn))
            ek = (None if al_equal(mk0, "__het__") else mk0)
            dyn1 = xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), [ek], state, dyn)
            return cons(xa_gtyp_get_claim_val(nth(1, nth(2, tm)), head(dyn1)), dyn1)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp, uk], state, cons(head(dyn), (gid + 2)))
            return cons(xa_gtyp_get_claim_val(uv, head(dyn1)), dyn1)
    elif ((al_equal(hn, "map-has") or al_equal(hn, "has")) and al_equal(argc, 2)):
        tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if (pairp(tm) and
            al_equal(head(tm), "m") and
            al_equal(nth(1, tm), "map") and
            al_equal(xa_list_len(nth(2, tm)), 2)):
            mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn))
            ek = (None if al_equal(mk0, "__het__") else mk0)
            return cons("bool", xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), [ek], state, dyn))
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            __th_1 = cons(head(dyn), (gid + 2))
            __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp, uk], state, __th_1)
            return cons("bool", __th_2)
    elif ((al_equal(hn, "map-del") or al_equal(hn, "del")) and al_equal(argc, 2)):
        tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        if ((tm is None) or al_equal(tm, "map")):
            return cons("map", dyn)
        elif (pairp(tm) and
            al_equal(head(tm), "m") and
            al_equal(nth(1, tm), "map") and
            al_equal(xa_list_len(nth(2, tm)), 2)):
            mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn))
            ek = (None if al_equal(mk0, "__het__") else mk0)
            dyn1 = xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), [ek], state, dyn)
            return cons(xa_gtyp_resolve_eval(tm, head(dyn1), None), dyn1)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            dyn1 = cons(head(dyn), (gid + 2))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp, uk], state, dyn1)
            return cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
    elif (al_equal(hn, "map-keys") and al_equal(argc, 1)):
        gid = tail(dyn)
        uk = ["uv", gid]
        uv = ["uv", (gid + 1)]
        mexp = ["g", "map", [uk, uv]]
        dyn1 = cons(head(dyn), (gid + 2))
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp], state, dyn1)
        rk = xa_gtyp_resolve_eval(uk, head(dyn2), None)
        if ((xa_gtyp_own_uv_or_nil(rk, gid) is None) or al_equal(rk, "__het__")):
            return cons("list", dyn2)
        else:
            return cons(["g", "list", [rk]], dyn2)
    elif (al_equal(hn, "map-merge") and al_equal(argc, 2)):
        t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
        t1 = xa_gtyp_deref(nth(1, arg_vals), head(dyn))
        if ((t0 is None) or
            al_equal(t0, "__err__") or
            al_equal(t0, "map") or
            (t1 is None) or
            al_equal(t1, "__err__") or
            al_equal(t1, "map")):
            gid = tail(dyn)
            m0 = ["g", "map", [["uv", gid], ["uv", (gid + 1)]]]
            m1 = ["g", "map", [["uv", (gid + 2)], ["uv", (gid + 3)]]]
            __th_1 = cons(head(dyn), (gid + 4))
            __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [m0, m1], state, __th_1)
            return cons("map", __th_2)
        elif (pairp(t0) and
            al_equal(head(t0), "m") and
            al_equal(nth(1, t0), "map") and
            pairp(t1) and
            al_equal(head(t1), "m") and
            al_equal(nth(1, t1), "map")):
            a0 = nth(2, t0)
            a1 = nth(2, t1)
            jk = xa_gtyp_join2_strict(nth(0, a0), nth(0, a1), dyn, True)
            nk = ("__het__" if (head(jk) is None) else head(jk))
            dyn1 = tail(jk)
            jv = xa_gtyp_join2_strict(nth(1, a0), nth(1, a1), dyn1, True)
            nv = ("__het__" if (head(jv) is None) else head(jv))
            dyn2 = tail(jv)
            return cons(xa_gtyp_resolve_eval(["m", "map", [nk, nv]], head(dyn2), None), dyn2)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            mexp = ["g", "map", [uk, uv]]
            dyn1 = cons(head(dyn), (gid + 2))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [mexp, mexp], state, dyn1)
            return cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
    elif (al_equal(hn, "map-from-pairs") and al_equal(argc, 1)):
        t0 = xa_gtyp_deref(head(arg_vals), head(dyn))
        if ((t0 is None) or
            al_equal(t0, "__err__") or
            al_equal(t0, "list") or
            (pairp(t0) and al_equal(head(t0), "h") and al_equal(nth(1, t0), "list"))):
            return cons("map", dyn)
        else:
            gid = tail(dyn)
            uk = ["uv", gid]
            uv = ["uv", (gid + 1)]
            pexp = ["g", "list", [["g", "pair", [uk, uv]]]]
            dyn1 = cons(head(dyn), (gid + 2))
            dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [pexp], state, dyn1)
            rk = xa_gtyp_resolve_eval(uk, head(dyn2), None)
            rv = xa_gtyp_resolve_eval(uv, head(dyn2), None)
            if ((xa_gtyp_own_uv_or_nil(rk, gid) is None) or (xa_gtyp_own_uv_or_nil(rv, (gid + 1)) is None)):
                return cons("map", dyn2)
            else:
                return cons(["g", "map", [rk, rv]], dyn2)
    else:
        return None

# Normalizes a list of gradual base types into generic-unifier base terms.
def xa_gtyp_norm_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_norm_list(tail(xs), cons(xa_gtyp_norm_base(head(xs)), acc))

# Replaces the slot at index `k` with gradual `(list any)` when the rest parameter carries no annotation.
def xa_rest_fix_loop(ts, k, i, acc):
    if (ts is None):
        return reverse(acc)
    elif (al_equal(i, k) and (head(ts) is None)):
        return xa_rest_fix_loop(tail(ts), k, (i + 1), cons(["g", "list", [None]], acc))
    else:
        return xa_rest_fix_loop(tail(ts), k, (i + 1), cons(head(ts), acc))

# Types an unannotated `&rest xs` binder as gradual `(list any)` inside the function body, using the
# rest index recorded at scan time (the compiled parameter list no longer carries the `&rest` marker).
def xa_rest_fix_ptypes(fname, st0, ptypes):
    rhit = (xa_sb_get((" ?rest:" + fname), st0) if al_truthy(xa_rest_any_p(st0)) else None)
    if (rhit is None):
        return ptypes
    else:
        return xa_rest_fix_loop(ptypes, tail(rhit), 0, None)

# Continuation step of `xa-gtyp-fresh-uvs-eval` rebuilding instantiated `"g"`, `"m"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
def xa_gtyp_fresh_uvs_cont(val, tmap, uvmap, kstk, gid):
    if (kstk is None):
        return [val, uvmap, gid]
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                return xa_gtyp_fresh_uvs_cont([nth(1, fr), nth(2, fr), reverse(ndone)], tmap, uvmap, rem, gid)
            else:
                return xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons([0, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem), gid)
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_fresh_uvs_eval(nth(3, fr), tmap, uvmap, cons([2, reverse(ndone), nth(4, fr)], rem), gid)
            else:
                return xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons([1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), gid)
        elif al_equal(kind, 2):
            return xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), tmap, uvmap, rem, gid)
        elif al_equal(kind, 3):
            return xa_gtyp_fresh_uvs_eval(nth(1, fr), tmap, uvmap, cons([4, val], rem), gid)
        elif al_equal(kind, 4):
            return xa_gtyp_fresh_uvs_cont(["u", nth(1, fr), val], tmap, uvmap, rem, gid)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            expl = nth(3, fr)
            if (todo is None):
                return xa_gtyp_fresh_uvs_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), tmap, uvmap, rem, gid)
            else:
                return xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons([5, ndone, tail(todo), expl], rem), gid)
        elif al_equal(kind, 9):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_or(reverse(ndone)), tmap, uvmap, rem, gid)
            else:
                return xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons([9, ndone, tail(todo)], rem), gid)
        elif al_equal(kind, 10):
            return xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), tmap, uvmap, rem, gid)
        else:
            return xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_opt(val), tmap, uvmap, rem, gid)

# Refreshes skolem `"tp"` parameters and `"uv"` variables in an inferred generic/function/nullable/values/union type at each call site.
def xa_gtyp_fresh_uvs_eval(tp, tmap, uvmap, kstk, gid):
    if (pairp(tp) and al_equal(head(tp), "tp") and (not (tmap is None))):
        th = xa_avl_get(nth(1, tp), tmap)
        return xa_gtyp_fresh_uvs_cont((tp if (th is None) else tail(th)), tmap, uvmap, kstk, gid)
    elif (pairp(tp) and al_equal(head(tp), "uv")):
        uk = str(nth(1, tp))
        uh = xa_avl_get(uk, uvmap)
        if (not (uh is None)):
            return xa_gtyp_fresh_uvs_cont(tail(uh), tmap, uvmap, kstk, gid)
        else:
            nv = ["uv", gid]
            return xa_gtyp_fresh_uvs_cont(nv, tmap, xa_avl_put(uk, nv, uvmap), kstk, (gid + 1))
    elif (pairp(tp) and (al_equal(head(tp), "g") or al_equal(head(tp), "m")) and pairp(nth(2, tp))):
        args = nth(2, tp)
        return xa_gtyp_fresh_uvs_eval(head(args), tmap, uvmap, cons([0, head(tp), nth(1, tp), None, tail(args)], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "values") and pairp(nth(1, tp))):
        ts = nth(1, tp)
        return xa_gtyp_fresh_uvs_eval(head(ts), tmap, uvmap, cons([5, None, tail(ts), xa_nth_safe(2, tp)], kstk), gid)
    elif al_truthy(xa_gtyp_or_p(tp)):
        ms = nth(1, tp)
        return xa_gtyp_fresh_uvs_eval(head(ms), tmap, uvmap, cons([9, None, tail(ms)], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "?")):
        return xa_gtyp_fresh_uvs_eval(nth(1, tp), tmap, uvmap, cons([6], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "fn")):
        fps = nth(1, tp)
        fret = nth(2, tp)
        feff = xa_gtyp_fn_eff(tp)
        if (fps is None):
            return xa_gtyp_fresh_uvs_eval(fret, tmap, uvmap, cons([2, None, feff], kstk), gid)
        else:
            return xa_gtyp_fresh_uvs_eval(head(fps), tmap, uvmap, cons([1, None, tail(fps), fret, feff], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "u")):
        return xa_gtyp_fresh_uvs_eval(nth(1, tp), tmap, uvmap, cons([3, nth(2, tp)], kstk), gid)
    elif al_truthy(xa_gtyp_vn_p(tp)):
        return xa_gtyp_fresh_uvs_eval(nth(2, tp), tmap, uvmap, cons([10, nth(1, tp), nth(3, tp), xa_nth_safe(4, tp)], kstk), gid)
    else:
        return xa_gtyp_fresh_uvs_cont(tp, tmap, uvmap, kstk, gid)

# Continuation step of `xa-gtyp-inst-poly-eval` rebuilding instantiated let-polymorphic terms.
def xa_gtyp_inst_poly_cont(val, min_gid, uvmap, kstk, gid):
    if (kstk is None):
        return [val, uvmap, gid]
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                return xa_gtyp_inst_poly_cont([nth(1, fr), nth(2, fr), reverse(ndone)], min_gid, uvmap, rem, gid)
            else:
                return xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons([0, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem), gid)
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_inst_poly_eval(nth(3, fr), min_gid, uvmap, cons([2, reverse(ndone), nth(4, fr)], rem), gid)
            else:
                return xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons([1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), gid)
        elif al_equal(kind, 2):
            return xa_gtyp_inst_poly_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), min_gid, uvmap, rem, gid)
        elif al_equal(kind, 3):
            return xa_gtyp_inst_poly_eval(nth(1, fr), min_gid, uvmap, cons([4, val], rem), gid)
        elif al_equal(kind, 4):
            return xa_gtyp_inst_poly_cont(["u", nth(1, fr), val], min_gid, uvmap, rem, gid)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            expl = nth(3, fr)
            if (todo is None):
                return xa_gtyp_inst_poly_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), min_gid, uvmap, rem, gid)
            else:
                return xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons([5, ndone, tail(todo), expl], rem), gid)
        elif al_equal(kind, 9):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_inst_poly_cont(xa_gtyp_mk_or(reverse(ndone)), min_gid, uvmap, rem, gid)
            else:
                return xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons([9, ndone, tail(todo)], rem), gid)
        elif al_equal(kind, 10):
            return xa_gtyp_inst_poly_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), min_gid, uvmap, rem, gid)
        else:
            return xa_gtyp_inst_poly_cont(xa_gtyp_mk_opt(val), min_gid, uvmap, rem, gid)

# Instantiates only lambda-local unification variables (`uid >= min_gid`) of a let-bound polymorphic function type.
def xa_gtyp_inst_poly_eval(tp, min_gid, uvmap, kstk, gid):
    if (pairp(tp) and al_equal(head(tp), "uv") and (nth(1, tp) >= min_gid)):
        uk = str(nth(1, tp))
        uh = xa_avl_get(uk, uvmap)
        if (not (uh is None)):
            return xa_gtyp_inst_poly_cont(tail(uh), min_gid, uvmap, kstk, gid)
        else:
            nv = ["uv", gid]
            return xa_gtyp_inst_poly_cont(nv, min_gid, xa_avl_put(uk, nv, uvmap), kstk, (gid + 1))
    elif (pairp(tp) and (al_equal(head(tp), "g") or al_equal(head(tp), "m")) and pairp(nth(2, tp))):
        args = nth(2, tp)
        return xa_gtyp_inst_poly_eval(head(args), min_gid, uvmap, cons([0, head(tp), nth(1, tp), None, tail(args)], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "values") and pairp(nth(1, tp))):
        ts = nth(1, tp)
        return xa_gtyp_inst_poly_eval(head(ts), min_gid, uvmap, cons([5, None, tail(ts), xa_nth_safe(2, tp)], kstk), gid)
    elif al_truthy(xa_gtyp_or_p(tp)):
        ms = nth(1, tp)
        return xa_gtyp_inst_poly_eval(head(ms), min_gid, uvmap, cons([9, None, tail(ms)], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "?")):
        return xa_gtyp_inst_poly_eval(nth(1, tp), min_gid, uvmap, cons([6], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "fn")):
        fps = nth(1, tp)
        fret = nth(2, tp)
        feff = xa_gtyp_fn_eff(tp)
        if (fps is None):
            return xa_gtyp_inst_poly_eval(fret, min_gid, uvmap, cons([2, None, feff], kstk), gid)
        else:
            return xa_gtyp_inst_poly_eval(head(fps), min_gid, uvmap, cons([1, None, tail(fps), fret, feff], kstk), gid)
    elif (pairp(tp) and al_equal(head(tp), "u")):
        return xa_gtyp_inst_poly_eval(nth(1, tp), min_gid, uvmap, cons([3, nth(2, tp)], kstk), gid)
    elif al_truthy(xa_gtyp_vn_p(tp)):
        return xa_gtyp_inst_poly_eval(nth(2, tp), min_gid, uvmap, cons([10, nth(1, tp), nth(3, tp), xa_nth_safe(4, tp)], kstk), gid)
    else:
        return xa_gtyp_inst_poly_cont(tp, min_gid, uvmap, kstk, gid)

# Checks whether any type term in `stk` contains an unbound unification variable with `uid >= min_gid`.
def xa_gtyp_has_uv_ge_p(stk, min_gid, subst):
    if (stk is None):
        return None
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(t0) and al_equal(head(t0), "uv")):
            if (nth(1, t0) >= min_gid):
                return True
            else:
                return xa_gtyp_has_uv_ge_p(rem, min_gid, subst)
        elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
            return xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(2, t0), rem), min_gid, subst)
        elif (pairp(t0) and al_equal(head(t0), "values")):
            return xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst)
        elif al_truthy(xa_gtyp_or_p(t0)):
            return xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst)
        elif (pairp(t0) and al_equal(head(t0), "?")):
            return xa_gtyp_has_uv_ge_p(cons(nth(1, t0), rem), min_gid, subst)
        elif (pairp(t0) and al_equal(head(t0), "fn")):
            return xa_gtyp_has_uv_ge_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), min_gid, subst)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_has_uv_ge_p(cons(nth(1, t0), cons(nth(2, t0), rem)), min_gid, subst)
        else:
            return xa_gtyp_has_uv_ge_p(rem, min_gid, subst)

# Tests whether the current function being checked has no declared parameter or return type annotations
# and `--strict-types` is not active (gradual untyped legacy mode).
def xa_gtyp_curfn_untyped_p(state):
    fn = state[0]
    return (
        (
            xa_gtyp_rawsig_untyped_p(xa_gtyp_raw_signature(fn, state))
            if (not al_equal(fn, "<top>"))
            else None
        )
        if (state[10] is None)
        else None
    )

# Widens one inferred (non-explicit) `"nil"`, `("?" T 'inf)`, or single-arg container carrying it.
def xa_gtyp_widen_inf_opt_one(t0):
    if al_equal(t0, "nil"):
        return None
    elif (pairp(t0) and al_equal(head(t0), "?") and (not (xa_nth_safe(2, t0) is None))):
        return None
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        (al_equal(nth(1, t0), "list") or al_equal(nth(1, t0), "vec")) and
        pairp(nth(2, t0)) and
        al_truthy((
            lambda e0:
                (pairp(e0) and (al_equal(head(e0), "?") and al_bool((not (xa_nth_safe(2, e0) is None)))))
        )(head(nth(2, t0))))):
        return nth(1, t0)
    else:
        return t0

# Maps `xa-gtyp-widen-inf-opt-one` across every slot of an inferred `("values" ts)` list.
def xa_gtyp_widen_inf_opt_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_widen_inf_opt_list(tail(xs), cons(xa_gtyp_widen_inf_opt_one(head(xs)), acc))

# Widens inferred (non-explicit) `"nil"`, `("?" T 'inf)`, single-arg containers carrying it, and
# unannotated `("values" ts)` slots for unannotated gradual defs.
def xa_gtyp_widen_inf_opt(t0):
    if (pairp(t0) and al_equal(head(t0), "values") and (xa_nth_safe(2, t0) is None)):
        return ["values", xa_gtyp_widen_inf_opt_list(nth(1, t0), None)]
    else:
        return xa_gtyp_widen_inf_opt_one(t0)

# Generalizes an unmutated `let`/`let*`-bound `("fn" ...)` carrying local UVs (`uid >= bgid`) into `("poly" bgid fn)`,
# widening inferred (not explicit) `("?" T 'inf)` bindings only in unannotated `let`s of completely untyped gradual defs.
def xa_gtyp_bind_val_type(vn, val, bgid, mset, subst, state):
    if (al_equal(val, "__err__") or (not (xa_sb_has_p(vn, mset) is None))):
        return None
    else:
        rval = xa_gtyp_resolve_eval(val, subst, None)
        if (pairp(rval) and
            al_equal(head(rval), "fn") and
            al_truthy(xa_gtyp_has_uv_ge_p([rval], bgid, subst))):
            refs = (None if (subst is None) else subst.get(" ?efftp-refs"))
            prefs = (None if (refs is None) else xa_gtyp_eff_refs_ge(refs, bgid, subst, None))
            if (prefs is None):
                return ["poly", bgid, rval]
            else:
                return ["poly", bgid, rval, prefs]
        elif al_truthy(xa_gtyp_curfn_untyped_p(state)):
            return xa_gtyp_widen_inf_opt(rval)
        else:
            return rval

# Instantiates a `("poly" min_gid tp)` local binding on use, or returns a monomorphic binding unchanged.
def xa_gtyp_env_lookup_inst(tp, dyn):
    if (pairp(tp) and al_equal(head(tp), "poly")):
        ir = xa_gtyp_inst_poly_eval(nth(2, tp), nth(1, tp), None, None, tail(dyn))
        prefs = xa_nth_safe(3, tp)
        s0 = head(dyn)
        s1 = (
            s0
            if (prefs is None)
            else xa_avl_put(
                " ?efftp-refs",
                xa_gtyp_eff_remap_refs(prefs, nth(1, ir), s0, (None if (s0 is None) else s0.get(" ?efftp-refs"))),
                s0
            )
        )
        return cons(nth(0, ir), cons(s1, nth(2, ir)))
    else:
        return cons(tp, dyn)

# Reports whether any type in `xs` derefs to a concrete/rigid type (neither `nil` nor an unbound `"uv"`).
def xa_gtyp_any_concrete_p(xs, subst):
    if (xs is None):
        return None
    else:
        d = xa_gtyp_deref(head(xs), subst)
        if ((not (d is None)) and (not (pairp(d) and al_equal(head(d), "uv")))):
            return True
        else:
            return xa_gtyp_any_concrete_p(tail(xs), subst)

# Reports whether a function type `("fn" fps fret)` carries at least one concrete/rigid parameter or return type.
def xa_gtyp_fn_has_concrete_p(ft, subst):
    return (
        (
            xa_gtyp_any_concrete_p(cons(nth(2, ft), nth(1, ft)), subst)
            if al_equal(head(ft), "fn")
            else None
        )
        if pairp(ft)
        else None
    )

# Checks whether an `ft2` gradual signature `(ptypes . rtype)` has all-0 (completely unannotated) types.
def xa_gtyp_fhit_untyped_p(fhit):
    if (fhit is None):
        return True
    else:
        return (xa_gtyp_all_zero_p(head(fhit)) if al_equal(tail(fhit), 0) else None)

# Predicate returning `t` when every element in a normalized parameter type list is `0` (`any`).
def xa_gtyp_all_zero_p(xs):
    if (xs is None):
        return True
    elif (not al_equal(head(xs), 0)):
        return None
    else:
        return xa_gtyp_all_zero_p(tail(xs))

# Builds a list of `n` `nil` (`any`) parameter slots for unannotated fixed-arity user functions.
def xa_gtyp_mk_nils(n: int, acc: list[Any]) -> list[Any]:
    if (n <= 0):
        return acc
    else:
        return xa_gtyp_mk_nils((n - 1), cons(None, acc))

# Collects expected normalized parameter types for a fixed-arity builtin used as a first-class value.
def xa_gtyp_bi_arg_types(bi, arity, idx, acc):
    if (idx >= arity):
        return reverse(acc)
    else:
        return xa_gtyp_bi_arg_types(bi, arity, (idx + 1), cons(xa_gtyp_norm_base(xa_typ_builtin_arg_type(bi, arity, idx)), acc))

# Extracts the primary (first) value type when a multi-value `("values" ts ...)` appears in a single-value position.
def xa_gtyp_primary_type(val, subst):
    d = xa_gtyp_deref(val, subst)
    if (pairp(d) and al_equal(head(d), "values")):
        if pairp(nth(1, d)):
            return head(nth(1, d))
        else:
            return "nil"
    else:
        return val

# Fast predicate testing whether any argument type in `xs` resolves to a multi-value `("values" ...)` tuple.
def xa_gtyp_primary_list_need_p(xs, subst):
    if (xs is None):
        return None
    else:
        x = head(xs)
        if (pairp(x) and
            al_truthy((lambda d: (pairp(d) and al_equal(head(d), "values")))(xa_gtyp_deref(x, subst)))):
            return True
        else:
            return xa_gtyp_primary_list_need_p(tail(xs), subst)

# Applies `xa-gtyp-primary-type` to every element of a call-argument type list, reusing `xs` when none is `"values"`.
def xa_gtyp_primary_list(xs, subst, acc):
    if ((acc is None) and (xa_gtyp_primary_list_need_p(xs, subst) is None)):
        return xs
    else:
        return xa_gtyp_primary_list_loop(xs, subst, acc)

# Rebuilding loop for `xa-gtyp-primary-list` when at least one element resolves to `"values"`.
def xa_gtyp_primary_list_loop(xs, subst, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_primary_list_loop(tail(xs), subst, cons(xa_gtyp_primary_type(head(xs), subst), acc))

# Looks up a module or external `.xao2` function's computed capability effect `("eff" mask efdecl)` from ` ?xfglobs` (` ?xf`/` ?xc`) and ` ?fneffdecl:` in `st0`.
def xa_gtyp_fn_cap_eff(nm, st0):
    if (st0 is None):
        return None
    else:
        globs = xa_sb_get_val(" ?xfglobs", st0)
        hit = (None if (globs is None) else xa_sb_get((" ?xf " + string_downcase(nm)), globs))
        efdecl = (
            xa_sb_get_val((" ?fneffdecl:" + nm), st0)
            if al_truthy(xa_sb_has_p(" ?has_fneffdecl", st0))
            else None
        )
        if (not (hit is None)):
            return ["eff", tail(hit), efdecl]
        else:
            xhit = (None if (globs is None) else xa_fncap_ext_lookup(nm, globs))
            if (not (xhit is None)):
                return ["eff", tail(xhit), efdecl]
            elif (not (efdecl is None)):
                return ["eff", 0, efdecl]
            else:
                return None

# Replaces rigid effect variable names belonging to `fneff` with named `("euv" ev)` placeholders at a polymorphic call site.
def xa_gtyp_inst_eff_vars(evs, fneff, acc):
    if (evs is None):
        return reverse(acc)
    else:
        ev = head(evs)
        return xa_gtyp_inst_eff_vars(tail(evs), fneff, cons((["euv", ev] if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, fneff))) else ev), acc))

# Checks whether any rigid effect variable name in `evs` belongs to `fneff`.
def xa_gtyp_evars_any_in_p(evs, fneff):
    if (evs is None):
        return None
    elif (stringp(head(evs)) and al_truthy(xa_str_in_list_p(head(evs), fneff))):
        return True
    else:
        return xa_gtyp_evars_any_in_p(tail(evs), fneff)

# Substitutes each rigid effect variable in `evs` using `emap`. A variable bound to an UNKNOWN effect stands for
# `!dyn` (bit 256): always for `'ndyn` (an argument of unknown type met it where nothing but this checker
# accounts for it, such as the nominal `!e` of `(Router !e)`) and, for a nominal effect argument of a TYPE
# (`nomty`), for `'dyn` too, so an unknown effect never reads back as a definite one a later `(Router !pure)`
# could claim. An unbound variable (no argument mentions it, or the argument was the `nil` literal) and any
# other `'dyn` binding (whose callable the capability pass's typed-effect argument checks account for)
# contribute nothing; when nothing else remains (`open`) the result is `nil`, the unconstrained effect.
def xa_gtyp_subst_eff_vars_loop(evs, fneff, emap, mask, outevs, nomty, open):
    if (evs is None):
        if (al_truthy(open) and al_equal(mask, 0) and (outevs is None)):
            return None
        else:
            return ["eff", mask, outevs]
    else:
        ev = head(evs)
        if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, fneff))):
            hit = xa_avl_get(ev, emap)
            hv = (None if (hit is None) else tail(hit))
            if (al_eq(hv, sym("ndyn")) or (al_truthy(nomty) and al_eq(hv, sym("dyn")))):
                return xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, (mask | 256), outevs, nomty, open)
            elif ((hv is None) or al_eq(hv, sym("dyn"))):
                return xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, mask, outevs, nomty, True)
            else:
                return xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, (mask | nth(1, hv)), xa_fncap_union_caps(nth(2, hv), outevs), nomty, open)
        else:
            return xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, mask, (outevs if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, outevs))) else cons(ev, outevs)), nomty, open)

# Drops the effect variables of `fneff` from `evs`, keeping every other entry in order.
def xa_gtyp_evars_minus(evs, fneff, acc):
    if (evs is None):
        return reverse(acc)
    elif (stringp(head(evs)) and al_truthy(xa_str_in_list_p(head(evs), fneff))):
        return xa_gtyp_evars_minus(tail(evs), fneff, acc)
    else:
        return xa_gtyp_evars_minus(tail(evs), fneff, cons(head(evs), acc))

# Rewrites one `("eff" mask evars)` record under `mode`: `'inst` (call-site placeholders), `'erase` (a
# first-class reference, which no call instantiates), `'subst` (a call's charge via `emap`) or `'substt` (an
# instantiated TYPE via `emap`). `nomp` marks a nominal effect argument (`!e` of `(Router !e)`) rather than a
# function type's effect slot: erasing one, or substituting a `'dyn` binding into one, yields `!dyn` instead of
# the unconstrained `nil`, which would let the value pass for `(Router !pure)` and charge nothing.
def xa_gtyp_eff_subst_one(ef, fneff, emap, mode, nomp):
    if ((ef is None) or (fneff is None)):
        return ef
    elif al_eq(mode, sym("inst")):
        return ["eff", nth(1, ef), xa_gtyp_inst_eff_vars(nth(2, ef), fneff, None)]
    elif al_eq(mode, sym("erase")):
        if (xa_gtyp_evars_any_in_p(nth(2, ef), fneff) is None):
            return ef
        elif al_truthy(nomp):
            return ["eff", (nth(1, ef) | 256), xa_gtyp_evars_minus(nth(2, ef), fneff, None)]
        else:
            return None
    else:
        if al_truthy(xa_gtyp_evars_any_in_p(nth(2, ef), fneff)):
            return xa_gtyp_subst_eff_vars_loop(nth(2, ef), fneff, emap, nth(1, ef), None, (al_eq(mode, sym("substt")) if al_truthy(nomp) else None), None)
        else:
            return ef

# Explicit-stack type rewriter instantiating, substituting, or erasing `fneff` effect vars anywhere in `ty`.
def xa_gtyp_rw_eff_eval(ty, fneff, emap, mode, kstk):
    if ((ty is None) or (fneff is None) or (pairp(ty) is None)):
        return xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
    else:
        tg = head(ty)
        if al_equal(tg, "fn"):
            ps = nth(1, ty)
            rt = nth(2, ty)
            ef = xa_gtyp_eff_subst_one(xa_gtyp_fn_eff(ty), fneff, emap, mode, None)
            if (ps is None):
                return xa_gtyp_rw_eff_eval(rt, fneff, emap, mode, cons([1, None, ef], kstk))
            else:
                return xa_gtyp_rw_eff_eval(head(ps), fneff, emap, mode, cons([0, None, tail(ps), rt, ef], kstk))
        elif al_equal(tg, "?"):
            return xa_gtyp_rw_eff_eval(nth(1, ty), fneff, emap, mode, cons([2, xa_nth_safe(2, ty)], kstk))
        elif al_equal(tg, "values"):
            ts = nth(1, ty)
            fl = xa_nth_safe(2, ty)
            if (ts is None):
                return xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            else:
                return xa_gtyp_rw_eff_eval(head(ts), fneff, emap, mode, cons([3, None, tail(ts), fl], kstk))
        elif (al_equal(tg, "g") or al_equal(tg, "m")):
            args = nth(2, ty)
            lits = xa_nth_safe(3, ty)
            if (args is None):
                return xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            else:
                return xa_gtyp_rw_eff_eval(head(args), fneff, emap, mode, cons([4, tg, nth(1, ty), None, tail(args), lits], kstk))
        elif al_equal(tg, "or"):
            ms = nth(1, ty)
            if (pairp(ms) is None):
                return xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            else:
                return xa_gtyp_rw_eff_eval(head(ms), fneff, emap, mode, cons([5, None, tail(ms)], kstk))
        elif al_equal(tg, "u"):
            return xa_gtyp_rw_eff_eval(nth(1, ty), fneff, emap, mode, cons([6, nth(2, ty)], kstk))
        elif al_equal(tg, "eff"):
            return xa_gtyp_rw_eff_cont(xa_gtyp_eff_subst_one(ty, fneff, emap, mode, True), fneff, emap, mode, kstk)
        elif al_equal(tg, "vn"):
            return xa_gtyp_rw_eff_eval(nth(2, ty), fneff, emap, mode, cons([8, nth(1, ty), nth(3, ty), xa_nth_safe(4, ty)], kstk))
        else:
            return xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)

# Continuation step for `xa-gtyp-rw-eff-eval` rebuilding rewritten function, optional, values, unique, union, and container types.
def xa_gtyp_rw_eff_cont(val, fneff, emap, mode, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        k = head(fr)
        if al_equal(k, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_rw_eff_eval(nth(3, fr), fneff, emap, mode, cons([1, reverse(ndone), nth(4, fr)], rem))
            else:
                return xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons([0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem))
        elif al_equal(k, 1):
            return xa_gtyp_rw_eff_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), fneff, emap, mode, rem)
        elif al_equal(k, 2):
            inf = nth(1, fr)
            return xa_gtyp_rw_eff_cont((["?", val] if (inf is None) else ["?", val, inf]), fneff, emap, mode, rem)
        elif al_equal(k, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                fl = nth(3, fr)
                return xa_gtyp_rw_eff_cont((["values", reverse(ndone)] if (fl is None) else ["values", reverse(ndone), fl]), fneff, emap, mode, rem)
            else:
                return xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons([3, ndone, tail(todo), nth(3, fr)], rem))
        elif al_equal(k, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_gtyp_rw_eff_cont(xa_gtyp_mk_or(reverse(ndone)), fneff, emap, mode, rem)
            else:
                return xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons([5, ndone, tail(todo)], rem))
        elif al_equal(k, 6):
            return xa_gtyp_rw_eff_eval(nth(1, fr), fneff, emap, mode, cons([7, val], rem))
        elif al_equal(k, 7):
            return xa_gtyp_rw_eff_cont(["u", nth(1, fr), val], fneff, emap, mode, rem)
        elif al_equal(k, 8):
            return xa_gtyp_rw_eff_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), fneff, emap, mode, rem)
        else:
            ndone = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                lits = nth(5, fr)
                return xa_gtyp_rw_eff_cont((
                    [nth(1, fr), nth(2, fr), reverse(ndone)]
                    if (lits is None)
                    else [nth(1, fr), nth(2, fr), reverse(ndone), lits]
                ), fneff, emap, mode, rem)
            else:
                return xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons([4, nth(1, fr), nth(2, fr), ndone, tail(todo), nth(5, fr)], rem))

# Applies `xa-gtyp-rw-eff-eval` to every type in `pts`.
def xa_gtyp_rw_eff_list(pts, fneff, emap, mode, acc):
    if (pts is None):
        return reverse(acc)
    else:
        return xa_gtyp_rw_eff_list(tail(pts), fneff, emap, mode, cons(xa_gtyp_rw_eff_eval(head(pts), fneff, emap, mode, None), acc))

# Merges an actual effect `aef` (or `'dyn` when `nil`) into `emap` for each effect variable in `pevs` belonging to
# `fneff`. A non-nil `invp` marks an INVARIANT occurrence (the effect argument of a nominal type such as `(Sink !e)`),
# where a second, different actual effect is a type error rather than a bitwise union: `(Sink !pure)` and `(Sink !io)`
# are unrelated types, so one `!e` can never stand for both.
def xa_gtyp_bind_eff_evars_k(pevs, aef, fneff, emap, invp):
    if (pevs is None):
        return emap
    else:
        ev = head(pevs)
        if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, fneff))):
            hit = xa_avl_get(ev, emap)
            _ic = xa_gtyp_chk_eff_invariant(ev, hit, aef, invp)
            nval = (sym("ndyn") if ((not (hit is None)) and al_eq(tail(hit), sym("ndyn"))) else (sym("dyn") if (aef is None) else (aef if (hit is None) else (sym("dyn") if al_eq(tail(hit), sym("dyn")) else ["eff", (nth(1, tail(hit)) | nth(1, aef)), xa_fncap_union_caps(nth(2, aef), nth(2, tail(hit)))]))))
            return xa_gtyp_bind_eff_evars_k(tail(pevs), aef, fneff, xa_avl_put(ev, nval, emap), invp)
        else:
            return xa_gtyp_bind_eff_evars_k(tail(pevs), aef, fneff, emap, invp)

# Rejects a second, different effect bound to the same effect variable at an invariant occurrence, comparing
# effect sets order-insensitively and rejecting a definite non-!dyn effect paired with an unknown/dynamic one.
def xa_gtyp_chk_eff_invariant(ev, hit, aef, invp):
    if ((invp is None) or (hit is None) or (aef is None)):
        return True
    elif (al_eq(tail(hit), sym("dyn")) or al_eq(tail(hit), sym("ndyn"))):
        if al_truthy(xa_gtyp_eff_definite_p(aef)):
            raise RuntimeError(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both !dyn and " + xa_gtyp_fmt_eff(aef)))))
        else:
            return True
    elif (xa_gtyp_eff_eq_p(tail(hit), aef) is None):
        raise RuntimeError(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xa_gtyp_fmt_eff(tail(hit)) + (" and " + xa_gtyp_fmt_eff(aef)))))))
    else:
        return True

# Marks each effect variable of `fneff` in `evs` as `'ndyn` in invariant map `imap`, rejecting a conflict with an
# already-pinned definite non-!dyn invariant effect.
def xa_gtyp_bind_eff_inv_unk(evs, fneff, imap):
    if (evs is None):
        return imap
    else:
        ev = head(evs)
        if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, fneff))):
            hit = xa_avl_get(ev, imap)
            if ((not (hit is None)) and pairp(tail(hit)) and al_truthy(xa_gtyp_eff_definite_p(tail(hit)))):
                raise RuntimeError(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xa_gtyp_fmt_eff(tail(hit)) + " and !dyn")))))
            else:
                return xa_gtyp_bind_eff_inv_unk(tail(evs), fneff, xa_avl_put(ev, sym("ndyn"), imap))
        else:
            return xa_gtyp_bind_eff_inv_unk(tail(evs), fneff, imap)

# Covariant binding of effect variables, used where a wider effect still accepts a narrower actual one
# (a callback parameter's own `(fn ... !e)` annotation).
def xa_gtyp_bind_eff_evars(pevs, aef, fneff, emap):
    return xa_gtyp_bind_eff_evars_k(pevs, aef, fneff, emap, None)

# Pushes parallel `(param-type . actual-type)` pairs onto a worklist `stk`.
def xa_gtyp_push_type_pairs(ps, as_, stk):
    if ((ps is None) or (as_ is None)):
        return stk
    else:
        return xa_gtyp_push_type_pairs(tail(ps), tail(as_), cons(cons(head(ps), head(as_)), stk))

# Pushes parallel `(list param-type actual-type invp)` items onto the effect-binding worklist `stk`.
def xa_gtyp_push_eff_pairs(ps, as_, invp, stk):
    if ((ps is None) or (as_ is None)):
        return stk
    else:
        return xa_gtyp_push_eff_pairs(tail(ps), tail(as_), invp, cons([head(ps), head(as_), invp], stk))

# Pushes `(list pt at_i invp)` for every actual type in `ats` onto `stk`.
def xa_gtyp_push_eff_one_to_all(pt, ats, invp, stk):
    if (ats is None):
        return stk
    else:
        return xa_gtyp_push_eff_one_to_all(pt, tail(ats), invp, cons([pt, head(ats), invp], stk))

# Pushes `(list pt_i at invp)` for every parameter type in `pts` onto `stk`.
def xa_gtyp_push_eff_all_to_one(pts, at, invp, stk):
    if (pts is None):
        return stk
    else:
        return xa_gtyp_push_eff_all_to_one(tail(pts), at, invp, cons([head(pts), at, invp], stk))

# Tests whether a union member has the same head shape as the actual argument type, so only the member
# that can really be instantiated at this call site contributes effect bindings.
def xa_gtyp_eff_or_shape_p(m, at):
    return (pairp(m) and (pairp(at) and al_equal(head(m), head(at))))

# Pushes the shape-matching members of a closed union onto the effect-binding worklist, carrying `invp`
# so a union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still binds `!e` from the actual argument.
def xa_gtyp_push_eff_or(ms, at, invp, stk):
    if (ms is None):
        return stk
    elif al_truthy(xa_gtyp_eff_or_shape_p(head(ms), at)):
        return xa_gtyp_push_eff_or(tail(ms), at, invp, cons([head(ms), at, invp], stk))
    else:
        return xa_gtyp_push_eff_or(tail(ms), at, invp, stk)

# Pushes the shape-matching cross product of a union parameter's members and a union ACTUAL's members, so
# `(or (Router !e) i64)` still binds `!e` when the argument is itself the union `(or (Router !io) i64)`.
def xa_gtyp_push_eff_or_ors(ms, ats, invp, stk):
    if (ats is None):
        return stk
    else:
        return xa_gtyp_push_eff_or_ors(ms, tail(ats), invp, xa_gtyp_push_eff_or(ms, head(ats), invp, stk))

# Element terms an actual vector-like type offers to one parameter element position: `(vec T)` and
# `(vec T N)` offer their element, a heterogeneous or tuple term offers each slot, so a cross-tag
# coercion (`(vec (fn ... !e))` from `(vec (fn ... !io) 2)`) never drops the effect binding.
def xa_gtyp_eff_vec_elems(at):
    if (pairp(at) is None):
        return None
    elif al_equal(head(at), "vn"):
        return [nth(2, at)]
    elif (al_equal(head(at), "g") and al_truthy(xa_str_in(nth(1, at), "vec", "tuple", "list", "pvec"))):
        return nth(2, at)
    elif (al_equal(head(at), "h") and al_truthy(xa_str_in(nth(1, at), "vec", "list"))):
        return nth(2, at)
    else:
        return None

# Tests whether a parameter type tag names a sequence container whose single element position accepts
# every slot of a differently tagged actual sequence (`(list T)` from a `(pair A B)`, `(vec T)` from a tuple).
def xa_gtyp_eff_seq_tag_p(nm):
    return xa_str_in(nm, "vec", "list", "pvec", "tuple")

# Marks every effect variable of `fneff` in `evs` as bound to an UNKNOWN effect `val` (`'dyn` or `'ndyn`, see
# `xa-gtyp-subst-eff-vars-loop`); `'ndyn` absorbs every other binding and `'dyn` absorbs all but `'ndyn`.
def xa_gtyp_bind_eff_mark(evs, fneff, emap, val):
    if (evs is None):
        return emap
    else:
        ev = head(evs)
        if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, fneff))):
            hit = xa_avl_get(ev, emap)
            return xa_gtyp_bind_eff_mark(tail(evs), fneff, (emap if ((not (hit is None)) and al_eq(tail(hit), sym("ndyn"))) else xa_avl_put(ev, val, emap)), val)
        else:
            return xa_gtyp_bind_eff_mark(tail(evs), fneff, emap, val)

# Tags every type in `pts` with invariant flag `invp`, prepending `(cons ty invp)` items onto `acc`.
def xa_gtyp_tag_inv_list(pts, invp, acc):
    if (pairp(pts) is None):
        return acc
    else:
        return xa_gtyp_tag_inv_list(tail(pts), invp, cons(cons(head(pts), invp), acc))

# Tags each type argument of a `("g"/"m" name args)` term with per-position invariance (`'strict` and `'contra`
# force `t`), prepending `(cons arg ninv)` items onto `acc`.
def xa_gtyp_tag_inv_g(name, mode, args, invp, idx, subst, acc):
    if (pairp(args) is None):
        return acc
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        ninv = (invp if al_truthy(invp) else (al_eq(m, sym("strict")) or al_eq(m, sym("contra"))))
        return xa_gtyp_tag_inv_g(name, mode, tail(args), invp, (idx + 1), subst, cons(cons(head(args), ninv), acc))

# Pushes paired `("g"/"m" name args)` parameter and actual types onto `xa-gtyp-bind-eff-work`'s worklist using
# each argument position's computed variance (`'strict` and `'contra` force `ninv = t`).
def xa_gtyp_push_eff_g_pairs(name, mode, pts, ats, invp, idx, subst, acc):
    if ((pairp(pts) is None) or (pairp(ats) is None)):
        return acc
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        ninv = (sym("cov") if ((invp is None) and al_truthy(xa_gtyp_eff_cov_at_p(name, idx, subst))) else (True if (al_truthy(invp) or al_eq(m, sym("strict")) or al_eq(m, sym("contra"))) else None))
        return xa_gtyp_push_eff_g_pairs(name, mode, tail(pts), tail(ats), invp, (idx + 1), subst, cons([head(pts), head(ats), ninv], acc))

# Splits the effect variables a worklist of `(type . invp)` items mentions into `(fnevs . nomevs)`:
# covariant callback effect slots go to `fnevs`, while nominal effect arguments (`!e` of `(Router !e)`),
# function parameter types, and anything nested inside an invariant (`'strict`) or contravariant (`'contra`)
# container/nominal position go to `nomevs`.
def xa_gtyp_type_evars_split(stk, fnevs, nomevs, subst):
    if (stk is None):
        return cons(fnevs, nomevs)
    else:
        it = head(stk)
        t0 = head(it)
        invp = tail(it)
        rem = tail(stk)
        if (pairp(t0) is None):
            return xa_gtyp_type_evars_split(rem, fnevs, nomevs, subst)
        elif al_equal(head(t0), "eff"):
            return xa_gtyp_type_evars_split(rem, fnevs, xa_fncap_union_caps(nth(2, t0), nomevs), subst)
        elif al_equal(head(t0), "fn"):
            ef = xa_gtyp_fn_eff(t0)
            r1 = cons(cons(nth(2, t0), invp), xa_gtyp_tag_inv_list(nth(1, t0), True, rem))
            if al_truthy(invp):
                return xa_gtyp_type_evars_split(r1, fnevs, (xa_fncap_union_caps(nth(2, ef), nomevs) if pairp(ef) else nomevs), subst)
            else:
                return xa_gtyp_type_evars_split(r1, (xa_fncap_union_caps(nth(2, ef), fnevs) if pairp(ef) else fnevs), nomevs, subst)
        elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
            lits = xa_nth_safe(3, t0)
            nm = nth(1, t0)
            return xa_gtyp_type_evars_split(xa_gtyp_tag_inv_g(nm, xa_gtyp_inv_mode(nm), nth(2, t0), invp, 0, subst, (xa_gtyp_tag_inv_list(lits, invp, rem) if pairp(lits) else rem)), fnevs, nomevs, subst)
        elif al_equal(head(t0), "h"):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_type_evars_split((xa_gtyp_tag_inv_list(lits, invp, rem) if pairp(lits) else rem), fnevs, nomevs, subst)
        elif (al_equal(head(t0), "or") or al_equal(head(t0), "values")):
            return xa_gtyp_type_evars_split(xa_gtyp_tag_inv_list(nth(1, t0), invp, rem), fnevs, nomevs, subst)
        elif al_equal(head(t0), "?"):
            return xa_gtyp_type_evars_split(cons(cons(nth(1, t0), invp), rem), fnevs, nomevs, subst)
        elif al_equal(head(t0), "u"):
            return xa_gtyp_type_evars_split(cons(cons(nth(1, t0), invp), cons(cons(nth(2, t0), invp), rem)), fnevs, nomevs, subst)
        elif al_equal(head(t0), "vn"):
            return xa_gtyp_type_evars_split(cons(cons(nth(2, t0), invp), rem), fnevs, nomevs, subst)
        else:
            return xa_gtyp_type_evars_split(rem, fnevs, nomevs, subst)

# Binds every effect variable of `fneff` mentioned in `pts` (under invariant flag `invp` and substitution `subst`)
# to an unknown effect, updating `(emap . imap)`: covariant slots mark `'dyn` in `emap`, nominal/invariant/
# contravariant slots mark `'ndyn` in `imap`.
def xa_gtyp_bind_eff_unknown_pair(pts, invp, fneff, subst, emap, imap):
    sp = xa_gtyp_type_evars_split(xa_gtyp_tag_inv_list(pts, invp, None), None, None, subst)
    return cons(
        xa_gtyp_bind_eff_mark(head(sp), fneff, emap, sym("dyn")),
        xa_gtyp_bind_eff_inv_unk(tail(sp), fneff, imap)
    )

# Reconciles invariant (`imap`) and covariant (`emap`) effect bindings for every callee effect parameter:
# each invariant binding pins the parameter's exact effect, and any covariant binding must be a sub-effect of it.
def xa_gtyp_reconcile_eff_maps(fneff, emap, imap):
    if (fneff is None):
        return emap
    else:
        ev = head(fneff)
        ihit = xa_avl_get(ev, imap)
        chit = xa_avl_get(ev, emap)
        if (ihit is None):
            return xa_gtyp_reconcile_eff_maps(tail(fneff), emap, imap)
        elif (al_eq(tail(ihit), sym("ndyn")) or al_eq(tail(ihit), sym("dyn"))):
            nval = (
                sym("ndyn")
                if (al_eq(tail(ihit), sym("ndyn")) or ((not (chit is None)) and al_eq(tail(chit), sym("ndyn"))))
                else sym("dyn")
            )
            return xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, nval, emap), imap)
        elif (chit is None):
            return xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
        elif (al_eq(tail(chit), sym("dyn")) or al_eq(tail(chit), sym("ndyn"))):
            if al_truthy(xa_gtyp_eff_definite_p(tail(ihit))):
                raise RuntimeError(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xa_gtyp_fmt_eff(tail(ihit)) + " and !dyn")))))
            else:
                return xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
        elif al_truthy(xa_gtyp_eff_sub_p(tail(chit), tail(ihit))):
            return xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
        else:
            raise RuntimeError(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xa_gtyp_fmt_eff(tail(ihit)) + (" and " + xa_gtyp_fmt_eff(tail(chit))))))))

# Effect variables of `fneff` that no raw parameter type in `rawps` mentions: only the return type publishes
# them, so no argument can bind them.
def xa_gtyp_ret_only_evars(rawps, fneff):
    if (fneff is None):
        return None
    else:
        return xa_gtyp_evars_minus(fneff, xa_fncap_rawt_evars(rawps, None), None)

# The `("eff" mask nil)` record of `fn`'s own inferred capabilities when it has return-only effect variables
# and some capability, else nil. Every callable `fn`'s body builds into its result is charged to `fn`, so those
# capabilities bound what a callback typed with such a variable can do; a function with none keeps the variable
# polymorphic, as the phantom effect argument of a generated constructor (`make-Phantom`) needs.
def xa_gtyp_ret_only_eff(fn, rawps, fneff, st0):
    if (xa_gtyp_ret_only_evars(rawps, fneff) is None):
        return None
    else:
        ce = xa_gtyp_fn_cap_eff(fn, st0)
        m = (nth(1, ce) if pairp(ce) else 0)
        if (numberp(m) and (not al_equal(m, 0))):
            return ["eff", m, None]
        else:
            return None

# Binds each effect variable of `evs` the call left unbound in `emap` to `eff`.
def xa_gtyp_bind_ro_loop(evs, eff, emap):
    if (evs is None):
        return emap
    elif (not (xa_avl_get(head(evs), emap) is None)):
        return xa_gtyp_bind_ro_loop(tail(evs), eff, emap)
    else:
        return xa_gtyp_bind_ro_loop(tail(evs), eff, xa_avl_put(head(evs), eff, emap))

# Binds the return-only effect variables of a call to `hn` to `hn`'s own capabilities (`xa-gtyp-ret-only-eff`),
# so `(specs ls)` of `(def (specs !e) ((ls (list i64))) -> (list (ChildSpec sym sym !e)) (!io !actors !e) ...)`
# reads back as `(list (ChildSpec sym sym (!io !actors)))`, never as a polymorphic result passing for `!pure`.
def xa_gtyp_bind_ret_only(hn, rawps, fneff, st0, emap):
    eff = xa_gtyp_ret_only_eff(hn, rawps, fneff, st0)
    if (eff is None):
        return emap
    else:
        return xa_gtyp_bind_ro_loop(xa_gtyp_ret_only_evars(rawps, fneff), eff, emap)

# Extends the skolem type map of `fn`'s body check so each return-only effect variable reads as `fn`'s own
# capabilities (`xa-gtyp-ret-only-eff`), exactly what every call site binds it to.
def xa_gtyp_ret_only_tmap(fn, rawps, st0, tmap):
    fneff = (None if (st0 is None) else xa_sb_get_val((" ?gfneff:" + fn), st0))
    eff = xa_gtyp_ret_only_eff(fn, rawps, fneff, st0)
    if (eff is None):
        return tmap
    else:
        return xa_gtyp_ro_tmap_loop(xa_gtyp_ret_only_evars(rawps, fneff), eff, tmap)

# Maps the effect token `!ev` of each `ev` in `evs` to `eff` in `tmap`.
def xa_gtyp_ro_tmap_loop(evs, eff, tmap):
    if (evs is None):
        return tmap
    else:
        return xa_gtyp_ro_tmap_loop(tail(evs), eff, xa_avl_put(("!" + head(evs)), eff, tmap))

# True when actual type `at` says nothing about the effects the structured parameter type `pt` carries: gradual
# `any`, an unbound unification variable, the heterogeneous-slot marker, a heterogeneous literal that records no
# element types, or a bare container name standing for any instance of `pt`. A `(Router !e)` parameter met by
# such an argument cannot bind `!e`; leaving it unbound would charge nothing for the callbacks inside.
def xa_gtyp_eff_at_unknown_p(pt, at):
    if (at is None):
        return True
    elif al_equal(at, "__het__"):
        return True
    elif stringp(at):
        return (
            xa_gtyp_gradual_compat_p(pt, at)
            if (al_equal(head(pt), "g") or al_equal(head(pt), "m"))
            else None
        )
    elif al_equal(head(at), "uv"):
        return True
    elif al_equal(head(at), "h"):
        return al_bool((xa_gtyp_het_elems(at) is None))
    else:
        return None

# Explicit-worklist matcher binding callee effect parameters `fneff` from instantiated param types and actual arg
# types. Each worklist entry carries `(list pt at invp)` so nominal effect arguments and types nested inside a
# strict invariant container (`(pid M)`) pin exact bindings in `imap`, while covariant callback occurrences collect
# lower bounds in `emap` checked as sub-effects by `xa-gtyp-reconcile-eff-maps`.
def xa_gtyp_bind_eff_work(stk, fneff, subst, emap, imap):
    if (stk is None):
        return xa_gtyp_reconcile_eff_maps(fneff, emap, imap)
    else:
        it = head(stk)
        rem = tail(stk)
        pt = nth(0, it)
        at = xa_gtyp_deref(nth(1, it), subst)
        invp = nth(2, it)
        if ((pt is None) or (pairp(pt) is None) or al_equal(at, "nil") or al_equal(at, "__err__")):
            return xa_gtyp_bind_eff_work(rem, fneff, subst, emap, imap)
        else:
            tg = head(pt)
            if ((xa_str_in(tg, "eff", "fn", "?", "or") is None) and
                al_truthy(xa_gtyp_eff_at_unknown_p(pt, at))):
                res = xa_gtyp_bind_eff_unknown_pair([pt], invp, fneff, subst, emap, imap)
                return xa_gtyp_bind_eff_work(rem, fneff, subst, head(res), tail(res))
            elif (pairp(at) and al_equal(head(at), "u")):
                return xa_gtyp_bind_eff_work(cons([pt, nth(1, at), invp], cons([pt, nth(2, at), invp], rem)), fneff, subst, emap, imap)
            elif ((not al_equal(tg, "or")) and al_truthy(xa_gtyp_or_p(at))):
                return xa_gtyp_bind_eff_work(xa_gtyp_push_eff_one_to_all(pt, nth(1, at), invp, rem), fneff, subst, emap, imap)
            elif ((not al_equal(tg, "?")) and pairp(at) and al_equal(head(at), "?")):
                return xa_gtyp_bind_eff_work(cons([pt, nth(1, at), invp], rem), fneff, subst, emap, imap)
            elif al_equal(tg, "fn"):
                pef = xa_gtyp_fn_eff(pt)
                atfn = (pairp(at) and al_equal(head(at), "fn"))
                aef0 = (xa_gtyp_fn_eff(at) if al_truthy(atfn) else None)
                aef = (None if (pairp(aef0) and al_truthy(xa_gtyp_evars_has_euv_p(nth(2, aef0)))) else aef0)
                hasp = (xa_gtyp_evars_any_in_p(nth(2, pef), fneff) if (not (pef is None)) else None)
                emap1 = (
                    xa_gtyp_bind_eff_evars(nth(2, pef), aef, fneff, emap)
                    if ((invp is None) and al_truthy(hasp))
                    else emap
                )
                imap1 = (
                    (
                        xa_gtyp_bind_eff_evars_k(nth(2, pef), aef, fneff, imap, True)
                        if (not (aef is None))
                        else xa_gtyp_bind_eff_inv_unk(nth(2, pef), fneff, imap)
                    )
                    if ((not (invp is None)) and al_truthy(hasp))
                    else imap
                )
                if al_truthy(atfn):
                    return xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(nth(1, pt), nth(1, at), True, cons([nth(2, pt), nth(2, at), invp], rem)), fneff, subst, emap1, imap1)
                else:
                    r1 = xa_gtyp_bind_eff_unknown_pair([nth(2, pt)], invp, fneff, subst, emap1, imap1)
                    r2 = xa_gtyp_bind_eff_unknown_pair(nth(1, pt), True, fneff, subst, head(r1), tail(r1))
                    return xa_gtyp_bind_eff_work(rem, fneff, subst, head(r2), tail(r2))
            elif al_equal(tg, "?"):
                if (pairp(at) and al_equal(head(at), "?")):
                    return xa_gtyp_bind_eff_work(cons([nth(1, pt), nth(1, at), invp], rem), fneff, subst, emap, imap)
                elif al_equal(at, "nil"):
                    return xa_gtyp_bind_eff_work(rem, fneff, subst, emap, imap)
                else:
                    return xa_gtyp_bind_eff_work(cons([nth(1, pt), at, invp], rem), fneff, subst, emap, imap)
            elif ((al_equal(tg, "g") or al_equal(tg, "m")) and
                pairp(at) and
                (al_equal(head(at), "g") or al_equal(head(at), "m")) and
                al_equal(nth(1, pt), nth(1, at))):
                return xa_gtyp_bind_eff_work(xa_gtyp_push_eff_g_pairs(nth(1, pt), xa_gtyp_inv_mode(nth(1, pt)), nth(2, pt), nth(2, at), invp, 0, subst, rem), fneff, subst, emap, imap)
            elif (al_equal(tg, "g") and
                al_equal(nth(1, pt), "pair") and
                al_equal(xa_list_len(nth(2, pt)), 2) and
                pairp(at) and
                (al_equal(head(at), "g") or al_equal(head(at), "h")) and
                al_equal(nth(1, at), "list") and
                pairp(nth(2, at))):
                return xa_gtyp_bind_eff_work(cons([nth(0, nth(2, pt)), head(nth(2, at)), invp], cons([nth(1, nth(2, pt)), at, invp], rem)), fneff, subst, emap, imap)
            elif (al_equal(tg, "g") and
                al_equal(nth(1, pt), "list") and
                al_equal(xa_list_len(nth(2, pt)), 1) and
                pairp(at) and
                al_equal(head(at), "g") and
                al_equal(nth(1, at), "pair") and
                al_equal(xa_list_len(nth(2, at)), 2)):
                return xa_gtyp_bind_eff_work(cons([head(nth(2, pt)), nth(0, nth(2, at)), invp], cons([pt, nth(1, nth(2, at)), invp], rem)), fneff, subst, emap, imap)
            elif (al_equal(tg, "g") and
                al_equal(nth(1, pt), "tuple") and
                pairp(nth(2, pt)) and
                pairp(xa_gtyp_eff_vec_elems(at))):
                es = xa_gtyp_eff_vec_elems(at)
                return xa_gtyp_bind_eff_work((
                    xa_gtyp_push_eff_pairs(nth(2, pt), es, invp, rem)
                    if al_equal(xa_list_len(es), xa_list_len(nth(2, pt)))
                    else xa_gtyp_push_eff_all_to_one(nth(2, pt), head(es), invp, rem)
                ), fneff, subst, emap, imap)
            elif (al_equal(tg, "g") and
                al_truthy(xa_gtyp_eff_seq_tag_p(nth(1, pt))) and
                al_equal(xa_list_len(nth(2, pt)), 1) and
                pairp(xa_gtyp_eff_vec_elems(at))):
                return xa_gtyp_bind_eff_work(xa_gtyp_push_eff_one_to_all(head(nth(2, pt)), xa_gtyp_eff_vec_elems(at), invp, rem), fneff, subst, emap, imap)
            elif al_equal(tg, "or"):
                ats = (nth(1, at) if (pairp(at) and al_equal(head(at), "or")) else [at])
                sel = xa_gtyp_push_eff_or_ors(nth(1, pt), ats, invp, None)
                return xa_gtyp_bind_eff_work(xa_rev_prepend(
                    (xa_gtyp_push_eff_all_to_one(nth(1, pt), at, invp, None) if (sel is None) else sel),
                    rem
                ), fneff, subst, emap, imap)
            elif (al_equal(tg, "values") and pairp(at) and al_equal(head(at), "values")):
                return xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(nth(1, pt), nth(1, at), invp, rem), fneff, subst, emap, imap)
            elif al_equal(tg, "vn"):
                es = xa_gtyp_eff_vec_elems(at)
                return xa_gtyp_bind_eff_work((rem if (es is None) else xa_gtyp_push_eff_one_to_all(nth(2, pt), es, invp, rem)), fneff, subst, emap, imap)
            elif (al_equal(tg, "eff") and al_eq(invp, sym("cov"))):
                defp = (
                    pairp(at) and
                    (al_equal(head(at), "eff") and al_bool((xa_gtyp_evars_has_euv_p(nth(2, at)) is None)))
                )
                inp = xa_gtyp_evars_any_in_p(nth(2, pt), fneff)
                return xa_gtyp_bind_eff_work(rem, fneff, subst, (
                    xa_gtyp_bind_eff_evars(nth(2, pt), at, fneff, emap)
                    if (al_truthy(defp) and al_truthy(inp))
                    else emap
                ), (imap if ((at is None) or (inp is None)) else (imap if al_truthy(defp) else xa_gtyp_bind_eff_inv_unk(nth(2, pt), fneff, imap))))
            elif al_equal(tg, "eff"):
                return xa_gtyp_bind_eff_work(rem, fneff, subst, emap, (imap if ((at is None) or (xa_gtyp_evars_any_in_p(nth(2, pt), fneff) is None)) else (xa_gtyp_bind_eff_evars_k(nth(2, pt), at, fneff, imap, True) if (pairp(at) and al_equal(head(at), "eff") and (xa_gtyp_evars_has_euv_p(nth(2, at)) is None)) else xa_gtyp_bind_eff_inv_unk(nth(2, pt), fneff, imap))))
            else:
                res = xa_gtyp_bind_eff_unknown_pair([pt], invp, fneff, subst, emap, imap)
                return xa_gtyp_bind_eff_work(rem, fneff, subst, head(res), tail(res))

# Instantiates rigid effect parameters `fneff` inside instantiated callee parameter types `iptypes` at a call site.
def xa_gtyp_inst_eff_ptypes(pts, fneff, acc):
    return xa_gtyp_rw_eff_list(pts, fneff, None, sym("inst"), acc)

# Unwraps an optional `("p" min_gid inner)` poly-scheme wrapper when inspecting local function types.
def xa_gtyp_unwrap_poly(vt):
    if (pairp(vt) and al_equal(head(vt), "p")):
        return nth(2, vt)
    else:
        return vt

# Analyzes a callable argument executed by a higher-order form (`xa-try`, `spawn`, `pmap*`, `pfold`, `__xa_future`,
# `__xa_par_run`, `funcall`/`apply`, or an effect-polymorphic callee) inside a lambda body, returning
# `(list nstk nmask nevs)` or `nil` when the callee is dynamic/unknown (an `extern-c` name is never a builtin).
def xa_gtyp_lam_eff_ho_arg(targ, shad, env, state, subst, rem, mask, evs):
    if al_truthy(xa_fncap_is_inline_lam_p(targ)):
        lh = xa_parse_lambda_hdr(tail(targ))
        nshad = xa_sym_set_add_list(nth(1, lh), shad)
        return [xa_push_exprs_with(nshad, rem, nth(4, lh)), mask, evs]
    elif symbolp(targ):
        tn = str(targ)
        if al_truthy(xa_sb_has_p(tn, shad)):
            return None
        elif (not (xa_avl_get(tn, head(env)) is None)):
            vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(xa_avl_get(tn, head(env)))), subst)
            if (pairp(vt) and al_equal(head(vt), "fn") and (not (xa_gtyp_fn_eff(vt) is None))):
                ve = xa_gtyp_fn_eff(vt)
                if al_truthy(xa_gtyp_evars_has_euv_p(nth(2, ve))):
                    return None
                else:
                    return [rem, (mask | nth(1, ve)), xa_fncap_union_caps(nth(2, ve), evs)]
            else:
                return None
        elif al_truthy(xa_sb_has_p(tn, state[1])):
            if ((not (xa_sb_get_val((" ?fneffdecl:" + tn), state[3]) is None)) or
                (not (xa_fncap_callee_eff_params(tn, state[3]) is None))):
                return None
            else:
                fe = xa_gtyp_fn_cap_eff(tn, state[3])
                if (fe is None):
                    return None
                else:
                    return [rem, (mask | nth(1, fe)), evs]
        elif ((xa_extern_c_p(tn, state[3]) is None) and (not (xa_builtin_info(xa_bi_name(tn)) is None))):
            bn = xa_bi_name(tn)
            thk = xa_fncap_ho_kind(bn)
            if (not (thk is None)):
                return None
            else:
                rc = xa_op_required_cap(bn)
                return [rem, (mask if (rc is None) else (mask | xa_cap_one_mask(rc))), evs]
        else:
            return None
    else:
        return None

# Explicit-stack predicate testing whether a raw type mentions an effect var in `efdecl`, either on a nested
# `(fn ... eff)` annotation or as the effect ARGUMENT of an effect-parameterized nominal type (`(Router !e)`);
# missing the second form made every lambda that captures such a value look dynamic-effect.
def xa_gtyp_rawt_has_evar_p(stk, efdecl):
    if (stk is None):
        return None
    else:
        t0 = head(stk)
        rem = tail(stk)
        if (pairp(t0) and al_truthy(xa_proper_list_p(t0)) and symbolp(head(t0))):
            hs = string_downcase(str(head(t0)))
            as_ = tail(t0)
            if (al_equal(hs, "fn") and
                al_equal(xa_list_len(as_), 3) and
                al_truthy(xa_proper_list_p(nth(0, as_)))):
                pe = xa_parse_fn_type_eff(nth(2, as_), None, None)
                if ((not (pe is None)) and al_truthy(xa_fncap_any_in_list_p(nth(2, pe), efdecl))):
                    return True
                else:
                    return xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), xa_rev_prepend(nth(0, as_), rem)), efdecl)
            elif (al_equal(hs, "fn") and
                al_equal(xa_list_len(as_), 2) and
                al_truthy(xa_proper_list_p(nth(0, as_)))):
                return xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), xa_rev_prepend(nth(0, as_), rem)), efdecl)
            elif al_truthy(xa_eff_list_targ_p(t0)):
                return xa_gtyp_rawt_has_evar_p(xa_rev_prepend(t0, rem), efdecl)
            else:
                return xa_gtyp_rawt_has_evar_p(xa_rev_prepend(as_, rem), efdecl)
        else:
            ev = xa_eff_token_name(t0)
            if (stringp(ev) and al_truthy(xa_str_in_list_p(ev, efdecl))):
                return True
            else:
                return xa_gtyp_rawt_has_evar_p(rem, efdecl)

# Verifies that every declared effect variable in `efdecl` occurs somewhere inside callee raw parameter types `rawps`.
def xa_gtyp_rawps_cover_efdecl_p(efdecl, rawps):
    if (efdecl is None):
        return True
    elif al_truthy(xa_gtyp_rawt_has_evar_p(rawps, [head(efdecl)])):
        return xa_gtyp_rawps_cover_efdecl_p(tail(efdecl), rawps)
    else:
        return None

# Pushes `(rawp . elem)` pairs for every element of `xs` onto a poly-arg matching worklist `stk`.
def xa_gtyp_lam_eff_push_one_to_all(rawp, xs, stk):
    if (xs is None):
        return stk
    else:
        return xa_gtyp_lam_eff_push_one_to_all(rawp, tail(xs), cons(cons(rawp, head(xs)), stk))

# Pushes all non-tail expressions of a non-empty `progn` onto `rem`, returning `(last-expr . new-rem)`.
def xa_gtyp_lam_eff_push_progn(xs, shad, rem):
    if (tail(xs) is None):
        return cons(head(xs), rem)
    else:
        return xa_gtyp_lam_eff_push_progn(tail(xs), shad, cons(cons(head(xs), shad), rem))

# Explicit-stack folder extracting `(mask . evs)` contributed to `efdecl` from `(raw-param-type . var-type)` pairs for
# local variables passed to top-level or nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-polymorphic params.
def xa_gtyp_lam_eff_ty_fold(stk, efdecl, subst, mask, evs):
    if (stk is None):
        return cons(mask, evs)
    else:
        pr = head(stk)
        rem = tail(stk)
        rawp = head(pr)
        vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(pr)), subst)
        if (not al_truthy(xa_gtyp_rawt_has_evar_p([rawp], efdecl))):
            return xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
        elif (pairp(vt) and al_equal(head(vt), "u")):
            return xa_gtyp_lam_eff_ty_fold(cons(cons(rawp, nth(1, vt)), cons(cons(rawp, nth(2, vt)), rem)), efdecl, subst, mask, evs)
        elif ((not (xa_eff_token_name(rawp) is None)) or al_truthy(xa_eff_list_targ_p(rawp))):
            if (pairp(vt) and al_equal(head(vt), "eff") and (xa_gtyp_evars_has_euv_p(nth(2, vt)) is None)):
                return xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, (mask | nth(1, vt)), xa_fncap_union_caps(nth(2, vt), evs))
            else:
                return None
        elif (not (pairp(rawp) and al_truthy(xa_proper_list_p(rawp)) and symbolp(head(rawp)))):
            return None
        else:
            hs0 = string_downcase(str(head(rawp)))
            hs = (al_sub(hs0, 1, al_len(hs0)) if ((al_len(hs0) > 1) and al_equal(al_at(hs0, 0), 33)) else hs0)
            as_ = tail(rawp)
            if (al_equal(hs, "fn") and
                al_equal(xa_list_len(as_), 3) and
                al_truthy(xa_proper_list_p(nth(0, as_)))):
                if (not (pairp(vt) and al_equal(head(vt), "fn"))):
                    return None
                else:
                    pe = xa_parse_fn_type_eff(nth(2, as_), None, None)
                    has_out = (xa_fncap_any_in_list_p(nth(2, pe), efdecl) if (not (pe is None)) else None)
                    has_in = xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), nth(0, as_)), efdecl)
                    ve = xa_gtyp_fn_eff(vt)
                    if (al_truthy(has_out) and ((ve is None) or al_truthy(xa_gtyp_evars_has_euv_p(nth(2, ve))))):
                        return None
                    else:
                        m1 = ((mask | nth(1, ve)) if al_truthy(has_out) else mask)
                        e1 = (xa_fncap_union_caps(nth(2, ve), evs) if al_truthy(has_out) else evs)
                        if al_truthy(has_in):
                            if (not al_equal(xa_list_len(nth(0, as_)), xa_list_len(nth(1, vt)))):
                                return None
                            else:
                                return xa_gtyp_lam_eff_ty_fold(cons(cons(nth(1, as_), nth(2, vt)), xa_gtyp_push_type_pairs(nth(0, as_), nth(1, vt), rem)), efdecl, subst, m1, e1)
                        else:
                            return xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, m1, e1)
            elif (al_equal(hs, "fn") and
                al_equal(xa_list_len(as_), 2) and
                al_truthy(xa_proper_list_p(nth(0, as_)))):
                if (pairp(vt) and
                    al_equal(head(vt), "fn") and
                    al_equal(xa_list_len(nth(0, as_)), xa_list_len(nth(1, vt)))):
                    return xa_gtyp_lam_eff_ty_fold(cons(cons(nth(1, as_), nth(2, vt)), xa_gtyp_push_type_pairs(nth(0, as_), nth(1, vt), rem)), efdecl, subst, mask, evs)
                else:
                    return None
            elif (al_equal(hs, "?") and al_equal(xa_list_len(as_), 1)):
                if al_equal(vt, "nil"):
                    return xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
                elif (pairp(vt) and al_equal(head(vt), "?")):
                    return xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), nth(1, vt)), rem), efdecl, subst, mask, evs)
                else:
                    return xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), vt), rem), efdecl, subst, mask, evs)
            elif (al_equal(hs, "list") and al_equal(xa_list_len(as_), 1) and al_equal(vt, "nil")):
                return xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
            elif (al_equal(hs, "list") and
                al_equal(xa_list_len(as_), 1) and
                pairp(vt) and
                al_equal(head(vt), "g") and
                al_equal(nth(1, vt), "pair") and
                al_equal(xa_list_len(nth(2, vt)), 2)):
                return xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), nth(0, nth(2, vt))), cons(cons(rawp, nth(1, nth(2, vt))), rem)), efdecl, subst, mask, evs)
            elif (al_equal(hs, "vec") and
                al_equal(xa_list_len(as_), 1) and
                pairp(vt) and
                al_equal(head(vt), "g") and
                al_equal(nth(1, vt), "tuple")):
                return xa_gtyp_lam_eff_ty_fold(xa_gtyp_lam_eff_push_one_to_all(head(as_), nth(2, vt), rem), efdecl, subst, mask, evs)
            elif (al_equal(hs, "tuple") and
                pairp(vt) and
                al_equal(head(vt), "g") and
                al_equal(nth(1, vt), "vec") and
                pairp(xa_nth_safe(3, vt)) and
                al_equal(xa_list_len(nth(3, vt)), xa_list_len(as_))):
                return xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(3, vt), rem), efdecl, subst, mask, evs)
            elif (pairp(vt) and al_equal(head(vt), "h") and pairp(xa_nth_safe(2, vt))):
                if (al_equal(hs, nth(1, vt)) and al_equal(xa_list_len(as_), 1)):
                    return xa_gtyp_lam_eff_ty_fold(xa_gtyp_lam_eff_push_one_to_all(head(as_), nth(2, vt), rem), efdecl, subst, mask, evs)
                elif (al_equal(hs, "tuple") and
                    al_equal(nth(1, vt), "vec") and
                    al_equal(xa_list_len(as_), xa_list_len(nth(2, vt)))):
                    return xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(2, vt), rem), efdecl, subst, mask, evs)
                else:
                    return None
            elif (pairp(vt) and
                (al_equal(head(vt), "g") or al_equal(head(vt), "m")) and
                al_equal(nth(1, vt), hs) and
                al_equal(xa_list_len(nth(2, vt)), xa_list_len(as_))):
                return xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(2, vt), rem), efdecl, subst, mask, evs)
            else:
                return None

# Explicit-stack worker matching call arguments against effect-polymorphic raw parameter types (including nested
# `(? (fn ... !e))`, `(list (fn ... !e))`, `(vec ...)`, `(pair ...)`, `(tuple ...)`, and typed local vars).
def xa_gtyp_lam_eff_poly_work(stk, efdecl, shad, env, state, subst, rem, mask, evs):
    if (stk is None):
        return [rem, mask, evs]
    else:
        pr = head(stk)
        srem = tail(stk)
        rawp = head(pr)
        arg = tail(pr)
        if (not al_truthy(xa_gtyp_rawt_has_evar_p([rawp], efdecl))):
            return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, cons(cons(arg, shad), rem), mask, evs)
        elif (pairp(arg) and
            al_truthy(xa_proper_list_p(arg)) and
            symbolp(head(arg)) and
            al_equal(str(head(arg)), "if") and
            al_equal(xa_list_len(tail(arg)), 3)):
            return xa_gtyp_lam_eff_poly_work(cons(cons(rawp, nth(2, arg)), cons(cons(rawp, nth(3, arg)), srem)), efdecl, shad, env, state, subst, cons(cons(nth(1, arg), shad), rem), mask, evs)
        elif (pairp(arg) and
            al_truthy(xa_proper_list_p(arg)) and
            symbolp(head(arg)) and
            al_equal(str(head(arg)), "progn") and
            pairp(tail(arg))):
            pgr = xa_gtyp_lam_eff_push_progn(tail(arg), shad, rem)
            return xa_gtyp_lam_eff_poly_work(cons(cons(rawp, head(pgr)), srem), efdecl, shad, env, state, subst, tail(pgr), mask, evs)
        elif (not (pairp(rawp) and al_truthy(xa_proper_list_p(rawp)) and symbolp(head(rawp)))):
            return None
        else:
            hs0 = string_downcase(str(head(rawp)))
            hs = (al_sub(hs0, 1, al_len(hs0)) if ((al_len(hs0) > 1) and al_equal(al_at(hs0, 0), 33)) else hs0)
            as_ = tail(rawp)
            lhit = (
                xa_avl_get(str(arg), head(env))
                if (symbolp(arg) and (not (arg is None)) and (xa_sb_has_p(str(arg), shad) is None))
                else None
            )
            if (al_equal(hs, "fn") and
                al_equal(xa_list_len(as_), 3) and
                al_truthy(xa_proper_list_p(nth(0, as_)))):
                if al_truthy(xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), nth(0, as_)), efdecl)):
                    if (lhit is None):
                        return None
                    else:
                        tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                        if (tr is None):
                            return None
                        else:
                            return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                else:
                    r = xa_gtyp_lam_eff_ho_arg(arg, shad, env, state, subst, rem, mask, evs)
                    if (r is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))
            elif (al_equal(hs, "?") and al_equal(xa_list_len(as_), 1)):
                if ((arg is None) or al_equal(arg, [sym("quote"), None])):
                    return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, mask, evs)
                elif (not (lhit is None)):
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                else:
                    return xa_gtyp_lam_eff_poly_work(cons(cons(head(as_), arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
            elif (al_equal(hs, "list") and al_equal(xa_list_len(as_), 1)):
                if ((arg is None) or al_equal(arg, [sym("quote"), None])):
                    return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, mask, evs)
                elif (not (lhit is None)):
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                elif (pairp(arg) and al_truthy(xa_proper_list_p(arg)) and symbolp(head(arg))):
                    ahn = str(head(arg))
                    abn = xa_bi_name(ahn)
                    if (al_truthy(xa_sb_has_p(ahn, shad)) or
                        al_truthy(xa_sb_has_p(ahn, state[1])) or
                        (not (xa_avl_get(ahn, head(env)) is None)) or
                        al_truthy(xa_extern_c_p(ahn, state[3]))):
                        return None
                    elif al_equal(abn, "list"):
                        return xa_gtyp_lam_eff_poly_work(xa_gtyp_lam_eff_push_one_to_all(head(as_), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    elif (al_equal(abn, "cons") and al_equal(xa_list_len(tail(arg)), 2)):
                        return xa_gtyp_lam_eff_poly_work(cons(cons(head(as_), nth(1, arg)), cons(cons(rawp, nth(2, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs)
                    else:
                        return None
                else:
                    return None
            elif (al_equal(hs, "vec") and al_equal(xa_list_len(as_), 1)):
                if (not (lhit is None)):
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                elif (pairp(arg) and al_truthy(xa_proper_list_p(arg)) and symbolp(head(arg))):
                    ahn = str(head(arg))
                    abn = xa_bi_name(ahn)
                    if ((xa_sb_has_p(ahn, shad) is None) and
                        (xa_sb_has_p(ahn, state[1]) is None) and
                        (xa_avl_get(ahn, head(env)) is None) and
                        (xa_extern_c_p(ahn, state[3]) is None) and
                        al_equal(abn, "vec")):
                        return xa_gtyp_lam_eff_poly_work(xa_gtyp_lam_eff_push_one_to_all(head(as_), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    else:
                        return None
                else:
                    return None
            elif (al_equal(hs, "pair") and al_equal(xa_list_len(as_), 2)):
                if (not (lhit is None)):
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                elif (pairp(arg) and
                    al_truthy(xa_proper_list_p(arg)) and
                    symbolp(head(arg)) and
                    al_equal(xa_list_len(tail(arg)), 2)):
                    ahn = str(head(arg))
                    abn = xa_bi_name(ahn)
                    if ((xa_sb_has_p(ahn, shad) is None) and
                        (xa_sb_has_p(ahn, state[1]) is None) and
                        (xa_avl_get(ahn, head(env)) is None) and
                        (xa_extern_c_p(ahn, state[3]) is None) and
                        al_equal(abn, "cons")):
                        return xa_gtyp_lam_eff_poly_work(cons(cons(nth(0, as_), nth(1, arg)), cons(cons(nth(1, as_), nth(2, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs)
                    else:
                        return None
                else:
                    return None
            elif al_equal(hs, "tuple"):
                if (not (lhit is None)):
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                elif (pairp(arg) and
                    al_truthy(xa_proper_list_p(arg)) and
                    symbolp(head(arg)) and
                    al_equal(xa_list_len(tail(arg)), xa_list_len(as_))):
                    ahn = str(head(arg))
                    abn = xa_bi_name(ahn)
                    if ((xa_sb_has_p(ahn, shad) is None) and
                        (xa_sb_has_p(ahn, state[1]) is None) and
                        (xa_avl_get(ahn, head(env)) is None) and
                        (xa_extern_c_p(ahn, state[3]) is None) and
                        al_equal(abn, "vec")):
                        return xa_gtyp_lam_eff_poly_work(xa_gtyp_push_type_pairs(as_, tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    else:
                        return None
                else:
                    return None
            else:
                if (lhit is None):
                    return None
                else:
                    tr = xa_gtyp_lam_eff_ty_fold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs)
                    if (tr is None):
                        return None
                    else:
                        return xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))

# Analyzes positional call arguments to an effect-polymorphic callee inside `xa-gtyp-lam-eff-loop`, folding top-level
# and nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-variable args into `(mask, evs)` or returning `nil`.
def xa_gtyp_lam_eff_poly_args(args, rawps, efdecl, shad, env, state, subst, rem, mask, evs):
    return xa_gtyp_lam_eff_poly_work(xa_gtyp_push_type_pairs(rawps, args, None), efdecl, shad, env, state, subst, rem, mask, evs)

# Scans every thunk inside `(__xa_par_vec ...)` for `xa-gtyp-lam-eff-loop`, returning `nil` if any thunk is dynamic.
def xa_gtyp_lam_eff_par_vec(elems, shad, env, state, subst, rem, mask, evs):
    if (elems is None):
        return [rem, mask, evs]
    else:
        r = xa_gtyp_lam_eff_ho_arg(head(elems), shad, env, state, subst, rem, mask, evs)
        if (r is None):
            return None
        else:
            return xa_gtyp_lam_eff_par_vec(tail(elems), shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))

# Explicit-stack fast scanner computing `("eff" mask evars)` of a lambda body under `env` and `state` (`nil` if dynamic/unknown).
def xa_gtyp_lam_eff_loop(stk, env, state, subst, mask, evs):
    if (stk is None):
        return ["eff", mask, evs]
    else:
        it = head(stk)
        rem = tail(stk)
        expr = head(it)
        shad = tail(it)
        if (pairp(expr) is None):
            return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    else:
                        bnds = head(args)
                        s1 = xa_fncap_push_let_rhss(bnds, shad, rem)
                        nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
                        return xa_gtyp_lam_eff_loop(xa_push_exprs_with(nshad, s1, tail(args)), env, state, subst, mask, evs)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    else:
                        lr = xa_fncap_push_letstar(head(args), shad, rem)
                        return xa_gtyp_lam_eff_loop(xa_push_exprs_with(head(lr), tail(lr), tail(args)), env, state, subst, mask, evs)
                elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    else:
                        nshad = xa_sym_set_add_list(xa_pure_param_names(head(args), None), shad)
                        s1 = cons(cons(nth(1, args), shad), xa_push_exprs_with(nshad, rem, tail(tail(args))))
                        return xa_gtyp_lam_eff_loop(s1, env, state, subst, mask, evs)
                elif al_equal(hn, "lambda"):
                    return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                elif al_equal(hn, "cond"):
                    return xa_gtyp_lam_eff_loop(xa_fncap_push_cond(args, shad, rem), env, state, subst, mask, evs)
                elif al_equal(hn, "case"):
                    if (pairp(args) is None):
                        return xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    else:
                        return xa_gtyp_lam_eff_loop(cons(cons(head(args), shad), xa_fncap_push_case(tail(args), shad, rem)), env, state, subst, mask, evs)
                elif (al_equal(hn, "if") or
                    al_equal(hn, "and") or
                    al_equal(hn, "or") or
                    al_equal(hn, "progn") or
                    al_equal(hn, "values") or
                    al_equal(hn, "with-arena") or
                    al_equal(hn, "catch-return") or
                    al_equal(hn, "return-val") or
                    al_equal(hn, "__xa_while")):
                    return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, mask, evs)
                elif (al_equal(hn, "__xa_uniq") or al_equal(hn, "__xa_setq")):
                    return xa_gtyp_lam_eff_loop((cons(cons(nth(1, args), shad), rem) if pairp(tail(args)) else rem), env, state, subst, mask, evs)
                elif al_truthy(xa_sb_has_p(hn, shad)):
                    return None
                elif (not (xa_avl_get(hn, head(env)) is None)):
                    vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(xa_avl_get(hn, head(env)))), subst)
                    if (pairp(vt) and al_equal(head(vt), "fn") and (not (xa_gtyp_fn_eff(vt) is None))):
                        ve = xa_gtyp_fn_eff(vt)
                        if al_truthy(xa_gtyp_evars_has_euv_p(nth(2, ve))):
                            return None
                        else:
                            return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | nth(1, ve)), xa_fncap_union_caps(nth(2, ve), evs))
                    else:
                        return None
                elif al_truthy(xa_sb_has_p(hn, state[1])):
                    st0 = state[3]
                    fe = xa_gtyp_fn_cap_eff(hn, st0)
                    efdecl = xa_sb_get_val((" ?fneffdecl:" + hn), st0)
                    if (fe is None):
                        return None
                    elif (efdecl is None):
                        return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | nth(1, fe)), evs)
                    else:
                        ghit = xa_gtyp_raw_signature(hn, state)
                        rawps = (None if (ghit is None) else head(ghit))
                        if ((ghit is None) or
                            (not al_num_eq(xa_list_len(args), xa_list_len(rawps))) or
                            (not al_truthy(xa_gtyp_rawps_cover_efdecl_p(efdecl, rawps)))):
                            return None
                        else:
                            pr = xa_gtyp_lam_eff_poly_args(args, rawps, efdecl, shad, env, state, subst, rem, (mask | nth(1, fe)), evs)
                            if (pr is None):
                                return None
                            else:
                                return xa_gtyp_lam_eff_loop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
                elif al_truthy(xa_extern_c_p(hn, state[3])):
                    return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | xa_cap_one_mask("ffi")), evs)
                else:
                    bn = xa_bi_name(hn)
                    rc = xa_op_call_required_cap(bn, args)
                    hk = xa_fncap_ho_kind(bn)
                    if al_equal(hk, 3):
                        if (pairp(args) is None):
                            return None
                        else:
                            sr0 = xa_push_exprs_with(shad, rem, tail(args))
                            r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, mask, evs)
                            if (r0 is None):
                                return None
                            else:
                                return xa_gtyp_lam_eff_loop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
                    elif (not (hk is None)):
                        hrc = xa_fncap_ho_req(hk)
                        m0 = (mask if (hrc is None) else (mask | xa_cap_one_mask(hrc)))
                        if al_equal(hk, 7):
                            if (pairp(args) and
                                (tail(args) is None) and
                                pairp(head(args)) and
                                symbolp(head(head(args))) and
                                al_equal(str(head(head(args))), "__xa_par_vec")):
                                pr = xa_gtyp_lam_eff_par_vec(tail(head(args)), shad, env, state, subst, rem, m0, evs)
                                if (pr is None):
                                    return None
                                else:
                                    return xa_gtyp_lam_eff_loop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
                            else:
                                return None
                        elif al_equal(hk, 5):
                            if (pairp(args) and pairp(tail(args))):
                                sr0 = xa_push_exprs_with(shad, rem, tail(tail(args)))
                                r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, m0, evs)
                                if (r0 is None):
                                    return None
                                else:
                                    r1 = xa_gtyp_lam_eff_ho_arg(nth(1, args), shad, env, state, subst, nth(0, r0), nth(1, r0), nth(2, r0))
                                    if (r1 is None):
                                        return None
                                    else:
                                        return xa_gtyp_lam_eff_loop(nth(0, r1), env, state, subst, nth(1, r1), nth(2, r1))
                            else:
                                return None
                        else:
                            if (pairp(args) is None):
                                return None
                            else:
                                sr0 = xa_push_exprs_with(shad, rem, tail(args))
                                r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, m0, evs)
                                if (r0 is None):
                                    return None
                                else:
                                    return xa_gtyp_lam_eff_loop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
                    elif (not (rc is None)):
                        return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | xa_cap_one_mask(rc)), evs)
                    else:
                        return xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, mask, evs)

# Computes the static capability effect `("eff" mask evars)` of a lambda body (or `nil` if it performs dynamic calls).
def xa_gtyp_lam_eff_body(body, env, state, subst):
    return xa_gtyp_lam_eff_loop(xa_push_exprs_with(None, None, body), env, state, subst, 0, None)

# Validates an inline surface type annotation inside a `lambda`/`bind`/`mv-let` against `st0`, function type params, and effect vars.
def xa_gtyp_validate_body_type(rawt, state):
    curfn = state[0]
    st0 = state[3]
    fntps = xa_sb_get_val((" ?gfntp:" + curfn), st0)
    tpset = (None if (fntps is None) else xa_str_list_to_avl(fntps, None))
    fneff = xa_sb_get_val((" ?gfneff:" + curfn), st0)
    effset = (None if (fneff is None) else xa_str_list_to_avl(fneff, None))
    _v1 = xa_norm_type_validate_loop([cons(rawt, None)], st0, True, tpset, True)
    return xa_validate_fn_type_effs([rawt], effset)

# `xa-gtyp-validate-body-type` for a `lambda` parameter or `bind`/`mv-let` binder, where `(values ...)` is never valid.
def xa_gtyp_validate_binder_type(rawt, state):
    _vchk = xa_chk_not_values_type(rawt)
    return xa_gtyp_validate_body_type(rawt, state)

# Allocates parameter bindings for a `(lambda rawps ...)`: typed params use their declared types,
# while untyped params allocate fresh UVs (or raise under `--strict-types` when `check-strict` is set).
def xa_gtyp_alloc_lam_params(rawps, env, gid, acc, state, check_strict):
    if (rawps is None):
        return [env, reverse(acc), gid]
    else:
        p = head(rawps)
        st0 = state[3]
        strict_p = (
            (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?strict_tc", st0) is None))))
            if al_truthy(check_strict)
            else None
        )
        if al_truthy(xa_rest_marker_p(p)):
            _rok = xa_chk_rest_tail_type(tail(rawps))
            rp = (head(tail(rawps)) if pairp(tail(rawps)) else None)
            if (rp is None):
                return [env, reverse(acc), gid]
            elif pairp(rp):
                return xa_gtyp_alloc_lam_params(tail(rawps), env, gid, acc, state, check_strict)
            else:
                lt = ["g", "list", [None]]
                return xa_gtyp_alloc_lam_params(tail(tail(rawps)), xa_gtyp_env_put(str(rp), lt, env), gid, cons(lt, acc), state, check_strict)
        elif pairp(p):
            nm = str(head(p))
            rawt = nth(1, p)
            _v = xa_gtyp_validate_binder_type(rawt, state)
            pt = xa_gtyp_raw_eval(rawt, state[7], st0, None)
            return xa_gtyp_alloc_lam_params(tail(rawps), xa_gtyp_env_put(nm, pt, env), gid, cons(pt, acc), state, check_strict)
        else:
            nm = str(p)
            if al_truthy(strict_p):
                raise RuntimeError(("Strict type error in " + (state[0] + (": untyped lambda parameter " + nm))))
            else:
                uv = ["uv", gid]
                return xa_gtyp_alloc_lam_params(tail(rawps), xa_gtyp_env_put(nm, uv, env), (gid + 1), cons(uv, acc), state, check_strict)

# Binds `lambda` parameters against expected `(fn (fps...) ...)` parameter types, checking explicit annotations
# contravariantly (`expected <: declared`) and enforcing `--strict-types` when expected param is `any`.
def xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn):
    if ((rawps is None) or (fps is None)):
        return cons(env, dyn)
    else:
        p = head(rawps)
        fp = head(fps)
        st0 = state[3]
        strict_p = (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?strict_tc", st0) is None))))
        if al_truthy(xa_rest_marker_p(p)):
            return xa_gtyp_bind_lam_expected(tail(rawps), fps, env, state, dyn)
        elif pairp(p):
            nm = str(head(p))
            rawt = nth(1, p)
            _v = xa_gtyp_validate_binder_type(rawt, state)
            pt = xa_gtyp_raw_eval(rawt, state[7], st0, None)
            ur = xa_gtyp_unify_one(fp, pt, dyn)
            if al_truthy(head(ur)):
                return xa_gtyp_bind_lam_expected(tail(rawps), tail(fps), xa_gtyp_env_put(nm, pt, env), state, tail(ur))
            else:
                raise RuntimeError(("Type error in " + (state[0] + (": lambda parameter " + (nm + (" declared " + (xa_gtyp_fmt_eval(pt, head(dyn), None) + (" incompatible with expected " + xa_gtyp_fmt_eval(fp, head(dyn), None)))))))))
        else:
            nm = str(p)
            dfp = xa_gtyp_deref(fp, head(dyn))
            if (al_truthy(strict_p) and (dfp is None)):
                raise RuntimeError(("Strict type error in " + (state[0] + (": untyped lambda parameter " + nm))))
            else:
                return xa_gtyp_bind_lam_expected(tail(rawps), tail(fps), xa_gtyp_env_put(nm, fp, env), state, dyn)

# Binds `mv-let`/`bind` variables slot-by-slot against `ts` (`nil` pads extra untyped slots), validating explicit
# annotations and unifying each annotated slot against its produced type.
def xa_gtyp_bind_mvlet_slots(vars, ts, env, state, dyn):
    if (vars is None):
        return cons(env, dyn)
    else:
        v = head(vars)
        nm = str(xa_chk_binder_name(v))
        st = (head(ts) if pairp(ts) else "nil")
        rts = (tail(ts) if pairp(ts) else None)
        st0 = state[3]
        if pairp(v):
            rawt = nth(1, v)
            _v = xa_gtyp_validate_binder_type(rawt, state)
            declt = xa_gtyp_raw_eval(rawt, state[7], st0, None)
            if ((declt is None) or al_equal(st, "__err__")):
                return xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, declt, env), state, dyn)
            else:
                ur = xa_gtyp_unify_one(st, declt, dyn)
                if al_truthy(head(ur)):
                    dyn1 = tail(ur)
                    return xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, xa_gtyp_resolve_eval(declt, head(dyn1), None), env), state, dyn1)
                else:
                    raise RuntimeError(("Type error in " + (state[0] + (": bind variable " + (nm + (" expected " + (xa_gtyp_fmt_eval(declt, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(st, head(dyn), None)))))))))
        else:
            return xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, (None if al_equal(st, "__err__") else xa_gtyp_resolve_eval(st, head(dyn), None)), env), state, dyn)

# Binds `mv-let`/`bind` variables when the producer type `prod` is unknown (`any`/`"__err__"`/`"uv"`), validating
# any explicit annotations and binding unannotated variables to `nil`. Effects are erased at runtime, so a binder
# annotated with a definite effect claim (`(r (Router !pure))`) never accepts a producer of unknown type.
def xa_gtyp_bind_mvlet_any(vars, prod, env, state, dyn):
    if (vars is None):
        return cons(env, dyn)
    else:
        v = head(vars)
        nm = str(xa_chk_binder_name(v))
        st0 = state[3]
        if pairp(v):
            rawt = nth(1, v)
            _v = xa_gtyp_validate_binder_type(rawt, state)
            declt = xa_gtyp_raw_eval(rawt, state[7], st0, None)
            _c = (
                raise_err(("Type error in " + (state[0] + (": bind/mv-let binder " + (nm + (" expected " + (xa_gtyp_fmt_eval(declt, head(dyn), None) + ", got any")))))))
                if ((not al_equal(prod, "__err__")) and al_truthy(xa_gtyp_eff_cast_bad_p(declt, head(dyn))))
                else True
            )
            return xa_gtyp_bind_mvlet_any(tail(vars), prod, xa_gtyp_env_put(nm, declt, env), state, dyn)
        else:
            return xa_gtyp_bind_mvlet_any(tail(vars), prod, xa_gtyp_env_put(nm, None, env), state, dyn)

# Type-checks `mv-let`/`bind` binders against producer type `pt`, enforcing slot arity on typed `bind`, declared
# `-> (values ...)`, and `--strict-types` while keeping legacy untyped nil-padding semantics intact.
def xa_gtyp_bind_mvlet(vars, pt, env, state, dyn):
    dpt = xa_gtyp_deref(pt, head(dyn))
    nvars = xa_list_len(vars)
    has_ann = xa_pure_typed_binder_p(vars)
    st0 = state[3]
    strict_p = (al_bool((not (st0 is None))) and al_bool((not (xa_sb_get_val(" ?strict_tc", st0) is None))))
    if (pairp(dpt) and al_equal(head(dpt), "values")):
        ts = nth(1, dpt)
        nts = xa_list_len(ts)
        expl = al_bool((not (xa_nth_safe(2, dpt) is None)))
        if ((not al_equal(nvars, nts)) and (al_truthy(has_ann) or al_truthy(strict_p) or al_truthy(expl))):
            raise RuntimeError(("Type error in " + (state[0] + (": bind/mv-let expected " + (str(nvars) + (" values, got " + str(nts)))))))
        else:
            return xa_gtyp_bind_mvlet_slots(vars, ts, env, state, dyn)
    elif ((dpt is None) or al_equal(dpt, "__err__") or (pairp(dpt) and al_equal(head(dpt), "uv"))):
        if (al_equal(nvars, 1) and pairp(dpt) and al_equal(head(dpt), "uv") and pairp(head(vars))):
            return xa_gtyp_bind_mvlet_slots(vars, [dpt], env, state, dyn)
        else:
            return xa_gtyp_bind_mvlet_any(vars, dpt, env, state, dyn)
    elif al_equal(nvars, 1):
        return xa_gtyp_bind_mvlet_slots(vars, [dpt], env, state, dyn)
    elif (al_truthy(has_ann) or al_truthy(strict_p)):
        raise RuntimeError(("Type error in " + (state[0] + (": bind/mv-let expected " + (str(nvars) + (" values, got single value " + xa_gtyp_fmt_eval(dpt, head(dyn), None)))))))
    else:
        return xa_gtyp_bind_mvlet_slots(vars, [dpt], env, state, dyn)

# Looks up a raw signature without constructing a prefixed string at each call or function reference.
def xa_gtyp_raw_signature(nm, state):
    return xa_sb_get_val(nm, state[9])

# Infers a first-class function type `("fn" params ret [eff])` for a top-level function or builtin reference.
def xa_gtyp_fn_ref_type(nm, state, dyn):
    funs = state[1]
    ft2 = state[2]
    st0 = state[3]
    grtbl = state[5]
    frec = xa_sb_get_val(nm, funs)
    ghit = xa_gtyp_raw_signature(nm, state)
    fhit = xa_sb_get_val(nm, ft2)
    grhit0 = xa_sb_get_val(nm, grtbl)
    grw = xa_gtyp_widened_p(grhit0)
    grhit = (None if al_truthy(grw) else grhit0)
    feff = xa_gtyp_fn_cap_eff(nm, st0)
    if ((not (ghit is None)) and (not al_truthy(xa_gtyp_rawsig_untyped_p(ghit)))):
        rawps = head(ghit)
        rawret = tail(ghit)
        fntps = xa_sb_get_val((" ?gfntp:" + nm), st0)
        fneff = xa_sb_get_val((" ?gfneff:" + nm), st0)
        fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn))
        alltp = xa_sb_get_val(" ?all_tparams", st0)
        fr = xa_gtyp_fresh_tmap_loop([rawps, rawret], alltp, head(fr0), tail(fr0))
        tmap1 = head(fr)
        gid1 = tail(fr)
        subst1 = head(xa_gtyp_eff_tp_note_ref(nm, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn))
        iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None)
        iptypes = (iptypes0 if (fneff is None) else xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None))
        feff1 = (feff if (fneff is None) else xa_gtyp_eff_subst_one(feff, fneff, None, sym("erase"), None))
        if (not (rawret is None)):
            iret0 = xa_gtyp_raw_eval(rawret, tmap1, st0, None)
            iret = (iret0 if (fneff is None) else xa_gtyp_rw_eff_eval(iret0, fneff, None, sym("erase"), None))
            return cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, gid1))
        elif (not (grhit is None)):
            ufr = xa_gtyp_fresh_uvs_eval(grhit, tmap1, None, None, gid1)
            iret = (
                nth(0, ufr)
                if (fneff is None)
                else xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, None, sym("erase"), None)
            )
            return cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, nth(2, ufr)))
        elif al_truthy(grw):
            return cons(xa_gtyp_mk_fn(iptypes, None, feff1), cons(subst1, gid1))
        else:
            rbase = (None if (fhit is None) else xa_gtyp_norm_base(tail(fhit)))
            iret = (None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase)
            return cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, gid1))
    elif ((not (fhit is None)) and (not al_truthy(xa_gtyp_fhit_untyped_p(fhit)))):
        ptypes = xa_gtyp_norm_list(head(fhit), None)
        if (not (grhit is None)):
            ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn))
            return cons(xa_gtyp_mk_fn(ptypes, nth(0, ufr), feff), cons(head(dyn), nth(2, ufr)))
        elif al_truthy(grw):
            return cons(xa_gtyp_mk_fn(ptypes, None, feff), dyn)
        else:
            rbase = xa_gtyp_norm_base(tail(fhit))
            iret = (None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase)
            return cons(xa_gtyp_mk_fn(ptypes, iret, feff), dyn)
    elif (not (frec is None)):
        if ((not (grhit is None)) and (not al_equal(grhit, "fn"))):
            ptypes = xa_gtyp_mk_nils(nth(1, frec), None)
            ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn))
            return cons(xa_gtyp_mk_fn(ptypes, nth(0, ufr), feff), cons(head(dyn), nth(2, ufr)))
        else:
            return cons(xa_gtyp_mk_fn(xa_gtyp_mk_nils(nth(1, frec), None), None, feff), dyn)
    else:
        bi = xa_bi_name(nm)
        binfo = xa_builtin_info(bi)
        if (binfo is None):
            return cons(None, dyn)
        elif (head(binfo) < 0):
            return cons("fn", dyn)
        else:
            ar = head(binfo)
            ps = xa_gtyp_bi_arg_types(bi, ar, 0, None)
            rt = xa_gtyp_norm_base(xa_typ_builtin_ret(bi, ar))
            rc = xa_op_required_cap(bi)
            beff = (
                None
                if (not (xa_fncap_ho_kind(bi) is None))
                else ["eff", (0 if (rc is None) else xa_cap_one_mask(rc)), None]
            )
            return cons(xa_gtyp_mk_fn(ps, rt, beff), dyn)

# Verifies that calling a function value with declared effect `feff` is permitted by the enclosing function's declared caps and effect vars.
def xa_gtyp_chk_call_eff_allowed(callee, feff, state):
    curfn = state[0]
    st0 = state[3]
    if ((feff is None) or (st0 is None) or al_equal(curfn, "<top>") or al_truthy(state[6])):
        return True
    else:
        globs = xa_sb_get_val(" ?xfglobs", st0)
        dhit = (None if (globs is None) else xa_sb_get((" ?xd " + string_downcase(curfn)), globs))
        if (dhit is None):
            return True
        else:
            dmask = tail(dhit)
            if (not al_equal((dmask & 256), 0)):
                return True
            else:
                efdecl = xa_sb_get_val((" ?fneffdecl:" + curfn), st0)
                allowed = ["eff", dmask, efdecl]
                if al_truthy(xa_gtyp_eff_sub_p(feff, allowed)):
                    return True
                else:
                    raise RuntimeError(("Capability error in " + (curfn + (": calling " + (callee + (" requires effect " + (xa_gtyp_fmt_eff(feff) + (" not declared on " + curfn))))))))

# Effect parameters of the function being checked. They are rigid inside its body, so a call through a callback
# typed with one is charged that very variable instead of instantiating it from the call's own arguments (which
# would let `(funcall (R2-h x) pure-router)` read `x`'s `!e` as `!pure`).
def xa_gtyp_scope_evars(state):
    st0 = state[3]
    if (st0 is None):
        return None
    else:
        return xa_sb_get_val((" ?gfneff:" + state[0]), st0)

# Checks a higher-order call (`funcall`, local fn variable, or direct expression call) against a callee type: exact
# arity for every `("fn" ...)` term, argument types (fitting list/vector literals as direct calls do via
# `xa-gtyp-lit-args`), effect bounds, and bidirectional checking of literal lambda arguments.
def xa_gtyp_call_fn_type(callee, ftype, arg_vals, args_orig, env, state, dyn):
    ft = xa_gtyp_deref(ftype, head(dyn))
    if ((ft is None) or al_equal(ft, "fn") or al_equal(ft, "__err__")):
        _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
        return cons(None, dyn)
    elif (pairp(ft) and al_equal(head(ft), "fn")):
        fps = nth(1, ft)
        fret = nth(2, ft)
        feff = xa_gtyp_fn_eff(ft)
        want = xa_list_len(fps)
        got = xa_list_len(arg_vals)
        if (not al_equal(want, got)):
            raise RuntimeError(("Type error in " + (state[0] + (": call to " + (callee + (" expects " + (str(want) + ((" argument, got " if al_equal(want, 1) else " arguments, got ") + str(got)))))))))
        else:
            evs = xa_gtyp_evars_minus((None if (feff is None) else nth(2, feff)), xa_gtyp_scope_evars(state), None)
            has_ev = pairp(evs)
            fps1 = (xa_gtyp_inst_eff_ptypes(fps, evs, None) if al_truthy(has_ev) else fps)
            la = xa_gtyp_lit_args(args_orig, arg_vals, fps1, env, state, dyn, None)
            dyn1 = xa_gtyp_chk_arg_pairs(callee, head(la), fps1, state, tail(la))
            _bs = xa_gtyp_chk_bot_sinks(callee, head(la), fps1, state, dyn1)
            _sl = xa_gtyp_chk_strict_lam_args(args_orig, fps1, state, dyn1)
            dyn2 = xa_gtyp_refine_lambda_args(callee, args_orig, arg_vals, fps1, env, state, dyn1)
            emap = (
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(fps, arg_vals, None, None), evs, head(dyn2), None, None)
                if al_truthy(has_ev)
                else None
            )
            feff2 = (feff if (emap is None) else xa_gtyp_eff_subst_one(feff, evs, emap, sym("subst"), None))
            _efok = xa_gtyp_chk_call_eff_allowed(callee, feff2, state)
            fret2 = (fret if (emap is None) else xa_gtyp_rw_eff_eval(fret, evs, emap, sym("substt"), None))
            return cons(xa_gtyp_resolve_eval(fret2, head(dyn2), None), dyn2)
    elif (pairp(ft) and al_equal(head(ft), "uv")):
        _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
        gid = tail(dyn)
        ruv = ["uv", gid]
        dyn1 = cons(head(dyn), (gid + 1))
        ur = xa_gtyp_unify_one(ft, ["fn", arg_vals, ruv], dyn1)
        if al_truthy(head(ur)):
            return cons(xa_gtyp_resolve_eval(ruv, head(tail(ur)), None), tail(ur))
        else:
            return cons(None, dyn1)
    else:
        raise RuntimeError(("Type error in " + (state[0] + (": cannot call non-function " + (callee + (" of type " + xa_gtyp_fmt_eval(ft, head(dyn), None)))))))

# Counts occurrences of an unbound unification variable `uid` across a worklist of type terms.
def xa_gtyp_count_uv(uid, stk, subst, cnt):
    if (stk is None):
        return cnt
    else:
        t0 = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(t0) and al_equal(head(t0), "uv")):
            return xa_gtyp_count_uv(uid, rem, subst, ((cnt + 1) if al_equal(nth(1, t0), uid) else cnt))
        elif (pairp(t0) and (al_equal(head(t0), "g") or al_equal(head(t0), "m"))):
            s1 = xa_rev_prepend(nth(2, t0), rem)
            lits = xa_nth_safe(3, t0)
            s2 = (xa_rev_prepend(lits, s1) if pairp(lits) else s1)
            return xa_gtyp_count_uv(uid, s2, subst, cnt)
        elif (pairp(t0) and al_equal(head(t0), "h")):
            lits = xa_nth_safe(2, t0)
            return xa_gtyp_count_uv(uid, (xa_rev_prepend(lits, rem) if pairp(lits) else rem), subst, cnt)
        elif (pairp(t0) and al_equal(head(t0), "values")):
            return xa_gtyp_count_uv(uid, xa_rev_prepend(nth(1, t0), rem), subst, cnt)
        elif al_truthy(xa_gtyp_or_p(t0)):
            return xa_gtyp_count_uv(uid, xa_rev_prepend(nth(1, t0), rem), subst, cnt)
        elif (pairp(t0) and al_equal(head(t0), "?")):
            return xa_gtyp_count_uv(uid, cons(nth(1, t0), rem), subst, cnt)
        elif (pairp(t0) and al_equal(head(t0), "u")):
            return xa_gtyp_count_uv(uid, cons(nth(1, t0), cons(nth(2, t0), rem)), subst, cnt)
        elif (pairp(t0) and al_equal(head(t0), "fn")):
            return xa_gtyp_count_uv(uid, cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, cnt)
        elif al_truthy(xa_gtyp_vn_p(t0)):
            return xa_gtyp_count_uv(uid, cons(nth(2, t0), rem), subst, cnt)
        else:
            return xa_gtyp_count_uv(uid, rem, subst, cnt)

# Widens unconstrained, disconnected lambda-parameter UVs (count == 1) to `nil` (`any`) for gradual interop.
def xa_gtyp_clean_orphan_uvs(puvs, rparams, allterms, subst, acc):
    if ((puvs is None) or (rparams is None)):
        return reverse(acc)
    else:
        ou = head(puvs)
        rp = head(rparams)
        if (pairp(ou) and
            al_equal(head(ou), "uv") and
            pairp(rp) and
            al_equal(head(rp), "uv") and
            al_equal(nth(1, ou), nth(1, rp)) and
            al_equal(xa_gtyp_count_uv(nth(1, ou), allterms, subst, 0), 1)):
            return xa_gtyp_clean_orphan_uvs(tail(puvs), tail(rparams), allterms, subst, cons(None, acc))
        else:
            return xa_gtyp_clean_orphan_uvs(tail(puvs), tail(rparams), allterms, subst, cons(rp, acc))

# Checks whether a `(lambda ...)` expression has any unannotated parameter, returning the first such name or `nil`.
def xa_gtyp_first_untyped_param(rawps):
    if (rawps is None):
        return None
    elif al_truthy(xa_rest_marker_p(head(rawps))):
        return xa_gtyp_first_untyped_param(tail(rawps))
    elif symbolp(head(rawps)):
        return str(head(rawps))
    else:
        return xa_gtyp_first_untyped_param(tail(rawps))

# Finds the first unannotated parameter in `rawps` whose corresponding expected type in `fps` is `any` or an unbound UV.
def xa_gtyp_first_unconcrete_param(rawps, fps, subst):
    if (rawps is None):
        return None
    elif symbolp(head(rawps)):
        ft = (xa_gtyp_deref(head(fps), subst) if pairp(fps) else None)
        if ((ft is None) or (pairp(ft) and al_equal(head(ft), "uv"))):
            return str(head(rawps))
        else:
            return xa_gtyp_first_unconcrete_param(tail(rawps), (tail(fps) if pairp(fps) else None), subst)
    else:
        return xa_gtyp_first_unconcrete_param(tail(rawps), (tail(fps) if pairp(fps) else None), subst)

# Dereferences `t0` and strips one or more enclosing `("?" ...)` optional wrappers for bidirectional checking.
def xa_gtyp_unwrap_opt(t0, subst):
    d = xa_gtyp_deref(t0, subst)
    if (pairp(d) and al_equal(head(d), "?")):
        return xa_gtyp_unwrap_opt(nth(1, d), subst)
    else:
        return d

# Enforces under `--strict-types` that any inline `(lambda ...)` call argument without concrete `(fn (E ...) R)`
# expected parameter types cannot omit explicit parameter type annotations.
def xa_gtyp_chk_strict_lam_args(args_orig, exps, state, dyn):
    if ((state[10] is None) or (args_orig is None)):
        return True
    else:
        ao = head(args_orig)
        et = (xa_gtyp_unwrap_opt(head(exps), head(dyn)) if pairp(exps) else None)
        rexp = (tail(exps) if pairp(exps) else None)
        if (pairp(ao) and symbolp(head(ao)) and al_equal(str(head(ao)), "lambda") and pairp(tail(ao))):
            rawps = nth(1, ao)
            bad = (
                xa_gtyp_first_unconcrete_param(rawps, nth(1, et), head(dyn))
                if (pairp(et) and
                    al_equal(head(et), "fn") and
                    al_equal(xa_list_len(rawps), xa_list_len(nth(1, et))))
                else xa_gtyp_first_untyped_param(rawps)
            )
            if (not (bad is None)):
                raise RuntimeError(("Strict type error in " + (state[0] + (": untyped lambda parameter " + bad))))
            else:
                return xa_gtyp_chk_strict_lam_args(tail(args_orig), rexp, state, dyn)
        else:
            return xa_gtyp_chk_strict_lam_args(tail(args_orig), rexp, state, dyn)

# Unconditionally re-checks literal `(lambda ...)` call arguments against resolved expected parameter and return types
# (supporting optional typed lambda params and `-> RetType`); also re-checks branch expressions with tail lambdas.
def xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, exps, env, state, dyn):
    if ((args_orig is None) or (arg_vals is None) or (exps is None)):
        return dyn
    else:
        ao = head(args_orig)
        et = (xa_gtyp_unwrap_opt(head(exps), head(dyn)) if pairp(ao) else None)
        if (pairp(et) and
            al_equal(head(et), "fn") and
            pairp(ao) and
            symbolp(head(ao)) and
            al_equal(str(head(ao)), "lambda") and
            pairp(tail(ao)) and
            pairp(tail(tail(ao))) and
            al_equal(xa_list_len(nth(1, ao)), xa_list_len(nth(1, et)))):
            lh = xa_parse_lambda_hdr(tail(ao))
            rawps = nth(0, lh)
            hasret = nth(2, lh)
            rawret = nth(3, lh)
            lbody = nth(4, lh)
            fps = xa_gtyp_resolve_list(nth(1, et), head(dyn), None)
            fret = xa_gtyp_deref(nth(2, et), head(dyn))
            br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn)
            nenv = head(br)
            dyn0 = tail(br)
            if al_truthy(hasret):
                _rv = xa_gtyp_validate_body_type(rawret, state)
                declret = xa_gtyp_raw_eval(rawret, state[7], state[3], None)
                dyn1 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, declret, None), state, dyn0)
                if (fret is None):
                    return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
                else:
                    ur = xa_gtyp_compat_one(declret, fret, dyn1)
                    if al_truthy(head(ur)):
                        return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur))
                    else:
                        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected return " + (xa_gtyp_fmt_eval(fret, head(dyn1), None) + (", got " + xa_gtyp_fmt_eval(declret, head(dyn1), None)))))))))
            elif ((not (fret is None)) and (not (pairp(fret) and al_equal(head(fret), "uv")))):
                dyn1 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, None), state, dyn0)
                return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
            else:
                er = xa_gtyp_eval(xa_mac_mk_progn(lbody), nenv, None, state, dyn0)
                tr = head(er)
                dyn1 = tail(er)
                if ((tr is None) or al_equal(tr, "__err__") or (fret is None)):
                    return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, (
                        cons(xa_gtyp_absorb_unk_deep(fret, head(dyn1)), tail(dyn1))
                        if ((tr is None) and (not (fret is None)))
                        else dyn1
                    ))
                else:
                    ur = xa_gtyp_compat_one(tr, fret, dyn1)
                    if al_truthy(head(ur)):
                        return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur))
                    else:
                        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected return " + (xa_gtyp_fmt_eval(fret, head(dyn1), None) + (", got " + xa_gtyp_fmt_eval(tr, head(dyn1), None)))))))))
        elif (pairp(et) and
            al_equal(head(et), "fn") and
            pairp(ao) and
            al_truthy(xa_gtyp_tail_lambda_p([ao])) and
            al_truthy(xa_gtyp_fn_has_concrete_p(et, head(dyn)))):
            dyn1 = xa_gtyp_chk_loop([[ao, env, xa_gtyp_resolve_eval(et, head(dyn), None)]], state, dyn)
            return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
        else:
            return xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn)

# Rejects a parallel worker (a `pmap`/`pmap-vec`/`pfold` callable, a `par-let` thunk or a `future` body) whose type
# `wt` carries a definite effect other than `!pure`. Workers run on other threads with no capability at all, so an
# effect a worker body performs, such as the instantiated `!io` of `(dispatch r x)` on an `(Router !io)`, is an
# error rather than a charge on the enclosing function. An unknown effect is left to the capability pass.
def xa_gtyp_chk_worker_pure(hn, wt, state, dyn):
    ft = xa_gtyp_deref(wt, head(dyn))
    return xa_gtyp_chk_worker_eff(hn, (xa_gtyp_fn_eff(ft) if (pairp(ft) and al_equal(head(ft), "fn")) else None), state)

# `xa-gtyp-chk-worker-pure` for a worker whose static effect `ef` is already known (`nil` when unknown).
def xa_gtyp_chk_worker_eff(hn, ef, state):
    if (pairp(ef) and
        al_equal(head(ef), "eff") and
        ((not al_equal(nth(1, ef), 0)) or (not (nth(2, ef) is None)))):
        raise RuntimeError(("Capability error in " + (state[0] + (": parallel worker of " + (hn + (" must be pure, got effect " + xa_gtyp_fmt_eff(ef)))))))
    else:
        return True

# Applies `xa-gtyp-chk-worker-pure` to every worker type in `wts`.
def xa_gtyp_chk_workers_pure(hn, wts, state, dyn):
    if (wts is None):
        return True
    else:
        _w = xa_gtyp_chk_worker_pure(hn, head(wts), state, dyn)
        return xa_gtyp_chk_workers_pure(hn, tail(wts), state, dyn)

# `(list T)` when `(apply vec lst)` spreads a list `lst` of element type `T` into the unshadowed `vec` builtin, else
# nil. The vector holds exactly the list's elements, so it is typed `(vec T)` rather than `any`, which a binding
# such as `((entries (vec (Route v w !e))) (apply vec routes))` could not accept for its definite effect claim.
def xa_gtyp_apply_vec_elem(args_orig, arg_vals, env, state, subst):
    if (pairp(args_orig) and
        symbolp(head(args_orig)) and
        al_equal(xa_bi_name(str(head(args_orig))), "vec") and
        al_truthy(xa_gtyp_builtin_head_p(str(head(args_orig)), env, state))):
        lt = xa_gtyp_deref(nth(1, arg_vals), subst)
        if (pairp(lt) and
            al_equal(head(lt), "g") and
            al_equal(nth(1, lt), "list") and
            al_equal(xa_list_len(nth(2, lt)), 1)):
            return [xa_gtyp_resolve_eval(head(nth(2, lt)), subst, None)]
        else:
            return None
    else:
        return None

# Result type of `(get m k)`: `any`, as for every map lookup, except that a value type `vt` making a definite effect
# claim (`xa-gtyp-eff-claim-p`) is kept. A missing key yields `nil`, through which no callback can run, so a lookup
# in a typed `(map str (Router !pure))` stays usable although no value of unknown type may pass for that type.
def xa_gtyp_get_claim_val(vt, subst):
    r = xa_gtyp_resolve_eval(vt, subst, None)
    if ((not (r is None)) and al_truthy(xa_gtyp_eff_claim_p([r], subst, 0))):
        return r
    else:
        return None

# At a direct call of `hn`, a verified pure higher-order function (`" ?xsafe <hn>"` from the capability pass: its
# dynamic calls of the parameters at those indices need no `!dyn`), refuses an argument there whose function type
# trusts a parameter making a definite effect claim (`xa-gtyp-eff-claim-p`), such as `(r (Router !pure))` or an
# unannotated lambda parameter inferred as one: `hn` calls it with values of unchecked type, so an `!io` router
# could run inside that "pure" function uncharged.
def xa_gtyp_chk_pure_ho_args(hn, arg_vals, state, dyn):
    st0 = state[3]
    globs = (None if (st0 is None) else xa_sb_get_val(" ?xfglobs", st0))
    pidxs = (None if (globs is None) else xa_sb_get_val((" ?xsafe " + string_downcase(hn)), globs))
    if (pidxs is None):
        return True
    else:
        return xa_gtyp_chk_pure_ho_idxs(hn, pidxs, arg_vals, state, dyn)

# Worker of `xa-gtyp-chk-pure-ho-args` over the dynamically called parameter indices `pidxs`.
def xa_gtyp_chk_pure_ho_idxs(hn, pidxs, arg_vals, state, dyn):
    if (pidxs is None):
        return True
    else:
        at = xa_gtyp_deref(xa_nth_safe(head(pidxs), arg_vals), head(dyn))
        if (pairp(at) and
            al_equal(head(at), "fn") and
            al_truthy(xa_gtyp_eff_claim_p(nth(1, at), head(dyn), 0))):
            raise RuntimeError(("Capability error in " + (hn + (": dynamic closure call requires !dyn when module has escaping effectful closures (argument " + (str((head(pidxs) + 1)) + (" passed in " + (state[0] + (" has type " + (xa_gtyp_fmt_eval(at, head(dyn), None) + ", whose parameter types make effect claims the dynamic call cannot check)")))))))))
        else:
            return xa_gtyp_chk_pure_ho_idxs(hn, tail(pidxs), arg_vals, state, dyn)

# Checks the arguments `avs` (source forms `aos`) of `(apply f a1 ... an xs)` against `f`'s parameter types `ps` as a
# direct call would (`xa-gtyp-chk-apply-each-claim`): `apply` hands them over unchecked and its result is typed from
# `ps` themselves, so a positional argument meets the parameter it fills, and every element the spread list `xs`
# may hold meets each parameter it may fill (`xa-gtyp-chk-apply-rest-claims`). Returns the updated `dyn`.
def xa_gtyp_chk_apply_claims(avs, aos, ps, env, state, dyn):
    if ((avs is None) or (ps is None)):
        return dyn
    elif (tail(avs) is None):
        return xa_gtyp_chk_apply_rest_claims(xa_gtyp_deref(head(avs), head(dyn)), (head(aos) if pairp(aos) else None), ps, env, state, dyn)
    else:
        return xa_gtyp_chk_apply_claims(tail(avs), (tail(aos) if pairp(aos) else None), tail(ps), env, state, xa_gtyp_chk_claim_arg(head(avs), head(ps), state, dyn))

# Checks one `apply` argument type `ta` (nil when unknown) against the parameter type `tk` it fills
# (`xa-gtyp-chk-apply-each-claim`).
def xa_gtyp_chk_claim_arg(ta, tk, state, dyn):
    return xa_gtyp_chk_apply_each_claim([ta], tk, state, dyn)

# `xa-gtyp-chk-apply-claims` for the spread list of type `lt` and source form `lo` against the parameters `ps` it
# fills: `nil` fills nothing, a literal `(list e1 ... en)` fills them in order (each element typed on its own), a
# `(pair A B)` fills one with `A` and the rest from `B`, a `(list E)` fills each with `E`, a heterogeneous list of
# recorded element types may put any of them anywhere, and any other list holds elements of unknown type.
def xa_gtyp_chk_apply_rest_claims(lt, lo, ps, env, state, dyn):
    if ((ps is None) or al_equal(lt, "nil")):
        return dyn
    elif (pairp(lo) and
        symbolp(head(lo)) and
        al_equal(xa_bi_name(str(head(lo))), "list") and
        al_truthy(xa_gtyp_builtin_head_p(str(head(lo)), env, state)) and
        al_truthy(xa_proper_list_p(lo))):
        return xa_gtyp_chk_apply_lit_claims(tail(lo), ps, env, state, dyn)
    elif (pairp(lt) and
        al_equal(head(lt), "g") and
        al_equal(nth(1, lt), "pair") and
        al_equal(xa_list_len(nth(2, lt)), 2)):
        dyn1 = xa_gtyp_chk_claim_arg(nth(0, nth(2, lt)), head(ps), state, dyn)
        return xa_gtyp_chk_apply_rest_claims(xa_gtyp_deref(nth(1, nth(2, lt)), head(dyn1)), None, tail(ps), env, state, dyn1)
    elif (pairp(lt) and
        al_equal(head(lt), "g") and
        al_equal(nth(1, lt), "list") and
        al_equal(xa_list_len(nth(2, lt)), 1)):
        return xa_gtyp_chk_apply_same_claims([head(nth(2, lt))], ps, state, dyn)
    elif (pairp(lt) and
        al_equal(head(lt), "h") and
        al_equal(nth(1, lt), "list") and
        pairp(xa_nth_safe(2, lt))):
        return xa_gtyp_chk_apply_same_claims(nth(2, lt), ps, state, dyn)
    else:
        return xa_gtyp_chk_apply_same_claims([None], ps, state, dyn)

# Types each element form of a literal spread list in `env` and checks it against the parameter it fills.
def xa_gtyp_chk_apply_lit_claims(es, ps, env, state, dyn):
    if ((es is None) or (ps is None)):
        return dyn
    else:
        er = xa_gtyp_eval(head(es), env, None, state, dyn)
        return xa_gtyp_chk_apply_lit_claims(tail(es), tail(ps), env, state, xa_gtyp_chk_claim_arg(head(er), head(ps), state, tail(er)))

# Checks every possible spread-list element type in `ets` (nil when unknown) against every parameter in `ps`.
def xa_gtyp_chk_apply_same_claims(ets, ps, state, dyn):
    if (ps is None):
        return dyn
    else:
        return xa_gtyp_chk_apply_same_claims(ets, tail(ps), state, xa_gtyp_chk_apply_each_claim(ets, head(ps), state, dyn))

# Checks the possible types `ets` (nil when unknown) of the value `apply` passes to a parameter of type `tk`, as a
# direct call checks its argument. A parameter making a definite effect claim (`xa-gtyp-eff-claim-p`) is unified with
# each of them and raises the direct call's type error on a mismatch. Any other parameter is unified with all of them
# in turn (`xa-gtyp-apply-soft-loop`), so its open variables, such as the `A` of `(def (id A) ((x A)) -> A x)`, are
# bound to the types they receive: `(apply id (list r))` then types as `r` does, never as an open variable a later
# use could claim as `(Router !pure)` while `r` is an `(Router !io)` or unknown.
def xa_gtyp_chk_apply_each_claim(ets, tk, state, dyn):
    if (al_truthy(xa_gtyp_eff_claim_p([tk], head(dyn), 0)) or
        al_truthy(xa_gtyp_chk_apply_sinks(ets, tk, state, dyn))):
        return xa_gtyp_chk_apply_hard_loop(ets, tk, state, dyn)
    else:
        return xa_gtyp_apply_soft_loop(ets, tk, dyn, dyn)

# Rejects an `apply` value of `ets` that would fill a bottom slot of the parameter type `tk`
# (`xa-gtyp-chk-bot-sinks`); returns nil when none does.
def xa_gtyp_chk_apply_sinks(ets, tk, state, dyn):
    if (ets is None):
        return None
    else:
        _bs = xa_gtyp_chk_bot_sinks("apply", [head(ets)], [tk], state, dyn)
        return xa_gtyp_chk_apply_sinks(tail(ets), tk, state, dyn)

# Worker of `xa-gtyp-chk-apply-each-claim` for a claiming parameter type `tk`.
def xa_gtyp_chk_apply_hard_loop(ets, tk, state, dyn):
    if (ets is None):
        return dyn
    else:
        return xa_gtyp_chk_apply_hard_loop(tail(ets), tk, state, xa_gtyp_chk_arg_pairs("apply", [head(ets)], [tk], state, dyn))

# Worker of `xa-gtyp-chk-apply-each-claim` for a non-claiming parameter type `tk`: unifies it with each of `ets` in
# turn (an unknown one binds its open variables to `any`, `xa-gtyp-absorb-unk-deep`). A type that does not fit, a
# mismatch `apply` leaves to the callee's runtime guards, drops the bindings made since `dyn0` and binds the open
# variables of `tk` to `any` instead, so no single element type stands for values of another type.
def xa_gtyp_apply_soft_loop(ets, tk, dyn0, dyn):
    if (ets is None):
        return dyn
    else:
        ur = xa_gtyp_compat_one(head(ets), tk, dyn)
        if al_truthy(head(ur)):
            return xa_gtyp_apply_soft_loop(tail(ets), tk, dyn0, tail(ur))
        else:
            return cons(xa_gtyp_absorb_unk_deep(tk, head(dyn0)), tail(dyn))

# Type inference and checking for higher-order builtins (`funcall`, `apply`, `pmap-vec`,
# `pmap`, `pfold`); returns `nil` if unhandled. `apply` is routed through the same callee-type path as
# `funcall` (checked against the callee's own parameter list, since the spread list hides the arity), so an
# effectful callback extracted from a container still demands its capability instead of escaping unchecked;
# its arguments meet the parameters they fill first (`xa-gtyp-chk-apply-claims`).
def xa_gtyp_eval_ho_bi(hn, argc, args_orig, arg_vals, env, state, dyn):
    if (al_equal(hn, "funcall") and pairp(arg_vals)):
        _sl0 = (xa_gtyp_chk_strict_lam_args([head(args_orig)], None, state, dyn) if pairp(args_orig) else True)
        return xa_gtyp_call_fn_type("funcall", head(arg_vals), tail(arg_vals), (tail(args_orig) if pairp(args_orig) else None), env, state, dyn)
    elif (al_equal(hn, "apply") and
        al_equal(argc, 2) and
        (not (xa_gtyp_apply_vec_elem(args_orig, arg_vals, env, state, head(dyn)) is None))):
        return cons(["g", "vec", [head(xa_gtyp_apply_vec_elem(args_orig, arg_vals, env, state, head(dyn)))]], dyn)
    elif (al_equal(hn, "apply") and
        pairp(arg_vals) and
        al_truthy((
            lambda ft0:
                (pairp(ft0) and al_equal(head(ft0), "fn"))
        )(xa_gtyp_deref(head(arg_vals), head(dyn))))):
        ft = xa_gtyp_deref(head(arg_vals), head(dyn))
        _sl0 = (xa_gtyp_chk_strict_lam_args([head(args_orig)], None, state, dyn) if pairp(args_orig) else True)
        dyn1 = xa_gtyp_chk_apply_claims(tail(arg_vals), (tail(args_orig) if pairp(args_orig) else None), nth(1, ft), env, state, dyn)
        return xa_gtyp_call_fn_type("apply", ft, nth(1, ft), None, env, state, dyn1)
    elif ((al_equal(hn, "pmap-vec") or al_equal(hn, "pmap")) and al_equal(argc, 2)):
        ctor = ("vec" if al_equal(hn, "pmap-vec") else "list")
        gid = tail(dyn)
        ua = ["uv", gid]
        ub = ["uv", (gid + 1)]
        fexp = ["fn", [ua], ub]
        cexp = ["g", ctor, [ua]]
        dyn1 = cons(head(dyn), (gid + 2))
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, [fexp, cexp], state, dyn1)
        _sl = xa_gtyp_chk_strict_lam_args(args_orig, [fexp, cexp], state, dyn2)
        dyn3 = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, [fexp, cexp], env, state, dyn2)
        _wp = xa_gtyp_chk_worker_pure(hn, head(arg_vals), state, dyn3)
        rb = xa_gtyp_resolve_eval(ub, head(dyn3), None)
        if ((rb is None) or (xa_gtyp_own_uv_or_nil(rb, (gid + 1)) is None)):
            return cons(ctor, dyn3)
        else:
            return cons(["g", ctor, [rb]], dyn3)
    elif (al_equal(hn, "pfold") and al_equal(argc, 4)):
        gid = tail(dyn)
        ua = ["uv", gid]
        ub = ["uv", (gid + 1)]
        uacc = ["uv", (gid + 2)]
        uret = ["uv", (gid + 3)]
        fexp = ["fn", [ua], ub]
        cexp = ["fn", [uacc, ub], uret]
        dyn0 = cons(head(dyn), (gid + 4))
        txs = xa_gtyp_vn_unindex(xa_gtyp_deref(nth(3, arg_vals), head(dyn0)))
        dyn1 = (xa_gtyp_chk_arg_pairs(hn, ["i64"], [ua], state, dyn0) if (al_equal(txs, "i64-vec") or al_equal(txs, "i32-vec") or al_equal(txs, "u8-vec")) else (xa_gtyp_chk_arg_pairs(hn, ["f64"], [ua], state, dyn0) if (al_equal(txs, "f64-vec") or al_equal(txs, "f32-vec")) else (cons(xa_gtyp_absorb_unk_deep(ua, head(dyn0)), tail(dyn0)) if ((txs is None) or (pairp(txs) and al_equal(head(txs), "uv"))) else dyn0)))
        xexp = (["g", "vec", [ua]] if (al_equal(txs, "vec") or
            (pairp(txs) and al_equal(head(txs), "h") and al_equal(nth(1, txs), "vec")) or
            (pairp(txs) and
                al_equal(head(txs), "g") and
                (al_equal(nth(1, txs), "vec") or al_equal(nth(1, txs), "tuple")))) else (["g", "list", [ua]] if (al_equal(txs, "list") or
            al_equal(txs, "pair") or
            al_equal(txs, "nil") or
            (pairp(txs) and al_equal(head(txs), "h") and al_equal(nth(1, txs), "list")) or
            (pairp(txs) and
                al_equal(head(txs), "g") and
                (al_equal(nth(1, txs), "list") or al_equal(nth(1, txs), "pair")))) else (None if (al_truthy(xa_gtyp_packed_vec_str_p(txs)) or
            (txs is None) or
            al_equal(txs, "__err__") or
            (pairp(txs) and al_equal(head(txs), "uv"))) else raise_err(("Type error in " + (state[0] + (": argument to pfold expected vec/list/packed-vec, got " + xa_gtyp_fmt_eval(txs, head(dyn1), None))))))))
        exps = [fexp, cexp, uacc, xexp]
        dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, exps, state, dyn1)
        _sl = xa_gtyp_chk_strict_lam_args(args_orig, exps, state, dyn2)
        dyn3 = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, exps, env, state, dyn2)
        _wp = xa_gtyp_chk_workers_pure(hn, [nth(0, arg_vals), nth(1, arg_vals)], state, dyn3)
        tinit0 = xa_gtyp_resolve_eval(uacc, head(dyn3), None)
        tinit = xa_gtyp_own_uv_or_nil(tinit0, (gid + 2))
        tret0 = xa_gtyp_resolve_eval(uret, head(dyn3), None)
        tret = xa_gtyp_own_uv_or_nil(tret0, (gid + 3))
        dyn4 = (
            (
                lambda gid4:
                    (
                        lambda uret2:
                            (
                                lambda cexp2:
                                    (
                                        lambda c0:
                                            (
                                                lambda dyn4a:
                                                    (
                                                        xa_gtyp_refine_lambda_args(hn, [c0], [nth(1, arg_vals)], [cexp2], env, state, dyn4a)
                                                        if (pairp(c0) and symbolp(head(c0)) and al_equal(str(head(c0)), "lambda"))
                                                        else xa_gtyp_chk_arg_pairs(hn, [nth(1, arg_vals)], [cexp2], state, dyn4a)
                                                    )
                                            )(cons(head(dyn3), (gid4 + 1)))
                                    )(nth(1, args_orig))
                            )(["fn", [tret, xa_gtyp_resolve_eval(ub, head(dyn3), None)], uret2])
                    )(["uv", gid4])
            )(tail(dyn3))
            if ((not (tret is None)) and (not al_equal(tret, "__err__")))
            else dyn3
        )
        if al_equal(tinit, "__err__"):
            return cons(tret, dyn4)
        elif al_equal(tret, "__err__"):
            return cons(tinit, dyn4)
        elif (tinit is None):
            return cons((None if al_truthy(xa_gtyp_claim_bot_p([tret], head(dyn4))) else tret), dyn4)
        elif (tret is None):
            return cons((None if al_truthy(xa_gtyp_claim_bot_p([tinit], head(dyn4))) else tinit), dyn4)
        else:
            ur = xa_gtyp_unify_one(tinit, tret, dyn4)
            if al_truthy(head(ur)):
                dyn5 = tail(ur)
                return cons(xa_gtyp_bot_keep(tinit, tret, head(dyn5)), dyn5)
            else:
                ur2 = xa_gtyp_unify_one(tret, tinit, dyn4)
                if al_truthy(head(ur2)):
                    dyn5 = tail(ur2)
                    return cons(xa_gtyp_bot_keep(tret, tinit, head(dyn5)), dyn5)
                else:
                    return cons(["u", tinit, tret], dyn4)
    else:
        return None

# Evaluates a call site in the generic typechecker and forwards its result to the same charged continuation.
def xa_gtyp_apply_call(hn, args_orig, arg_vals, env, kstk, state, dyn):
    res = xa_gtyp_apply_call_val(hn, args_orig, arg_vals, env, state, dyn)
    if ((kstk is None) and (state[8] is None)):
        return res
    else:
        return xa_gtyp_cont(head(res), env, kstk, state, tail(res))

# Collects unification variable ids present in a call's instantiated parameter types `iptypes` into an AVL set.
def xa_gtyp_collect_uvs_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if (not pairp(x)):
            return xa_gtyp_collect_uvs_loop(rem, acc)
        elif al_equal(head(x), "uv"):
            return xa_gtyp_collect_uvs_loop(rem, xa_avl_put(str(nth(1, x)), True, acc))
        else:
            return xa_gtyp_collect_uvs_loop(cons(head(x), cons(tail(x), rem)), acc)

# Replaces any unbound UV in `uvset` (introduced by an untyped `nil` call argument) with `nil` (`any`) in a resolved return type.
def xa_gtyp_erase_uvset_eval(t0, uvset, kstk):
    if (not pairp(t0)):
        return xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
    elif al_equal(head(t0), "uv"):
        return xa_gtyp_erase_uvset_cont((None if al_truthy(xa_sb_has_p(str(nth(1, t0)), uvset)) else t0), uvset, kstk)
    elif (al_equal(head(t0), "g") or al_equal(head(t0), "m")):
        as_ = nth(2, t0)
        if (as_ is None):
            return xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
        else:
            return xa_gtyp_erase_uvset_eval(head(as_), uvset, cons([0, head(t0), nth(1, t0), None, tail(as_)], kstk))
    elif al_equal(head(t0), "fn"):
        ps = nth(1, t0)
        rt = nth(2, t0)
        ef = xa_gtyp_fn_eff(t0)
        if (ps is None):
            return xa_gtyp_erase_uvset_eval(rt, uvset, cons([2, None, ef], kstk))
        else:
            return xa_gtyp_erase_uvset_eval(head(ps), uvset, cons([1, None, tail(ps), rt, ef], kstk))
    elif al_equal(head(t0), "values"):
        ts = nth(1, t0)
        if (ts is None):
            return xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
        else:
            return xa_gtyp_erase_uvset_eval(head(ts), uvset, cons([5, None, tail(ts), xa_nth_safe(2, t0)], kstk))
    elif al_equal(head(t0), "?"):
        return xa_gtyp_erase_uvset_eval(nth(1, t0), uvset, cons([6], kstk))
    elif al_truthy(xa_gtyp_or_p(t0)):
        ms = nth(1, t0)
        return xa_gtyp_erase_uvset_eval(head(ms), uvset, cons([9, None, tail(ms)], kstk))
    elif al_equal(head(t0), "u"):
        return xa_gtyp_erase_uvset_eval(nth(1, t0), uvset, cons([3, nth(2, t0)], kstk))
    elif al_equal(head(t0), "vn"):
        return xa_gtyp_erase_uvset_eval(nth(2, t0), uvset, cons([10, nth(1, t0), nth(3, t0), xa_nth_safe(4, t0)], kstk))
    else:
        return xa_gtyp_erase_uvset_cont(t0, uvset, kstk)

# Continuation dispatcher for `xa-gtyp-erase-uvset-eval`.
def xa_gtyp_erase_uvset_cont(val, uvset, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(3, fr))
            rest = nth(4, fr)
            if (rest is None):
                return xa_gtyp_erase_uvset_cont([nth(1, fr), nth(2, fr), reverse(ndone)], uvset, rem)
            else:
                return xa_gtyp_erase_uvset_eval(head(rest), uvset, cons([0, nth(1, fr), nth(2, fr), ndone, tail(rest)], rem))
        elif al_equal(kind, 1):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            if (rest is None):
                return xa_gtyp_erase_uvset_eval(nth(3, fr), uvset, cons([2, reverse(ndone), nth(4, fr)], rem))
            else:
                return xa_gtyp_erase_uvset_eval(head(rest), uvset, cons([1, ndone, tail(rest), nth(3, fr), nth(4, fr)], rem))
        elif al_equal(kind, 2):
            return xa_gtyp_erase_uvset_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), uvset, rem)
        elif al_equal(kind, 3):
            return xa_gtyp_erase_uvset_eval(nth(1, fr), uvset, cons([4, val], rem))
        elif al_equal(kind, 4):
            return xa_gtyp_erase_uvset_cont(["u", nth(1, fr), val], uvset, rem)
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            expl = nth(3, fr)
            if (rest is None):
                return xa_gtyp_erase_uvset_cont((["values", reverse(ndone), True] if al_truthy(expl) else ["values", reverse(ndone)]), uvset, rem)
            else:
                return xa_gtyp_erase_uvset_eval(head(rest), uvset, cons([5, ndone, tail(rest), expl], rem))
        elif al_equal(kind, 9):
            ndone = cons(val, nth(1, fr))
            rest = nth(2, fr)
            if (rest is None):
                return xa_gtyp_erase_uvset_cont(xa_gtyp_mk_or(reverse(ndone)), uvset, rem)
            else:
                return xa_gtyp_erase_uvset_eval(head(rest), uvset, cons([9, ndone, tail(rest)], rem))
        elif al_equal(kind, 10):
            return xa_gtyp_erase_uvset_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), uvset, rem)
        else:
            return xa_gtyp_erase_uvset_cont(xa_gtyp_mk_opt(val), uvset, rem)

# Explicit-stack walk pairing an instantiated type `pt` with an actual type, classifying the occurrences of the
# unification variable `uid` in `pt`: 0 none, 1 every occurrence meets bottom ("__err__"), 2 some may hold a value.
# Occurrences under constructors other than `"g"` (functions, maps, unions, ...) conservatively count as values.
def xa_gtyp_occ_bot_loop(stk, uid, subst, st):
    if ((stk is None) or al_equal(st, 2)):
        return st
    else:
        pt = head(head(stk))
        at = tail(head(stk))
        rem = tail(stk)
        if (pairp(pt) and al_equal(head(pt), "uv")):
            if al_equal(nth(1, pt), uid):
                return xa_gtyp_occ_bot_loop(rem, uid, subst, ((1 if al_equal(st, 0) else st) if al_equal(xa_gtyp_deref(at, subst), "__err__") else 2))
            else:
                return xa_gtyp_occ_bot_loop(rem, uid, subst, st)
        elif (pairp(pt) and al_equal(head(pt), "?")):
            d = xa_gtyp_deref(at, subst)
            if (al_equal(d, "__err__") or al_equal(d, "nil")):
                return xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), "__err__"), rem), uid, subst, st)
            elif (pairp(d) and al_equal(head(d), "?")):
                return xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), nth(1, d)), rem), uid, subst, st)
            else:
                return xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), d), rem), uid, subst, st)
        elif (pairp(pt) and al_equal(head(pt), "g")):
            d = xa_gtyp_deref(at, subst)
            pargs = nth(2, pt)
            if al_equal(d, "__err__"):
                return xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(pargs, pargs, rem), uid, subst, st)
            elif (pairp(d) and
                al_equal(head(d), "g") and
                al_equal(nth(1, d), nth(1, pt)) and
                al_equal(xa_list_len(nth(2, d)), xa_list_len(pargs))):
                return xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(pargs, nth(2, d), rem), uid, subst, st)
            else:
                return xa_gtyp_occ_bot_loop(xa_gtyp_occ_unknown(pargs, rem), uid, subst, st)
        elif (pairp(pt) and al_truthy(xa_gtyp_occurs_p(uid, [pt], None))):
            return 2
        else:
            return xa_gtyp_occ_bot_loop(rem, uid, subst, st)

# Pairs every sub-type with `nil` (an unknown actual) for `xa-gtyp-occ-bot-loop`.
def xa_gtyp_occ_unknown(pts, stk):
    if (pts is None):
        return stk
    else:
        return xa_gtyp_occ_unknown(tail(pts), cons(cons(head(pts), None), stk))

# Lists the names in `qs` whose marker variables ("p:<q>") in a return template meet bottom at every occurrence
# of an inferred body type.
def xa_gtyp_bot_qs(qs, template, inf, acc):
    if (qs is None):
        return reverse(acc)
    else:
        return xa_gtyp_bot_qs(tail(qs), template, inf, (
            cons(head(qs), acc)
            if al_equal(xa_gtyp_occ_bot_loop([cons(template, inf)], ("p:" + head(qs)), None, 0), 1)
            else acc
        ))

# Maps every type parameter name of a return type to its marker variable ("uv" "p:<q>") for return templates.
def xa_gtyp_marker_tmap(qs, tmap):
    if (qs is None):
        return tmap
    else:
        return xa_gtyp_marker_tmap(tail(qs), xa_avl_put(head(qs), ["uv", ("p:" + head(qs))], tmap))

# Lists the type parameter names bound in a (possibly empty) type-parameter map.
def xa_gtyp_tmap_names(tmap):
    if (tmap is None):
        return None
    else:
        return map_keys(tmap)

# The type-parameter names a polymorphic function's signature may use: module-wide data/struct parameters plus its
# own explicit `(def (name tp ...) ...)` parameters.
def xa_gtyp_fn_tparam_set(fn, st0):
    return xa_str_list_to_avl(xa_sb_get_val((" ?gfntp:" + fn), st0), xa_sb_get_val(" ?all_tparams", st0))

# Probes a polymorphic body's result with selected parameters overridden to bottom, reusing its mutability facts. The
# probe's substitution carries `" ?probe"`: it only computes bottom flags, so bottom sink checks stay off there.
def xa_gtyp_probe_body(fn, funs, ft2, st0, msets, grtbl, tmap, wlim, w):
    frec = xa_sb_get_val(fn, funs)
    rawps = head(xa_sb_get_val((" ?gfn:" + fn), st0))
    body = nth(3, frec)
    sktmap = xa_gtyp_skolem_tmap(xa_sb_get_val((" ?gfntp:" + fn), st0), None)
    ptmap = xa_gtyp_tmap_merge(xa_gtyp_tmap_names(tmap), tmap, sktmap)
    ptypes = xa_gtyp_raw_list(rawps, ptmap, st0, None)
    env0 = xa_gtyp_env_bind_params(nth(2, frec), ptypes, cons(None, None))
    state = xa_gtyp_make_state(fn, funs, ft2, st0, msets.get(fn), grtbl, True, sktmap, wlim)
    d0 = xa_gtyp_init_dyn(st0, wlim, w)
    er = xa_gtyp_eval(xa_typ_last_expr(body), env0, None, state, cons(xa_avl_put(" ?probe", True, head(d0)), tail(d0)))
    return cons(
        xa_gtyp_resolve_eval(head(er), head(tail(er)), None),
        (w if (wlim is None) else tail(tail(er)))
    )

# Copies the entries named in `ks` from `src` over `dst`.
def xa_gtyp_tmap_merge(ks, src, dst):
    if (ks is None):
        return dst
    else:
        return xa_gtyp_tmap_merge(tail(ks), src, xa_avl_put(head(ks), tail(xa_avl_get(head(ks), src)), dst))

# Keeps parameters whose result slots stay bottom when every corresponding input slot is bottom.
def xa_gtyp_pres_qs(qs, bot, template, fn, funs, ft2, st0, msets, grtbl, acc, wlim, w):
    if (qs is None):
        return cons(reverse(acc), w)
    elif al_truthy(member(head(qs), bot)):
        return xa_gtyp_pres_qs(tail(qs), bot, template, fn, funs, ft2, st0, msets, grtbl, cons(head(qs), acc), wlim, w)
    else:
        pr = xa_gtyp_probe_body(fn, funs, ft2, st0, msets, grtbl, xa_avl_put(head(qs), "__err__", None), wlim, w)
        inf = head(pr)
        return xa_gtyp_pres_qs(tail(qs), bot, template, fn, funs, ft2, st0, msets, grtbl, (
            cons(head(qs), acc)
            if al_equal(xa_gtyp_occ_bot_loop([cons(template, inf)], ("p:" + head(qs)), None, 0), 1)
            else acc
        ), wlim, tail(pr))

# Re-probes each function with surviving bottom flags, in order, without rewriting unchanged entries.
def xa_gtyp_flags_round(cands, funs, ft2, st0, msets, grtbl, changed, wlim, w):
    if (cands is None):
        return [grtbl, changed, w]
    else:
        c = head(cands)
        fn = nth(0, c)
        template = nth(1, c)
        bkey = nth(3, c)
        pkey = nth(4, c)
        bot0 = xa_sb_get_val(bkey, grtbl)
        pres0 = xa_sb_get_val(pkey, grtbl)
        if ((bot0 is None) and (pres0 is None)):
            return xa_gtyp_flags_round(tail(cands), funs, ft2, st0, msets, grtbl, changed, wlim, w)
        else:
            bp = (
                cons(None, w)
                if (bot0 is None)
                else xa_gtyp_probe_body(fn, funs, ft2, st0, msets, grtbl, None, wlim, w)
            )
            bot1 = (None if (bot0 is None) else xa_gtyp_bot_qs(bot0, template, head(bp), None))
            pr = xa_gtyp_pres_qs(pres0, bot1, template, fn, funs, ft2, st0, msets, grtbl, None, wlim, tail(bp))
            pres1 = head(pr)
            bchg = al_bool((not al_equal(bot0, bot1)))
            pchg = al_bool((not al_equal(pres0, pres1)))
            gr1 = (xa_sb_put(bkey, bot1, grtbl) if al_truthy(bchg) else grtbl)
            gr2 = (xa_sb_put(pkey, pres1, gr1) if al_truthy(pchg) else gr1)
            return xa_gtyp_flags_round(tail(cands), funs, ft2, st0, msets, gr2, (changed if al_truthy(changed) else (bchg if al_truthy(bchg) else pchg)), wlim, tail(pr))

# Iterates optimistic bottom flags to convergence, or drops all flags at the round cap.
def xa_gtyp_flags_fix(cands, funs, ft2, st0, msets, grtbl, rounds, wlim, w):
    if (rounds > 64):
        return cons(xa_gtyp_flags_clear(cands, grtbl), w)
    else:
        r = xa_gtyp_flags_round(cands, funs, ft2, st0, msets, grtbl, None, wlim, w)
        if al_truthy(nth(1, r)):
            return xa_gtyp_flags_fix(cands, funs, ft2, st0, msets, nth(0, r), (rounds + 1), wlim, nth(2, r))
        else:
            return cons(nth(0, r), nth(2, r))

# Drops the bottom flags of every candidate when the fixpoint fails to converge.
def xa_gtyp_flags_clear(cands, grtbl):
    if (cands is None):
        return grtbl
    else:
        c = head(cands)
        return xa_gtyp_flags_clear(tail(cands), xa_sb_put(nth(4, c), None, xa_sb_put(nth(3, c), None, grtbl)))

# Seeds the optimistic fixpoint: every return-template parameter starts flagged both bottom and bottom-preserving.
def xa_gtyp_flags_seed(cands, grtbl):
    if (cands is None):
        return grtbl
    else:
        c = head(cands)
        return xa_gtyp_flags_seed(tail(cands), xa_sb_put(nth(4, c), nth(2, c), xa_sb_put(nth(3, c), nth(2, c), grtbl)))

# Collects polymorphic return templates and their flag keys in declaration order.
def xa_gtyp_flag_cands(names, funs, st0, grtbl, decl, acc):
    return xa_gtyp_flag_cands_idx(names, funs, st0, xa_sb_get_val(" ?gfn-index", st0), grtbl, decl, acc)

# Indexed inner loop for `xa-gtyp-flag-cands` reusing `" ?gfn-index"` to avoid per-function key concatenation.
def xa_gtyp_flag_cands_idx(names, funs, st0, gidx, grtbl, decl, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        ghit = (xa_sb_get_val((" ?gfn:" + fn), st0) if (gidx is None) else gidx.get(fn))
        rawret = (None if (ghit is None) else tail(ghit))
        inf = (None if (al_truthy(decl) or al_truthy(rawret)) else xa_sb_get_val(fn, grtbl))
        raw = (rawret if al_truthy(decl) else (head(ghit) if al_truthy(inf) else None))
        if ((ghit is None) or (raw is None) or (nth(3, funs.get(fn)) is None)):
            return xa_gtyp_flag_cands_idx(tail(names), funs, st0, gidx, grtbl, decl, acc)
        else:
            alltp = xa_gtyp_fn_tparam_set(fn, st0)
            qs = xa_gtyp_tmap_names(head(xa_gtyp_fresh_tmap_loop([raw], alltp, None, 0)))
            c = (
                None
                if (qs is None)
                else (
                    lambda tm:
                        (
                            lambda tpl:
                                [fn, tpl, qs, (" ?bot:" + fn), (" ?pres:" + fn)]
                        )((
                                xa_gtyp_raw_eval(raw, tm, st0, None)
                                if al_truthy(decl)
                                else nth(0, xa_gtyp_fresh_uvs_eval(inf, tm, None, None, 0))
                            ))
                )(xa_gtyp_marker_tmap(qs, None))
            )
            return xa_gtyp_flag_cands_idx(tail(names), funs, st0, gidx, grtbl, decl, (acc if (c is None) else cons(c, acc)))

# Instantiates a polymorphic callee's result: a parameter whose result slots its body proves empty becomes bottom,
# and so does a bottom-preserving parameter whose every argument slot is bottom; the rest keep their variables.
def xa_gtyp_call_ret_tmap(hn, tmap, iptypes, arg_vals, subst, grtbl):
    if (tmap is None):
        return None
    else:
        bot = xa_sb_get_val((" ?bot:" + hn), grtbl)
        pres = xa_sb_get_val((" ?pres:" + hn), grtbl)
        return xa_gtyp_call_ret_pres(pres, iptypes, arg_vals, subst, xa_gtyp_call_ret_bot(bot, tmap))

# Binds every body-proven bottom parameter to "__err__".
def xa_gtyp_call_ret_bot(qs, tmap):
    if (qs is None):
        return tmap
    else:
        return xa_gtyp_call_ret_bot(tail(qs), xa_avl_put(head(qs), "__err__", tmap))

# Binds a bottom-preserving parameter to "__err__" when its variable is still unbound and all of its argument slots
# are bottom.
def xa_gtyp_call_ret_pres(qs, iptypes, arg_vals, subst, tmap):
    if (qs is None):
        return tmap
    else:
        hit = xa_avl_get(head(qs), tmap)
        u = (None if (hit is None) else tail(hit))
        d = (xa_gtyp_deref(u, subst) if (pairp(u) and al_equal(head(u), "uv")) else None)
        allbot = (
            pairp(d) and
            (
                al_equal(head(d), "uv") and
                al_equal(xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(iptypes, arg_vals, None), nth(1, u), subst, 0), 1)
            )
        )
        return xa_gtyp_call_ret_pres(tail(qs), iptypes, arg_vals, subst, (xa_avl_put(head(qs), "__err__", tmap) if al_truthy(allbot) else tmap))

# Erases the call's own unbound type variables in its result (`uvset` built from `terms`) to `any`, so a parameter
# the arguments do not determine and the body does not prove empty never acts as bottom in a later join.
def xa_gtyp_erase_call_uvs(r0, terms):
    if (not pairp(r0)):
        return r0
    else:
        uvset = xa_gtyp_collect_uvs_loop(terms, None)
        if (uvset is None):
            return r0
        else:
            return xa_gtyp_erase_uvset_eval(r0, uvset, None)

# Extracts each thunk's primary return type for `__xa_par_vec` so `par-let` bindings preserve static types as a tuple.
def xa_gtyp_par_vec_slots(arg_vals, subst, acc):
    if (arg_vals is None):
        return ["g", "tuple", reverse(acc)]
    else:
        da = xa_gtyp_deref(head(arg_vals), subst)
        return xa_gtyp_par_vec_slots(tail(arg_vals), subst, cons(
            (xa_gtyp_primary_type(nth(2, da), subst) if (pairp(da) and al_equal(head(da), "fn")) else None),
            acc
        ))

# Computes optional expected argument types for `vec-set`/`put` so `--strict-types` checks untyped lambda values against concrete container slots.
def xa_gtyp_vecset_strict_exps(args_orig, arg_vals, subst):
    t0 = xa_gtyp_deref(nth(0, arg_vals), subst)
    if (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(nth(1, t0), "vec") and
        al_equal(xa_list_len(nth(2, t0)), 1)):
        return [None, None, head(nth(2, t0))]
    elif (pairp(t0) and
        al_equal(head(t0), "g") and
        al_equal(nth(1, t0), "map") and
        al_equal(xa_list_len(nth(2, t0)), 2)):
        return [None, nth(0, nth(2, t0)), nth(1, nth(2, t0))]
    elif (pairp(t0) and al_equal(head(t0), "g") and al_equal(nth(1, t0), "tuple")):
        idx = nth(1, args_orig)
        ts = nth(2, t0)
        n = xa_list_len(ts)
        if (numberp(idx) and (not f64p(idx))):
            ridx = ((n + idx) if (idx < 0) else idx)
            if ((ridx >= 0) and (ridx < n)):
                return [None, None, nth(ridx, ts)]
            else:
                return None
        else:
            return None
    else:
        return None

# True when every return type in `xs` is bottom (`"__err__"`).
def xa_gtyp_gen_union_all_err_p(xs):
    if (xs is None):
        return True
    elif al_equal(head(xs), "__err__"):
        return xa_gtyp_gen_union_all_err_p(tail(xs))
    else:
        return None

# True when any return type in `xs` is a multi-value `("values" ...)` term.
def xa_gtyp_gen_union_has_vals_p(xs):
    if (xs is None):
        return None
    elif (pairp(head(xs)) and al_equal(head(head(xs)), "values")):
        return True
    else:
        return xa_gtyp_gen_union_has_vals_p(tail(xs))

# Joins a list of multi-value return types with `xa-gtyp-join2-strict`.
def xa_gtyp_gen_union_join_vals(xs, acc, dyn):
    if (xs is None):
        return cons(acc, dyn)
    else:
        jr = xa_gtyp_join2_strict(acc, head(xs), dyn, True)
        return xa_gtyp_gen_union_join_vals(tail(xs), head(jr), tail(jr))

# Pre-checks that every closed-union member in `ms` is concrete (not `any` or an open `uv`) and fits a fresh
# instantiation of the 1-arg generic callee described by `spec`, without side effects on failure.
def xa_gtyp_gen_union_fits_p(ms, spec, dyn):
    if (ms is None):
        return True
    else:
        dm = xa_gtyp_deref(head(ms), head(dyn))
        if ((dm is None) or (pairp(dm) and al_equal(head(dm), "uv"))):
            return None
        else:
            rawps = spec[1]
            rawret = spec[2]
            fntps = spec[4]
            fneff = spec[5]
            alltp = spec[6]
            st0 = spec[11]
            fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn))
            fr = xa_gtyp_fresh_tmap_loop([rawps, rawret], alltp, head(fr0), tail(fr0))
            tmap1 = head(fr)
            dyn1 = cons(head(dyn), tail(fr))
            iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None)
            iptypes = (iptypes0 if (fneff is None) else xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None))
            fit = xa_gtyp_arg_pairs_fit([dm], iptypes, dyn1, 0)
            if (head(fit) < 0):
                return xa_gtyp_gen_union_fits_p(tail(ms), spec, tail(fit))
            else:
                return None

# Evaluates a 1-arg generic call over every member of a closed union `ms` (already proven by
# `xa-gtyp-gen-union-fits-p`), checking effects and generic recheck refs per member and combining all member
# return types into a canonical closed union (or strict join for multi-value returns).
def xa_gtyp_gen_union_eval(ms, spec, state, dyn, acc):
    if (ms is None):
        rets = reverse(acc)
        if (rets is None):
            return cons(None, dyn)
        elif al_truthy(xa_gtyp_gen_union_has_vals_p(rets)):
            return xa_gtyp_gen_union_join_vals(tail(rets), head(rets), dyn)
        elif al_truthy(xa_gtyp_gen_union_all_err_p(rets)):
            return cons("__err__", dyn)
        else:
            return cons(xa_gtyp_mk_or(rets), dyn)
    else:
        hn = spec[0]
        rawps = spec[1]
        rawret = spec[2]
        fhit = spec[3]
        fntps = spec[4]
        fneff = spec[5]
        alltp = spec[6]
        grhit = spec[7]
        isinf = spec[8]
        curfn = spec[9]
        ft2 = spec[10]
        st0 = spec[11]
        grtbl = spec[12]
        dm = xa_gtyp_deref(head(ms), head(dyn))
        av = [dm]
        fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn))
        fr = xa_gtyp_fresh_tmap_loop([rawps, rawret], alltp, head(fr0), tail(fr0))
        tmap1 = head(fr)
        dyn1 = cons(head(dyn), tail(fr))
        iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None)
        iptypes = (iptypes0 if (fneff is None) else xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None))
        dyn2a = tail(xa_gtyp_arg_pairs_fit(av, iptypes, dyn1, 0))
        dyn2 = xa_gtyp_eff_tp_note_ref(hn, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn2a)
        emap = (
            None
            if (fneff is None)
            else xa_gtyp_bind_ret_only(hn, rawps, fneff, st0, xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(iptypes0, av, None, None), fneff, head(dyn2), None, None))
        )
        _effok = (
            True
            if (fneff is None)
            else xa_gtyp_chk_call_eff_allowed(hn, xa_gtyp_eff_subst_one(xa_gtyp_fn_cap_eff(hn, st0), fneff, emap, sym("subst"), None), state)
        )
        rr = ((
            lambda rtmap:
                (
                    lambda iret0:
                        (
                            lambda iret:
                                (
                                    lambda r0:
                                        cons(xa_gtyp_erase_call_uvs(r0, cons(iret, iptypes)), dyn2)
                                )(xa_gtyp_resolve_eval(iret, head(dyn2), None))
                        )((iret0 if (fneff is None) else xa_gtyp_rw_eff_eval(iret0, fneff, emap, sym("substt"), None)))
                )(xa_gtyp_raw_eval(rawret, rtmap, st0, None))
        )(xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, av, head(dyn2), grtbl)) if (not (rawret is None)) else (cons(None, dyn2) if al_truthy(xa_gtyp_widened_p(grhit)) else ((
            lambda rtmap:
                (
                    lambda ufr:
                        (
                            lambda dyn3:
                                (
                                    lambda iret:
                                        (
                                            lambda r0:
                                                cons(xa_gtyp_erase_call_uvs(r0, [iret]), dyn3)
                                        )(xa_gtyp_resolve_eval(iret, head(dyn3), None))
                                )((
                                        nth(0, ufr)
                                        if (fneff is None)
                                        else xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, emap, sym("substt"), None)
                                    ))
                        )(cons(head(dyn2), nth(2, ufr)))
                )(xa_gtyp_fresh_uvs_eval(grhit, rtmap, None, None, tail(dyn2)))
        )(xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, av, head(dyn2), grtbl)) if (not (grhit is None)) else (cons("__err__", dyn2) if (al_truthy(isinf) and al_equal(hn, curfn)) else (
            lambda rbase:
                (
                    lambda iret:
                        cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
                )((None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase))
        )((None if (fhit is None) else xa_gtyp_norm_base(tail(fhit))))))))
        return xa_gtyp_gen_union_eval(tail(ms), spec, state, tail(rr), cons(head(rr), acc))

# Attempts per-member checking of a 1-arg generic call on closed-union members `ms`, returning `(ret . dyn)`
# when every member fits or `nil` to fall back to the normal raising path.
def xa_gtyp_gen_union_try(ms, spec, state, dyn):
    if al_truthy(xa_gtyp_gen_union_fits_p(ms, spec, dyn)):
        return xa_gtyp_gen_union_eval(ms, spec, state, dyn, None)
    else:
        return None

# Rejects a call through a function VALUE that would put an argument value into a bottom slot of the function's
# parameter type (`xa-gtyp-bot-sink-bad-p`): the function was checked or joined assuming that slot empty, as for the
# `(fn ((Opt __err__)) i64)` join of `(mk (None))` and a `pf` trusting `(Opt (Router !pure))`.
def xa_gtyp_chk_bot_sinks(callee, args, fps, state, dyn):
    if ((pairp(args) is None) or (pairp(fps) is None)):
        return True
    elif al_truthy(xa_gtyp_bot_sink_bad_p(head(args), head(fps), head(dyn))):
        raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (callee + (" expected " + (xa_gtyp_fmt_eval(head(fps), head(dyn), None) + (", got " + xa_gtyp_fmt_eval(head(args), head(dyn), None)))))))))
    else:
        return xa_gtyp_chk_bot_sinks(callee, tail(args), tail(fps), state, dyn)

# Core generic call-site type inference/checking handling polymorphic user functions, higher-order calls,
# `(future T)` thunks, generic structs/ADTs, tuples, and builtins.
def xa_gtyp_apply_call_val(hn, args_orig, arg_vals0, env, state, dyn):
    arg_vals = xa_gtyp_primary_list(arg_vals0, head(dyn), None)
    hlen = al_len(hn)
    hc0 = (al_at(hn, 0) if (hlen > 0) else 0)
    if al_num_eq(hlen, 0):
        if pairp(arg_vals):
            return xa_gtyp_call_fn_type("<expr>", head(arg_vals), tail(arg_vals), (tail(args_orig) if pairp(args_orig) else None), env, state, dyn)
        else:
            return cons(None, dyn)
    elif (al_num_eq(hc0, 95) and
        al_truthy((True if al_equal(hn, "__xa_par_vec") else (True if al_equal(hn, "__xa_par_run") else (True if al_equal(hn, "__xa_par_ref") else (True if al_equal(hn, "__xa_future") else (True if (al_equal(hn, "__xa_b_xa-try") and
            pairp(arg_vals) and
            (tail(arg_vals) is None) and
            al_truthy(xa_gtyp_builtin_head_p(hn, env, state)) and
            al_truthy(xa_gtyp_fn_arity_pos_p(head(arg_vals), dyn))) else None))))))):
        if al_equal(hn, "__xa_par_vec"):
            _wp = xa_gtyp_chk_workers_pure("par-let", arg_vals, state, dyn)
            return cons(xa_gtyp_par_vec_slots(arg_vals, head(dyn), None), dyn)
        elif al_equal(hn, "__xa_par_run"):
            return cons((xa_gtyp_deref(head(arg_vals), head(dyn)) if pairp(arg_vals) else "vec"), dyn)
        elif al_equal(hn, "__xa_par_ref"):
            if (al_equal(xa_list_len(arg_vals), 2) and
                numberp(nth(1, args_orig)) and
                (not f64p(nth(1, args_orig)))):
                pv = xa_gtyp_deref(nth(0, arg_vals), head(dyn))
                idx = nth(1, args_orig)
                if (pairp(pv) and
                    al_equal(head(pv), "g") and
                    al_equal(nth(1, pv), "tuple") and
                    (idx >= 0) and
                    (idx < xa_list_len(nth(2, pv)))):
                    return cons(xa_gtyp_resolve_eval(nth(idx, nth(2, pv)), head(dyn), None), dyn)
                else:
                    return cons(None, dyn)
            else:
                return cons(None, dyn)
        elif al_equal(hn, "__xa_future"):
            t0 = (xa_gtyp_deref(head(arg_vals), head(dyn)) if pairp(arg_vals) else None)
            _wp = xa_gtyp_chk_worker_pure("future", t0, state, dyn)
            if (pairp(t0) and al_equal(head(t0), "fn")):
                return cons(["g", "future", [xa_gtyp_primary_type(nth(2, t0), head(dyn))]], dyn)
            else:
                return cons("future", dyn)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": xa-try expects a 0-argument thunk, got " + (str(xa_list_len(nth(1, xa_gtyp_deref(head(arg_vals), head(dyn))))) + "-arg function")))))
    elif (al_num_eq(hc0, 120) and
        al_equal(hn, "xa-try") and
        pairp(arg_vals) and
        (tail(arg_vals) is None) and
        al_truthy(xa_gtyp_builtin_head_p(hn, env, state)) and
        al_truthy(xa_gtyp_fn_arity_pos_p(head(arg_vals), dyn))):
        raise RuntimeError(("Type error in " + (state[0] + (": xa-try expects a 0-argument thunk, got " + (str(xa_list_len(nth(1, xa_gtyp_deref(head(arg_vals), head(dyn))))) + "-arg function")))))
    else:
        ebh = xa_avl_get(hn, head(env))
        if (not (ebh is None)):
            ir = xa_gtyp_env_lookup_inst(tail(ebh), dyn)
            return xa_gtyp_call_fn_type(hn, head(ir), arg_vals, args_orig, env, state, tail(ir))
        else:
            argc = al_len(arg_vals)
            curfn = state[0]
            funs = state[1]
            ft2 = state[2]
            st0 = state[3]
            grtbl = state[5]
            isinf = state[6]
            ghit = xa_gtyp_raw_signature(hn, state)
            if (al_truthy(xa_gtyp_std_poly_p(hn)) and
                ((state[13] is None) or (xa_sb_get_val((" ?user_std:" + hn), st0) is None)) and
                al_truthy(xa_gtyp_rawsig_untyped_p(ghit))):
                _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                return xa_gtyp_eval_std_poly(hn, argc, args_orig, arg_vals, state, dyn)
            elif (al_truthy(ghit) or al_truthy(xa_sb_has_p(hn, funs))):
                grhit = xa_sb_get_val(hn, grtbl)
                _ph = xa_gtyp_chk_pure_ho_args(hn, arg_vals, state, dyn)
                midx = state[11]
                mono = (midx.get(hn) if (al_truthy(ghit) and al_truthy(midx)) else None)
                if (not (mono is None)):
                    if (not al_num_eq(argc, al_at(mono, 0))):
                        return cons(None, dyn)
                    else:
                        iptypes = al_at(mono, 1)
                        dyn2 = (
                            (
                                lambda _sl:
                                    dyn
                            )((xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn) if al_truthy(state[10]) else True))
                            if al_truthy(al_at(mono, 5))
                            else (
                                lambda hasc:
                                    (
                                        lambda la:
                                            (
                                                lambda dyn2a:
                                                    (
                                                        lambda _sl:
                                                            (
                                                                xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, iptypes, env, state, dyn2a)
                                                                if al_truthy(hasc)
                                                                else dyn2a
                                                            )
                                                    )((
                                                            xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn2a)
                                                            if al_truthy(state[10])
                                                            else True
                                                        ))
                                            )(xa_gtyp_chk_arg_pairs(hn, head(la), iptypes, state, tail(la)))
                                    )((
                                            xa_gtyp_lit_args(args_orig, arg_vals, iptypes, env, state, dyn, None)
                                            if al_truthy(hasc)
                                            else cons(arg_vals, dyn)
                                        ))
                            )(al_at(mono, 4))
                        )
                        if al_truthy(al_at(mono, 2)):
                            return cons(al_at(mono, 3), dyn2)
                        elif al_truthy(xa_gtyp_widened_p(grhit)):
                            return cons(None, dyn2)
                        elif (not (grhit is None)):
                            ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn2))
                            dyn3 = cons(head(dyn2), nth(2, ufr))
                            r0 = xa_gtyp_resolve_eval(nth(0, ufr), head(dyn3), None)
                            return cons(xa_gtyp_erase_call_uvs(r0, [nth(0, ufr)]), dyn3)
                        elif (al_truthy(isinf) and al_equal(hn, curfn)):
                            return cons("__err__", dyn2)
                        else:
                            fhit = xa_sb_get_val(hn, ft2)
                            rbase = (None if (fhit is None) else xa_gtyp_norm_base(tail(fhit)))
                            iret = (None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase)
                            return cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
                elif (ghit is None):
                    fnidx = state[12]
                    fnent = (None if (fnidx is None) else fnidx.get(hn))
                    fhit = (None if (not (fnent is None)) else xa_sb_get_val(hn, ft2))
                    ptypes = (al_at(fnent, 1) if (not (fnent is None)) else (None if (fhit is None) else xa_gtyp_norm_list(head(fhit), None)))
                    hasf = (al_bool((not (fnent is None))) or al_bool((not (fhit is None))))
                    par = (al_at(fnent, 0) if (not (fnent is None)) else xa_list_len(ptypes))
                    _sl = (xa_gtyp_chk_strict_lam_args(args_orig, ptypes, state, dyn) if al_truthy(state[10]) else True)
                    dyn1 = (
                        (
                            lambda la:
                                xa_gtyp_chk_arg_pairs(hn, head(la), ptypes, state, tail(la))
                        )((
                                xa_gtyp_lit_args(args_orig, arg_vals, ptypes, env, state, dyn, None)
                                if ((fnent is None) or al_truthy(al_at(fnent, 3)))
                                else cons(arg_vals, dyn)
                            ))
                        if (al_truthy(hasf) and al_num_eq(argc, par) and ((fnent is None) or (al_at(fnent, 4) is None)))
                        else dyn
                    )
                    if al_truthy(xa_gtyp_widened_p(grhit)):
                        return cons(None, dyn1)
                    elif (not (grhit is None)):
                        fr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn1))
                        rt = xa_gtyp_resolve_eval(nth(0, fr), head(dyn1), None)
                        return cons(rt, cons(head(dyn1), nth(2, fr)))
                    elif (al_truthy(isinf) and al_equal(hn, curfn)):
                        return cons("__err__", dyn1)
                    elif (not (fnent is None)):
                        return cons(al_at(fnent, 2), dyn1)
                    else:
                        rbase = (None if (fhit is None) else xa_gtyp_norm_base(tail(fhit)))
                        rt = (None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase)
                        return cons(rt, dyn1)
                else:
                    rawps = head(ghit)
                    rawret = tail(ghit)
                    if (not al_equal(argc, xa_list_len(rawps))):
                        return cons(None, dyn)
                    else:
                        fhit = xa_sb_get_val(hn, ft2)
                        fntps = xa_sb_get_val((" ?gfntp:" + hn), st0)
                        fneff = xa_sb_get_val((" ?gfneff:" + hn), st0)
                        fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn))
                        alltp = xa_sb_get_val(" ?all_tparams", st0)
                        fr = xa_gtyp_fresh_tmap_loop([rawps, rawret], alltp, head(fr0), tail(fr0))
                        tmap1 = head(fr)
                        dyn1 = cons(head(dyn), tail(fr))
                        iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None)
                        iptypes = (iptypes0 if (fneff is None) else xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None))
                        la = xa_gtyp_lit_args(args_orig, arg_vals, iptypes, env, state, dyn1, None)
                        d0 = (xa_gtyp_deref(head(head(la)), head(tail(la))) if al_equal(argc, 1) else None)
                        ucheck = (
                            xa_gtyp_gen_union_try(nth(1, d0), [hn, rawps, rawret, fhit, fntps, fneff, alltp, grhit, isinf, curfn, ft2, st0, grtbl], state, dyn)
                            if (al_equal(argc, 1) and
                                al_truthy(xa_gtyp_or_p(d0)) and
                                pairp(nth(1, d0)) and
                                pairp(tail(nth(1, d0))) and
                                (xa_list_len(nth(1, d0)) <= xa_gtyp_or_lim()) and
                                (head(xa_gtyp_arg_pairs_fit(head(la), iptypes, tail(la), 0)) >= 0))
                            else None
                        )
                        if (not (ucheck is None)):
                            return ucheck
                        else:
                            dyn2a = xa_gtyp_chk_arg_pairs(hn, head(la), iptypes, state, tail(la))
                            _sl = xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn2a)
                            dyn2b = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, iptypes, env, state, dyn2a)
                            dyn2 = xa_gtyp_eff_tp_note_ref(hn, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn2b)
                            emap = (
                                None
                                if (fneff is None)
                                else xa_gtyp_bind_ret_only(hn, rawps, fneff, st0, xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(iptypes0, arg_vals, None, None), fneff, head(dyn2), None, None))
                            )
                            _effok = (
                                True
                                if (fneff is None)
                                else xa_gtyp_chk_call_eff_allowed(hn, xa_gtyp_eff_subst_one(xa_gtyp_fn_cap_eff(hn, st0), fneff, emap, sym("subst"), None), state)
                            )
                            if (not (rawret is None)):
                                rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl)
                                iret0 = xa_gtyp_raw_eval(rawret, rtmap, st0, None)
                                iret = (iret0 if (fneff is None) else xa_gtyp_rw_eff_eval(iret0, fneff, emap, sym("substt"), None))
                                r0 = xa_gtyp_resolve_eval(iret, head(dyn2), None)
                                return cons(xa_gtyp_erase_call_uvs(r0, cons(iret, iptypes)), dyn2)
                            elif al_truthy(xa_gtyp_widened_p(grhit)):
                                return cons(None, dyn2)
                            elif (not (grhit is None)):
                                rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl)
                                ufr = xa_gtyp_fresh_uvs_eval(grhit, rtmap, None, None, tail(dyn2))
                                dyn3 = cons(head(dyn2), nth(2, ufr))
                                iret = (
                                    nth(0, ufr)
                                    if (fneff is None)
                                    else xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, emap, sym("substt"), None)
                                )
                                r0 = xa_gtyp_resolve_eval(iret, head(dyn3), None)
                                return cons(xa_gtyp_erase_call_uvs(r0, [iret]), dyn3)
                            elif (al_truthy(isinf) and al_equal(hn, curfn)):
                                return cons("__err__", dyn2)
                            else:
                                rbase = (None if (fhit is None) else xa_gtyp_norm_base(tail(fhit)))
                                iret = (None if al_truthy(xa_typ_stypes_generic_p(rbase, st0)) else rbase)
                                return cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
            else:
                hn_2 = xa_bi_name(hn)
                fast_bi = (
                    (lambda __xar_k: ((
                        (
                            lambda t0, t1:
                                (
                                    "i64"
                                    if (((t0 is None) or al_equal(t0, "str")) and ((t1 is None) or al_equal(t1, "i64")))
                                    else sym("slow")
                                )
                        )(nth(0, arg_vals), nth(1, arg_vals))
                        if (al_equal(argc, 2) and al_equal(hn_2, "byte"))
                        else sym("slow")
                    ) if al_equal(__xar_k, 98) else ((
                        (
                            lambda t0, t1:
                                (
                                    "str"
                                    if (((t0 is None) or al_equal(t0, "str")) and ((t1 is None) or al_equal(t1, "str")))
                                    else sym("slow")
                                )
                        )(nth(0, arg_vals), nth(1, arg_vals))
                        if (al_equal(argc, 2) and al_equal(hn_2, "cat"))
                        else sym("slow")
                    ) if al_equal(__xar_k, 99) else ((
                        "bool"
                        if (al_equal(argc, 2) and (al_equal(hn_2, "eq") or al_equal(hn_2, "equal")))
                        else sym("slow")
                    ) if al_equal(__xar_k, 101) else (("bool" if (al_equal(argc, 1) and al_equal(hn_2, "f64p")) else ((
                        lambda t0, t1:
                            (
                                ("i64" if al_truthy(xa_str_in(hn_2, "fx+", "fx-", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr")) else ("bool" if al_truthy(xa_str_in(hn_2, "fx=", "fx<", "fx>", "fx<=", "fx>=")) else sym("slow")))
                                if (((t0 is None) or al_equal(t0, "i64")) and ((t1 is None) or al_equal(t1, "i64")))
                                else sym("slow")
                            )
                    )(nth(0, arg_vals), nth(1, arg_vals)) if (al_equal(argc, 2) and (al_len(hn_2) >= 3) and al_num_eq(al_at(hn_2, 1), 120)) else sym("slow"))) if al_equal(__xar_k, 102) else (("bool" if (al_equal(argc, 1) and al_equal(hn_2, "mapp")) else sym("slow")) if al_equal(__xar_k, 109) else ((
                        "bool"
                        if (al_equal(argc, 1) and
                            (al_equal(hn_2, "null") or al_equal(hn_2, "not") or al_equal(hn_2, "numberp")))
                        else sym("slow")
                    ) if al_equal(__xar_k, 110) else (("bool" if (al_equal(argc, 1) and al_equal(hn_2, "pairp")) else sym("slow")) if al_equal(__xar_k, 112) else (("str" if (al_equal(argc, 1) and al_equal(hn_2, "str")) else ("bool" if (al_equal(argc, 1) and (al_equal(hn_2, "symbolp") or al_equal(hn_2, "stringp"))) else sym("slow"))) if al_equal(__xar_k, 115) else (("bool" if (al_equal(argc, 1) and al_equal(hn_2, "vecp")) else sym("slow")) if al_equal(__xar_k, 118) else sym("slow")))))))))))(al_at(hn_2, 0))
                    if ((state[10] is None) and (al_len(hn_2) > 0))
                    else sym("slow")
                )
                if (not al_eq(fast_bi, sym("slow"))):
                    return cons(fast_bi, dyn)
                elif (al_equal(hn_2, "error") or al_equal(hn_2, "__xa_contract_fail")):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    return cons("__err__", dyn)
                elif al_equal(hn_2, "not"):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    return cons("bool", dyn)
                elif (al_equal(hn_2, "vec") or
                    al_equal(hn_2, "__xa_raw_f64_struct") or
                    al_equal(hn_2, "__xa_raw_i64_struct")):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    return xa_gtyp_eval_vec(hn_2, args_orig, arg_vals, state, dyn)
                elif al_equal(hn_2, "__xa_raw_f64_ref"):
                    return cons("f64", dyn)
                elif al_equal(hn_2, "__xa_raw_i64_ref"):
                    return cons("i64", dyn)
                elif (al_equal(hn_2, "__xa_plain_vec_p") or
                    al_equal(hn_2, "__xa_raw_f64_struct_p") or
                    al_equal(hn_2, "__xa_raw_i64_struct_p")):
                    return cons("bool", dyn)
                elif ((al_equal(hn_2, "vec-ref") or al_equal(hn_2, "at")) and al_equal(argc, 2)):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    dyn1 = (xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn) if al_equal(hn_2, "at") else dyn)
                    return xa_gtyp_eval_vecref(hn_2, args_orig, arg_vals, env, state, dyn1)
                elif ((al_equal(hn_2, "vec-set") or al_equal(hn_2, "put")) and al_equal(argc, 3)):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, xa_gtyp_vecset_strict_exps(args_orig, arg_vals, head(dyn)), state, dyn)
                    return xa_gtyp_eval_vecset(hn_2, args_orig, arg_vals, state, dyn)
                elif (al_equal(hn_2, "vec-make") and
                    al_equal(argc, 2) and
                    al_truthy(xa_vecn_len_ok_p(head(args_orig)))):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn)
                    return cons(xa_gtyp_mk_vn_k("vec", None, head(args_orig), sym("inf")), dyn1)
                elif al_truthy(xa_gtyp_packed_bi_p(hn_2, argc)):
                    _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                    pres = xa_gtyp_eval_packed_vecn(hn_2, argc, args_orig, arg_vals, env, state, dyn)
                    if (not (pres is None)):
                        return pres
                    else:
                        dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn)
                        return cons(xa_gtyp_norm_base(xa_typ_builtin_ret(hn_2, argc)), dyn1)
                else:
                    hores = xa_gtyp_eval_ho_bi(hn_2, argc, args_orig, arg_vals, env, state, dyn)
                    if (not (hores is None)):
                        return hores
                    else:
                        _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn)
                        pres = xa_gtyp_eval_bi_poly(hn_2, argc, args_orig, arg_vals, state, dyn)
                        if (not (pres is None)):
                            return pres
                        else:
                            dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn)
                            if (al_equal(hn_2, "int") and al_equal(argc, 1)):
                                t0 = xa_gtyp_deref(head(arg_vals), head(dyn1))
                                return cons(
                                    ("i64" if (al_equal(t0, "f64") or al_equal(t0, "i64")) else ("int" if (al_equal(t0, "int") or al_equal(t0, "num")) else None)),
                                    dyn1
                                )
                            elif al_truthy(xa_str_in(hn_2, "+", "-", "*", "/")):
                                dyn2 = xa_gtyp_chk_num_ops(hn_2, arg_vals, state, dyn1)
                                return cons((xa_gtyp_num_res_type(arg_vals, head(dyn2), "i64") if (argc > 0) else "i64"), dyn2)
                            elif al_truthy(xa_str_in(hn_2, "<", "<=", ">", ">=", "=")):
                                dyn2 = xa_gtyp_chk_num_ops(hn_2, arg_vals, state, dyn1)
                                return cons("bool", dyn2)
                            else:
                                return cons(xa_gtyp_norm_base(xa_typ_builtin_ret(hn_2, argc)), dyn1)

# Builds `(arm-progn . refined-arm-env)` work items for every `case` clause using `xa-gtyp-case-arm-env`.
def xa_gtyp_push_case_items(scrut, cls, env, state, dyn, acc):
    if (cls is None):
        return reverse(acc)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return xa_gtyp_push_case_items(scrut, tail(cls), env, state, dyn, acc)
        else:
            aenv = xa_gtyp_case_arm_env(scrut, cl, env, state, dyn)
            return xa_gtyp_push_case_items(scrut, tail(cls), env, state, dyn, cons(cons(xa_mac_mk_progn(tail(cl)), aenv), acc))

# Checks whether a `case` form has an `else`/`t` default arm (required to avoid widening its join type to `nil`).
def xa_gtyp_case_has_def_p(cls, hasdef):
    if (cls is None):
        return hasdef
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            return xa_gtyp_case_has_def_p(tail(cls), (hasdef if al_truthy(hasdef) else xa_case_is_def_head_p(head(cl))))

# Tests whether a resolved generic type never holds `nil` at runtime: scalar, string, symbol, slice, pid, packed
# vector, struct/ADT, function and non-`list` container types; `any`, `bool`, `list`, `(? T)` and variables may.
def xa_gtyp_never_nil_p(tp):
    if stringp(tp):
        return al_or(
            xa_typ_is_struct_p(tp),
            lambda: xa_str_in(
                tp,
                "i64",
                "f64",
                "str",
                "sym",
                "slice",
                "strbuf",
                "pid",
                "vec",
                "pvec",
                "map",
                "pair",
                "fn",
                "future",
                "i64-vec",
                "f64-vec",
                "f32-vec",
                "i32-vec",
                "u8-vec"
            )
        )
    elif (pairp(tp) is None):
        return None
    elif al_equal(head(tp), "fn"):
        return True
    elif (al_equal(head(tp), "g") or al_equal(head(tp), "m")):
        return (stringp(nth(1, tp)) and al_bool((not al_equal(nth(1, tp), "list"))))
    elif al_equal(head(tp), "h"):
        return al_equal(nth(1, tp), "vec")
    elif al_equal(head(tp), "vn"):
        return True
    elif al_equal(head(tp), "or"):
        return xa_gtyp_never_nil_all_p(nth(1, tp))
    else:
        return None

# Tests whether every member of a closed union never holds `nil` at runtime.
def xa_gtyp_never_nil_all_p(ms):
    if (ms is None):
        return True
    elif al_truthy(xa_gtyp_never_nil_p(head(ms))):
        return xa_gtyp_never_nil_all_p(tail(ms))
    else:
        return None

# Recognizes a `cond` test naming an unmutated local whose flow-refined generic type never holds `nil`, so the clause
# always runs (a nullable, `bool` or untyped local keeps the fallthrough).
def xa_gtyp_cond_local_never_nil_p(test, env, state, subst):
    if ((test is None) or (symbolp(test) is None)):
        return None
    else:
        nm = str(test)
        hit = xa_avl_get(nm, head(env))
        return (
            (
                xa_gtyp_never_nil_p(xa_gtyp_deref(tail(hit), subst))
                if (xa_sb_has_p(nm, state[4]) is None)
                else None
            )
            if (not (hit is None))
            else None
        )

# Evaluates each reachable `cond` test before refining the environments for its body and fallthrough; `exh` records
# that a never-`nil` local test already closed the fallthrough, and `tacc` holds pre-joined test-only clause types.
def xa_gtyp_eval_cond(cls, env, arms, tacc, kstk, state, dyn, exh):
    if (cls is None):
        return xa_gtyp_join_cond_arms(arms, tacc, exh, env, kstk, state, dyn)
    elif pairp(head(cls)):
        return xa_gtyp_eval(head(head(cls)), env, cons([7, cls, env, arms, exh, tacc], kstk), state, dyn)
    else:
        return xa_gtyp_eval_cond(tail(cls), env, arms, tacc, kstk, state, dyn, exh)

# Joins the reachable `cond` bodies after the last reachable test, seeding the accumulator with pre-joined
# test-only clause types `tacc`; a non-exhaustive `cond` falls through to `nil` (widened to `any`).
def xa_gtyp_join_cond_arms(arms, tacc, exhaustive, env, kstk, state, dyn):
    items = reverse(arms)
    if (items is None):
        return xa_gtyp_cont((tacc if (al_truthy(exhaustive) and (not al_equal(tacc, "__err__"))) else None), env, kstk, state, dyn)
    else:
        return xa_gtyp_eval(head(head(items)), tail(head(items)), cons([1, tacc, tail(items), exhaustive], kstk), state, dyn)

# Tail-recursive helper pairing each expression in a list with its active generic type environment.
def xa_gtyp_push_pairs_env_loop[A, B](xs: list[A], env: B, acc: XaCompAnaPairList[A, B]) -> XaCompAnaPairList[A, B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xa_gtyp_push_pairs_env_loop(tail(xs), env, cons(cons(head(xs), env), acc))

# Pairs a list of expressions with `env` for sequential generic type evaluation.
def xa_gtyp_push_pairs_env[A, B](xs: list[A], env: B) -> XaCompAnaPairList[A, B]:
    return xa_gtyp_push_pairs_env_loop(xs, env, None)

# Pairs reachable short-circuit operands with flow-sensitive `then` (for `and`) or `else` (for `or`) refinements.
def xa_gtyp_short_circuit_items(args, truth, env, state, dyn, acc):
    if (args is None):
        return reverse(acc)
    else:
        val = head(args)
        done = cons(cons(val, env), acc)
        next = xa_gtyp_f64_test_env(val, truth, env, state, head(dyn))
        if al_truthy(next):
            nenv = (
                xa_gtyp_if_then_env(val, tail(next), state, dyn)
                if al_truthy(truth)
                else xa_gtyp_if_else_env(val, tail(next), state, dyn)
            )
            return xa_gtyp_short_circuit_items(tail(args), truth, nenv, state, dyn, done)
        else:
            return reverse(done)

# Explicit-stack scan of tail positions (`if`/`cond`/`case` arms, `let`/`let*`/`progn` bodies) for a literal
# `lambda`, so a typed `fn` let binding checks such branch lambdas bidirectionally instead of only by unification.
def xa_gtyp_tail_lambda_p(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) and symbolp(head(e)) and al_truthy(xa_proper_list_p(e))):
            hn = str(head(e))
            args = tail(e)
            if al_equal(hn, "lambda"):
                return True
            elif al_equal(hn, "if"):
                return xa_gtyp_tail_lambda_p((xa_rev_prepend(tail(args), rem) if pairp(args) else rem))
            elif (al_equal(hn, "progn") or al_equal(hn, "let") or al_equal(hn, "let*")):
                body = (args if al_equal(hn, "progn") else (tail(args) if pairp(args) else None))
                return xa_gtyp_tail_lambda_p((cons(xa_gtyp_last_elt(body), rem) if pairp(body) else rem))
            elif (al_equal(hn, "cond") or al_equal(hn, "case")):
                return xa_gtyp_tail_lambda_p(xa_gtyp_push_clause_tails(((tail(args) if pairp(args) else None) if al_equal(hn, "case") else args), rem))
            elif al_equal(hn, "or"):
                return xa_gtyp_tail_lambda_p(xa_rev_prepend(args, rem))
            elif al_equal(hn, "and"):
                return xa_gtyp_tail_lambda_p((cons(xa_gtyp_last_elt(args), rem) if pairp(args) else rem))
            else:
                return xa_gtyp_tail_lambda_p(rem)
        else:
            return xa_gtyp_tail_lambda_p(rem)

# Returns the last element of a non-empty proper list.
def xa_gtyp_last_elt(xs):
    if (tail(xs) is None):
        return head(xs)
    else:
        return xa_gtyp_last_elt(tail(xs))

# Pushes the final body expression of every well-formed `cond`/`case` clause onto worklist `rem`.
def xa_gtyp_push_clause_tails(cls, rem):
    if (pairp(cls) is None):
        return rem
    elif (pairp(head(cls)) and al_truthy(xa_proper_list_p(head(cls))) and pairp(tail(head(cls)))):
        return xa_gtyp_push_clause_tails(tail(cls), cons(xa_gtyp_last_elt(tail(head(cls))), rem))
    else:
        return xa_gtyp_push_clause_tails(tail(cls), rem)

# Evaluates sequence operands without propagating their final type, retaining each work charge.
def xa_gtyp_eval_discard_args(args, env, kstk, state, dyn):
    if (args is None):
        return xa_gtyp_cont(None, env, kstk, state, dyn)
    else:
        return xa_gtyp_eval(head(args), env, cons([4, xa_gtyp_push_pairs_env(tail(args), env), None, None], kstk), state, dyn)

# Checks a typed uniqueness/let-annotation wrapper (including bidirectional typed-lambda, effect, and branch checks),
# preserving parameter static types across contract snapshot wrappers.
def xa_gtyp_eval_uniq(args, env, kstk, state, dyn):
    if (pairp(tail(args)) and pairp(tail(tail(args))) and al_truthy(xa_cc_copy_tag_p(nth(2, args)))):
        return xa_gtyp_eval(nth(1, nth(2, args)), env, kstk, state, dyn)
    elif (pairp(tail(args)) and
        pairp(tail(tail(args))) and
        pairp(nth(2, args)) and
        al_equal(head(nth(2, args)), sym("quote")) and
        pairp(tail(nth(2, args)))):
        rawt = nth(1, nth(2, args))
        declt = xa_gtyp_raw_eval(rawt, state[7], state[3], None)
        rhs = nth(1, args)
        if (pairp(declt) and
            al_equal(head(declt), "fn") and
            pairp(rhs) and
            symbolp(head(rhs)) and
            al_equal(str(head(rhs)), "lambda") and
            pairp(tail(rhs))):
            lh = xa_parse_lambda_hdr(tail(rhs))
            rawps = nth(0, lh)
            hasret = nth(2, lh)
            rawret = nth(3, lh)
            lbody = nth(4, lh)
            fps = nth(1, declt)
            fret = nth(2, declt)
            deff = xa_gtyp_fn_eff(declt)
            if (not al_equal(xa_list_len(rawps), xa_list_len(fps))):
                raise RuntimeError(("Type error in " + (state[0] + (": let binding expected " + (xa_gtyp_fmt_eval(declt, head(dyn), None) + (", got " + (str(xa_list_len(rawps)) + "-arg lambda")))))))
            else:
                br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn)
                nenv = head(br)
                dyn0 = tail(br)
                leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn0))
                _efchk = (
                    raise_err(("Capability error in " + (state[0] + (": function effect " + (xa_gtyp_fmt_eff(leff) + (" exceeds expected " + xa_gtyp_fmt_eff(deff)))))))
                    if ((not (deff is None)) and (not al_truthy(xa_gtyp_eff_sub_p(leff, deff))))
                    else True
                )
                dyn1 = (
                    (
                        lambda _rv:
                            (
                                lambda dret:
                                    (
                                        lambda d1:
                                            (
                                                lambda ur:
                                                    (
                                                        tail(ur)
                                                        if al_truthy(head(ur))
                                                        else raise_err(("Type error in " + (state[0] + (": let binding expected return " + (xa_gtyp_fmt_eval(fret, head(d1), None) + (", got " + xa_gtyp_fmt_eval(dret, head(d1), None)))))))
                                                    )
                                            )(xa_gtyp_unify_one(dret, fret, d1))
                                    )(xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, dret, None), state, dyn0))
                            )(xa_gtyp_raw_eval(rawret, state[7], state[3], None))
                    )(xa_gtyp_validate_body_type(rawret, state))
                    if al_truthy(hasret)
                    else xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, None), state, dyn0)
                )
                return xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
        elif (pairp(declt) and al_equal(head(declt), "fn") and al_truthy(xa_gtyp_tail_lambda_p([rhs]))):
            dyn1 = xa_gtyp_chk_loop([[rhs, env, declt]], state, dyn)
            return xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
        elif ((not (declt is None)) and
            pairp(rhs) and
            symbolp(head(rhs)) and
            (al_truthy(xa_str_in(str(head(rhs)), "if", "cond", "case", "progn", "let", "let*", "mv-let")) or
                (al_equal(str(head(rhs)), "lambda") and
                    al_truthy((lambda u: (pairp(u) and al_equal(head(u), "fn")))(xa_gtyp_unwrap_opt(declt, head(dyn))))) or
                (al_equal(str(head(rhs)), "vec") and
                    al_truthy((
                        lambda u:
                            (pairp(u) and (al_equal(head(u), "g") and al_equal(nth(1, u), "tuple")))
                    )(xa_gtyp_unwrap_opt(declt, head(dyn))))) or
                (al_equal(str(head(rhs)), "values") and pairp(declt) and al_equal(head(declt), "values")))):
            dyn1 = xa_gtyp_chk_loop([[rhs, env, declt]], state, dyn)
            return xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
        else:
            return xa_gtyp_eval(rhs, env, cons([11, declt, env, rhs], kstk), state, dyn)
    elif pairp(tail(args)):
        return xa_gtyp_eval(nth(1, args), env, kstk, state, dyn)
    else:
        return xa_gtyp_cont(None, env, kstk, state, dyn)

# Fast zero-frame evaluator for atomic arguments (literals and non-scheme local variables); returns `('ok . typ)` or `nil`.
def xa_gtyp_try_atom_val(e, lex):
    if (e is None):
        return cons(sym("ok"), "nil")
    elif f64p(e):
        return cons(sym("ok"), "f64")
    elif numberp(e):
        return cons(sym("ok"), xa_gtyp_int_lit_type(e))
    elif stringp(e):
        return cons(sym("ok"), "str")
    elif symbolp(e):
        nm = str(e)
        bh = xa_avl_get(nm, lex)
        if (not (bh is None)):
            typ = tail(bh)
            if (pairp(typ) and al_equal(head(typ), "poly")):
                return None
            else:
                return cons(sym("ok"), typ)
        elif al_eq(e, True):
            return cons(sym("ok"), "bool")
        else:
            return None
    elif (pairp(e) is None):
        return cons(sym("ok"), None)
    else:
        return None

# Explicit-stack generic type evaluator implementing bidirectional HM inference, flow-sensitive narrowing,
# `let*` generalization, `mv-let`/`values` destructuring, `case`/`cond` joins, and lambda inference.
def xa_gtyp_eval(expr, env, kstk, state, dyn):
    if (expr is None):
        return xa_gtyp_cont("nil", env, kstk, state, dyn)
    elif f64p(expr):
        return xa_gtyp_cont("f64", env, kstk, state, dyn)
    elif numberp(expr):
        return xa_gtyp_cont(xa_gtyp_int_lit_type(expr), env, kstk, state, dyn)
    elif stringp(expr):
        return xa_gtyp_cont("str", env, kstk, state, dyn)
    elif symbolp(expr):
        nm = str(expr)
        bh = xa_avl_get(nm, head(env))
        if (not (bh is None)):
            typ = tail(bh)
            if (typ is None):
                return xa_gtyp_cont(None, env, kstk, state, dyn)
            else:
                ir = xa_gtyp_env_lookup_inst(typ, dyn)
                return xa_gtyp_cont(head(ir), env, kstk, state, tail(ir))
        elif al_eq(expr, True):
            return xa_gtyp_cont("bool", env, kstk, state, dyn)
        else:
            fr = xa_gtyp_fn_ref_type(nm, state, dyn)
            return xa_gtyp_cont(head(fr), env, kstk, state, tail(fr))
    elif (pairp(expr) is None):
        return xa_gtyp_cont(None, env, kstk, state, dyn)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_gtyp_eval(hd, env, cons([0, "", expr, None, args, env], kstk), state, dyn)
        else:
            __xar_case_k = hd
            if al_equal(__xar_case_k, sym("quote")):
                qr = xa_gtyp_quote_eval(head(args), None, dyn)
                return xa_gtyp_cont(head(qr), env, kstk, state, tail(qr))
            elif al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("with-arena")):
                if (args is None):
                    return xa_gtyp_cont(None, env, kstk, state, dyn)
                elif (tail(args) is None):
                    return xa_gtyp_eval(head(args), env, kstk, state, dyn)
                else:
                    return xa_gtyp_eval(head(args), env, cons([4, xa_gtyp_push_pairs_env(tail(args), env), True, None], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
                bnds = head(args)
                body = tail(args)
                if (body is None):
                    return xa_gtyp_cont(None, env, kstk, state, dyn)
                else:
                    bprog = xa_mac_mk_progn(body)
                    if (bnds is None):
                        return xa_gtyp_eval(bprog, env, kstk, state, dyn)
                    else:
                        b0 = head(bnds)
                        v0 = str(xa_mac_bnd_var(b0))
                        r0 = nth(1, b0)
                        bgid = tail(dyn)
                        fr = (
                            [3, v0, tail(bnds), bprog, env, bgid, r0]
                            if al_eq(hd, sym("let*"))
                            else [2, v0, tail(bnds), bprog, env, env, bgid, r0]
                        )
                        return xa_gtyp_eval(r0, env, cons(fr, kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("mv-let")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_gtyp_cont(None, env, kstk, state, dyn)
                else:
                    return xa_gtyp_eval(nth(1, args), env, cons([14, head(args), tail(tail(args)), env], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("lambda")):
                lh = xa_parse_lambda_hdr(args)
                rawps = nth(0, lh)
                hasret = nth(2, lh)
                rawret = nth(3, lh)
                lbody = nth(4, lh)
                if (lbody is None):
                    return xa_gtyp_cont(["fn", xa_gtyp_mk_nils(xa_list_len(rawps), None), None], env, kstk, state, dyn)
                else:
                    is_call_arg = (
                        pairp(kstk) and
                        (
                            al_equal(head(kstk)[0], 0) and
                            (al_bool((not al_equal(head(kstk)[1], ""))) or pairp(head(kstk)[3]))
                        )
                    )
                    al = xa_gtyp_alloc_lam_params(rawps, env, tail(dyn), None, state, al_bool((not al_truthy(is_call_arg))))
                    nenv = nth(0, al)
                    puvs = nth(1, al)
                    dyn1 = cons(head(dyn), nth(2, al))
                    leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn1))
                    if al_truthy(hasret):
                        _rv = xa_gtyp_validate_body_type(rawret, state)
                        declret = xa_gtyp_raw_eval(rawret, state[7], state[3], None)
                        dyn2 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, declret, None), state, dyn1)
                        subst2 = head(dyn2)
                        rparams = xa_gtyp_resolve_list(puvs, subst2, None)
                        rret = xa_gtyp_resolve_eval(declret, subst2, None)
                        cparams = xa_gtyp_clean_orphan_uvs(puvs, rparams, cons(rret, rparams), subst2, None)
                        return xa_gtyp_cont(xa_gtyp_mk_fn(cparams, rret, leff), env, kstk, state, dyn2)
                    else:
                        return xa_gtyp_eval(xa_mac_mk_progn(lbody), nenv, cons([6, env, puvs, leff], kstk), state, dyn1)
            elif al_equal(__xar_case_k, sym("values")):
                if (args is None):
                    return xa_gtyp_cont(["values", None], env, kstk, state, dyn)
                elif (tail(args) is None):
                    return xa_gtyp_eval(head(args), env, kstk, state, dyn)
                else:
                    return xa_gtyp_eval(head(args), env, cons([13, None, tail(args), env], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("future")):
                if pairp(args):
                    _wp = xa_gtyp_chk_worker_eff("future", xa_gtyp_lam_eff_body([head(args)], env, state, head(dyn)), state)
                    return xa_gtyp_eval(head(args), env, cons([15, env], kstk), state, dyn)
                else:
                    return xa_gtyp_cont("future", env, kstk, state, dyn)
            elif al_equal(__xar_case_k, sym("if")):
                if al_equal(xa_list_len(args), 3):
                    return xa_gtyp_eval(head(args), env, cons([5, args, env, None], kstk), state, dyn)
                elif al_equal(xa_list_len(args), 2):
                    return xa_gtyp_eval(head(args), env, cons([5, [head(args), nth(1, args), None], env, True], kstk), state, dyn)
                elif (args is None):
                    return xa_gtyp_cont(None, env, kstk, state, dyn)
                else:
                    return xa_gtyp_eval(head(args), env, cons([4, xa_gtyp_push_pairs_env(tail(args), env), None, None], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("cond")):
                return xa_gtyp_eval_cond(args, env, None, "__err__", kstk, state, dyn, None)
            elif al_equal(__xar_case_k, sym("case")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_gtyp_cont(None, env, kstk, state, dyn)
                else:
                    scrut = head(args)
                    hasdef = xa_gtyp_case_has_def_p(tail(args), None)
                    return xa_gtyp_eval(scrut, env, cons([8, scrut, tail(args), hasdef, env], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("and")):
                if (args is None):
                    return xa_gtyp_cont("bool", env, kstk, state, dyn)
                elif (tail(args) is None):
                    return xa_gtyp_eval(head(args), env, cons([9, env, None], kstk), state, dyn)
                else:
                    items = xa_gtyp_short_circuit_items(args, True, env, state, dyn, None)
                    return xa_gtyp_eval(head(args), env, cons([4, tail(items), True, [9, env, True]], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("or")):
                if (args is None):
                    return xa_gtyp_cont("nil", env, kstk, state, dyn)
                else:
                    items = xa_gtyp_short_circuit_items(args, None, env, state, dyn, None)
                    return xa_gtyp_eval(head(args), env, cons([1, "__err__", tail(items), sym("or")], kstk), state, dyn)
            elif al_equal(__xar_case_k, sym("catch-return")) or al_equal(__xar_case_k, sym("return-val")):
                return xa_gtyp_eval_discard_args(args, env, kstk, state, dyn)
            else:
                hn = str(hd)
                if al_equal(hn, "__xa_vec_lit"):
                    qr = (
                        xa_gtyp_eval_vec("vec", args, ["i64"], state, dyn)
                        if al_truthy(xa_typ_nullary_adt_literal(args, state[0], state[3]))
                        else xa_gtyp_quote_eval(expr, None, dyn)
                    )
                    return xa_gtyp_cont(head(qr), env, kstk, state, tail(qr))
                elif al_equal(hn, "__xa_uniq"):
                    return xa_gtyp_eval_uniq(args, env, kstk, state, dyn)
                elif al_equal(hn, "__xa_while"):
                    return xa_gtyp_eval_discard_args(args, env, kstk, state, dyn)
                elif al_equal(hn, "__xa_setq"):
                    if pairp(tail(args)):
                        return xa_gtyp_eval(nth(1, args), env, kstk, state, dyn)
                    else:
                        return xa_gtyp_cont(None, env, kstk, state, dyn)
                elif ((al_equal(hn, "xa-try") or al_equal(hn, "__xa_b_xa-try")) and
                    (xa_sb_has_p(hn, head(env)) is None) and
                    (xa_sb_has_p(hn, state[1]) is None) and
                    pairp(args) and
                    (tail(args) is None) and
                    pairp(head(args)) and
                    symbolp(head(head(args))) and
                    al_equal(str(head(head(args))), "lambda")):
                    lps = (nth(1, head(args)) if pairp(tail(head(args))) else None)
                    if pairp(lps):
                        raise RuntimeError(("Type error in " + (state[0] + (": xa-try expects a 0-argument thunk, got " + (str(xa_list_len(lps)) + "-arg lambda")))))
                    else:
                        return xa_gtyp_eval(head(args), env, cons([12, "vec", env], kstk), state, dyn)
                elif (args is None):
                    return xa_gtyp_apply_call(hn, None, None, env, kstk, state, dyn)
                elif (state[8] is None):
                    lex = head(env)
                    a0 = head(args)
                    r1 = tail(args)
                    v0 = xa_gtyp_try_atom_val(a0, lex)
                    if (v0 is None):
                        return xa_gtyp_eval(a0, env, cons([0, hn, args, None, r1, env], kstk), state, dyn)
                    elif (r1 is None):
                        return xa_gtyp_apply_call(hn, args, [tail(v0)], env, kstk, state, dyn)
                    else:
                        a1 = head(r1)
                        r2 = tail(r1)
                        v1 = xa_gtyp_try_atom_val(a1, lex)
                        if (v1 is None):
                            return xa_gtyp_eval(a1, env, cons([0, hn, args, [tail(v0)], r2, env], kstk), state, dyn)
                        elif (r2 is None):
                            return xa_gtyp_apply_call(hn, args, [tail(v0), tail(v1)], env, kstk, state, dyn)
                        else:
                            a2 = head(r2)
                            r3 = tail(r2)
                            v2 = xa_gtyp_try_atom_val(a2, lex)
                            if (v2 is None):
                                return xa_gtyp_eval(a2, env, cons([0, hn, args, [tail(v1), tail(v0)], r3, env], kstk), state, dyn)
                            elif (r3 is None):
                                return xa_gtyp_apply_call(hn, args, [tail(v0), tail(v1), tail(v2)], env, kstk, state, dyn)
                            else:
                                return xa_gtyp_eval(head(r3), env, cons([0, hn, args, [tail(v2), tail(v1), tail(v0)], tail(r3), env], kstk), state, dyn)
                else:
                    return xa_gtyp_eval(head(args), env, cons([0, hn, args, None, tail(args), env], kstk), state, dyn)

# Continuation machine for `xa-gtyp-eval` managing call args, branch joins, `let*` scoping, `case`/`cond`
# arms, and `setq` checks; each result type is first charged to the sandbox work clock (`xa-gtyp-charge`).
def xa_gtyp_cont(val, env, kstk, state, dyn):
    wlim = state[8]
    return xa_gtyp_cont_at(val, env, kstk, state, (dyn if (wlim is None) else xa_gtyp_charge(val, wlim, dyn)))

# Continuation dispatcher of `xa-gtyp-cont` once the sub-expression result has been charged to the work clock.
def xa_gtyp_cont_at(val, env, kstk, state, dyn):
    if (kstk is None):
        return cons(val, dyn)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = fr[0]
        __xar_case_k = kind
        if al_equal(__xar_case_k, 0):
            done = fr[3]
            todo = fr[4]
            oenv = fr[5]
            hn = fr[1]
            args_orig = fr[2]
            if (todo is None):
                vals = ([val] if (done is None) else ([head(done), val] if (tail(done) is None) else xa_rev_prepend(done, [val])))
                return xa_gtyp_apply_call(hn, args_orig, vals, oenv, rem, state, dyn)
            else:
                return xa_gtyp_eval(head(todo), oenv, cons([0, hn, args_orig, cons(val, done), tail(todo), oenv], rem), state, dyn)
        elif al_equal(__xar_case_k, 1):
            todo = fr[2]
            keep = fr[3]
            jval = (
                (
                    lambda dv:
                        ("__err__" if al_equal(dv, "nil") else (nth(1, dv) if (pairp(dv) and al_equal(head(dv), "?")) else val))
                )(xa_gtyp_deref(val, head(dyn)))
                if (al_eq(keep, sym("or")) and (not (todo is None)))
                else val
            )
            strict_p = al_or(
                state[10],
                lambda: (al_eq(keep, sym("if2")) or (al_eq(keep, sym("or")) and al_bool((todo is None))))
            )
            jr = xa_gtyp_join2_strict(fr[1], jval, dyn, strict_p)
            nacc = head(jr)
            dyn1 = tail(jr)
            if (todo is None):
                return xa_gtyp_cont(((None if (nacc is None) else nacc) if al_truthy(keep) else None), env, rem, state, dyn1)
            else:
                nx = head(todo)
                return xa_gtyp_eval(head(nx), tail(nx), cons([1, nacc, tail(todo), keep], rem), state, dyn1)
        elif al_equal(__xar_case_k, 2):
            vn = fr[1]
            btodo = fr[2]
            bprog = fr[3]
            oenv = fr[4]
            cenv = fr[5]
            bgid = fr[6]
            rhs0 = fr[7]
            mset = state[4]
            pval = xa_gtyp_primary_type(val, head(dyn))
            btyp = xa_gtyp_bind_val_type(vn, pval, bgid, mset, head(dyn), state)
            nenv = xa_gtyp_env_put_alias(vn, btyp, rhs0, oenv, mset, cenv)
            if (btodo is None):
                return xa_gtyp_eval(bprog, nenv, rem, state, dyn)
            else:
                bn = head(btodo)
                nvn = str(xa_mac_bnd_var(bn))
                nrhs = nth(1, bn)
                return xa_gtyp_eval(nrhs, oenv, cons([2, nvn, tail(btodo), bprog, oenv, nenv, tail(dyn), nrhs], rem), state, dyn)
        elif al_equal(__xar_case_k, 3):
            vn = fr[1]
            btodo = fr[2]
            bprog = fr[3]
            cenv = fr[4]
            bgid = fr[5]
            rhs0 = fr[6]
            mset = state[4]
            pval = xa_gtyp_primary_type(val, head(dyn))
            btyp = xa_gtyp_bind_val_type(vn, pval, bgid, mset, head(dyn), state)
            nenv = xa_gtyp_env_put_alias(vn, btyp, rhs0, cenv, mset, cenv)
            if (btodo is None):
                return xa_gtyp_eval(bprog, nenv, rem, state, dyn)
            else:
                bn = head(btodo)
                nvn = str(xa_mac_bnd_var(bn))
                nrhs = nth(1, bn)
                return xa_gtyp_eval(nrhs, nenv, cons([3, nvn, tail(btodo), bprog, nenv, tail(dyn), nrhs], rem), state, dyn)
        elif al_equal(__xar_case_k, 4):
            todo = fr[1]
            keep = fr[2]
            after = fr[3]
            if (todo is None):
                if (not (after is None)):
                    return xa_gtyp_cont(val, env, cons(after, rem), state, dyn)
                else:
                    return xa_gtyp_cont((val if al_truthy(keep) else None), env, rem, state, dyn)
            else:
                nx = head(todo)
                if ((tail(todo) is None) and al_truthy(keep) and (after is None)):
                    return xa_gtyp_eval(head(nx), tail(nx), rem, state, dyn)
                else:
                    return xa_gtyp_eval(head(nx), tail(nx), cons([4, tail(todo), keep, after], rem), state, dyn)
        elif al_equal(__xar_case_k, 5):
            args = fr[1]
            oenv = fr[2]
            snil = fr[3]
            c0 = head(args)
            e1 = nth(1, args)
            e2 = nth(2, args)
            yes = xa_gtyp_f64_test_env(c0, True, oenv, state, head(dyn))
            no = xa_gtyp_f64_test_env(c0, None, oenv, state, head(dyn))
            tenv = (xa_gtyp_if_then_env(c0, tail(yes), state, dyn) if al_truthy(yes) else None)
            eenv = (xa_gtyp_if_else_env(c0, tail(no), state, dyn) if al_truthy(no) else None)
            if (yes is None):
                if al_truthy(no):
                    return xa_gtyp_eval(e2, eenv, rem, state, dyn)
                else:
                    return xa_gtyp_cont("__err__", env, rem, state, dyn)
            elif (no is None):
                return xa_gtyp_eval(e1, tenv, rem, state, dyn)
            else:
                return xa_gtyp_eval(e1, tenv, cons([1, "__err__", [cons(e2, eenv)], (sym("if2") if al_truthy(snil) else True)], rem), state, dyn)
        elif al_equal(__xar_case_k, 6):
            oenv = fr[1]
            puvs = fr[2]
            leff = fr[3]
            subst = head(dyn)
            rparams = xa_gtyp_resolve_list(puvs, subst, None)
            rret = (None if al_equal(val, "__err__") else xa_gtyp_resolve_eval(val, subst, None))
            cparams = xa_gtyp_clean_orphan_uvs(puvs, rparams, cons(rret, rparams), subst, None)
            return xa_gtyp_cont(xa_gtyp_mk_fn(cparams, rret, leff), oenv, rem, state, dyn)
        elif al_equal(__xar_case_k, 7):
            cls = fr[1]
            oenv = fr[2]
            arms = fr[3]
            oexh = fr[4]
            tacc = fr[5]
            cl = head(cls)
            test = head(cl)
            isdef = xa_typ_cond_catch_all_p(test, head(oenv), state[1])
            branch = xa_gtyp_f64_test_env(test, True, oenv, state, head(dyn))
            next = xa_gtyp_f64_test_env(test, None, oenv, state, head(dyn))
            tenv = (xa_gtyp_if_then_env(test, tail(branch), state, dyn) if al_truthy(branch) else None)
            eenv = (xa_gtyp_if_else_env(test, tail(next), state, dyn) if al_truthy(next) else None)
            tonly = (al_bool((tail(cl) is None)) if al_truthy(branch) else None)
            narms = (
                cons(cons(xa_mac_mk_progn(tail(cl)), tenv), arms)
                if (al_truthy(branch) and (not al_truthy(tonly)))
                else arms
            )
            strict_p = state[10]
            dt = xa_gtyp_deref(xa_gtyp_primary_type(val, head(dyn)), head(dyn))
            vt0 = ("bool" if al_truthy(isdef) else (xa_gtyp_deref(nth(1, dt), head(dyn)) if (pairp(dt) and al_equal(head(dt), "?") and pairp(tail(dt))) else dt))
            jr = (
                cons(tacc, dyn)
                if ((tonly is None) or ((not al_truthy(isdef)) and al_equal(vt0, "nil")))
                else xa_gtyp_join2_strict(tacc, vt0, dyn, strict_p)
            )
            ntacc = head(jr)
            dyn1 = tail(jr)
            closed = (True if (next is None) else isdef)
            exh = (oexh if al_truthy(oexh) else xa_gtyp_cond_local_never_nil_p(test, oenv, state, head(dyn1)))
            if (al_truthy(closed) or (tail(cls) is None)):
                return xa_gtyp_join_cond_arms(narms, ntacc, (closed if al_truthy(closed) else exh), oenv, rem, state, dyn1)
            else:
                return xa_gtyp_eval_cond(tail(cls), eenv, narms, ntacc, rem, state, dyn1, exh)
        elif al_equal(__xar_case_k, 8):
            scrut = fr[1]
            cls = fr[2]
            hasdef = fr[3]
            oenv = fr[4]
            arms = xa_gtyp_push_case_items(scrut, cls, oenv, state, dyn, None)
            if (arms is None):
                return xa_gtyp_cont(None, oenv, rem, state, dyn)
            else:
                a0 = head(arms)
                return xa_gtyp_eval(head(a0), tail(a0), cons([1, "__err__", tail(arms), hasdef], rem), state, dyn)
        elif al_equal(__xar_case_k, 10):
            vnm = fr[1]
            vexp = fr[2]
            oenv = fr[3]
            if (al_equal(val, "__err__") or
                ((val is None) and (xa_gtyp_eff_cast_bad_p(vexp, head(dyn)) is None))):
                return xa_gtyp_cont(val, oenv, rem, state, dyn)
            else:
                ur = xa_gtyp_compat_one(val, vexp, dyn)
                if al_truthy(head(ur)):
                    return xa_gtyp_cont(val, oenv, rem, state, tail(ur))
                else:
                    raise RuntimeError(("Type error in " + (state[0] + (": setq " + (vnm + (" expected " + (xa_gtyp_fmt_eval(vexp, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(val, head(dyn), None)))))))))
        elif al_equal(__xar_case_k, 11):
            declt = fr[1]
            oenv = fr[2]
            cval = xa_gtyp_primary_type(val, head(dyn))
            if (declt is None):
                return xa_gtyp_cont(cval, oenv, rem, state, dyn)
            elif al_equal(cval, "__err__"):
                return xa_gtyp_cont(declt, oenv, rem, state, dyn)
            else:
                ur0 = xa_gtyp_compat_one(cval, declt, dyn)
                ur = (ur0 if al_truthy(head(ur0)) else xa_gtyp_lit_fit(fr[3], cval, declt, oenv, state, dyn))
                if al_truthy(head(ur)):
                    dyn1 = tail(ur)
                    return xa_gtyp_cont((
                        xa_gtyp_resolve_eval(cval, head(dyn1), None)
                        if (stringp(declt) and al_truthy(xa_gtyp_eff_erase_bad_p(cval, head(dyn1))))
                        else xa_gtyp_resolve_eval(declt, head(dyn1), None)
                    ), oenv, rem, state, dyn1)
                else:
                    da = xa_gtyp_deref(cval, head(dyn))
                    dk = xa_gtyp_deref(declt, head(dyn))
                    if (pairp(da) and
                        al_equal(head(da), "fn") and
                        pairp(dk) and
                        al_equal(head(dk), "fn") and
                        al_equal(xa_list_len(nth(1, da)), xa_list_len(nth(1, dk))) and
                        (not al_truthy(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(da), xa_gtyp_fn_eff(dk))))):
                        raise RuntimeError(("Capability error in " + (state[0] + (": function effect " + (xa_gtyp_fmt_eff(xa_gtyp_fn_eff(da)) + (" exceeds expected " + xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dk))))))))
                    else:
                        raise RuntimeError(("Type error in " + (state[0] + (": let binding expected " + (xa_gtyp_fmt_eval(declt, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(cval, head(dyn), None)))))))
        elif al_equal(__xar_case_k, 12):
            return xa_gtyp_cont(fr[1], fr[2], rem, state, dyn)
        elif al_equal(__xar_case_k, 13):
            ndone = cons(xa_gtyp_primary_type(val, head(dyn)), fr[1])
            todo = fr[2]
            oenv = fr[3]
            if (todo is None):
                return xa_gtyp_cont(["values", reverse(ndone)], oenv, rem, state, dyn)
            else:
                return xa_gtyp_eval(head(todo), oenv, cons([13, ndone, tail(todo), oenv], rem), state, dyn)
        elif al_equal(__xar_case_k, 14):
            vars = fr[1]
            body = fr[2]
            oenv = fr[3]
            br = xa_gtyp_bind_mvlet(vars, val, oenv, state, dyn)
            nenv = head(br)
            dyn1 = tail(br)
            if (body is None):
                return xa_gtyp_cont(None, oenv, rem, state, dyn1)
            else:
                return xa_gtyp_eval(xa_mac_mk_progn(body), nenv, rem, state, dyn1)
        elif al_equal(__xar_case_k, 15):
            return xa_gtyp_cont(["g", "future", [xa_gtyp_primary_type(val, head(dyn))]], fr[1], rem, state, dyn)
        else:
            dval = xa_gtyp_deref(val, head(dyn))
            multi = fr[2]
            if (al_equal(dval, "bool") or al_equal(dval, "nil")):
                return xa_gtyp_cont("bool", fr[1], rem, state, dyn)
            elif (al_truthy(multi) and (not (dval is None)) and (not al_equal(dval, "__err__"))):
                return xa_gtyp_cont(xa_gtyp_mk_opt_k(dval, True), fr[1], rem, state, dyn)
            else:
                return xa_gtyp_cont((None if al_truthy(multi) else val), fr[1], rem, state, dyn)

# Evaluates a tail expression in the generic typechecker and checks its result against the declared return type `exp`,
# supporting `(values ...)`, `(? T)` subtyping, `(tuple ...)`, and `(fn ... eff)` sub-effecting.
def xa_gtyp_chk_ret(expr, env, exp, state, dyn):
    er = xa_gtyp_eval(expr, env, None, state, dyn)
    tr = head(er)
    dyn1 = tail(er)
    if ((exp is None) and (xa_gtyp_eff_claim_neg_p(tr, head(dyn1)) is None)):
        return dyn1
    else:
        dtr = xa_gtyp_deref(tr, head(dyn1))
        dexp = xa_gtyp_deref(exp, head(dyn1))
        strict_p = state[10]
        chk_tr = (
            (head(nth(1, dtr)) if pairp(nth(1, dtr)) else "nil")
            if ((strict_p is None) and
                pairp(dtr) and
                al_equal(head(dtr), "values") and
                (xa_nth_safe(2, dtr) is None) and
                (not (pairp(dexp) and al_equal(head(dexp), "values"))))
            else tr
        )
        ur0 = xa_gtyp_compat_one(chk_tr, exp, dyn1)
        ur = (ur0 if al_truthy(head(ur0)) else xa_gtyp_lit_fit(expr, chk_tr, exp, env, state, dyn1))
        if al_truthy(head(ur)):
            return tail(ur)
        elif (pairp(dtr) and
            al_equal(head(dtr), "fn") and
            pairp(dexp) and
            al_equal(head(dexp), "fn") and
            al_equal(xa_list_len(nth(1, dtr)), xa_list_len(nth(1, dexp))) and
            (not al_truthy(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(dtr), xa_gtyp_fn_eff(dexp))))):
            raise RuntimeError(("Capability error in " + (state[0] + (": function effect " + (xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dtr)) + (" exceeds expected " + xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dexp))))))))
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": return expected " + (xa_gtyp_fmt_eval(exp, head(dyn1), None) + (", got " + xa_gtyp_fmt_eval(tr, head(dyn1), None)))))))

# Pushes body expressions onto the generic typecheck stack, forwarding `exp` only to the final tail expression.
def xa_gtyp_chk_push_seq(exprs, env, exp, stk):
    if (exprs is None):
        return stk
    elif (tail(exprs) is None):
        return cons([head(exprs), env, exp], stk)
    else:
        return xa_gtyp_chk_push_seq(tail(exprs), env, exp, cons([head(exprs), env, None], stk))

# Evaluates `let`/`let*` initializers in the generic typechecker and extends `cenv` with inferred/generalized types.
def xa_gtyp_chk_let_bnds(bnds, isstar, oenv, cenv, state, dyn):
    if (bnds is None):
        return cons(cenv, dyn)
    else:
        b = head(bnds)
        vn = str(xa_mac_bnd_var(b))
        evalenv = (cenv if al_truthy(isstar) else oenv)
        bgid = tail(dyn)
        er = xa_gtyp_eval(nth(1, b), evalenv, None, state, dyn)
        tb = xa_gtyp_primary_type(head(er), head(tail(er)))
        dyn1 = tail(er)
        tbind = xa_gtyp_bind_val_type(vn, tb, bgid, state[4], head(dyn1), state)
        return xa_gtyp_chk_let_bnds(tail(bnds), isstar, oenv, xa_gtyp_env_put_alias(vn, tbind, nth(1, b), evalenv, state[4], cenv), state, dyn1)

# Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
# test's generic type `tt` without a `(? T)` wrapper must fit `exp`; a `nil`-typed test never takes the clause.
def xa_gtyp_chk_test_only(tt, exp, state, dyn):
    dt = xa_gtyp_deref(xa_gtyp_primary_type(tt, head(dyn)), head(dyn))
    if ((exp is None) or al_equal(dt, "nil") or al_equal(dt, "__err__")):
        return dyn
    else:
        vt = (
            xa_gtyp_deref(nth(1, dt), head(dyn))
            if (pairp(dt) and al_equal(head(dt), "?") and pairp(tail(dt)))
            else dt
        )
        ur = (cons(True, dyn) if al_equal(vt, "nil") else xa_gtyp_compat_one(vt, exp, dyn))
        if al_truthy(head(ur)):
            return tail(ur)
        else:
            raise RuntimeError(("Type error in " + (state[0] + (": return expected " + (xa_gtyp_fmt_eval(exp, head(dyn), None) + (", got " + xa_gtyp_fmt_eval(vt, head(dyn), None)))))))

# Checks reachable `cond` tests and queues bodies with flow-sensitive `then` and `else` refinements, stopping after a
# catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
def xa_gtyp_chk_cond_cls(cls, env, exp, state, dyn, stk, exh):
    if (cls is None):
        return cons(dyn, (stk if (al_truthy(exh) or (exp is None)) else cons([None, env, exp], stk)))
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_gtyp_chk_cond_cls(tail(cls), env, exp, state, dyn, stk, exh)
        else:
            test = head(cl)
            er = xa_gtyp_eval(test, env, None, state, dyn)
            dyn0 = tail(er)
            isdef = xa_typ_cond_catch_all_p(test, head(env), state[1])
            branch = xa_gtyp_f64_test_env(test, True, env, state, head(dyn0))
            next = xa_gtyp_f64_test_env(test, None, env, state, head(dyn0))
            tenv = (xa_gtyp_if_then_env(test, tail(branch), state, dyn0) if al_truthy(branch) else None)
            eenv = (xa_gtyp_if_else_env(test, tail(next), state, dyn0) if al_truthy(next) else None)
            tonly = (al_bool((tail(cl) is None)) if al_truthy(branch) else None)
            dyn1 = (
                xa_gtyp_chk_test_only(("bool" if al_truthy(isdef) else head(er)), exp, state, dyn0)
                if al_truthy(tonly)
                else dyn0
            )
            s1 = (
                xa_gtyp_chk_push_seq(tail(cl), tenv, exp, stk)
                if (al_truthy(branch) and (not al_truthy(tonly)))
                else stk
            )
            if ((next is None) or al_truthy(isdef)):
                return cons(dyn1, s1)
            else:
                return xa_gtyp_chk_cond_cls(tail(cls), eenv, exp, state, dyn1, s1, (exh if al_truthy(exh) else xa_gtyp_cond_local_never_nil_p(test, env, state, head(dyn1))))

# Pushes element-wise `(expr env expected_slot)` items onto the check stack for bidirectional `(vec ...)` vs `(tuple ...)` checks.
def xa_gtyp_chk_push_tuple_elems(args, es, env, stk):
    if ((args is None) or (es is None)):
        return stk
    else:
        return xa_gtyp_chk_push_tuple_elems(tail(args), tail(es), env, cons([head(args), env, head(es)], stk))

# Queues `case` clause bodies onto the generic typecheck stack under each arm's ADT-refined environment,
# checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
def xa_gtyp_chk_case_cls(scrut, cls, hasdef, env, exp, state, dyn, stk):
    if (cls is None):
        if (al_truthy(hasdef) or (exp is None)):
            return stk
        else:
            return cons([None, env, exp], stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_gtyp_chk_case_cls(scrut, tail(cls), hasdef, env, exp, state, dyn, stk)
        else:
            nd = (
                hasdef
                if al_truthy(hasdef)
                else (xa_case_is_def_head_p(head(cl)) if pairp(tail(cl)) else None)
            )
            aenv = xa_gtyp_case_arm_env(scrut, cl, env, state, dyn)
            s1 = (
                (stk if (exp is None) else cons([None, aenv, exp], stk))
                if (tail(cl) is None)
                else xa_gtyp_chk_push_seq(tail(cl), aenv, exp, stk)
            )
            return xa_gtyp_chk_case_cls(scrut, tail(cls), nd, env, exp, state, dyn, s1)

# Pushes every expression in `xs` onto the generic typecheck stack with expected type `nil` (`any`).
def xa_gtyp_chk_push_any_list(xs, env, stk):
    if (xs is None):
        return stk
    else:
        return xa_gtyp_chk_push_any_list(tail(xs), env, cons([head(xs), env, None], stk))

# Explicit-stack bidirectional generic typechecker enforcing polymorphic argument, `let*`, `mv-let`, `lambda`,
# `(tuple ...)`, `case`, `cond`, `if`, and return constraints.
def xa_gtyp_chk_loop(stk, state, dyn):
    if (stk is None):
        return dyn
    else:
        item = head(stk)
        rem = tail(stk)
        expr = head(item)
        env = nth(1, item)
        exp = nth(2, item)
        if (pairp(expr) is None):
            if ((exp is None) and (state[8] is None)):
                return xa_gtyp_chk_loop(rem, state, dyn)
            else:
                return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    if ((exp is None) and (state[8] is None)):
                        return xa_gtyp_chk_loop(rem, state, dyn)
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("lambda")):
                    dexp = xa_gtyp_unwrap_opt(exp, head(dyn))
                    if (pairp(dexp) and al_equal(head(dexp), "fn") and pairp(args)):
                        lh = xa_parse_lambda_hdr(args)
                        rawps = nth(0, lh)
                        hasret = nth(2, lh)
                        rawret = nth(3, lh)
                        lbody = nth(4, lh)
                        fps = nth(1, dexp)
                        fret = nth(2, dexp)
                        deff = xa_gtyp_fn_eff(dexp)
                        if (not al_equal(xa_list_len(rawps), xa_list_len(fps))):
                            raise RuntimeError(("Type error in " + (state[0] + (": return expected " + (xa_gtyp_fmt_eval(dexp, head(dyn), None) + (", got " + (str(xa_list_len(rawps)) + "-arg lambda")))))))
                        else:
                            br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn)
                            nenv = head(br)
                            dyn0 = tail(br)
                            leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn0))
                            _efchk = (
                                raise_err(("Capability error in " + (state[0] + (": function effect " + (xa_gtyp_fmt_eff(leff) + (" exceeds expected " + xa_gtyp_fmt_eff(deff)))))))
                                if ((not (deff is None)) and (not al_truthy(xa_gtyp_eff_sub_p(leff, deff))))
                                else True
                            )
                            if al_truthy(hasret):
                                _rv = xa_gtyp_validate_body_type(rawret, state)
                                dret = xa_gtyp_raw_eval(rawret, state[7], state[3], None)
                                ur = (cons(True, dyn0) if (fret is None) else xa_gtyp_unify_one(dret, fret, dyn0))
                                if al_truthy(head(ur)):
                                    return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, dret, rem), state, tail(ur))
                                else:
                                    raise RuntimeError(("Type error in " + (state[0] + (": return expected " + (xa_gtyp_fmt_eval(fret, head(dyn0), None) + (", got " + xa_gtyp_fmt_eval(dret, head(dyn0), None)))))))
                            else:
                                return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, rem), state, dyn0)
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("vec")):
                    if ((exp is None) and
                        (state[8] is None) and
                        (state[10] is None) and
                        (xa_avl_get("vec", head(env)) is None) and
                        (xa_sb_get("vec", state[1]) is None)):
                        return xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn)
                    elif ((not (exp is None)) and
                        (xa_avl_get("vec", head(env)) is None) and
                        (xa_sb_get("vec", state[1]) is None) and
                        al_truthy((
                            lambda dexp:
                                (pairp(dexp) and (al_equal(head(dexp), "g") and al_equal(nth(1, dexp), "tuple")))
                        )(xa_gtyp_unwrap_opt(exp, head(dyn))))):
                        dexp = xa_gtyp_unwrap_opt(exp, head(dyn))
                        es = nth(2, dexp)
                        if al_equal(xa_list_len(args), xa_list_len(es)):
                            return xa_gtyp_chk_loop(xa_gtyp_chk_push_tuple_elems(args, es, env, rem), state, dyn)
                        else:
                            raise RuntimeError(("Type error in " + (state[0] + (": return expected " + (xa_gtyp_fmt_eval(dexp, head(dyn), None) + (", got " + (str(xa_list_len(args)) + "-element vec")))))))
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("list")):
                    if ((exp is None) and
                        (state[8] is None) and
                        (state[10] is None) and
                        (xa_avl_get("list", head(env)) is None) and
                        (xa_sb_get("list", state[1]) is None)):
                        return xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn)
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("cons")):
                    if ((exp is None) and
                        (state[8] is None) and
                        (state[10] is None) and
                        pairp(args) and
                        pairp(tail(args)) and
                        (tail(tail(args)) is None) and
                        (xa_avl_get("cons", head(env)) is None) and
                        (xa_sb_get("cons", state[1]) is None)):
                        return xa_gtyp_chk_loop(cons([head(args), env, None], cons([nth(1, args), env, None], rem)), state, dyn)
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("values")):
                    if ((exp is None) and (state[8] is None) and (state[10] is None)):
                        return xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn)
                    else:
                        dexp = (None if (exp is None) else xa_gtyp_deref(exp, head(dyn)))
                        if (pairp(dexp) and
                            al_equal(head(dexp), "values") and
                            al_equal(xa_list_len(args), xa_list_len(nth(1, dexp)))):
                            return xa_gtyp_chk_loop(xa_gtyp_chk_push_tuple_elems(args, nth(1, dexp), env, rem), state, dyn)
                        else:
                            return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("error")):
                    if ((xa_sb_has_p("error", head(env)) is None) and (xa_sb_get("error", state[1]) is None)):
                        return xa_gtyp_chk_loop(rem, state, tail(xa_gtyp_eval(expr, env, None, state, dyn)))
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                elif al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("with-arena")):
                    return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(args, env, exp, rem), state, dyn)
                elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
                    lr = xa_gtyp_chk_let_bnds(head(args), al_eq(hd, sym("let*")), env, env, state, dyn)
                    return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tail(args), head(lr), exp, rem), state, tail(lr))
                elif al_equal(__xar_case_k, sym("mv-let")):
                    pr = xa_gtyp_eval(nth(1, args), env, None, state, dyn)
                    br = xa_gtyp_bind_mvlet(head(args), head(pr), env, state, tail(pr))
                    return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tail(tail(args)), head(br), exp, rem), state, tail(br))
                elif al_equal(__xar_case_k, sym("if")):
                    dyn1 = (tail(xa_gtyp_eval(head(args), env, None, state, dyn)) if pairp(args) else dyn)
                    yes = (
                        xa_gtyp_f64_test_env(head(args), True, env, state, head(dyn1))
                        if pairp(args)
                        else cons(True, env)
                    )
                    no = (
                        xa_gtyp_f64_test_env(head(args), None, env, state, head(dyn1))
                        if pairp(args)
                        else cons(True, env)
                    )
                    tenv = (xa_gtyp_if_then_env(head(args), tail(yes), state, dyn1) if (al_truthy(yes) and pairp(args)) else (tail(yes) if al_truthy(yes) else env))
                    eenv = (xa_gtyp_if_else_env(head(args), tail(no), state, dyn1) if (al_truthy(no) and pairp(args)) else (tail(no) if al_truthy(no) else env))
                    s1 = (
                        cons([(nth(2, args) if pairp(tail(tail(args))) else None), eenv, exp], rem)
                        if al_truthy(no)
                        else rem
                    )
                    s2 = (cons([nth(1, args), tenv, exp], s1) if (al_truthy(yes) and pairp(tail(args))) else s1)
                    return xa_gtyp_chk_loop(s2, state, dyn1)
                elif al_equal(__xar_case_k, sym("cond")):
                    cr = xa_gtyp_chk_cond_cls(args, env, exp, state, dyn, rem, None)
                    return xa_gtyp_chk_loop(tail(cr), state, head(cr))
                elif al_equal(__xar_case_k, sym("case")):
                    dyn1 = (tail(xa_gtyp_eval(head(args), env, None, state, dyn)) if pairp(args) else dyn)
                    s1 = (xa_gtyp_chk_case_cls(head(args), tail(args), None, env, exp, state, dyn1, rem) if pairp(tail(args)) else (rem if (exp is None) else cons([None, env, exp], rem)))
                    return xa_gtyp_chk_loop(s1, state, dyn1)
                elif al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("and")):
                    if (pairp(args) and
                        (al_eq(hd, sym("or")) or (tail(args) is None)) and
                        al_truthy(xa_gtyp_fn_exp_p(exp, dyn))):
                        if al_eq(hd, sym("or")):
                            return xa_gtyp_chk_loop(xa_gtyp_chk_push_all(args, env, exp, rem), state, dyn)
                        else:
                            return xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(args, env, exp, rem), state, dyn)
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            if ((exp is None) and (state[8] is None)):
                                return xa_gtyp_chk_loop(rem, state, dyn)
                            else:
                                return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                        elif (al_equal(hn, "__xa_contract_fail") or al_equal(hn, "__xa_b_error")):
                            return xa_gtyp_chk_loop(rem, state, tail(xa_gtyp_eval(expr, env, None, state, dyn)))
                        elif al_equal(hn, "__xa_uniq"):
                            if (pairp(tail(args)) and pairp(tail(tail(args)))):
                                return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                            else:
                                return xa_gtyp_chk_loop((cons([nth(1, args), env, exp], rem) if pairp(tail(args)) else rem), state, dyn)
                        else:
                            return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))
                    else:
                        return xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn))

# Tests whether the expectation is a function type for bidirectional checking of short-circuit operands.
def xa_gtyp_fn_exp_p(exp, dyn):
    d = xa_gtyp_deref(exp, head(dyn))
    return (pairp(d) and al_equal(head(d), "fn"))

# Pushes `or` operands onto the check stack when expecting a function type `exp`: non-last operands may
# produce `nil` (checked against `(? exp)`), while the final operand must satisfy `exp` directly.
def xa_gtyp_chk_push_all(xs, env, exp, rem):
    if (pairp(xs) is None):
        return rem
    elif (tail(xs) is None):
        return cons([head(xs), env, exp], rem)
    elif (head(xs) is None):
        return xa_gtyp_chk_push_all(tail(xs), env, exp, rem)
    else:
        return xa_gtyp_chk_push_all(tail(xs), env, exp, cons([head(xs), env, xa_gtyp_mk_opt(exp)], rem))

# Sentinel `grtbl` entry for a function whose inferred return type a later round contradicted: it reads as `any`
# everywhere and is sticky, so polymorphic recursion can neither keep the stale round-1 type nor oscillate back to it.
def xa_gtyp_widened_p(gr):
    return al_equal(gr, "__any__")

# Explicit-stack structural equality of two inferred types up to a consistent bijective renaming of `"uv"` variables
# (fresh ids differ between inference rounds), used to detect the fixed point of `xa-gtyp-infer-fix`.
def xa_gtyp_alpha_eq_loop(stk, m1, m2):
    if (stk is None):
        return True
    else:
        pr = head(stk)
        a = head(pr)
        b = tail(pr)
        rem = tail(stk)
        if (pairp(a) and
            pairp(b) and
            al_equal(head(a), "uv") and
            al_equal(head(b), "uv") and
            pairp(tail(a)) and
            pairp(tail(b))):
            ka = str(nth(1, a))
            kb = str(nth(1, b))
            ha = xa_avl_get(ka, m1)
            hb = xa_avl_get(kb, m2)
            if ((ha is None) and (hb is None)):
                return xa_gtyp_alpha_eq_loop(rem, xa_avl_put(ka, kb, m1), xa_avl_put(kb, ka, m2))
            elif ((not (ha is None)) and
                (not (hb is None)) and
                al_equal(tail(ha), kb) and
                al_equal(tail(hb), ka)):
                return xa_gtyp_alpha_eq_loop(rem, m1, m2)
            else:
                return None
        elif (pairp(a) and pairp(b)):
            return xa_gtyp_alpha_eq_loop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), m1, m2)
        elif (pairp(a) or pairp(b)):
            return None
        elif al_equal(a, b):
            return xa_gtyp_alpha_eq_loop(rem, m1, m2)
        else:
            return None

# Tests whether a function last inferred at stamp `s` (`nil`: never) read a callee entry that changed after it: some
# callee in `cs` has a change stamp in `ctm` later than `s`.
def xa_gtyp_stale_p(cs, ctm, s):
    if (s is None):
        return True
    elif (cs is None):
        return None
    else:
        c = ctm.get(head(cs))
        if ((not (c is None)) and (c > s)):
            return True
        else:
            return xa_gtyp_stale_p(tail(cs), ctm, s)

# Runs one inter-procedural generic return-type inference pass over functions without explicit return annotations,
# returning `(grtbl w changed clk itm ctm)`: an entry contradicted by this round (now `any`/bottom), or a self-recursive
# function whose new type is not a fixed point of its own body (polymorphic recursion), is widened to the sticky
# `"__any__"` sentinel; `changed` lists the names whose entry was added, altered (modulo uv renaming), or widened.
# With a work budget `wlim` (Tier-1 sandbox) the work clock `w` carries over between functions. Each inference is
# stamped from clock `clk` in `itm` and each entry change in `ctm`; unless `full`, a function none of whose `deps`
# callees changed after its last stamp is skipped, since re-inferring it from identical inputs yields an alpha-equal
# type (its own entry is settled by the self-recursion re-check), so `grtbl` and `changed` match a full round.
def xa_gtyp_infer_round(names, funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, chg, full, deps, clk, itm, ctm):
    if (names is None):
        return [grtbl, w, chg, clk, itm, ctm]
    else:
        fn = head(names)
        old = xa_sb_get_val(fn, grtbl)
        if (al_truthy(xa_gtyp_widened_p(old)) or
            ((full is None) and (xa_gtyp_stale_p(deps.get(fn), ctm, itm.get(fn)) is None))):
            return xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, chg, full, deps, clk, itm, ctm)
        else:
            frec = funs.get(fn)
            params = nth(2, frec)
            body = nth(3, frec)
            midx = (xa_sb_get_val(" ?gfn-mono", st0) if al_truthy(has_gen) else None)
            mono = (None if (midx is None) else midx.get(fn))
            fnidx = (xa_sb_get_val(" ?ft2-norm", st0) if (mono is None) else None)
            fnent = (None if (fnidx is None) else fnidx.get(fn))
            sktmap = (None if (not (mono is None)) else (None if (has_gen is None) else (
                lambda tpidx:
                    (
                        lambda fntps:
                            (None if (fntps is None) else xa_gtyp_skolem_tmap(fntps, None))
                    )((None if (tpidx is None) else tpidx.get(fn)))
            )(xa_sb_get_val(" ?gfntp-index", st0))))
            ptypes0 = (al_at(mono, 1) if (not (mono is None)) else (al_at(fnent, 1) if (not (fnent is None)) else (
                lambda gidx:
                    (
                        lambda ghit:
                            (
                                (
                                    lambda fhit:
                                        (None if (fhit is None) else xa_gtyp_norm_list(head(fhit), None))
                                )(xa_sb_get_val(fn, ft2))
                                if (ghit is None)
                                else xa_gtyp_raw_list(head(ghit), sktmap, st0, None)
                            )
                    )((None if (gidx is None) else gidx.get(fn)))
            )((xa_sb_get_val(" ?gfn-index", st0) if al_truthy(has_gen) else None))))
            ptypes = xa_rest_fix_ptypes(fn, st0, ptypes0)
            mset = msets.get(fn)
            r1 = xa_gtyp_infer_one(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, grtbl, wlim, w)
            inf1 = head(r1)
            good = (al_bool((not (inf1 is None))) and al_bool((not al_equal(inf1, "__err__"))))
            fresh = (
                (
                    al_bool((old is None)) or
                    al_bool((xa_gtyp_alpha_eq_loop([cons(old, inf1)], None, None) is None))
                )
                if al_truthy(good)
                else None
            )
            selfr = (xa_sb_has_p(fn, selfs) if al_truthy(fresh) else None)
            r2 = (
                xa_gtyp_infer_one(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, xa_sb_put(fn, inf1, grtbl), wlim, tail(r1))
                if al_truthy(selfr)
                else r1
            )
            w1 = tail(r2)
            inf = (
                "__any__"
                if (al_truthy(selfr) and (xa_gtyp_alpha_eq_loop([cons(inf1, head(r2))], None, None) is None))
                else inf1
            )
            itm1 = map_put(itm, fn, clk)
            clk1 = al_wrap((clk + 1))
            if (good is None):
                if (old is None):
                    return xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm)
                else:
                    return xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, xa_sb_put(fn, "__any__", grtbl), wlim, w1, cons(fn, chg), full, deps, clk1, itm1, map_put(ctm, fn, clk))
            elif (fresh is None):
                return xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm)
            else:
                return xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, xa_sb_put(fn, inf, grtbl), wlim, w1, cons(fn, chg), full, deps, clk1, itm1, map_put(ctm, fn, clk))

# Evaluates one function body for return-type inference against `grtbl`, returning `(inferred-type . w)`
# (an inferred `fn` type with no concrete part collapses to bare `"fn"`).
def xa_gtyp_infer_one(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, grtbl, wlim, w):
    env0 = xa_gtyp_env_bind_params(params, ptypes, cons(None, None))
    state = xa_gtyp_make_state(fn, funs, ft2, st0, mset, grtbl, True, sktmap, wlim)
    er = xa_gtyp_eval(xa_typ_last_expr(body), env0, None, state, xa_gtyp_init_dyn(st0, wlim, w))
    w1 = (w if (wlim is None) else tail(tail(er)))
    inf0 = xa_gtyp_resolve_eval(head(er), head(tail(er)), None)
    inf = ("fn" if (pairp(inf0) and
        al_equal(head(inf0), "fn") and
        (xa_gtyp_fn_has_concrete_p(inf0, head(tail(er))) is None)) else (None if (al_equal(inf0, "nil") or (pairp(inf0) and al_equal(head(inf0), "?"))) else xa_gtyp_widen_inf_opt(inf0)))
    return cons(inf, w1)

# Builds a symbol-keyed copy of `nset` mapping exact and lowercased symbols to canonical function names for fast lookup.
def xa_gtyp_name_sym_set(names, nset, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        low = string_downcase(str(fn))
        canon = nset.get(low)
        a1 = map_put(acc, string_to_symbol(fn), canon)
        a2 = (a1 if al_equal(low, fn) else map_put(a1, string_to_symbol(low), canon))
        return xa_gtyp_name_sym_set(tail(names), nset, a2)

# Caches non-self edges and case-insensitive self mentions in the original leaf order, using symbol-keyed O(1) lookup
# to skip `string-downcase` on lowercase symbols.
def xa_gtyp_body_callees(x, stk, nset, nsym, self, self_s, self_ls, seen, acc, selfr):
    has_tail = pairp(x)
    hd = (head(x) if al_truthy(has_tail) else x)
    tl = (tail(x) if al_truthy(has_tail) else None)
    if (al_truthy(has_tail) and pairp(hd)):
        return xa_gtyp_body_callees(hd, (stk if (tl is None) else cons(tl, stk)), nset, nsym, self, self_s, self_ls, seen, acc, selfr)
    elif (symbolp(hd) and (not (hd is None))):
        if (al_eq(hd, self_s) or al_eq(hd, self_ls)):
            if al_truthy(tl):
                return xa_gtyp_body_callees(tl, stk, nset, nsym, self, self_s, self_ls, seen, acc, True)
            elif (stk is None):
                return cons(True, acc)
            else:
                return xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self, self_s, self_ls, seen, acc, True)
        else:
            r0 = nsym.get(hd)
            if (not (r0 is None)):
                add = al_bool((not al_truthy(xa_sb_has_p(r0, seen))))
                a1 = (cons(r0, acc) if al_truthy(add) else acc)
                sn1 = (xa_sb_put(r0, True, seen) if al_truthy(add) else seen)
                if al_truthy(tl):
                    return xa_gtyp_body_callees(tl, stk, nset, nsym, self, self_s, self_ls, sn1, a1, selfr)
                elif (stk is None):
                    return cons(selfr, a1)
                else:
                    return xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self, self_s, self_ls, sn1, a1, selfr)
            else:
                s = str(hd)
                slen = al_len(s)
                if al_truthy(xa_str_has_upper_p(s, 0, slen)):
                    k = string_downcase(s)
                    is_self = al_equal(k, self)
                    r = (nset.get(k) if (not al_truthy(is_self)) else None)
                    add = (al_bool((not al_truthy(xa_sb_has_p(r, seen)))) if al_truthy(r) else None)
                    a1 = (cons(r, acc) if al_truthy(add) else acc)
                    sn1 = (xa_sb_put(r, True, seen) if al_truthy(add) else seen)
                    s1 = (selfr if al_truthy(selfr) else is_self)
                    if al_truthy(tl):
                        return xa_gtyp_body_callees(tl, stk, nset, nsym, self, self_s, self_ls, sn1, a1, s1)
                    elif (stk is None):
                        return cons(s1, a1)
                    else:
                        return xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self, self_s, self_ls, sn1, a1, s1)
                elif al_truthy(tl):
                    return xa_gtyp_body_callees(tl, stk, nset, nsym, self, self_s, self_ls, seen, acc, selfr)
                elif (stk is None):
                    return cons(selfr, acc)
                else:
                    return xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self, self_s, self_ls, seen, acc, selfr)
    elif al_truthy(tl):
        return xa_gtyp_body_callees(tl, stk, nset, nsym, self, self_s, self_ls, seen, acc, selfr)
    elif (stk is None):
        return cons(selfr, acc)
    else:
        return xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self, self_s, self_ls, seen, acc, selfr)

# Keeps the original case-insensitive vertex mapping, including collisions with declared functions.
def xa_gtyp_name_set(names, acc):
    if (names is None):
        return acc
    else:
        return xa_gtyp_name_set(tail(names), map_put(acc, string_downcase(str(head(names))), head(names)))

# Indexes bodies that participate in inference; declared returns and empty bodies have no inference step.
def xa_gtyp_infer_names(names, funs, st0, has_gen, acc):
    return xa_gtyp_infer_names_idx(names, funs, (xa_sb_get_val(" ?gfn-index", st0) if al_truthy(has_gen) else None), acc)

# Indexed worker for `xa-gtyp-infer-names` reading raw return annotations from `" ?gfn-index"`.
def xa_gtyp_infer_names_idx(names, funs, gidx, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        body = nth(3, funs.get(fn))
        rawret = (None if (gidx is None) else tail(gidx.get(fn)))
        return xa_gtyp_infer_names_idx(tail(names), funs, gidx, (cons(fn, acc) if (al_truthy(body) and (rawret is None)) else acc))

# Builds the forward dependency map and the self-mention set, retaining all vertices that can affect the old postorder.
# A dependency on a declared function can still order inferred functions through its body; the reverse map is
# rebuilt from `deps` by `xa-gtyp-rdeps-loop` only when a non-converged fixpoint needs it.
def xa_gtyp_call_graph(ns, nset, nsym, funs, deps, selfs):
    if (ns is None):
        return cons(deps, selfs)
    else:
        fn = head(ns)
        body = nth(3, funs.get(fn))
        low = string_downcase(fn)
        rel = (
            xa_gtyp_body_callees(body, None, nset, nsym, low, string_to_symbol(fn), string_to_symbol(low), None, None, None)
            if al_truthy(body)
            else None
        )
        cs = (None if (rel is None) else tail(rel))
        return xa_gtyp_call_graph(tail(ns), nset, nsym, funs, (map_put(deps, fn, cs) if al_truthy(cs) else deps), (xa_sb_put(fn, True, selfs) if (al_truthy(rel) and al_truthy(head(rel))) else selfs))

# Records `fn` as a caller of every callee in `cs` in the reverse call map.
def xa_gtyp_add_callers(cs, fn, rdeps):
    if (cs is None):
        return rdeps
    else:
        return xa_gtyp_add_callers(tail(cs), fn, xa_sb_put(head(cs), cons(fn, xa_sb_get_val(head(cs), rdeps)), rdeps))

# Rebuilds the reverse call map from the forward `deps` of `xa-gtyp-call-graph`, visiting vertices `ns` in the same
# order so every callee's caller list matches an eager build.
def xa_gtyp_rdeps_loop(ns, deps, rdeps):
    if (ns is None):
        return rdeps
    else:
        return xa_gtyp_rdeps_loop(tail(ns), deps, xa_gtyp_add_callers(deps.get(head(ns)), head(ns), rdeps))

# Marks the exact names to retain after touring the full dependency graph.
def xa_gtyp_name_set_exact(names, acc):
    if (names is None):
        return acc
    else:
        return xa_gtyp_name_set_exact(tail(names), map_put(acc, head(names), True))

# Explicit-stack DFS in the original edge order, yielding only vertices with an inference step.
def xa_gtyp_topo_loop(todo, stk, deps, seen, active, acc):
    if pairp(stk):
        fr = head(stk)
        fn = head(fr)
        rem = tail(fr)
        rest = tail(stk)
        if (rem is None):
            return xa_gtyp_topo_loop(todo, rest, deps, seen, active, (cons(fn, acc) if ((active is None) or (fn in active)) else acc))
        elif (head(rem) in seen):
            return xa_gtyp_topo_loop(todo, cons(cons(fn, tail(rem)), rest), deps, seen, active, acc)
        else:
            c = head(rem)
            return xa_gtyp_topo_loop(todo, cons(cons(c, deps.get(c)), cons(cons(fn, tail(rem)), rest)), deps, map_put(seen, c, True), active, acc)
    elif (todo is None):
        return reverse(acc)
    elif (head(todo) in seen):
        return xa_gtyp_topo_loop(tail(todo), stk, deps, seen, active, acc)
    else:
        return xa_gtyp_topo_loop(tail(todo), [cons(head(todo), deps.get(head(todo)))], deps, map_put(seen, head(todo), True), active, acc)

# Widens the entries changed in a non-converged last round and every inferred entry that transitively depends on
# them (it may have been computed from their stale values) to `"__any__"`; unrelated entries keep their types.
def xa_gtyp_widen_deps(work, rdeps, grtbl, seen):
    if (work is None):
        return grtbl
    elif al_truthy(xa_sb_has_p(head(work), seen)):
        return xa_gtyp_widen_deps(tail(work), rdeps, grtbl, seen)
    else:
        fn = head(work)
        g2 = (grtbl if (xa_sb_get_val(fn, grtbl) is None) else xa_sb_put(fn, "__any__", grtbl))
        return xa_gtyp_widen_deps(xa_rev_prepend(xa_sb_get_val(fn, rdeps), tail(work)), rdeps, g2, xa_sb_put(fn, True, seen))

# Re-runs inference rounds (in call-graph postorder) from `grtbl` until a round changes nothing (a consistent fixed
# point, so no stale round-1 type survives a later widening); after `left` more rounds without convergence the last
# round's changes and their transitive dependents (through the reverse map of `deps` over `cgnames`) are widened.
# Rounds re-infer only stale functions unless `full`. Returns `(grtbl . w)`.
def xa_gtyp_infer_fix(names, funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, left, cgnames, deps, chg, full, clk, itm, ctm):
    if (left <= 0):
        return cons(xa_gtyp_widen_deps(chg, xa_gtyp_rdeps_loop(cgnames, deps, None), grtbl, None), w)
    else:
        r = xa_gtyp_infer_round(names, funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, None, full, deps, clk, itm, ctm)
        if (nth(2, r) is None):
            return cons(nth(0, r), nth(1, r))
        else:
            return xa_gtyp_infer_fix(names, funs, ft2, st0, has_gen, msets, selfs, nth(0, r), wlim, nth(1, r), (left - 1), cgnames, deps, nth(2, r), full, nth(3, r), nth(4, r), nth(5, r))

# True when any element in type list `ts` is a compound pair (`(g ...)`, `(fn ...)`, `(or ...)`, etc.).
def xa_gtyp_list_has_pair_p(ts):
    if (ts is None):
        return None
    elif pairp(head(ts)):
        return True
    else:
        return xa_gtyp_list_has_pair_p(tail(ts))

# Runs generic bidirectional typechecking across every function in the module using inferred `grtbl` return types,
# carrying the sandbox work clock `w` across functions when `wlim` is set; returns the final clock.
def xa_gtyp_chk_defuns(names, funs, ft2, st0, has_gen, msets, grtbl, wlim, w):
    return xa_gtyp_chk_defuns_idx(names, funs, ft2, st0, has_gen, (xa_sb_get_val(" ?gfn-index", st0) if al_truthy(has_gen) else None), (xa_sb_get_val(" ?gfn-mono", st0) if al_truthy(has_gen) else None), (xa_sb_get_val(" ?gfntp-index", st0) if al_truthy(has_gen) else None), (xa_sb_get_val(" ?gfneff-index", st0) if al_truthy(has_gen) else None), xa_sb_get_val(" ?ft2-norm", st0), msets, grtbl, wlim, w)

# Indexed worker for `xa-gtyp-chk-defuns` reusing precomputed monomorphic and normalized signature tables.
def xa_gtyp_chk_defuns_idx(names, funs, ft2, st0, has_gen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, w):
    if (names is None):
        return w
    else:
        fn = head(names)
        frec = funs.get(fn)
        params = nth(2, frec)
        body = nth(3, frec)
        if (body is None):
            return xa_gtyp_chk_defuns_idx(tail(names), funs, ft2, st0, has_gen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, w)
        else:
            mono = (None if (midx is None) else midx.get(fn))
            fnent = (fnidx.get(fn) if ((mono is None) and (not (fnidx is None))) else None)
            ghit = (None if ((not (mono is None)) or (gidx is None)) else gidx.get(fn))
            rawps = (None if (ghit is None) else head(ghit))
            rawret = (None if (ghit is None) else tail(ghit))
            fntps = (None if ((not (mono is None)) or (tpidx is None)) else tpidx.get(fn))
            sktmap0 = (None if (fntps is None) else xa_gtyp_skolem_tmap(fntps, None))
            sktmap = (
                xa_gtyp_ret_only_tmap(fn, rawps, st0, sktmap0)
                if ((mono is None) and (not (efidx is None)) and (fn in efidx))
                else sktmap0
            )
            fhit = (None if ((not (mono is None)) or (not (fnent is None))) else xa_sb_get_val(fn, ft2))
            ptypes0 = (al_at(mono, 1) if (not (mono is None)) else (al_at(fnent, 1) if (not (fnent is None)) else ((None if (fhit is None) else xa_gtyp_norm_list(head(fhit), None)) if (ghit is None) else xa_gtyp_raw_list(rawps, sktmap, st0, None))))
            ptypes = xa_rest_fix_ptypes(fn, st0, ptypes0)
            ret = ((
                al_at(mono, 3)
                if al_truthy(al_at(mono, 2))
                else (
                    lambda fh:
                        (
                            lambda rb:
                                (None if (al_truthy(has_gen) and al_truthy(xa_typ_stypes_generic_p(rb, st0))) else rb)
                        )((None if (fh is None) else xa_gtyp_norm_base(tail(fh))))
                )(xa_sb_get_val(fn, ft2))
            ) if (not (mono is None)) else (al_at(fnent, 2) if (not (fnent is None)) else (xa_gtyp_raw_eval(rawret, sktmap, st0, None) if (not (rawret is None)) else (
                lambda rbase:
                    (None if (al_truthy(has_gen) and al_truthy(xa_typ_stypes_generic_p(rbase, st0))) else rbase)
            )((None if (fhit is None) else xa_gtyp_norm_base(tail(fhit)))))))
            mset = msets.get(fn)
            env0 = xa_gtyp_env_bind_params(params, ptypes, cons(None, None))
            state = xa_gtyp_make_state(fn, funs, ft2, st0, mset, grtbl, None, sktmap, wlim)
            dyn0 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(body, env0, ret, None), state, xa_gtyp_init_dyn(st0, wlim, w))
            dyn = xa_gtyp_eff_tp_drain(state, dyn0)
            return xa_gtyp_chk_defuns_idx(tail(names), funs, ft2, st0, has_gen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, (w if (wlim is None) else tail(dyn)))

# Single-pass index builder over `st0` keys collecting raw signatures, function type/effect params, `" ?user_std:"`,
# and whether any `struct:`/`data:` entries exist.
def xa_gtyp_index_all(keys, st0, gidx, tpidx, efidx, has_ustd, has_sd):
    if (keys is None):
        return [gidx, tpidx, efidx, has_ustd, has_sd]
    else:
        k = head(keys)
        n = al_len(k)
        if ((n >= 6) and al_truthy(string_eq_at(k, 0, " ?gfn:"))):
            return xa_gtyp_index_all(tail(keys), st0, map_put(gidx, al_sub(k, 6, n), st0.get(k)), tpidx, efidx, has_ustd, has_sd)
        elif ((n >= 8) and al_truthy(string_eq_at(k, 0, " ?gfntp:"))):
            return xa_gtyp_index_all(tail(keys), st0, gidx, map_put(tpidx, al_sub(k, 8, n), st0.get(k)), efidx, has_ustd, has_sd)
        elif ((n >= 9) and al_truthy(string_eq_at(k, 0, " ?gfneff:"))):
            return xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, map_put(efidx, al_sub(k, 9, n), st0.get(k)), has_ustd, has_sd)
        elif ((has_ustd is None) and (n >= 11) and al_truthy(string_eq_at(k, 0, " ?user_std:"))):
            return xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, True, has_sd)
        elif ((has_sd is None) and
            (((n >= 7) and al_truthy(string_eq_at(k, 0, "struct:"))) or
                ((n >= 5) and al_truthy(string_eq_at(k, 0, "data:"))))):
            return xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, has_ustd, True)
        else:
            return xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, has_ustd, has_sd)

# Precomputes evaluated monomorphic signatures `#(argc iptypes has-rawret iret has-compound all-nil-p)` for every
# non-generic, non-effect-poly function in `gidx` so call sites and body checks skip raw-type re-evaluation.
def xa_gtyp_build_mono(ks, gidx, tpidx, efidx, alltp, st0, acc):
    if (ks is None):
        return acc
    else:
        fn = head(ks)
        ghit = gidx.get(fn)
        rawps = head(ghit)
        rawret = tail(ghit)
        if ((al_truthy(tpidx) and (fn in tpidx)) or (al_truthy(efidx) and (fn in efidx))):
            return xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
        elif ((rawret is None) and al_truthy(xa_gtyp_all_nil_p(rawps))):
            return xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, map_put(acc, fn, [xa_list_len(rawps), rawps, None, None, None, True]))
        elif ((not (alltp is None)) and
            (not (head(xa_gtyp_fresh_tmap_loop([rawps, rawret], alltp, None, 0)) is None))):
            return xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
        else:
            iptypes = xa_gtyp_raw_list(rawps, None, st0, None)
            hasret = al_bool((not (rawret is None)))
            iret = (xa_gtyp_raw_eval(rawret, None, st0, None) if al_truthy(hasret) else None)
            bigret = (
                (
                    pairp(iret) and
                    al_bool((xa_gtyp_size_n([iret], None, 0, xa_gtyp_size_lim()) > xa_gtyp_size_lim()))
                )
                if al_truthy(hasret)
                else None
            )
            if al_truthy(bigret):
                return xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
            else:
                hasc = xa_gtyp_list_has_pair_p(iptypes)
                allnil = xa_gtyp_all_nil_p(iptypes)
                return xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, map_put(acc, fn, [xa_list_len(rawps), iptypes, hasret, iret, hasc, allnil]))

# Pre-normalizes `ft2` signatures not covered by `gidx` into `#(argc ptypes ret has-compound all-nil-p)`.
def xa_gtyp_build_ft2_norm(ks, ft2, gidx, has_gen, st0, acc):
    if (ks is None):
        return acc
    else:
        fn = head(ks)
        if (al_truthy(gidx) and (fn in gidx)):
            return xa_gtyp_build_ft2_norm(tail(ks), ft2, gidx, has_gen, st0, acc)
        else:
            fhit = ft2.get(fn)
            ptypes = xa_gtyp_norm_list(head(fhit), None)
            rbase = xa_gtyp_norm_base(tail(fhit))
            rt = (None if (al_truthy(has_gen) and al_truthy(xa_typ_stypes_generic_p(rbase, st0))) else rbase)
            hasc = xa_gtyp_list_has_pair_p(ptypes)
            allnil = xa_gtyp_all_nil_p(ptypes)
            return xa_gtyp_build_ft2_norm(tail(ks), ft2, gidx, has_gen, st0, map_put(acc, fn, [xa_list_len(ptypes), ptypes, rt, hasc, allnil]))

# Pre-indexes raw signatures once for this checker invocation, including cross-module signatures.
def xa_gtyp_index_raws(keys, st0, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        n = al_len(k)
        a1 = (
            xa_sb_put(al_sub(k, 6, n), st0.get(k), acc)
            if ((n >= 6) and al_truthy(string_eq_at(k, 0, " ?gfn:")))
            else acc
        )
        return xa_gtyp_index_raws(tail(keys), st0, a1)

# Runs postorder return inference and bottom-flag discovery before checking each definition.
# The sandbox keeps the original order of every charged inference, probe, and body check. A module with generics
# also records its mutation sets (for generic re-checks) and its nominal effect-claim table in `st0`.
def xa_gtyp_check_mod_lim(names, funs, tops, ft2, st0, msets, wlim):
    has_gen = xa_sb_has_p(" ?has_gen", st0)
    st1 = ({} if (st0 is None) else st0)
    keys = map_keys(st1)
    ix = xa_gtyp_index_all(keys, st1, {}, {}, {}, None, None)
    gidx0 = nth(0, ix)
    tpidx0 = nth(1, ix)
    efidx0 = nth(2, ix)
    has_ustd = nth(3, ix)
    has_sd = nth(4, ix)
    gidx = (gidx0 if (al_truthy(has_gen) and (al_len(gidx0) > 0)) else None)
    tpidx = (tpidx0 if (al_truthy(has_gen) and (al_len(tpidx0) > 0)) else None)
    efidx = (efidx0 if (al_truthy(has_gen) and (al_len(efidx0) > 0)) else None)
    alltp = (None if (gidx is None) else xa_sb_get_val(" ?all_tparams", st1))
    midx = (
        None
        if (gidx is None)
        else xa_gtyp_build_mono(map_keys(gidx), gidx, tpidx, efidx, alltp, st1, {})
    )
    fnidx = (None if (ft2 is None) else xa_gtyp_build_ft2_norm(map_keys(ft2), ft2, gidx, has_gen, st1, {}))
    st0a = map_put(map_put(map_put(map_put(map_put(map_put(map_put(st1, " ?gfn-index", gidx), " ?gfntp-index", tpidx), " ?gfneff-index", efidx), " ?gfn-mono", midx), " ?ft2-norm", fnidx), " ?has-user-std", has_ustd), " ?has-struct-data", has_sd)
    st0b = (
        xa_gtyp_with_claim_noms(keys, xa_gtyp_with_tvar_noms(keys, map_put(st0a, " ?gtyp-msets", msets)))
        if al_truthy(has_gen)
        else st0a
    )
    evtbl = (xa_gtyp_effvar_tbl(keys, st0b) if al_truthy(has_gen) else None)
    st0_2 = (st0b if (evtbl is None) else map_put(st0b, " ?effcov", evtbl))
    eligible = xa_gtyp_infer_names(names, funs, st0_2, has_gen, None)
    c1 = (xa_gtyp_flag_cands(names, funs, st0_2, None, True, None) if al_truthy(has_gen) else None)
    f1 = (
        cons(None, 1)
        if (c1 is None)
        else xa_gtyp_flags_fix(c1, funs, ft2, st0_2, msets, xa_gtyp_flags_seed(c1, None), 0, wlim, 1)
    )
    r3 = (
        f1
        if (eligible is None)
        else xa_gtyp_infer_mod(names, eligible, funs, ft2, st0_2, has_gen, msets, wlim, f1)
    )
    gr3 = head(r3)
    w3 = xa_gtyp_chk_defuns(names, funs, ft2, st0_2, has_gen, msets, gr3, wlim, tail(r3))
    if (tops is None):
        return True
    else:
        tmset = xa_typ_scan_mset_loop(tops, None)
        tstate = xa_gtyp_make_state("<top>", funs, ft2, st0_2, tmset, gr3, None, None, wlim)
        tdyn = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tops, cons(None, None), None, None), tstate, xa_gtyp_init_dyn(st0_2, wlim, w3))
        _dr = xa_gtyp_eff_tp_drain(tstate, tdyn)
        return True

# Inference keeps the postorder of the full dependency graph, even through non-inferred definitions. Fixpoint rounds
# re-infer only stale functions (see `xa-gtyp-infer-round`) except under a sandbox work budget, whose clock must
# charge every body, or when two definitions share a case-folded name (the case-insensitive edges could then miss a
# read entry).
def xa_gtyp_infer_mod(names, eligible, funs, ft2, st0, has_gen, msets, wlim, f1):
    nset = xa_gtyp_name_set(names, {})
    nsym = xa_gtyp_name_sym_set(names, nset, {})
    nn = al_len(names)
    cg = xa_gtyp_call_graph(names, nset, nsym, funs, {}, None)
    deps = head(cg)
    selfs = tail(cg)
    full = (al_bool((not (wlim is None))) or al_bool((not al_num_eq(al_len(nset), nn))))
    active = (None if al_eq(al_len(eligible), nn) else xa_gtyp_name_set_exact(eligible, {}))
    inames = xa_gtyp_topo_loop(names, None, deps, {}, active, None)
    r1 = xa_gtyp_infer_round(inames, funs, ft2, st0, has_gen, msets, selfs, head(f1), wlim, tail(f1), None, True, deps, 0, {}, {})
    gr1 = nth(0, r1)
    ch1 = nth(2, r1)
    r2 = (
        cons(gr1, nth(1, r1))
        if ((gr1 is None) or ((wlim is None) and (ch1 is None)))
        else xa_gtyp_infer_fix(inames, funs, ft2, st0, has_gen, msets, selfs, gr1, wlim, nth(1, r1), 4, names, deps, ch1, full, nth(3, r1), nth(4, r1), nth(5, r1))
    )
    gr2 = head(r2)
    c2 = (
        xa_gtyp_flag_cands(eligible, funs, st0, gr2, None, None)
        if (al_truthy(has_gen) and al_truthy(gr2))
        else None
    )
    if (c2 is None):
        return r2
    else:
        f2 = xa_gtyp_flags_fix(c2, funs, ft2, st0, msets, xa_gtyp_flags_seed(c2, gr2), 0, wlim, tail(r2))
        r3a = xa_gtyp_infer_round(inames, funs, ft2, st0, has_gen, msets, selfs, head(f2), wlim, tail(f2), None, True, deps, 0, {}, {})
        if (nth(2, r3a) is None):
            return cons(nth(0, r3a), nth(1, r3a))
        else:
            return xa_gtyp_infer_fix(inames, funs, ft2, st0, has_gen, msets, selfs, nth(0, r3a), wlim, nth(1, r3a), 4, names, deps, nth(2, r3a), full, nth(3, r3a), nth(4, r3a), nth(5, r3a))

# `pmap-vec` worker entry checking gradual types on one slice of functions (`t` or `nil`, trapping on first error).
def xa_typ_chk_chunk_worker(task):
    return xa_typ_chk_defuns(al_at(task, 0), al_at(task, 1), al_at(task, 2), al_at(task, 3), al_at(task, 4))

# Builds chunk task vector for parallel `xa-typ-chk-defuns-par`.
def xa_typ_chk_mk_tasks(chunks, funs, ftypes, stypes, msets, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_typ_chk_mk_tasks(tail(chunks), funs, ftypes, stypes, msets, cons([head(chunks), funs, ftypes, stypes, msets], acc))

# Verifies every worker chunk in `res-vec` returned non-nil.
def xa_typ_chk_all_ok_p(rv, i, n):
    if (i >= n):
        return True
    elif (al_at(rv, i) is None):
        return None
    else:
        return xa_typ_chk_all_ok_p(rv, al_wrap((i + 1)), n)

# Runs gradual typechecking over `names`, parallelizing via `pmap-vec` only for large non-sandbox modules (>=1024 defs).
def xa_typ_chk_defuns_par(names, funs, ftypes, stypes, msets, sb):
    n = xa_list_len(names)
    if ((sb is None) and (n >= 1024)):
        nw = 8
        chunks = xa_o2_split_names_loop(names, nw, al_wrap((n // nw)), (n % nw), None)
        tasks = xa_typ_chk_mk_tasks(chunks, funs, ftypes, stypes, msets, None)
        rv = pmap_vec(xa_typ_chk_chunk_worker, tasks)
        return xa_typ_chk_all_ok_p(rv, 0, al_len(rv))
    else:
        return xa_typ_chk_defuns(names, funs, ftypes, stypes, msets)

# Runs non-generic gradual bidirectional typechecking over all module functions against their declared signatures.
def xa_typ_chk_defuns(names, funs, ftypes, stypes, msets):
    if (names is None):
        return True
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        params = nth(2, frec)
        body = nth(3, frec)
        if (body is None):
            return xa_typ_chk_defuns(tail(names), funs, ftypes, stypes, msets)
        else:
            fhit = xa_sb_get_val(fn, ftypes)
            ptypes = (None if (fhit is None) else head(fhit))
            ret = (0 if (fhit is None) else tail(fhit))
            mset = msets.get(fn)
            env0 = xa_typ_env_bind_params(params, ptypes, None)
            state = [fn, ftypes, stypes, mset, None, funs]
            if al_truthy(xa_typ_chk_loop(xa_typ_chk_push_seq(body, env0, ret, None), state)):
                return xa_typ_chk_defuns(tail(names), funs, ftypes, stypes, msets)
            else:
                return None

# Tests whether `stypes` holds no real type/generic/struct/data metadata, ignoring the soft `" ?has_ho"` /
# `" ?has_ho_strong"` pre-scan flags and the `" ?rest_none"` marker `xa-rstl-lower-cmod` leaves on a module
# without `&rest`.
def xa_typ_st_has_only_ho_p(st):
    return (
        al_bool((st is None)) or
        (
            mapp(st) and
            al_equal(al_len(st), ((1 if (" ?has_ho" in st) else 0) + ((1 if (" ?has_ho_strong" in st) else 0) + (1 if (" ?rest_none" in st) else 0))))
        )
    )

# Fast-path check testing whether both `ftypes` and `stypes` have no type/generic metadata (ignoring HO pre-scan flags).
def xa_typ_table_empty_p(tt):
    return (
        True
        if (tt is None)
        else (xa_typ_st_has_only_ho_p(head(tail(tt))) if (head(tt) is None) else None)
    )

# Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
def xa_parse_uint_str(s, idx, acc):
    if (idx >= al_len(s)):
        return acc
    else:
        c = (char_code(al_sub(s, idx, (idx + 1))) - 48)
        if ((c >= 0) and (c <= 9)):
            return xa_parse_uint_str(s, (idx + 1), ((acc * 10) + c))
        else:
            return acc

# Builds a shadow-proof `__xa_b_*` boolean predicate AST validating non-nullable runtime value `vsym` against `pt`
# (matching `defun` guards on 61-bit fixnum `i64`, `pvec` invariants, plain subtag-104 tuples/boxed structs/ADTs, and raw `f64`/`i64` structs).
def xa_inline_type_guard_base(vsym, pt, st0):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return None
    elif al_truthy(xa_norm_or_desc_p(pt)):
        return xa_inline_or_guard(tail(pt), vsym, st0, None)
    elif al_equal(pt, 1):
        return [
            sym("and"),
            [sym("__xa_b_numberp"), vsym],
            [sym("__xa_b_not"), [sym("__xa_b_f64p"), vsym]],
            [sym("__xa_b_>="), vsym, -1152921504606846976],
            [sym("__xa_b_<="), vsym, 1152921504606846975]
        ]
    elif al_equal(pt, "f64"):
        return [sym("__xa_b_f64p"), vsym]
    elif al_equal(pt, "int"):
        return [sym("and"), [sym("__xa_b_numberp"), vsym], [sym("__xa_b_not"), [sym("__xa_b_f64p"), vsym]]]
    elif al_equal(pt, "num"):
        return [sym("or"), [sym("__xa_b_numberp"), vsym], [sym("__xa_b_f64p"), vsym]]
    elif al_equal(pt, "str"):
        return [sym("__xa_b_stringp"), vsym]
    elif al_equal(pt, "sym"):
        return [sym("__xa_b_symbolp"), vsym]
    elif al_equal(pt, "pair"):
        return [sym("__xa_b_pairp"), vsym]
    elif al_equal(pt, "fn"):
        return [sym("__xa_b_functionp"), vsym]
    elif al_equal(pt, "list"):
        return [sym("or"), [sym("__xa_b_null"), vsym], [sym("__xa_b_pairp"), vsym]]
    elif al_equal(pt, "vec"):
        return [sym("__xa_b_vecp"), vsym]
    elif al_equal(pt, "map"):
        return [sym("__xa_b_mapp"), vsym]
    elif al_equal(pt, "slice"):
        return [sym("__xa_b_slicep"), vsym]
    elif al_equal(pt, "strbuf"):
        return [sym("__xa_b_strbufp"), vsym]
    elif al_equal(pt, "pid"):
        return [sym("__xa_b_pidp"), vsym]
    elif al_equal(pt, "future"):
        return [sym("__xa_b_futurep"), vsym]
    elif al_equal(pt, "i64-vec"):
        return [sym("__xa_b_i64-vecp"), vsym]
    elif al_equal(pt, "f64-vec"):
        return [sym("__xa_b_f64-vecp"), vsym]
    elif al_equal(pt, "f32-vec"):
        return [sym("__xa_b_f32-vecp"), vsym]
    elif al_equal(pt, "i32-vec"):
        return [sym("__xa_b_i32-vecp"), vsym]
    elif al_equal(pt, "u8-vec"):
        return [sym("__xa_b_u8-vecp"), vsym]
    elif al_equal(pt, "pvec"):
        return [
            sym("and"),
            [sym("__xa_plain_vec_p"), vsym],
            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], 5],
            [sym("__xa_b_symbolp"), [sym("__xa_b_vec-ref"), vsym, 0]],
            [sym("__xa_b_equal"), [sym("__xa_b_str"), [sym("__xa_b_vec-ref"), vsym, 0]], "__pvec"],
            [
                sym("let"),
                [
                    [sym("__xa_pv_c"), [sym("__xa_b_vec-ref"), vsym, 1]],
                    [sym("__xa_pv_s"), [sym("__xa_b_vec-ref"), vsym, 2]],
                    [sym("__xa_pv_r"), [sym("__xa_b_vec-ref"), vsym, 3]],
                    [sym("__xa_pv_t"), [sym("__xa_b_vec-ref"), vsym, 4]]
                ],
                [
                    sym("and"),
                    [sym("__xa_b_numberp"), sym("__xa_pv_c")],
                    [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_pv_c")]],
                    [sym("__xa_b_>="), sym("__xa_pv_c"), 0],
                    [sym("__xa_b_<="), sym("__xa_pv_c"), 1152921504606846975],
                    [sym("__xa_b_numberp"), sym("__xa_pv_s")],
                    [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_pv_s")]],
                    [sym("__xa_b_>="), sym("__xa_pv_s"), 5],
                    [sym("__xa_b_<="), sym("__xa_pv_s"), 60],
                    [sym("__xa_b_fx="), [sym("__xa_b_fxmod"), sym("__xa_pv_s"), 5], 0],
                    [sym("__xa_plain_vec_p"), sym("__xa_pv_t")],
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__xa_pv_t")], 32],
                    [
                        sym("or"),
                        [sym("__xa_b_null"), sym("__xa_pv_r")],
                        [
                            sym("and"),
                            [sym("__xa_plain_vec_p"), sym("__xa_pv_r")],
                            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__xa_pv_r")], 32]
                        ]
                    ]
                ]
            ]
        ]
    elif al_truthy(xa_typ_is_vecn_p(pt)):
        k = xa_typ_vecn_kind(pt)
        n = xa_typ_vecn_len(pt)
        if al_equal(k, "vec"):
            return [sym("and"), [sym("__xa_plain_vec_p"), vsym], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], n]]
        elif al_equal(k, "f64-vec"):
            return [
                sym("and"),
                [sym("__xa_b_f64-vecp"), vsym],
                [sym("__xa_b_fx="), [sym("__xa_b_f64-vec-len"), vsym], n]
            ]
        elif al_equal(k, "i64-vec"):
            return [
                sym("and"),
                [sym("__xa_b_i64-vecp"), vsym],
                [sym("__xa_b_fx="), [sym("__xa_b_i64-vec-len"), vsym], n]
            ]
        elif al_equal(k, "f32-vec"):
            return [
                sym("and"),
                [sym("__xa_b_f32-vecp"), vsym],
                [sym("__xa_b_fx="), [sym("__xa_b_f32-vec-len"), vsym], n]
            ]
        elif al_equal(k, "i32-vec"):
            return [
                sym("and"),
                [sym("__xa_b_i32-vecp"), vsym],
                [sym("__xa_b_fx="), [sym("__xa_b_i32-vec-len"), vsym], n]
            ]
        else:
            return [
                sym("and"),
                [sym("__xa_b_u8-vecp"), vsym],
                [sym("__xa_b_fx="), [sym("__xa_b_u8-vec-len"), vsym], n]
            ]
    elif al_truthy(xa_typ_is_tup_p(pt)):
        n = xa_parse_uint_str(al_sub(pt, 4, al_len(pt)), 0, 0)
        return [sym("and"), [sym("__xa_plain_vec_p"), vsym], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], n]]
    elif (stringp(pt) and al_truthy(xa_typ_is_struct_p(pt)) and (not (st0 is None))):
        srec = xa_sb_get_val(pt, st0)
        if (srec is None):
            return None
        elif (numberp(head(srec)) and (head(srec) >= 0)):
            sn = al_sub(pt, 7, al_len(pt))
            tsym = string_to_symbol(("__struct_" + sn))
            tm = xa_sb_get_val((" ?typmeta:" + sn), st0)
            ntp = (0 if (tm is None) else nth(0, tm))
            isf64 = (xa_typ_all_f64_fields_p(tail(srec)) if al_equal(ntp, 0) else None)
            isi64 = (
                None
                if al_truthy(isf64)
                else (xa_typ_all_i64_fields_p(tail(srec)) if al_equal(ntp, 0) else None)
            )
            if al_truthy(isf64):
                return [sym("__xa_raw_f64_struct_p"), vsym, head(srec), [sym("quote"), tsym]]
            elif al_truthy(isi64):
                return [sym("__xa_raw_i64_struct_p"), vsym, head(srec), [sym("quote"), tsym]]
            else:
                return [
                    sym("and"),
                    [sym("__xa_plain_vec_p"), vsym],
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (head(srec) + 1)],
                    [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vsym, 0], [sym("quote"), tsym]]
                ]
        elif (numberp(head(srec)) and al_equal(head(srec), -1) and pairp(tail(srec))):
            drec = tail(srec)
            base = head(drec)
            nvars = xa_list_len(nth(1, drec))
            return [
                sym("and"),
                [sym("__xa_plain_vec_p"), vsym],
                [sym("__xa_b_>="), [sym("__xa_b_vec-len"), vsym], 1],
                [
                    sym("let"),
                    [[sym("__xa_adt_t"), [sym("__xa_b_vec-ref"), vsym, 0]]],
                    [
                        sym("and"),
                        [sym("__xa_b_numberp"), sym("__xa_adt_t")],
                        [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_adt_t")]],
                        [sym("__xa_b_>="), sym("__xa_adt_t"), base],
                        [sym("__xa_b_<"), sym("__xa_adt_t"), (base + nvars)]
                    ]
                ]
            ]
        else:
            return None
    else:
        return None

# Builds a shadow-proof `__xa_b_*` boolean predicate AST validating runtime value `vsym` against normalized type `pt`
# (including nullable `"opt:..."` / `(opt . union)` wrappers and closed unions without direct self-recursion).
def xa_inline_type_guard_core(vsym, pt, st0):
    if (stringp(pt) and al_truthy(xa_typ_is_opt_p(pt))):
        ig = xa_inline_type_guard_base(vsym, xa_typ_opt_inner(pt), st0)
        if (ig is None):
            return None
        else:
            return [sym("or"), [sym("__xa_b_null"), vsym], ig]
    elif (pairp(pt) and al_eq(head(pt), sym("opt"))):
        ig = xa_inline_type_guard_base(vsym, tail(pt), st0)
        if (ig is None):
            return None
        else:
            return [sym("or"), [sym("__xa_b_null"), vsym], ig]
    else:
        return xa_inline_type_guard_base(vsym, pt, st0)

# Builds the `(or <m1-guard> <m2-guard> ...)` runtime check of a closed union, or `nil` when any member
# is unguardable (an unguardable member makes the whole union unconstrained).
def xa_inline_or_guard(ms, vsym, st0, acc):
    if (ms is None):
        if (acc is None):
            return None
        else:
            return cons(sym("or"), reverse(acc))
    else:
        g = xa_inline_type_guard_core(vsym, head(ms), st0)
        if (g is None):
            return None
        else:
            return xa_inline_or_guard(tail(ms), vsym, st0, cons(g, acc))

# Normalizes a raw surface type inside a `lambda` parameter or return annotation for runtime guard emission
# (passing `isstypes = t` for `st0` and treating function type parameters in `tpset` as erased `0`).
def xa_inline_norm_lam_type(rawt, st0, tpset):
    return xa_norm_type_in(rawt, st0, True, tpset, True)

# Builds a guard statement `(if <pred> nil (__xa_b_error msg))` for `vsym` against `rawt`, or `nil` if unconstrained.
def xa_inline_type_guard_stmt(vsym, rawt, msg, st0, tpset):
    pt = xa_inline_norm_lam_type(rawt, st0, tpset)
    pred = xa_inline_type_guard_core(vsym, pt, st0)
    if (pred is None):
        return None
    else:
        return [sym("if"), pred, None, [sym("__xa_b_error"), msg]]

# Collects inline runtime parameter guard statements for all typed parameters `(x T)` of a `lambda`.
def xa_wrap_lam_param_guards(rawps, st0, tpset, acc):
    if (rawps is None):
        return reverse(acc)
    else:
        p = head(rawps)
        if (pairp(p) and pairp(tail(p))):
            psym = head(p)
            rawt = nth(1, p)
            g = xa_inline_type_guard_stmt(psym, rawt, ("Type error: lambda parameter " + (str(psym) + " failed runtime type check")), st0, tpset)
            return xa_wrap_lam_param_guards(tail(rawps), st0, tpset, (acc if (g is None) else cons(g, acc)))
        else:
            return xa_wrap_lam_param_guards(tail(rawps), st0, tpset, acc)

# Collects temporary symbols and inline runtime return guard statements for `(values T1 ... TN)` lambda return types.
def xa_wrap_lam_mv_ret_loop(ts, idx, st0, tpset, syms, guards):
    if (ts is None):
        return cons(reverse(syms), reverse(guards))
    else:
        vs = string_to_symbol(("__xa_lr" + str(idx)))
        g = xa_inline_type_guard_stmt(vs, head(ts), ("Type error: lambda return slot " + (str(idx) + " failed runtime type check")), st0, tpset)
        return xa_wrap_lam_mv_ret_loop(tail(ts), (idx + 1), st0, tpset, cons(vs, syms), (guards if (g is None) else cons(g, guards)))

# Maps a normalized single-value lambda return type `pt` to its O(1)-stack `rt_tail_guard` AIR kind
# (`"any"` for unconstrained/bool/type-param, scalar/built-in kind string, or `nil` for composite guards).
def xa_lam_rt_tail_guard_kind(pt):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return "any"
    elif al_equal(pt, 1):
        return "fix"
    elif al_equal(pt, "str"):
        return "string"
    elif al_equal(pt, "sym"):
        return "symbol"
    elif al_equal(pt, "fn"):
        return "closure"
    elif (stringp(pt) and
        al_truthy(xa_str_in(
            pt,
            "f64",
            "pair",
            "list",
            "vec",
            "map",
            "slice",
            "pid",
            "future",
            "i64-vec",
            "f64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec"
        ))):
        return pt
    else:
        return None

# Wraps a single-value (or 1-slot `(values T)`) lambda return, selecting O(1)-stack AIR `rt_tail_guard`
# via `(cons gk body)` for `any`/bool/type-param/scalar/built-in types and an inline guard for composite types.
def xa_wrap_lam_single_ret_guard(body, rawt, st0, tpset):
    pt = xa_inline_norm_lam_type(rawt, st0, tpset)
    tgk = xa_lam_rt_tail_guard_kind(pt)
    if (not (tgk is None)):
        return cons(tgk, body)
    else:
        pred = xa_inline_type_guard_core(sym("__xa_lr"), pt, st0)
        if (pred is None):
            return cons("any", body)
        else:
            return cons(
                None,
                [
                    [
                        sym("let"),
                        [[sym("__xa_lr"), xa_mac_mk_progn(body)]],
                        [sym("if"), pred, sym("__xa_lr"), [sym("__xa_b_error"), "Runtime type error\n"]]
                    ]
                ]
            )

# Wraps a stripped `lambda` body with return-guard metadata (`(cons tail-gk body)`): single-value and
# 1-slot `(values T)` scalar/any/bool returns use O(1)-stack `rt_tail_guard`; composite single returns and
# guarded 2+-slot `(values ...)` use inline guards; unguarded 2+-slot `(values ...)` stays unwrapped for TCO.
def xa_wrap_lam_ret_guard(body, hasret, rawret, st0, tpset):
    if ((hasret is None) or (body is None)):
        return cons(None, body)
    elif (pairp(rawret) and
        symbolp(head(rawret)) and
        al_equal(string_downcase(str(head(rawret))), "values") and
        pairp(tail(rawret))):
        slots = tail(rawret)
        if (tail(slots) is None):
            return xa_wrap_lam_single_ret_guard(body, head(slots), st0, tpset)
        else:
            mvr = xa_wrap_lam_mv_ret_loop(slots, 0, st0, tpset, None, None)
            syms = head(mvr)
            guards = tail(mvr)
            if (guards is None):
                return cons(None, body)
            else:
                return cons(
                    None,
                    [
                        cons(
                            sym("mv-let"),
                            cons(syms, cons(xa_mac_mk_progn(body), xa_append_fast(guards, [cons(sym("values"), syms)])))
                        )
                    ]
                )
    else:
        return xa_wrap_lam_single_ret_guard(body, rawret, st0, tpset)

# Explicit-stack list walker helper for `xa-strip-la-eval` removing post-typecheck let/bind/lambda annotations.
def xa_strip_la_list(xs, kstk, st0, tpset):
    if (xs is None):
        return xa_strip_la_cont(None, kstk, st0, tpset)
    else:
        return xa_strip_la_eval(head(xs), cons([0, None, tail(xs)], kstk), st0, tpset)

# Explicit-stack `case` clause walker helper for `xa-strip-la-eval`.
def xa_strip_la_clauses(cls, kstk, st0, tpset):
    if (cls is None):
        return xa_strip_la_cont(None, kstk, st0, tpset)
    else:
        cl0 = head(cls)
        return xa_strip_la_list(tail(cl0), cons([4, None, tail(cls), head(cl0)], kstk), st0, tpset)

# Strips 3-arg `(__xa_uniq ...)` wrappers, typed `mv-let` binders, and typed `lambda` headers after type checking,
# injecting shadow-proof `__xa_b_*` runtime parameter/return guards on typed lambdas.
def xa_strip_la_eval(expr, kstk, st0, tpset):
    if (pairp(expr) is None):
        return xa_strip_la_cont(expr, kstk, st0, tpset)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_strip_la_list(expr, kstk, st0, tpset)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_strip_la_cont(expr, kstk, st0, tpset)
            elif al_equal(hn, "__xa_uniq"):
                if (pairp(tail(args)) is None):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                elif (head(args) is None):
                    return xa_strip_la_eval(nth(1, args), kstk, st0, tpset)
                else:
                    return xa_strip_la_eval(nth(1, args), cons([5, hd, head(args)], kstk), st0, tpset)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                bnds = head(args)
                body = tail(args)
                if (bnds is None):
                    return xa_strip_la_list(body, cons([1, [hd, None]], kstk), st0, tpset)
                else:
                    b0 = head(bnds)
                    return xa_strip_la_eval(nth(1, b0), cons([2, hd, None, tail(bnds), body, head(b0)], kstk), st0, tpset)
            elif al_equal(hn, "cond"):
                if (args is None):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                else:
                    return xa_strip_la_list(head(args), cons([3, None, tail(args)], cons([1, [hd]], kstk)), st0, tpset)
            elif al_equal(hn, "case"):
                if (pairp(args) is None):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                else:
                    return xa_strip_la_eval(head(args), cons([6, hd, tail(args)], kstk), st0, tpset)
            elif al_equal(hn, "mv-let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                else:
                    vnames = xa_pure_param_names(head(args), None)
                    return xa_strip_la_eval(nth(1, args), cons([7, hd, vnames, tail(tail(args))], kstk), st0, tpset)
            elif al_equal(hn, "lambda"):
                if (pairp(args) is None):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                else:
                    lh = xa_parse_lambda_hdr(args)
                    rawps = nth(0, lh)
                    pnames = nth(1, lh)
                    hasret = nth(2, lh)
                    rawret = nth(3, lh)
                    lbody = nth(4, lh)
                    return xa_strip_la_list(lbody, cons([8, hd, rawps, pnames, hasret, rawret], kstk), st0, tpset)
            elif al_equal(hn, "__xa_setq"):
                if (pairp(tail(args)) is None):
                    return xa_strip_la_cont(expr, kstk, st0, tpset)
                else:
                    return xa_strip_la_eval(nth(1, args), cons([5, hd, head(args)], kstk), st0, tpset)
            else:
                return xa_strip_la_list(args, cons([1, [hd]], kstk), st0, tpset)

# Continuation step rebuilding rewritten AST forms (including guarded stripped lambdas) for `xa-strip-la-eval`.
def xa_strip_la_cont(val, kstk, st0, tpset):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            else:
                return xa_strip_la_eval(head(todo), cons([0, ndone, tail(todo)], rem), st0, tpset)
        elif al_equal(kind, 1):
            return xa_strip_la_cont(xa_append_fast(nth(1, fr), val), rem, st0, tpset)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            ndone = cons([nth(5, fr), val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_strip_la_list(body, cons([1, [hd, reverse(ndone)]], rem), st0, tpset)
            else:
                bn = head(btodo)
                return xa_strip_la_eval(nth(1, bn), cons([2, hd, ndone, tail(btodo), body, head(bn)], rem), st0, tpset)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            else:
                return xa_strip_la_list(head(todo), cons([3, ndone, tail(todo)], rem), st0, tpset)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            else:
                nxt = head(todo)
                return xa_strip_la_list(tail(nxt), cons([4, ndone, tail(todo), head(nxt)], rem), st0, tpset)
        elif al_equal(kind, 5):
            return xa_strip_la_cont([nth(1, fr), nth(2, fr), val], rem, st0, tpset)
        elif al_equal(kind, 6):
            return xa_strip_la_clauses(nth(2, fr), cons([1, [nth(1, fr), val]], rem), st0, tpset)
        elif al_equal(kind, 7):
            return xa_strip_la_list(nth(3, fr), cons([1, [nth(1, fr), nth(2, fr), val]], rem), st0, tpset)
        else:
            hd = nth(1, fr)
            rawps = nth(2, fr)
            pnames = nth(3, fr)
            hasret = nth(4, fr)
            rawret = nth(5, fr)
            rg = xa_wrap_lam_ret_guard(val, hasret, rawret, st0, tpset)
            retgk = head(rg)
            b1 = tail(rg)
            pgs = xa_wrap_lam_param_guards(rawps, st0, tpset, None)
            b2 = (b1 if (pgs is None) else xa_append_fast(pgs, b1))
            b3 = (b2 if (retgk is None) else cons([sym("__xa_lam_ret"), retgk], b2))
            return xa_strip_la_cont(cons(hd, cons(pnames, b3)), rem, st0, tpset)

# Read-only mirror of an AST rewriter's traversal: walks the current item list `xs` of `kind` (0: expressions,
# 1: checked `let` bindings, 2: `cond` clauses, 3: `case` clauses, 4: a `case` scrutinee then its clauses) and the
# suspended `(kind . items)` frames in `stk`, dispatching heads as `xa-strip-la-eval` (mode 0) or
# `xa-ta-rw-expr-eval` (mode 1) does: returns t when the rewrite could rebuild a node differently (a form it rewrites,
# a shape it normalizes, or a malformed list it rejects).
def xa_rw_need_loop(kind, xs, stk, mode):
    if (xs is None):
        if (stk is None):
            return None
        else:
            fr = head(stk)
            return xa_rw_need_loop(head(fr), tail(fr), tail(stk), mode)
    elif (pairp(xs) is None):
        return True
    else:
        x = head(xs)
        rest = tail(xs)
        if al_equal(kind, 1):
            return xa_rw_need_step(head(tail(x)), 1, rest, stk, mode)
        elif al_equal(kind, 2):
            if (x is None):
                return xa_rw_need_loop(2, rest, stk, mode)
            elif pairp(x):
                return xa_rw_need_loop(0, x, xa_rw_need_push(2, rest, stk), mode)
            else:
                return True
        elif al_equal(kind, 3):
            if pairp(x):
                return xa_rw_need_loop(0, tail(x), xa_rw_need_push(3, rest, stk), mode)
            else:
                return True
        elif al_equal(kind, 4):
            return xa_rw_need_step(x, 3, rest, stk, mode)
        else:
            return xa_rw_need_step(x, 0, rest, stk, mode)

# Suspends the remaining items `rest` of `kind` on `stk` (an exhausted list needs no frame).
def xa_rw_need_push(kind, rest, stk):
    if (rest is None):
        return stk
    else:
        return cons(cons(kind, rest), stk)

# Examines one expression `x` for `xa-rw-need-loop`, then resumes with the remaining items `rest` of `kind`.
def xa_rw_need_step(x, kind, rest, stk, mode):
    if (pairp(x) is None):
        return xa_rw_need_loop(kind, rest, stk, mode)
    elif al_equal(mode, 0):
        return xa_strip_la_need_expr(x, kind, rest, stk)
    else:
        return xa_ta_rw_need_expr(x, kind, rest, stk)

# Compound-expression step of `xa-rw-need-loop` mode 0, dispatching on the head exactly as `xa-strip-la-eval` does
# (symbols are interned case-folded, so `case` keys match its name comparisons).
def xa_strip_la_need_expr(x, kind, rest, stk):
    hd = head(x)
    args = tail(x)
    if (symbolp(hd) is None):
        return xa_rw_need_loop(0, x, xa_rw_need_push(kind, rest, stk), 0)
    else:
        __xar_case_k = hd
        if al_equal(__xar_case_k, sym("quote")):
            return xa_rw_need_loop(kind, rest, stk, 0)
        elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
            if (pairp(args) and al_truthy(xa_mod_bnds_pair_list_p(head(args)))):
                return xa_rw_need_loop(1, head(args), xa_rw_need_push(0, tail(args), xa_rw_need_push(kind, rest, stk)), 0)
            else:
                return True
        elif al_equal(__xar_case_k, sym("cond")):
            if (args is None):
                return xa_rw_need_loop(kind, rest, stk, 0)
            else:
                return xa_rw_need_loop(2, args, xa_rw_need_push(kind, rest, stk), 0)
        elif al_equal(__xar_case_k, sym("case")):
            if pairp(args):
                return xa_rw_need_loop(4, args, xa_rw_need_push(kind, rest, stk), 0)
            else:
                return xa_rw_need_loop(kind, rest, stk, 0)
        elif al_equal(__xar_case_k, sym("mv-let")):
            if (pairp(args) and pairp(tail(args))):
                return True
            else:
                return xa_rw_need_loop(kind, rest, stk, 0)
        elif al_equal(__xar_case_k, sym("lambda")):
            if pairp(args):
                return True
            else:
                return xa_rw_need_loop(kind, rest, stk, 0)
        else:
            hn = str(hd)
            if al_equal(hn, "__xa_vec_lit"):
                return xa_rw_need_loop(kind, rest, stk, 0)
            elif (al_equal(hn, "__xa_uniq") or al_equal(hn, "__xa_setq")):
                if pairp(tail(args)):
                    return True
                else:
                    return xa_rw_need_loop(kind, rest, stk, 0)
            else:
                return xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 0)

# Applies `xa-strip-la-list` across all module `defun` bodies so downstream `-O2` and codegen see clean guarded ASTs;
# a 4-slot record whose body stripping would rebuild unchanged (`xa-rw-need-loop` mode 0) is kept as is.
def xa_strip_la_defuns(names, funs, st0):
    if (names is None):
        return funs
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if ((frec is None) or
            (nth(3, frec) is None) or
            ((tail(tail(tail(tail(frec)))) is None) and (xa_rw_need_loop(0, nth(3, frec), None, 0) is None))):
            return xa_strip_la_defuns(tail(names), funs, st0)
        else:
            fntps = (None if (st0 is None) else xa_sb_get_val((" ?gfntp:" + fn), st0))
            tpset = (None if (fntps is None) else xa_str_list_to_avl(fntps, None))
            nbody = xa_strip_la_list(nth(3, frec), None, st0, tpset)
            nrec = [nth(0, frec), nth(1, frec), nth(2, frec), nbody]
            return xa_strip_la_defuns(tail(names), xa_sb_put(fn, nrec, funs), st0)

# Strips typed-let/bind/lambda annotation wrappers from `mod` when `" ?has_let_ann"` is set, emitting lambda runtime guards.
def xa_strip_let_ann_mod(mod):
    tt = xa_cmod_typtbl(mod)
    st = (None if (tt is None) else head(tail(tt)))
    if ((st is None) or (xa_sb_get_val(" ?has_let_ann", st) is None)):
        return mod
    else:
        names = (
            xa_sb_get_val(" ?let_ann_fns", st)
            if al_truthy(xa_sb_has_p(" ?let_ann_fns", st))
            else xa_cmod_xcmfunord(mod)
        )
        nfuns = xa_strip_la_defuns(names, xa_cmod_xcmfuns(mod), st)
        ntops = (
            lambda ts:
                (
                    ts
                    if ((ts is None) or (xa_rw_need_loop(0, ts, None, 0) is None))
                    else xa_strip_la_list(ts, None, st, None)
                )
        )(xa_cmod_xcmtops(mod))
        v = tail(tail(tail(mod)))
        mod1 = xa_cmod_with_v(mod, map_put(map_put(v, 0, nfuns), 4, ntops))
        nst = xa_sb_put(
            " ?has_let_ann",
            None,
            (map_del(st, " ?let_ann_fns") if al_truthy(xa_sb_has_p(" ?let_ann_fns", st)) else st)
        )
        return xa_cmod_set_typtbl(mod1, [head(tt), nst])

# Explicit-stack validator enforcing `--strict-types` on one raw type expression: rejects explicit `any` and
# bare unparameterized containers (`vec`, `list`, `map`, `pair`, `pvec`, `fn`, `future`, `tuple`, generic user types).
def xa_strict_check_raw_type_loop(stk, st0, ctx, what):
    if (stk is None):
        return True
    else:
        t0 = head(stk)
        rem = tail(stk)
        if (t0 is None):
            return xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        elif (not (xa_eff_token_name(t0) is None)):
            return xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        elif symbolp(t0):
            raws = string_downcase(str(t0))
            low = (xa_type_unique_base(t0) if al_truthy(xa_type_is_unique_p(t0)) else raws)
            if (al_equal(low, "any") or al_equal(low, "t")):
                raise RuntimeError(("Strict type error in " + (ctx + (": explicit '" + (low + ("' is forbidden in " + what))))))
            elif al_equal(low, "pid"):
                raise RuntimeError(("Strict type error in " + (ctx + (": bare pid requires a message type argument (pid M) in " + what))))
            elif al_truthy(xa_str_in(low, "vec", "vector", "list", "map", "pair", "pvec", "fn", "function", "future", "tuple")):
                raise RuntimeError(("Strict type error in " + (ctx + (": unparameterized container '" + (low + ("' is forbidden in " + what))))))
            elif al_truthy((
                lambda tm:
                    (al_bool((not (tm is None))) and al_bool((nth(0, tm) > 0)))
            )((None if (st0 is None) else xa_sb_get_val((" ?typmeta:" + low), st0)))):
                raise RuntimeError(("Strict type error in " + (ctx + (": unparameterized generic type '" + (low + ("' is forbidden in " + what))))))
            else:
                return xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        elif (pairp(t0) and symbolp(head(t0))):
            hs = string_downcase(str(head(t0)))
            if al_equal(hs, "fn"):
                args = tail(t0)
                fps = (head(args) if pairp(args) else None)
                fret = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
                s1 = (xa_rev_prepend(fps, rem) if al_truthy(xa_proper_list_p(fps)) else rem)
                return xa_strict_check_raw_type_loop(cons(fret, s1), st0, ctx, what)
            else:
                return xa_strict_check_raw_type_loop((
                    xa_rev_prepend(tail(t0), rem)
                    if al_truthy(xa_proper_list_p(tail(t0)))
                    else cons(tail(t0), rem)
                ), st0, ctx, what)
        elif pairp(t0):
            return xa_strict_check_raw_type_loop(cons(head(t0), cons(tail(t0), rem)), st0, ctx, what)
        else:
            return xa_strict_check_raw_type_loop(rem, st0, ctx, what)

# Pushes post-expansion `let`/`let*` initializer expressions onto the `--strict-types` body walk stack without
# rejecting compiler-synthesized `__xa_*` bindings.
def xa_strict_push_let_bnds(bnds, rem):
    if (pairp(bnds) is None):
        return rem
    else:
        b = head(bnds)
        return xa_strict_push_let_bnds(tail(bnds), (cons(nth(1, b), rem) if (pairp(b) and pairp(tail(b))) else rem))

# Pushes `case` clause bodies (skipping key datums like `quote`) onto the `--strict-types` body walk stack.
def xa_strict_push_case_cls(cls, rem):
    if (pairp(cls) is None):
        return rem
    else:
        cl = head(cls)
        return xa_strict_push_case_cls(tail(cls), (xa_rev_prepend(tail(cl), rem) if pairp(cl) else rem))

# Pushes all `cond` clause test and body expressions onto the `--strict-types` body walk stack.
def xa_strict_push_cond_cls(cls, rem):
    if (pairp(cls) is None):
        return rem
    else:
        cl = head(cls)
        return xa_strict_push_cond_cls(tail(cls), (xa_rev_prepend(cl, rem) if pairp(cl) else rem))

# Validates all inline surface type annotations inside `exprs` (`let`, `lambda`, `mv-let`/`bind`) under `--strict-types`.
def xa_strict_check_body_loop(stk, st0, fn):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_strict_check_body_loop(rem, st0, fn)
        else:
            hd = head(e)
            args = tail(e)
            if (symbolp(hd) is None):
                return xa_strict_check_body_loop(xa_rev_prepend(e, rem), st0, fn)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_strict_check_body_loop(rem, st0, fn)
                elif (al_equal(hn, "__xa_uniq") and
                    pairp(tail(args)) and
                    pairp(tail(tail(args))) and
                    pairp(nth(2, args)) and
                    al_equal(head(nth(2, args)), sym("quote")) and
                    pairp(tail(nth(2, args)))):
                    _ok = xa_strict_check_raw_type_loop([nth(1, nth(2, args))], st0, fn, "let binding")
                    return xa_strict_check_body_loop(cons(nth(1, args), rem), st0, fn)
                elif (al_equal(hn, "lambda") and pairp(args)):
                    lh = xa_parse_lambda_hdr(args)
                    _pk = xa_strict_check_typed_binders(nth(0, lh), st0, fn, "lambda parameter")
                    _rk = (
                        xa_strict_check_raw_type_loop([nth(3, lh)], st0, fn, "lambda return type")
                        if al_truthy(nth(2, lh))
                        else True
                    )
                    return xa_strict_check_body_loop(xa_rev_prepend(nth(4, lh), rem), st0, fn)
                elif (al_equal(hn, "mv-let") and pairp(args) and pairp(tail(args))):
                    _bk = xa_strict_check_typed_binders(head(args), st0, fn, "bind variable")
                    return xa_strict_check_body_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), st0, fn)
                elif ((al_equal(hn, "let") or al_equal(hn, "let*")) and pairp(args)):
                    return xa_strict_check_body_loop(xa_rev_prepend(tail(args), xa_strict_push_let_bnds(head(args), rem)), st0, fn)
                elif (al_equal(hn, "case") and pairp(args)):
                    return xa_strict_check_body_loop(cons(head(args), xa_strict_push_case_cls(tail(args), rem)), st0, fn)
                elif al_equal(hn, "cond"):
                    return xa_strict_check_body_loop(xa_strict_push_cond_cls(args, rem), st0, fn)
                else:
                    return xa_strict_check_body_loop(xa_rev_prepend(args, rem), st0, fn)

# Checks every explicitly typed binder `(x T)` in a `lambda` or `mv-let` binder list under `--strict-types`.
def xa_strict_check_typed_binders(bs, st0, fn, what):
    if (pairp(bs) is None):
        return True
    else:
        b = head(bs)
        if (pairp(b) and pairp(tail(b))):
            _ok = xa_strict_check_raw_type_loop([nth(1, b)], st0, fn, (what + (" " + str(head(b)))))
            return xa_strict_check_typed_binders(tail(bs), st0, fn, what)
        else:
            return xa_strict_check_typed_binders(tail(bs), st0, fn, what)

# Checks all parameter annotations of user function `fn` under `--strict-types`.
def xa_strict_check_fn_params(fn, params, rawps, st0):
    if (params is None):
        return True
    else:
        p = head(params)
        rt = (head(rawps) if pairp(rawps) else None)
        if al_truthy(xa_rest_marker_p(p)):
            return xa_strict_check_fn_params(fn, tail(params), (tail(rawps) if pairp(rawps) else None), st0)
        elif (rt is None):
            raise RuntimeError(("Strict type error in " + (fn + (": missing type annotation for parameter " + str(p)))))
        else:
            _ok = xa_strict_check_raw_type_loop([rt], st0, fn, ("parameter " + str(p)))
            return xa_strict_check_fn_params(fn, tail(params), (tail(rawps) if pairp(rawps) else None), st0)

# Checks all field type annotations of a user `struct` or `data` variant list under `--strict-types`.
def xa_strict_check_fields(fts, st0, ctx):
    if (fts is None):
        return True
    elif ((head(fts) is None) or al_equal(head(fts), 0)):
        raise RuntimeError(("Strict type error in " + (ctx + ": missing field type annotation")))
    else:
        _ok = xa_strict_check_raw_type_loop([head(fts)], st0, ctx, "field")
        return xa_strict_check_fields(tail(fts), st0, ctx)

# Checks every variant of a user `data` declaration under `--strict-types`.
def xa_strict_check_data_vars(vars, st0, ctx):
    if (vars is None):
        return True
    else:
        v = head(vars)
        _ok = (xa_strict_check_fields(tail(v), st0, ctx) if pairp(v) else True)
        return xa_strict_check_data_vars(tail(vars), st0, ctx)

# Checks all user `struct` and `data` definitions recorded under `" ?user_types"` for `--strict-types`.
def xa_strict_check_user_types(names, st0):
    if (names is None):
        return True
    else:
        nm = head(names)
        tm = xa_sb_get_val((" ?typmeta:" + nm), st0)
        if (tm is None):
            return xa_strict_check_user_types(tail(names), st0)
        else:
            _ok = (
                xa_strict_check_data_vars(nth(2, tm), st0, ("data " + nm))
                if al_truthy(nth(3, tm))
                else xa_strict_check_fields(nth(2, tm), st0, ("struct " + nm))
            )
            return xa_strict_check_user_types(tail(names), st0)

# Checks all user `(type Name ...)` alias targets recorded under `" ?user_taliases"` for `--strict-types`.
def xa_strict_check_user_taliases(aliases, st0):
    if (aliases is None):
        return True
    else:
        al = head(aliases)
        _ok = xa_strict_check_raw_type_loop([tail(al)], st0, ("type " + head(al)), "alias target")
        return xa_strict_check_user_taliases(tail(aliases), st0)

# Checks all non-stdlib, non-generated user `def`/`def-` declarations in `mod` under `--strict-types`.
def xa_strict_check_defuns(names, funs, st0):
    if (names is None):
        return True
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        skip = (
            al_bool((frec is None)) or
            (
                al_bool((nth(3, frec) is None)) or
                (
                    (al_bool((al_len(fn) >= 5)) and al_equal(al_sub(fn, 0, 5), "__xa_")) or
                    (
                        al_bool((not (xa_sb_get_val((" ?std_fn:" + fn), st0) is None))) or
                        al_bool((not (xa_sb_get_val((" ?genfn:" + fn), st0) is None)))
                    )
                )
            )
        )
        if al_truthy(skip):
            return xa_strict_check_defuns(tail(names), funs, st0)
        else:
            params = nth(2, frec)
            body = nth(3, frec)
            ghit = xa_sb_get_val((" ?gfn:" + fn), st0)
            rawps = (None if (ghit is None) else head(ghit))
            rawret = (None if (ghit is None) else tail(ghit))
            _pk = xa_strict_check_fn_params(fn, params, rawps, st0)
            _rk = (
                raise_err(("Strict type error in " + (fn + ": missing return type annotation")))
                if (rawret is None)
                else xa_strict_check_raw_type_loop([rawret], st0, fn, "return type")
            )
            _bk = xa_strict_check_body_loop(body, st0, fn)
            return xa_strict_check_defuns(tail(names), funs, st0)

# Top-level `--strict-types` structural verifier enforcing explicit parameter/return/field types and forbidding
# `any` and bare unparameterized container types across user declarations and bodies.
def xa_strict_check_mod(mod):
    tt = xa_cmod_typtbl(mod)
    st0 = (None if (tt is None) else head(tail(tt)))
    _ut = xa_strict_check_user_types((None if (st0 is None) else xa_sb_get_val(" ?user_types", st0)), st0)
    _ua = xa_strict_check_user_taliases((None if (st0 is None) else xa_sb_get_val(" ?user_taliases", st0)), st0)
    _ud = xa_strict_check_defuns(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), st0)
    tops = xa_cmod_xcmtops(mod)
    if (tops is None):
        return True
    else:
        return xa_strict_check_body_loop(tops, st0, "<top-level>")

# Core gradual/generic type inference and checking pass with optional type-check and `$f64` ABI gates,
# enforcing `--strict-types`, syncing fixparams, stripping let/bind/lambda annotations, and honoring `--no-typecheck`.
def xa_infer_types_mod_opts(mod, do_chk, do_f64abi):
    return head(xa_infer_types_mod_core(mod, do_chk, do_f64abi, None))

# Runs the generic checker now, or with `defer` returns it as a deferred `(gtyp names funs tops ft2 st0 msets wlim)`
# check: the checker only validates (it returns `t` or raises), so its verdict never changes the typed module. The
# check keeps the pre-strip `funs`/`tops`, so `xa-strip-let-ann-mod` never changes what it sees. A sandbox work budget
# (`wlim`) always checks inline.
def xa_typ_gtyp_run_or_defer(defer, names, funs, tops, ft2, st0, msets, wlim):
    if (al_truthy(defer) and (wlim is None)):
        return cons(True, [sym("gtyp"), names, funs, tops, ft2, st0, msets, wlim])
    else:
        return cons(xa_gtyp_check_mod_lim(names, funs, tops, ft2, st0, msets, wlim), None)

# `xa-infer-types-mod-opts` returning `(module . deferred-check)`: with `defer`, the generic checker is handed back as
# a `(gtyp ...)` check (see `xa-typ-gtyp-run-or-defer`) for the caller to run, else the check slot is `nil`. A deferred
# check has not run when the annotation strip raises, so a deferring caller must fall back to the canonical order.
def xa_infer_types_mod_core(mod, do_chk, do_f64abi, defer):
    _cf = xa_check_strict_notc_conflict(mod)
    strict_p = xa_cmod_strict_types_p(mod)
    tt0 = xa_cmod_typtbl(mod)
    hasexp = (strict_p if al_truthy(strict_p) else al_bool((not al_truthy(xa_typ_table_empty_p(tt0)))))
    st0pre = (None if (tt0 is None) else head(tail(tt0)))
    untyped_ho = (
        (
            (
                (
                    al_bool((xa_cmod_sandbox_p(mod) is None)) and
                    al_bool((xa_sb_has_p(" ?o2_transformed", st0pre) is None))
                )
                if al_truthy(xa_sb_has_p(" ?has_ho_strong", st0pre))
                else None
            )
            if (not (st0pre is None))
            else None
        )
        if (hasexp is None)
        else None
    )
    fixp0 = xa_cmod_xcmfixparams(mod)
    if ((hasexp is None) and (untyped_ho is None) and (xa_cmod_o2_p(mod) is None)):
        if (fixp0 is None):
            return cons(mod, None)
        else:
            names = xa_cmod_xcmfunord(mod)
            funs = xa_cmod_xcmfuns(mod)
            synced = xa_typ_sync_fix_loop(names, funs, None, fixp0)
            v = tail(tail(tail(mod)))
            mod1 = xa_cmod_with_v(mod, map_put(v, 17, tail(synced)))
            return cons(xa_cmod_set_typtbl(mod1, [head(synced), None]), None)
    else:
        ft0 = (None if (tt0 is None) else head(tt0))
        st0 = (None if (tt0 is None) else head(tail(tt0)))
        names = xa_cmod_xcmfunord(mod)
        funs = xa_cmod_xcmfuns(mod)
        synced = xa_typ_sync_fix_loop(names, funs, ft0, fixp0)
        ft0s = head(synced)
        notc = al_bool((not (xa_nth_safe(6, xa_cmod_cflags(mod)) is None)))
        _sck = (
            xa_strict_check_mod(mod)
            if (al_truthy(do_chk) and
                al_truthy(strict_p) and
                (notc is None) and
                ((st0 is None) or (xa_sb_has_p(" ?o2_transformed", st0) is None)))
            else True
        )
        run_gtyp = (
            (
                (
                    untyped_ho
                    if al_truthy(untyped_ho)
                    else (
                        (
                            (al_bool((st0 is None)) or al_bool((xa_sb_has_p(" ?o2_transformed", st0) is None)))
                            if al_truthy((
                                strict_p
                                if al_truthy(strict_p)
                                else al_or(
                                    xa_sb_has_p(" ?has_gen", st0),
                                    lambda: al_or(xa_sb_has_p(" ?has_ho", st0), lambda: xa_sb_has_p(" ?has_ho_strong", st0))
                                )
                            ))
                            else None
                        )
                        if al_truthy(hasexp)
                        else None
                    )
                )
                if (notc is None)
                else None
            )
            if al_truthy(do_chk)
            else None
        )
        ut0 = xa_cmod_utbl(mod)
        msets = ({} if al_truthy(notc) else ((
            lambda sfns:
                ({} if (sfns is None) else xa_typ_build_msets(sfns, funs, {}))
        )(xa_sb_get_val(" ?setq_fns", ut0)) if ((not (ut0 is None)) and al_truthy(xa_sb_has_p(" ?saw_setq_scan", ut0))) else xa_typ_build_msets(names, funs, {})))
        ft1 = (ft0s if al_truthy(notc) else xa_typ_infer_round(names, funs, ft0s, st0, msets))
        ft2 = (
            ft1
            if (al_truthy(notc) or al_eq(ft1, ft0s))
            else xa_typ_infer_round(names, funs, ft1, st0, msets)
        )
        ftc0 = (
            ft2
            if (al_truthy(notc) or (do_chk is None) or al_eq(ft0s, ft0))
            else (
                lambda fc1:
                    (fc1 if al_eq(fc1, ft0) else xa_typ_infer_round(names, funs, fc1, st0, msets))
            )(xa_typ_infer_round(names, funs, ft0, st0, msets))
        )
        ftc = (ft2 if (al_truthy(notc) or (do_chk is None)) else xa_xif_merge_extft(ftc0, st0))
        stg0 = (
            (
                lambda s1:
                    (xa_sb_put(" ?strict_tc", True, s1) if al_truthy(strict_p) else s1)
            )(xa_sb_put(" ?xfglobs", xa_cmod_xcmglobs(mod), st0))
            if al_truthy(run_gtyp)
            else st0
        )
        okc = ((
            (
                lambda tops:
                    (
                        lambda oktop:
                            (
                                xa_typ_gtyp_run_or_defer(defer, names, funs, tops, ftc, stg0, msets, xa_gtyp_work_lim(mod))
                                if (al_truthy(oktop) and al_truthy(run_gtyp))
                                else cons(oktop, None)
                            )
                    )((
                            True
                            if (tops is None)
                            else (
                                lambda tmset:
                                    xa_typ_chk_loop(xa_typ_chk_push_all0(tops, None, None), ["<top>", ftc, st0, tmset, None, funs])
                            )(xa_typ_scan_mset_loop(tops, None))
                        ))
            )(xa_cmod_xcmtops(mod))
            if al_truthy(xa_typ_chk_defuns_par(names, funs, ftc, st0, msets, xa_cmod_sandbox_p(mod)))
            else cons(None, None)
        ) if (al_truthy(do_chk) and al_truthy(hasexp) and (notc is None)) else (xa_typ_gtyp_run_or_defer(defer, names, funs, xa_cmod_xcmtops(mod), ftc, stg0, msets, xa_gtyp_work_lim(mod)) if al_truthy(run_gtyp) else cons(True, None)))
        if al_truthy(head(okc)):
            v = tail(tail(tail(mod)))
            mod1 = xa_cmod_with_v(mod, map_put(v, 17, tail(synced)))
            mod2 = xa_cmod_set_typtbl(mod1, [ft2, st0])
            mod3 = xa_strip_let_ann_mod(mod2)
            return cons((xa_o2_attach_f64abi(mod3) if (al_truthy(do_f64abi) and (notc is None)) else mod3), tail(okc))
        else:
            return cons(mod, None)

# Top-level gradual/generic type inference and checking pass syncing fixparams, running 2 infer rounds,
# checking, and attaching `$f64` ABI.
def xa_infer_types_mod(mod):
    return xa_infer_types_mod_opts(mod, True, True)

# Extern (sibling-module) function types recorded by the linker interface live
# under " ?extft" in the struct table. They only feed the static type check (so
# cross-module calls are checked like whole-program builds); they never enter
# the fn-type table that drives code generation / calling conventions.
# Merges sibling-module `" ?extft"` function signatures into a temporary checker `ft` map without
# overwriting local defs.
def xa_xif_merge_extft_loop(es, ft):
    if (es is None):
        return ft
    else:
        e = head(es)
        return xa_xif_merge_extft_loop(tail(es), (xa_sb_put(head(e), tail(e), ft) if (xa_sb_get(head(e), ft) is None) else ft))

# Augments the static checker's `ft` map with cross-module extern signatures from `" ?extft"` while keeping
# codegen `ftypes` clean.
def xa_xif_merge_extft(ft, st):
    h = xa_sb_get(" ?extft", st)
    if (h is None):
        return ft
    else:
        return xa_xif_merge_extft_loop(tail(h), ft)

