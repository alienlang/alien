# [Alien pure view (python) | 45 fns, 0 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies.
# local
def xal_as_drop_bind_names(bs: list[Any], scope: dict[str, int]) -> dict[str, int]:
    if (bs is None):
        return scope
    else:
        b = head(bs)
        return xal_as_drop_bind_names(tail(bs), (
            (lambda nm: (map_del(scope, nm) if (nm in scope) else scope))(symbol_to_string(head(b)))
            if (pairp(b) and symbolp(head(b)))
            else scope
        ))

# Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing.
# local
def xal_as_assigned_lids_loop(stmts: list[Any], scope: dict[str, int], seen: dict[int, bool], acc: list[int]) -> tuple[list[int], dict[int, bool]]:
    if (stmts is None):
        return cons(acc, seen)
    else:
        s = head(stmts)
        rest = tail(stmts)
        if (not (pairp(s) and symbolp(head(s)))):
            return xal_as_assigned_lids_loop(rest, scope, seen, acc)
        else:
            op = head(s)
            if al_eq(op, sym("set!")):
                nm = symbol_to_string(nth(1, s))
                lid = al_map_get_or(scope, nm, -1)
                if ((lid >= 0) and (not (lid in seen))):
                    return xal_as_assigned_lids_loop(rest, scope, map_put(seen, lid, True), cons(lid, acc))
                else:
                    return xal_as_assigned_lids_loop(rest, scope, seen, acc)
            elif (al_eq(op, sym("let")) or al_eq(op, sym("let*"))):
                sc1 = xal_as_drop_bind_names(nth(1, s), scope)
                r1 = xal_as_assigned_lids_loop(tail(tail(s)), sc1, seen, acc)
                return xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            elif al_eq(op, sym("let-mv")):
                sc1 = xal_as_drop_bind_names(nth(1, s), scope)
                r1 = xal_as_assigned_lids_loop(tail(tail(tail(s))), sc1, seen, acc)
                return xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            elif al_eq(op, sym("if")):
                r1 = xal_as_assigned_lids_loop([nth(2, s)], scope, seen, acc)
                r2 = (
                    xal_as_assigned_lids_loop([nth(3, s)], scope, tail(r1), head(r1))
                    if al_num_eq(xal_proper_list_len(s), 4)
                    else r1
                )
                return xal_as_assigned_lids_loop(rest, scope, tail(r2), head(r2))
            elif al_eq(op, sym("while")):
                r1 = xal_as_assigned_lids_loop(tail(tail(s)), scope, seen, acc)
                return xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            elif al_eq(op, sym("progn")):
                r1 = xal_as_assigned_lids_loop(tail(s), scope, seen, acc)
                return xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            else:
                return xal_as_assigned_lids_loop(rest, scope, seen, acc)

# Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`.
# local
def xal_as_assigned_lids(stmts: list[Any], scope: dict[str, int]) -> list[int]:
    return reverse(head(xal_as_assigned_lids_loop(stmts, scope, {}, None)))

# Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`.
# local
def xal_as_has_break_p(stmts: list[Any]) -> bool:
    if (stmts is None):
        return None
    else:
        s = head(stmts)
        if (not (pairp(s) and symbolp(head(s)))):
            return xal_as_has_break_p(tail(stmts))
        else:
            op = head(s)
            if al_eq(op, sym("break")):
                return True
            elif al_eq(op, sym("while")):
                return xal_as_has_break_p(tail(stmts))
            elif (al_eq(op, sym("let")) or al_eq(op, sym("let*"))):
                return al_or(xal_as_has_break_p(tail(tail(s))), lambda: xal_as_has_break_p(tail(stmts)))
            elif al_eq(op, sym("let-mv")):
                return al_or(xal_as_has_break_p(tail(tail(tail(s)))), lambda: xal_as_has_break_p(tail(stmts)))
            elif al_eq(op, sym("if")):
                return al_or(
                    xal_as_has_break_p([nth(2, s)]),
                    lambda: al_or(
                        (xal_as_has_break_p([nth(3, s)]) if al_num_eq(xal_proper_list_len(s), 4) else None),
                        lambda: xal_as_has_break_p(tail(stmts))
                    )
                )
            elif al_eq(op, sym("progn")):
                return al_or(xal_as_has_break_p(tail(s)), lambda: xal_as_has_break_p(tail(stmts)))
            else:
                return xal_as_has_break_p(tail(stmts))

# Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths.
# local
def xal_as_stmt_exits_p(s: Any) -> bool:
    if (not (pairp(s) and symbolp(head(s)))):
        return None
    else:
        op = head(s)
        if (al_eq(op, sym("return")) or al_eq(op, sym("break"))):
            return True
        elif (al_eq(op, sym("if")) and al_num_eq(xal_proper_list_len(s), 4)):
            return (xal_as_stmt_exits_p(nth(3, s)) if al_truthy(xal_as_stmt_exits_p(nth(2, s))) else None)
        elif (al_eq(op, sym("let")) or al_eq(op, sym("let*"))):
            return xal_as_stmts_exit_p(tail(tail(s)))
        elif al_eq(op, sym("let-mv")):
            return xal_as_stmts_exit_p(tail(tail(tail(s))))
        elif al_eq(op, sym("progn")):
            return xal_as_stmts_exit_p(tail(s))
        else:
            return None

# Returns true if any statement in `stmts` definitely exits before falling through.
# local
def xal_as_stmts_exit_p(stmts: list[Any]) -> bool:
    if (stmts is None):
        return None
    else:
        return al_or(xal_as_stmt_exits_p(head(stmts)), lambda: xal_as_stmts_exit_p(tail(stmts)))

# Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee.
# local
def xal_as_uses_oracle_p(wl: list[Any], ectx: list[Any]) -> bool:
    if (wl is None):
        return None
    else:
        x = head(wl)
        rest = tail(wl)
        if (not (pairp(x) and al_truthy(xal_proper_list_p(x)) and symbolp(head(x)))):
            return xal_as_uses_oracle_p(rest, ectx)
        else:
            op = head(x)
            if al_truthy(xal_as_io_active_p(op, al_at(ectx, 3), al_at(ectx, 4))):
                return True
            elif al_eq(op, sym("call-leaf")):
                cal = (al_at(ectx, 2)).get(symbol_to_string(nth(1, x)))
                if al_truthy(al_at(cal, 4)):
                    return True
                else:
                    return xal_as_uses_oracle_p(xal_append_fast(tail(tail(x)), rest), ectx)
            elif (al_eq(op, sym("let")) or al_eq(op, sym("let*"))):
                return xal_as_uses_oracle_p(xal_as_push_let_inits(nth(1, x), xal_append_fast(tail(tail(x)), rest)), ectx)
            elif al_eq(op, sym("let-mv")):
                return True
            else:
                return xal_as_uses_oracle_p(xal_append_fast(tail(x), rest), ectx)

# Builds a membership map `lid -> t` for a list of `lid`s.
# local
def xal_as_lid_set(lids: list[int], acc: dict[int, bool]) -> dict[int, bool]:
    if (lids is None):
        return acc
    else:
        return xal_as_lid_set(tail(lids), map_put(acc, head(lids), True))

# Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering.
# local
def xal_as_collect_syms(wl: list[Any], acc: dict[str, bool]) -> dict[str, bool]:
    if (wl is None):
        return acc
    else:
        x = head(wl)
        rest = tail(wl)
        if symbolp(x):
            return xal_as_collect_syms(rest, map_put(acc, symbol_to_string(x), True))
        elif pairp(x):
            return xal_as_collect_syms(cons(head(x), cons(tail(x), rest)), acc)
        else:
            return xal_as_collect_syms(rest, acc)

# Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop.
# local
def xal_as_loop_outer_refs(scope: dict[str, int], ro_slices: dict[str, str], mut_set: dict[int, bool], syms: dict[str, bool]) -> list[tuple[str, Any]]:
    sks = map_keys(scope)
    sc_refs = xal_as_filter_sc_refs(sks, scope, mut_set, syms, {}, None)
    sl_refs = xal_as_filter_sl_refs(map_keys(ro_slices), syms, None)
    return xal_append_fast(sc_refs, sl_refs)

# Filters outer read-only scalar `lid`s referenced in `syms`.
# local
def xal_as_filter_sc_refs(ks: list[str], scope: dict[str, int], mut_set: dict[int, bool], syms: dict[str, bool], seen: dict[int, bool], acc: list[tuple[str, Any]]) -> list[tuple[str, Any]]:
    if (ks is None):
        return reverse(acc)
    else:
        nm = head(ks)
        lid = scope.get(nm)
        if ((nm in syms) and (not (lid in mut_set)) and (not (lid in seen))):
            return xal_as_filter_sc_refs(tail(ks), scope, mut_set, syms, map_put(seen, lid, True), cons(cons(sym("scalar"), lid), acc))
        else:
            return xal_as_filter_sc_refs(tail(ks), scope, mut_set, syms, seen, acc)

# Filters outer read-only slice names referenced in `syms`.
# local
def xal_as_filter_sl_refs(ks: list[str], syms: dict[str, bool], acc: list[tuple[str, Any]]) -> list[tuple[str, Any]]:
    if (ks is None):
        return reverse(acc)
    else:
        nm = head(ks)
        return xal_as_filter_sl_refs(tail(ks), syms, (cons(cons(sym("slice"), nm), acc) if (nm in syms) else acc))

# Collects current Lean variable strings for a list of `lid`s from `est.vals`.
# local
def xal_as_lid_vars(lids: list[int], vals: dict[int, str], acc: list[str]) -> list[str]:
    if (lids is None):
        return reverse(acc)
    else:
        return xal_as_lid_vars(tail(lids), vals, cons(vals.get(head(lids)), acc))

# Builds a list of `"Word"` type strings matching the length of `lids`.
# local
def xal_as_word_types(lids: list[int], acc: list[str]) -> list[str]:
    if (lids is None):
        return acc
    else:
        return xal_as_word_types(tail(lids), cons("Word", acc))

# Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`.
# local
def xal_as_fresh_lids(lids: list[int], vals: dict[int, str], est: list[Any], acc: list[str]) -> list[Any]:
    if (lids is None):
        return [reverse(acc), vals, est]
    else:
        fv = xal_as_fresh_var("lv", est)
        return xal_as_fresh_lids(tail(lids), map_put(vals, head(lids), head(fv)), tail(fv), cons(head(fv), acc))

# Emits a return expression `v` with MutState `ms` in the active control-flow `mode`.
# local
def xal_as_emit_ret_val(v: str, ms: str, mode: list[Any]) -> str:
    k = al_at(mode, 0)
    if al_eq(k, sym("fn")):
        return ("SRes.ok " + v + " " + ms)
    elif al_eq(k, sym("loop")):
        return ("SRes.ok (Flow.ret " + v + ") " + ms)
    elif al_eq(k, sym("join-brk")):
        return ("SRes.ok (Flow.ret (Flow.ret " + v + ")) " + ms)
    else:
        return ("SRes.ok (Flow.ret " + v + ") " + ms)

# Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`.
# local
def xal_as_emit_break_val(ls: str, ms: str, mode: list[Any]) -> str:
    if al_eq(al_at(mode, 0), sym("join-brk")):
        return ("SRes.ok (Flow.ret (Flow.next " + ls + ")) " + ms)
    else:
        return ("SRes.ok (Flow.next " + ls + ") " + ms)

# Emits the fallthrough exit at the end of a statement sequence for the active `mode`.
# local
def xal_as_emit_fallthrough(ectx: list[Any], est: list[Any], mode: list[Any]) -> tuple[str, list[Any]]:
    k = al_at(mode, 0)
    ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est, 4))
    if al_eq(k, sym("loop")):
        lfn = al_at(mode, 1)
        fvar = al_at(mode, 2)
        use_io = al_at(mode, 3)
        inv_args = al_at(mode, 4)
        mlids = al_at(mode, 5)
        mvars = xal_as_lid_vars(mlids, al_at(est, 3), None)
        msvars = xal_as_live_vars(al_at(ectx, 5), al_at(est, 4), None)
        a0 = (cons(fvar, cons("oracle", inv_args)) if al_truthy(use_io) else cons(fvar, inv_args))
        all_args = xal_append_fast(a0, xal_append_fast(mvars, msvars))
        return cons((lfn + " " + xal_join(all_args, " ")), est)
    elif (al_eq(k, sym("join")) or al_eq(k, sym("join-brk"))):
        jv = xal_as_tuple_val(xal_as_lid_vars(al_at(mode, 1), al_at(est, 3), None))
        return cons(("SRes.ok (Flow.next " + jv + ") " + ms), est)
    else:
        return cons(("SRes.trap " + ms), est)

# Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously.
# local
def xal_as_emit_let_inits(bs: list[Any], ectx: list[Any], outer_scope: dict[str, int], est: list[Any], steps: list[list[Any]], inits: list[tuple[str, str]]) -> list[Any]:
    if (bs is None):
        return [reverse(inits), est, steps]
    else:
        b = head(bs)
        nm = symbol_to_string(head(b))
        r = xal_as_emit_expr(nth(2, b), ectx, xal_as_replace_scope(est, outer_scope), steps)
        fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1))
        step = [sym("let-val"), head(fv), "Word", al_at(r, 0)]
        return xal_as_emit_let_inits(tail(bs), ectx, outer_scope, tail(fv), cons(step, al_at(r, 2)), cons(cons(nm, head(fv)), inits))

# Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`.
# local
def xal_as_apply_let_binds(inits: list[tuple[str, str]], est: list[Any]) -> list[Any]:
    if (inits is None):
        return est
    else:
        return xal_as_apply_let_binds(tail(inits), xal_as_bind_scalar(est, head(head(inits)), tail(head(inits))))

# Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding.
# local
def xal_as_emit_letstar_binds(bs: list[Any], ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> tuple[list[Any], list[list[Any]]]:
    if (bs is None):
        return cons(est, steps)
    else:
        b = head(bs)
        nm = symbol_to_string(head(b))
        r = xal_as_emit_expr(nth(2, b), ectx, est, steps)
        fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1))
        e2 = xal_as_bind_scalar(tail(fv), nm, head(fv))
        step = [sym("let-val"), head(fv), "Word", al_at(r, 0)]
        return xal_as_emit_letstar_binds(tail(bs), ectx, e2, cons(step, al_at(r, 2)))

# Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`).
# local
def xal_as_emit_let_mv(bs: list[Any], mve: list[Any], ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> tuple[list[Any], list[list[Any]]]:
    op = head(mve)
    ar = xal_as_emit_expr_list(tail(mve), ectx, est, steps, None)
    avals = al_at(ar, 0)
    e1 = al_at(ar, 1)
    st1 = al_at(ar, 2)
    io_cur = (al_at(e1, 4)).get("io")
    op_s = (("(IoOp.x64Cpuid " + nth(0, avals) + " " + nth(1, avals) + ")") if al_eq(op, sym("x64-cpuid")) else ("IoOp.x64Rdrand" if al_eq(op, sym("x64-rdrand")) else ("IoOp.x64Rdseed" if al_eq(op, sym("x64-rdseed")) else ("IoOp.a64Rndr" if al_eq(op, sym("a64-rndr")) else "IoOp.a64Rndrrs"))))
    helper = ("sIsaQuad" if al_eq(op, sym("x64-cpuid")) else "sIsaPair")
    br = xal_as_alloc_mv_vars(bs, e1, None)
    bvars = head(br)
    e2 = tail(br)
    nio = xal_as_fresh_var("io", e2)
    e3 = xal_as_set_live(tail(nio), "io", head(nio))
    rhs = (helper + " oracle " + op_s + " " + io_cur)
    tup_var = xal_as_fresh_var("mv", e3)
    e4 = tail(tup_var)
    s_call = [sym("let-tuple"), [head(tup_var), head(nio)], rhs]
    s_unp = [sym("let-tuple"), bvars, head(tup_var)]
    return cons(e4, cons(s_unp, cons(s_call, st1)))

# Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`.
# local
def xal_as_alloc_mv_vars(bs: list[Any], est: list[Any], acc: list[str]) -> tuple[list[str], list[Any]]:
    if (bs is None):
        return cons(reverse(acc), est)
    else:
        nm = symbol_to_string(head(head(bs)))
        fv = xal_as_fresh_var(xal_as_var_base(nm), est)
        e1 = xal_as_bind_scalar(tail(fv), nm, head(fv))
        return xal_as_alloc_mv_vars(tail(bs), e1, cons(head(fv), acc))

# Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`.
# local
def xal_as_emit_expr_list(xs: list[Any], ectx: list[Any], est: list[Any], steps: list[list[Any]], acc: list[str]) -> list[Any]:
    if (xs is None):
        return [reverse(acc), est, steps]
    else:
        r = xal_as_emit_expr(head(xs), ectx, est, steps)
        return xal_as_emit_expr_list(tail(xs), ectx, al_at(r, 1), al_at(r, 2), cons(al_at(r, 0), acc))

# Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers).
# local
def xal_as_emit_isa_stmt(s: list[Any], op: str, ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> tuple[list[Any], list[list[Any]]]:
    r = ((
        lambda si:
            (
                lambda sr:
                    (
                        lambda rv:
                            [("(IoOp.a64Msr \"" + sr + "\" " + al_at(rv, 0) + ")"), al_at(rv, 1), al_at(rv, 2)]
                    )(xal_as_emit_expr(nth(2, s), ectx, est, steps))
            )(("" if (si is None) else head(si)))
    )(xal_as_sysreg_info(symbol_to_string(nth(1, s)))) if al_eq(op, sym("a64-msr!")) else ((
        lambda r1:
            (
                lambda r2:
                    (
                        lambda ops:
                            [ops, al_at(r2, 1), al_at(r2, 2)]
                    )((("(IoOp.x64Out 1 " + al_at(r1, 0) + " " + al_at(r2, 0) + ")") if al_eq(op, sym("x64-out8!")) else (("(IoOp.x64Out 2 " + al_at(r1, 0) + " " + al_at(r2, 0) + ")") if al_eq(op, sym("x64-out16!")) else (("(IoOp.x64Out 4 " + al_at(r1, 0) + " " + al_at(r2, 0) + ")") if al_eq(op, sym("x64-out32!")) else ("(IoOp.x64Wrmsr " + al_at(r1, 0) + " " + al_at(r2, 0) + ")")))))
            )(xal_as_emit_expr(nth(2, s), ectx, al_at(r1, 1), al_at(r1, 2)))
    )(xal_as_emit_expr(nth(1, s), ectx, est, steps)) if (al_eq(op, sym("x64-out8!")) or
        al_eq(op, sym("x64-out16!")) or
        al_eq(op, sym("x64-out32!")) or
        al_eq(op, sym("x64-wrmsr!"))) else ((
        lambda r1:
            (
                lambda ctor:
                    [("(" + ctor + " " + al_at(r1, 0) + ")"), al_at(r1, 1), al_at(r1, 2)]
            )(("IoOp.a64DcCvac" if al_eq(op, sym("a64-dc-cvac")) else ("IoOp.a64DcCivac" if al_eq(op, sym("a64-dc-civac")) else "IoOp.a64IcIvau")))
    )(xal_as_emit_expr(nth(1, s), ectx, est, steps)) if (al_eq(op, sym("a64-dc-cvac")) or
        al_eq(op, sym("a64-dc-civac")) or
        al_eq(op, sym("a64-ic-ivau"))) else (
        lambda ctor:
            [ctor, est, steps]
    )(("IoOp.a64DsbSy" if al_eq(op, sym("a64-dsb-sy")) else ("IoOp.a64DsbIsh" if al_eq(op, sym("a64-dsb-ish")) else ("IoOp.a64DsbIshst" if al_eq(op, sym("a64-dsb-ishst")) else "IoOp.a64Isb")))))))
    e1 = al_at(r, 1)
    st1 = al_at(r, 2)
    io_cur = (al_at(e1, 4)).get("io")
    nio = xal_as_fresh_var("io", e1)
    e2 = xal_as_set_live(tail(nio), "io", head(nio))
    step = [sym("let-val"), head(nio), "IoEnv σ", ("sIsaVoid oracle " + al_at(r, 0) + " " + io_cur)]
    return cons(e2, cons(step, st1))

# Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`.
# local
def xal_as_emit_mem_stmt(s: list[Any], op: str, ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> tuple[list[Any], list[list[Any]]]:
    if (al_eq(op, sym("put!")) or
        al_eq(op, sym("put-u16!")) or
        al_eq(op, sym("put-u32!")) or
        al_eq(op, sym("put-u64!"))):
        w = (1 if al_eq(op, sym("put!")) else (2 if al_eq(op, sym("put-u16!")) else (4 if al_eq(op, sym("put-u32!")) else 8)))
        snm = symbol_to_string(nth(1, s))
        ri = xal_as_emit_expr(nth(2, s), ectx, est, steps)
        rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2))
        e1 = al_at(rv, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        ns = xal_as_fresh_var(xal_as_var_base(snm), e1)
        e2 = xal_as_set_live(tail(ns), snm, head(ns))
        step = [
            sym("opt-val"),
            head(ns),
            ("Slice.store " + str(w) + " " + svar + " " + al_at(ri, 0) + " " + al_at(rv, 0)),
            ms
        ]
        return cons(e2, cons(step, al_at(rv, 2)))
    elif al_eq(op, sym("field-put!")):
        srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, s)))
        frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, s)))
        snm = symbol_to_string(nth(3, s))
        ri = xal_as_emit_expr(nth(4, s), ectx, est, steps)
        rv = xal_as_emit_expr(nth(5, s), ectx, al_at(ri, 1), al_at(ri, 2))
        e1 = al_at(rv, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        ns = xal_as_fresh_var(xal_as_var_base(snm), e1)
        e2 = xal_as_set_live(tail(ns), snm, head(ns))
        expr = ("Slice.fieldStore " + str(al_at(frec, 1)) + " " + str(al_at(frec, 2)) + " " + svar + " " + al_at(ri, 0) + " " + al_at(rv, 0))
        step = [sym("opt-val"), head(ns), expr, ms]
        return cons(e2, cons(step, al_at(rv, 2)))
    elif (al_eq(op, sym("mmio-put-u8!")) or
        al_eq(op, sym("mmio-put-u16!")) or
        al_eq(op, sym("mmio-put-u32!")) or
        al_eq(op, sym("mmio-put-u64!"))):
        w = (1 if al_eq(op, sym("mmio-put-u8!")) else (2 if al_eq(op, sym("mmio-put-u16!")) else (4 if al_eq(op, sym("mmio-put-u32!")) else 8)))
        snm = symbol_to_string(nth(1, s))
        ri = xal_as_emit_expr(nth(2, s), ectx, est, steps)
        rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2))
        e1 = al_at(rv, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        if al_equal(al_at(ectx, 3), "trace"):
            io_cur = (al_at(e1, 4)).get("io")
            nio = xal_as_fresh_var("io", e1)
            e2 = xal_as_set_live(tail(nio), "io", head(nio))
            expr = ("Slice.mmioStore " + str(w) + " oracle " + svar + " " + al_at(ri, 0) + " " + al_at(rv, 0) + " " + io_cur)
            step = [sym("opt-val"), head(nio), expr, ms]
            return cons(e2, cons(step, al_at(rv, 2)))
        else:
            ns = xal_as_fresh_var(xal_as_var_base(snm), e1)
            e2 = xal_as_set_live(tail(ns), snm, head(ns))
            expr = ("Slice.mmioStoreRam " + str(w) + " " + svar + " " + al_at(ri, 0) + " " + al_at(rv, 0))
            step = [sym("opt-val"), head(ns), expr, ms]
            return cons(e2, cons(step, al_at(rv, 2)))
    elif al_eq(op, sym("atomic-store-rel-u64!")):
        snm = symbol_to_string(nth(1, s))
        ri = xal_as_emit_expr(nth(2, s), ectx, est, steps)
        rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2))
        e1 = al_at(rv, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        ns = xal_as_fresh_var(xal_as_var_base(snm), e1)
        e2 = xal_as_set_live(tail(ns), snm, head(ns))
        step = [
            sym("opt-val"),
            head(ns),
            ("Slice.atomicStoreRel " + svar + " " + al_at(ri, 0) + " " + al_at(rv, 0)),
            ms
        ]
        return cons(e2, cons(step, al_at(rv, 2)))
    elif (al_eq(op, sym("atomic-xadd-u64!")) or al_eq(op, sym("atomic-cas-u64!"))):
        r = xal_as_emit_expr(s, ectx, est, steps)
        return cons(al_at(r, 1), al_at(r, 2))
    elif (al_eq(op, sym("fence-acq")) or al_eq(op, sym("fence-rel")) or al_eq(op, sym("fence-seq"))):
        if al_truthy(xal_as_io_active_p(op, al_at(ectx, 3), al_at(ectx, 4))):
            kind = ("FenceKind.acq" if al_eq(op, sym("fence-acq")) else ("FenceKind.rel" if al_eq(op, sym("fence-rel")) else "FenceKind.seq"))
            io_cur = (al_at(est, 4)).get("io")
            nio = xal_as_fresh_var("io", est)
            e2 = xal_as_set_live(tail(nio), "io", head(nio))
            step = [sym("let-val"), head(nio), "IoEnv σ", ("sFence oracle " + kind + " " + io_cur)]
            return cons(e2, cons(step, steps))
        else:
            return cons(est, steps)
    else:
        return xal_as_emit_isa_stmt(s, op, ectx, est, steps)

# Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`.
# local
def xal_as_fmt_param(nm: str, ty: str, body: str) -> str:
    pnm = (nm if al_truthy(xal_as_ident_used_p(nm, body)) else ("_" + nm))
    return ("(" + pnm + " : " + ty + ")")

# Builds the parameter declarations and caller argument list for a `while` loop helper.
# local
def xal_as_setup_loop_outer(refs: list[tuple[str, Any]], ectx: list[Any], caller_est: list[Any], loop_vals: dict[int, str], loop_ro: dict[str, str], est: list[Any], p_decls: list[tuple[str, str]], c_args: list[str]) -> list[Any]:
    if (refs is None):
        return [reverse(p_decls), reverse(c_args), loop_vals, loop_ro, est]
    else:
        rf = head(refs)
        k = head(rf)
        id = tail(rf)
        if al_eq(k, sym("scalar")):
            fv = xal_as_fresh_var("lp", est)
            cval = (al_at(caller_est, 3)).get(id)
            return xal_as_setup_loop_outer(tail(refs), ectx, caller_est, map_put(loop_vals, id, head(fv)), loop_ro, tail(fv), cons(cons(head(fv), "Word"), p_decls), cons(cval, c_args))
        else:
            fv = xal_as_fresh_var(xal_as_var_base(id), est)
            cval = (al_at(ectx, 8)).get(id)
            return xal_as_setup_loop_outer(tail(refs), ectx, caller_est, loop_vals, map_put(loop_ro, id, head(fv)), tail(fv), cons(cons(head(fv), "Slice"), p_decls), cons(cval, c_args))

# Builds mutable scalar parameter declarations for a `while` loop helper.
# local
def xal_as_setup_loop_mut(mlids: list[int], caller_est: list[Any], loop_vals: dict[int, str], est: list[Any], p_decls: list[tuple[str, str]], c_args: list[str]) -> list[Any]:
    if (mlids is None):
        return [reverse(p_decls), reverse(c_args), loop_vals, est]
    else:
        lid = head(mlids)
        fv = xal_as_fresh_var("lm", est)
        cval = (al_at(caller_est, 3)).get(lid)
        return xal_as_setup_loop_mut(tail(mlids), caller_est, map_put(loop_vals, lid, head(fv)), tail(fv), cons(cons(head(fv), "Word"), p_decls), cons(cval, c_args))

# Builds MutState slot parameter declarations for a `while` loop helper.
# local
def xal_as_setup_loop_ms(mslots: list[tuple[str, str]], caller_est: list[Any], loop_live: dict[str, str], est: list[Any], p_decls: list[tuple[str, str]], c_args: list[str]) -> list[Any]:
    if (mslots is None):
        return [reverse(p_decls), reverse(c_args), loop_live, est]
    else:
        sl = head(mslots)
        k = head(sl)
        is_io = al_eq(tail(sl), sym("io"))
        fv = xal_as_fresh_var(("io" if al_truthy(is_io) else xal_as_var_base(k)), est)
        cval = (al_at(caller_est, 4)).get(k)
        return xal_as_setup_loop_ms(tail(mslots), caller_est, map_put(loop_live, k, head(fv)), tail(fv), cons(cons(head(fv), ("IoEnv σ" if al_truthy(is_io) else "Slice")), p_decls), cons(cval, c_args))

# Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones.
# local
def xal_as_fmt_param_list(ps: list[tuple[str, str]], body: str, acc: list[str]) -> list[str]:
    if (ps is None):
        return reverse(acc)
    else:
        return xal_as_fmt_param_list(tail(ps), body, cons(xal_as_fmt_param(head(head(ps)), tail(head(ps)), body), acc))

# Extracts just the Lean parameter name strings from a `(name . type)` list.
# local
def xal_as_param_names(ps: list[tuple[str, str]], acc: list[str]) -> list[str]:
    if (ps is None):
        return reverse(acc)
    else:
        return xal_as_param_names(tail(ps), cons(head(head(ps)), acc))

# Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match.
# local
def xal_as_emit_while(s: list[Any], rest: list[Any], ectx: list[Any], est: list[Any], mode: list[Any]) -> tuple[str, list[Any]]:
    cond_e = nth(1, s)
    body = tail(tail(s))
    mlids = xal_as_assigned_lids(body, al_at(est, 2))
    syms = xal_as_collect_syms(cons(cond_e, body), {})
    orefs = xal_as_loop_outer_refs(al_at(est, 2), al_at(ectx, 8), xal_as_lid_set(mlids, {}), syms)
    loop_io = (xal_as_uses_oracle_p(cons(cond_e, body), ectx) if al_truthy(al_at(ectx, 6)) else None)
    k = al_at(est, 6)
    lfn = (al_at(ectx, 0) + "_loop_" + str(k))
    e0 = [
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        al_at(est, 3),
        al_at(est, 4),
        al_at(est, 5),
        al_wrap((k + 1))
    ]
    fvr = xal_as_fresh_var("f", e0)
    fvar = head(fvr)
    outr = xal_as_setup_loop_outer(orefs, ectx, est, {}, {}, tail(fvr), None, None)
    mutr = xal_as_setup_loop_mut(mlids, est, al_at(outr, 2), al_at(outr, 4), None, None)
    msr = xal_as_setup_loop_ms(al_at(ectx, 5), est, {}, al_at(mutr, 3), None, None)
    l_ectx = [
        al_at(ectx, 0),
        al_at(ectx, 1),
        al_at(ectx, 2),
        al_at(ectx, 3),
        al_at(ectx, 4),
        al_at(ectx, 5),
        al_at(ectx, 6),
        al_at(ectx, 7),
        al_at(outr, 3),
        al_at(ectx, 9)
    ]
    l_est0 = [
        al_at(al_at(msr, 3), 0),
        al_at(al_at(msr, 3), 1),
        al_at(est, 2),
        al_at(mutr, 2),
        al_at(msr, 2),
        al_at(al_at(msr, 3), 5),
        al_at(al_at(msr, 3), 6)
    ]
    l_mode = [
        sym("loop"),
        (al_at(ectx, 9) + "." + lfn),
        fvar,
        loop_io,
        xal_as_param_names(al_at(outr, 0), None),
        mlids
    ]
    rc = xal_as_emit_expr(cond_e, l_ectx, l_est0, None)
    est_c = al_at(rc, 1)
    rb = xal_as_emit_stmts(body, l_ectx, est_c, l_mode)
    est_b = tail(rb)
    exit_ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at(est_c, 3), None))
    exit_ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est_c, 4))
    step_body = xal_as_wrap_steps(
        al_at(rc, 2),
        ("if !(" + al_at(rc, 0) + ") then\n" + "  SRes.ok (Flow.next " + exit_ls + ") " + exit_ms + "\n" + "else\n" + xal_as_indent(head(rb), "  "))
    )
    f_pat = (fvar if al_truthy(xal_as_ident_used_p(fvar, step_body)) else "_")
    zero_ms = xal_as_pack_ms(al_at(ectx, 5), al_at(l_est0, 4))
    l_body = ("match fuel with\n" + "| 0 => SRes.outOfFuel " + zero_ms + "\n" + "| " + f_pat + " + 1 =>\n" + xal_as_indent(step_body, "  "))
    all_pdecls = xal_append_fast(al_at(outr, 0), xal_append_fast(al_at(mutr, 0), al_at(msr, 0)))
    sig_parts = xal_append_fast(
        xal_append_fast(
            (["{σ : Type}"] if al_truthy(al_at(ectx, 6)) else None),
            cons("(fuel : Nat)", (["(oracle : σ → IoOp → IoReply × σ)"] if al_truthy(loop_io) else None))
        ),
        xal_as_fmt_param_list(all_pdecls, l_body, None)
    )
    l_ty = xal_as_tuple_type(xal_as_word_types(mlids, None))
    ldef = ("def " + lfn + " " + xal_join(sig_parts, " ") + " : SRes (Flow Word (" + l_ty + ")) (" + al_at(ectx, 7) + ") :=\n" + xal_as_indent(l_body, "  "))
    est_after_def = [
        al_at(est_b, 0),
        al_at(est_b, 1),
        al_at(est, 2),
        al_at(est, 3),
        al_at(est, 4),
        cons(ldef, al_at(est_b, 5)),
        al_at(est_b, 6)
    ]
    call_args = xal_append_fast(
        cons("defaultFuel", (["oracle"] if al_truthy(loop_io) else None)),
        xal_append_fast(al_at(outr, 1), xal_append_fast(al_at(mutr, 1), al_at(msr, 1)))
    )
    call_s = (al_at(ectx, 9) + "." + lfn + " " + xal_join(call_args, " "))
    fl = xal_as_fresh_lids(mlids, al_at(est_after_def, 3), est_after_def, None)
    fm = xal_as_fresh_slots(al_at(ectx, 5), al_at(al_at(fl, 2), 4), al_at(fl, 2), None)
    e_next = [
        al_at(al_at(fm, 2), 0),
        al_at(al_at(fm, 2), 1),
        al_at(est, 2),
        al_at(fl, 1),
        al_at(fm, 1),
        al_at(al_at(fm, 2), 5),
        al_at(al_at(fm, 2), 6)
    ]
    rr = xal_as_emit_stmts(rest, ectx, e_next, mode)
    ret_arm = xal_as_emit_ret_val("rv_w", "ms_w", mode)
    match_s = ("match " + call_s + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + "| SRes.ok (Flow.ret rv_w) ms_w => " + ret_arm + "\n" + "| SRes.ok (Flow.next " + xal_as_tuple_pat(al_at(fl, 0), head(rr)) + ") " + xal_as_tuple_pat(al_at(fm, 0), head(rr)) + " =>\n" + xal_as_indent(head(rr), "  "))
    return cons(match_s, tail(rr))

# Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards.
# local
def xal_as_emit_if_stmt(s: list[Any], rest: list[Any], ectx: list[Any], est: list[Any], mode: list[Any]) -> tuple[str, list[Any]]:
    has_else = al_bool(al_num_eq(xal_proper_list_len(s), 4))
    rc = xal_as_emit_expr(nth(1, s), ectx, est, None)
    cv = al_at(rc, 0)
    e1 = al_at(rc, 1)
    stc = al_at(rc, 2)
    t_arm = nth(2, s)
    e_arm = (nth(3, s) if al_truthy(has_else) else None)
    t_exits = xal_as_stmt_exits_p(t_arm)
    e_exits = (xal_as_stmt_exits_p(e_arm) if al_truthy(has_else) else None)
    if ((rest is None) or (al_truthy(t_exits) and al_truthy(e_exits))):
        rt = xal_as_emit_stmts([t_arm], ectx, e1, mode)
        et = tail(rt)
        e1b = [al_at(et, 0), al_at(et, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(et, 5), al_at(et, 6)]
        re = xal_as_emit_stmts(([e_arm] if al_truthy(has_else) else None), ectx, e1b, mode)
        return cons(
            xal_as_wrap_steps(
                stc,
                ("if " + cv + " then\n" + xal_as_indent(head(rt), "  ") + "\nelse\n" + xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    elif al_truthy(t_exits):
        rt = xal_as_emit_stmts([t_arm], ectx, e1, mode)
        et = tail(rt)
        e1b = [al_at(et, 0), al_at(et, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(et, 5), al_at(et, 6)]
        re = xal_as_emit_stmts((cons(e_arm, rest) if al_truthy(has_else) else rest), ectx, e1b, mode)
        return cons(
            xal_as_wrap_steps(
                stc,
                ("if " + cv + " then\n" + xal_as_indent(head(rt), "  ") + "\nelse\n" + xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    elif al_truthy(e_exits):
        rt = xal_as_emit_stmts(cons(t_arm, rest), ectx, e1, mode)
        et = tail(rt)
        e1b = [al_at(et, 0), al_at(et, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(et, 5), al_at(et, 6)]
        re = xal_as_emit_stmts([e_arm], ectx, e1b, mode)
        return cons(
            xal_as_wrap_steps(
                stc,
                ("if " + cv + " then\n" + xal_as_indent(head(rt), "  ") + "\nelse\n" + xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    else:
        return xal_as_emit_if_join(cv, stc, t_arm, e_arm, has_else, rest, ectx, e1, mode)

# Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`.
# local
def xal_as_emit_if_join(cv: str, stc: list[list[Any]], t_arm: Any, e_arm: Any, has_else: bool, rest: list[Any], ectx: list[Any], e1: list[Any], mode: list[Any]) -> tuple[str, list[Any]]:
    both = ([t_arm, e_arm] if al_truthy(has_else) else [t_arm])
    jlids = xal_as_assigned_lids(both, al_at(e1, 2))
    in_loop = (al_eq(al_at(mode, 0), sym("loop")) or al_eq(al_at(mode, 0), sym("join-brk")))
    has_brk = (xal_as_has_break_p(both) if al_truthy(in_loop) else None)
    loop_mlids = (al_at(mode, 5) if al_eq(al_at(mode, 0), sym("loop")) else (al_at(mode, 2) if al_eq(al_at(mode, 0), sym("join-brk")) else None))
    jmode = ([sym("join-brk"), jlids, loop_mlids] if al_truthy(has_brk) else [sym("join"), jlids])
    rt = xal_as_emit_stmts([t_arm], ectx, e1, jmode)
    et = tail(rt)
    e1b = [al_at(et, 0), al_at(et, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(et, 5), al_at(et, 6)]
    re = xal_as_emit_stmts(([e_arm] if al_truthy(has_else) else None), ectx, e1b, jmode)
    ee = tail(re)
    e_join = [al_at(ee, 0), al_at(ee, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(ee, 5), al_at(ee, 6)]
    fl = xal_as_fresh_lids(jlids, al_at(e_join, 3), e_join, None)
    fm = xal_as_fresh_slots(al_at(ectx, 5), al_at(al_at(fl, 2), 4), al_at(fl, 2), None)
    e_next = [
        al_at(al_at(fm, 2), 0),
        al_at(al_at(fm, 2), 1),
        al_at(e1, 2),
        al_at(fl, 1),
        al_at(fm, 1),
        al_at(al_at(fm, 2), 5),
        al_at(al_at(fm, 2), 6)
    ]
    rr = xal_as_emit_stmts(rest, ectx, e_next, mode)
    if_expr = ("(if " + cv + " then\n" + xal_as_indent(head(rt), "  ") + "\nelse\n" + xal_as_indent(head(re), "  ") + ")")
    arms = (
        ("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => " + xal_as_emit_ret_val("rv_j", "ms_j", mode) + "\n" + "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => " + xal_as_emit_break_val("ls_j", "ms_j", mode) + "\n")
        if al_truthy(has_brk)
        else ("| SRes.ok (Flow.ret rv_j) ms_j => " + xal_as_emit_ret_val("rv_j", "ms_j", mode) + "\n")
    )
    match_s = ("match " + if_expr + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + arms + "| SRes.ok (Flow.next " + xal_as_tuple_pat(al_at(fl, 0), head(rr)) + ") " + xal_as_tuple_pat(al_at(fm, 0), head(rr)) + " =>\n" + xal_as_indent(head(rr), "  "))
    return cons(xal_as_wrap_steps(stc, match_s), tail(rr))

# Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`.
def xal_as_emit_stmts(stmts: list[Any], ectx: list[Any], est: list[Any], mode: list[Any]) -> tuple[str, list[Any]]:
    if (stmts is None):
        return xal_as_emit_fallthrough(ectx, est, mode)
    else:
        s = head(stmts)
        rest = tail(stmts)
        op = head(s)
        if al_eq(op, sym("xa-as-restore-scope")):
            return xal_as_emit_stmts(rest, ectx, xal_as_replace_scope(est, nth(1, s)), mode)
        elif al_eq(op, sym("return")):
            r = xal_as_emit_expr(nth(1, s), ectx, est, None)
            e1 = al_at(r, 1)
            ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
            return cons(xal_as_wrap_steps(al_at(r, 2), xal_as_emit_ret_val(al_at(r, 0), ms, mode)), e1)
        elif al_eq(op, sym("break")):
            mlids = (al_at(mode, 5) if al_eq(al_at(mode, 0), sym("loop")) else al_at(mode, 2))
            ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at(est, 3), None))
            ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est, 4))
            return cons(xal_as_emit_break_val(ls, ms, mode), est)
        elif al_eq(op, sym("set!")):
            nm = symbol_to_string(nth(1, s))
            lid = (al_at(est, 2)).get(nm)
            r = xal_as_emit_expr(nth(2, s), ectx, est, None)
            fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1))
            e2 = xal_as_set_val(tail(fv), lid, head(fv))
            rr = xal_as_emit_stmts(rest, ectx, e2, mode)
            step = [sym("let-val"), head(fv), "Word", al_at(r, 0)]
            return cons(xal_as_wrap_steps(cons(step, al_at(r, 2)), head(rr)), tail(rr))
        elif al_eq(op, sym("progn")):
            return xal_as_emit_stmts(xal_append_fast(tail(s), rest), ectx, est, mode)
        elif al_eq(op, sym("let")):
            saved = al_at(est, 2)
            ir = xal_as_emit_let_inits(nth(1, s), ectx, saved, est, None, None)
            e1 = xal_as_apply_let_binds(al_at(ir, 0), al_at(ir, 1))
            rr = xal_as_emit_stmts(xal_append_fast(tail(tail(s)), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, e1, mode)
            return cons(xal_as_wrap_steps(al_at(ir, 2), head(rr)), tail(rr))
        elif al_eq(op, sym("let*")):
            saved = al_at(est, 2)
            br = xal_as_emit_letstar_binds(nth(1, s), ectx, est, None)
            rr = xal_as_emit_stmts(xal_append_fast(tail(tail(s)), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode)
            return cons(xal_as_wrap_steps(tail(br), head(rr)), tail(rr))
        elif al_eq(op, sym("let-mv")):
            saved = al_at(est, 2)
            br = xal_as_emit_let_mv(nth(1, s), nth(2, s), ectx, est, None)
            rr = xal_as_emit_stmts(xal_append_fast(tail(tail(tail(s))), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode)
            return cons(xal_as_wrap_steps(tail(br), head(rr)), tail(rr))
        elif al_eq(op, sym("if")):
            return xal_as_emit_if_stmt(s, rest, ectx, est, mode)
        elif al_eq(op, sym("while")):
            return xal_as_emit_while(s, rest, ectx, est, mode)
        else:
            mr = xal_as_emit_mem_stmt(s, op, ectx, est, None)
            rr = xal_as_emit_stmts(rest, ectx, head(mr), mode)
            return cons(xal_as_wrap_steps(tail(mr), head(rr)), tail(rr))

# Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list.
# local
def xal_as_seed_leaf_params(params: list[list[Any]], ms_set: dict[str, bool], est: list[Any], ro: dict[str, str], pdecls: list[tuple[str, str]]) -> list[Any]:
    if (params is None):
        return [est, ro, reverse(pdecls)]
    else:
        p = head(params)
        nm = al_at(p, 0)
        k = al_at(p, 1)
        lnm = xal_as_var_base(nm)
        if al_eq(k, sym("i64")):
            return xal_as_seed_leaf_params(tail(params), ms_set, xal_as_bind_scalar(est, nm, lnm), ro, cons(cons(lnm, "Word"), pdecls))
        elif (nm in ms_set):
            return xal_as_seed_leaf_params(tail(params), ms_set, xal_as_set_live(est, nm, lnm), ro, cons(cons(lnm, "Slice"), pdecls))
        else:
            return xal_as_seed_leaf_params(tail(params), ms_set, est, map_put(ro, nm, lnm), cons(cons(lnm, "Slice"), pdecls))

# Builds a membership map `slot-key -> t` from `mslots`.
# local
def xal_as_mslot_set(mslots: list[tuple[str, str]], acc: dict[str, bool]) -> dict[str, bool]:
    if (mslots is None):
        return acc
    else:
        return xal_as_mslot_set(tail(mslots), map_put(acc, head(head(mslots)), True))

# Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record.
# local
def xal_as_emit_leaf(lrec: list[Any], smap: dict[str, list[Any]], lmap: dict[str, list[Any]], mmio_model: str, isa_oracle: str | None, mod_name: str) -> str:
    nm = al_at(lrec, 0)
    params = al_at(lrec, 1)
    isr_p = al_at(lrec, 2)
    body = al_at(lrec, 3)
    uses_io = al_at(lrec, 4)
    mslots = al_at(lrec, 6)
    fn_id = xal_as_fn_ident(nm)
    ms_ty = xal_as_tuple_type(xal_as_mslots_types(mslots, None))
    est0 = [0, 0, {}, {}, (map_put({}, "io", "io") if al_truthy(uses_io) else {}), None, 0]
    seed = xal_as_seed_leaf_params(params, xal_as_mslot_set(mslots, {}), est0, {}, None)
    ectx = [fn_id, smap, lmap, mmio_model, isa_oracle, mslots, uses_io, ms_ty, al_at(seed, 1), mod_name]
    rr = xal_as_emit_stmts(body, ectx, al_at(seed, 0), [sym("fn")])
    body_s = head(rr)
    loops = reverse(al_at(tail(rr), 5))
    p_base = xal_as_fmt_param_list(al_at(seed, 2), body_s, None)
    p_io = (
        [
            xal_as_fmt_param("oracle", "σ → IoOp → IoReply × σ", body_s),
            xal_as_fmt_param("io", "IoEnv σ", body_s)
        ]
        if al_truthy(uses_io)
        else None
    )
    p_all = xal_append_fast((["{σ : Type}"] if al_truthy(uses_io) else None), xal_append_fast(p_base, p_io))
    sig_args = ("" if (p_all is None) else (" " + xal_join(p_all, " ")))
    isr_hdr = ("-- (attrs isr)\n" if al_truthy(isr_p) else "")
    fdef = (isr_hdr + "def " + fn_id + sig_args + " : SRes Word (" + ms_ty + ") :=\n" + xal_as_indent(body_s, "  "))
    blocks = xal_append_fast(loops, [fdef])
    return xal_join(blocks, "\n\n")

# Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`.
# local
def xal_as_emit_struct_consts(srec: list[Any]) -> str:
    snm = xal_as_fn_ident(al_at(srec, 0))
    sz = al_at(srec, 1)
    flist = al_at(srec, 4)
    hdr = ("def " + snm + "_sizeof : Word := " + xal_as_emit_lit(sz))
    fdefs = xal_as_emit_field_consts(snm, flist, None)
    return xal_join(cons(hdr, fdefs), "\n")

# Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct.
# local
def xal_as_emit_field_consts(snm: str, flist: list[list[Any]], acc: list[str]) -> list[str]:
    if (flist is None):
        return reverse(acc)
    else:
        f = head(flist)
        fid = xal_as_fn_ident(al_at(f, 0))
        return xal_as_emit_field_consts(snm, tail(flist), cons(("def " + snm + "_off_" + fid + " : Word := " + xal_as_emit_lit(al_at(f, 1))), acc))

# Emits Lean code for all structs in `slist`.
# local
def xal_as_emit_structs(slist: list[list[Any]], acc: list[str]) -> list[str]:
    if (slist is None):
        return reverse(acc)
    else:
        return xal_as_emit_structs(tail(slist), cons(xal_as_emit_struct_consts(head(slist)), acc))

# Emits Lean code for all leaves in topological order.
# local
def xal_as_emit_leaves(leaves: list[list[Any]], smap: dict[str, list[Any]], lmap: dict[str, list[Any]], mmio_model: str, isa_oracle: str | None, mod_name: str, acc: list[str]) -> list[str]:
    if (leaves is None):
        return reverse(acc)
    else:
        return xal_as_emit_leaves(tail(leaves), smap, lmap, mmio_model, isa_oracle, mod_name, cons(xal_as_emit_leaf(head(leaves), smap, lmap, mmio_model, isa_oracle, mod_name), acc))

# Counts ISR and privileged leaves in an analyzed leaf list for `--stats`.
# local
def xal_as_count_leaf_flags(leaves: list[list[Any]], isr: int, priv: int) -> tuple[int, int]:
    if (leaves is None):
        return cons(isr, priv)
    else:
        l = head(leaves)
        return xal_as_count_leaf_flags(tail(leaves), (al_wrap((isr + 1)) if al_truthy(al_at(l, 2)) else isr), (al_wrap((priv + 1)) if al_truthy(al_at(l, 7)) else priv))

# Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`.
def xal_as_emit_module(amod: list[Any], cfg: dict[str, Any]) -> list[Any]:
    slist = al_at(amod, 0)
    smap = al_at(amod, 1)
    leaves = al_at(amod, 2)
    lmap = al_at(amod, 3)
    uses_unchk = al_at(amod, 4)
    mod_name = al_map_get_or(cfg, "module", "AlienSExtracted")
    import_pre = al_map_get_or(cfg, "import-prelude", None)
    pre_mod = al_map_get_or(cfg, "prelude-module", "AlienSModel")
    mmio_model = al_map_get_or(cfg, "mmio-model", "trace")
    isa_oracle = al_map_get_or(cfg, "isa-oracle", None)
    hdr = ("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n" + "-- mmio_model=" + mmio_model + " isa_oracle=" + ("none" if (isa_oracle is None) else isa_oracle) + "\n" + (
        "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n"
        if al_truthy(uses_unchk)
        else ""
    ) + "\n" + (
        ("import " + pre_mod + "\n\nnamespace " + mod_name + "\n\nopen " + pre_mod + "\n\n")
        if al_truthy(import_pre)
        else ("namespace " + mod_name + "\n\n" + xal_as_prelude_body() + "\n")
    ))
    s_parts = xal_as_emit_structs(slist, None)
    l_parts = xal_as_emit_leaves(leaves, smap, lmap, mmio_model, isa_oracle, mod_name, None)
    all_parts = xal_append_fast(s_parts, l_parts)
    body = xal_join(all_parts, "\n\n")
    out = (hdr + body + "\n\nend " + mod_name + "\n")
    fcnt = xal_as_count_leaf_flags(leaves, 0, 0)
    stats = [
        xal_proper_list_len(slist),
        xal_proper_list_len(leaves),
        head(fcnt),
        tail(fcnt),
        xal_count_lines(out)
    ]
    return [out, stats]

