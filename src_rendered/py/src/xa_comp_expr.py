# [Alien pure view (python) | 824 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of integer hardware register indices for expression codegen.
type XaCompExprRegList = list[int]

# List of strings used for expression codegen labels and identifiers.
type XaCompExprStrList = list[str]

# Generic list of `(a . b)` pairs for expression codegen binding tables.
type XaCompExprPairList[A, B] = list[tuple[A, B]]

# Discovered pure macro (via alien-fmt --discover-macros)
# Convenience macro that rewinds the slot cursor on the context returned in the car of a codegen result pair.
# macro
def xa_ctx_restore_car(saved, res):
    return [sym("xa-ctx-restore-slot"), saved, [sym("car"), res]]

# Append a single encoded IR instruction into the current compilation module's code buffer.
def xa_emit_seq(mod, ins):
    return xa_cmod_emit(ins, mod)

# Emit RDTSC function-exit cycle accounting before a non-leaf return when profiling instrumentation is enabled.
def xa_emit_prof_exit_in(ctx, mod):
    if (xa_cmod_xcmprof(mod) is None):
        return mod
    else:
        fn = xa_fnctx_xfcfn(ctx)
        if al_equal(al_len(fn), 0):
            return mod
        else:
            frec = xa_sb_get_val(fn, xa_cmod_xcmfuns(mod))
            if (frec is None):
                return mod
            else:
                fid = head(frec)
                tlbl = xa_cat3("xpc_", str(fid), "_t")
                return xa_emit(
                    mod,
                    mov_rr(11, 0),
                    mov_rm(10, 4, 0),
                    mov_mr(4, 0, 2),
                    rdtsc(),
                    shl_ri(2, 32),
                    or_rr(0, 2),
                    sub_rr(0, 10),
                    mov_rrip(10, tlbl),
                    add_rr(10, 0),
                    mov_ripr(tlbl, 10),
                    mov_rm(2, 4, 0),
                    mov_rr(0, 11)
                )

# Zero the thread-local multi-value frame marker (gs:[224]) when a single-value expression sits in mv-let tail mode.
def xa_clear_mv_if2(intail, mod):
    if (not al_equal(intail, 2)):
        return mod
    else:
        m1 = xa_emit(mod, mov_ri(11, 0))
        return xa_emit(m1, mov_gsr(224, 11))

# Emit a runtime type guard check against a register, bypassing untyped or boolean annotations.
def xa_cg_emit_type_guard(pt, reg, scr, scr2, allowbig, mod):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return mod
    else:
        lp = xa_cmod_label(".Ltg", mod)
        lok = head(lp)
        mod1 = tail(lp)
        nc = xa_emit_type_guard_core(pt, reg, scr, scr2, lok, allowbig, mod1, xa_cmod_xcmcode(mod1))
        return cons(nc, tail(mod1))

# Check whether the current function is declared to return exactly one value (scalar return contract).
def xa_cg_scalar_return_p(ctx, mod):
    return al_equal(xa_cmod_declared_retcnt(xa_fnctx_xfcfn(ctx), mod), 1)

# Map legacy return-guard + scalar-return flag to rt_tail_guard descriptor code:
# nil (plain tail jump), 0..16 (O(1)-stack trampoline), or 'unsupported (struct/ADT guard).
def xa_cg_tail_guard_code(rg, scalar_p):
    if (rg is None):
        if al_truthy(scalar_p):
            return 0
        else:
            return None
    elif al_equal(rg, 1):
        return 1
    elif al_equal(rg, "f64"):
        return 2
    elif al_equal(rg, "str"):
        return 3
    elif al_equal(rg, "sym"):
        return 4
    elif al_equal(rg, "pair"):
        return 5
    elif al_equal(rg, "list"):
        return 6
    elif al_equal(rg, "vec"):
        return 7
    elif al_equal(rg, "map"):
        return 8
    elif al_equal(rg, "fn"):
        return 9
    elif al_equal(rg, "slice"):
        return 10
    elif al_equal(rg, "pid"):
        return 11
    elif al_equal(rg, "i64-vec"):
        return 12
    elif al_equal(rg, "f64-vec"):
        return 13
    elif al_equal(rg, "f32-vec"):
        return 14
    elif al_equal(rg, "i32-vec"):
        return 15
    elif al_equal(rg, "u8-vec"):
        return 16
    else:
        return sym("unsupported")

# True when a direct callee already enforces caller's return type guard `rg` itself.
def xa_cg_callee_covers_retguard_p(callee, rg, mod):
    if (rg is None):
        return True
    else:
        crt = xa_typ_fn_ret(callee, mod)
        if (al_equal(crt, rg) and al_equal(xa_cmod_declared_retcnt(callee, mod), 1)):
            if al_equal(rg, 1):
                frec = xa_sb_get_val(callee, xa_cmod_xcmfuns(mod))
                return (al_bool((not (frec is None))) and al_bool((xa_body_is_raw_i64_ref_p(nth(3, frec)) is None)))
            else:
                return True
        else:
            return None

# Classify a direct tail call as `'tail-jmp` (covered single-return) or `'scalar-tail` (needs truncation/guard).
def xa_cg_call_tail_mode(callee, intail, ctx, mod):
    if (not al_equal(intail, True)):
        return intail
    else:
        rg = xa_cmod_retguard(mod)
        need_trunc = (
            al_bool((not al_truthy(xa_o2_callee_single_ret_p(callee, mod))))
            if al_truthy(xa_cg_scalar_return_p(ctx, mod))
            else None
        )
        need_rg = (
            al_bool((not (rg is None))) and
            al_bool((not al_truthy(xa_cg_callee_covers_retguard_p(callee, rg, mod))))
        )
        if ((need_trunc is None) and (need_rg is None)):
            return sym("tail-jmp")
        else:
            return sym("scalar-tail")

# Finalize expression codegen in tail or mv-let mode by clearing MV state, checking return guards, and emitting epilogue/ret.
def xa_finish_tail(intail, ctx, mod):
    if al_equal(intail, 2):
        return xa_clear_mv_if2(2, mod)
    elif (al_equal(intail, True) is None):
        return mod
    else:
        rg = xa_cmod_retguard(mod)
        m0 = (xa_clear_mv_if2(2, mod) if al_truthy(xa_cg_scalar_return_p(ctx, mod)) else mod)
        mg = (m0 if (rg is None) else xa_cg_emit_type_guard(rg, 0, 11, 10, None, m0))
        if al_truthy(xa_fnctx_xfcleaf(ctx)):
            return xa_emit(mg, ret())
        else:
            mp = xa_emit_prof_exit_in(ctx, mg)
            nc = xa_rt_epi_onto(xa_cmod_xcmcode(mp))
            return xa_cmod_upd(mp, _code, nc)

# Load a lexical binding from its register, stack frame slot, raw-sp slot, or closure environment slot into a target register.
def xa_emit_load_loc(loc, reg, mod):
    kind = head(loc)
    idx = nth(1, loc)
    if al_equal(kind, 0):
        return xa_emit(mod, mov_rr(reg, idx))
    elif al_equal(kind, 1):
        return xa_emit(mod, mov_rm(reg, 5, xa_slot_off(idx)))
    elif al_equal(kind, 4):
        return xa_emit(mod, mov_rm(reg, 4, (idx * 8)))
    else:
        i8 = (idx * 8)
        off = (36 + i8)
        mod2 = xa_emit(mod, mov_rm(reg, 5, -40))
        return xa_emit(mod2, mov_rm(reg, reg, off))

# Read a lexical variable into a general-purpose register, boxing unboxed XMM f64 locals on the fly.
def xa_emit_read_var(loc, reg, mod):
    if al_equal(head(loc), 3):
        m1 = xa_emit(mod, movsd_xx(0, nth(1, loc)))
        m2 = xa_cg_f64_box_xmm0(m1)
        if al_equal(reg, 0):
            return m2
        else:
            return xa_emit(m2, mov_rr(reg, 0))
    else:
        return xa_emit_load_loc(loc, reg, mod)

# Store a register value into a mutable lexical binding's register, frame slot, or sp-relative slot.
def xa_emit_store_loc(loc, reg, mod):
    kind = head(loc)
    idx = nth(1, loc)
    if al_equal(kind, 0):
        return xa_emit(mod, mov_rr(idx, reg))
    elif al_equal(kind, 2):
        raise RuntimeError("Compiler error: unboxed closure slot store")
    elif al_equal(kind, 4):
        return xa_emit(mod, mov_mr(4, (idx * 8), reg))
    else:
        return xa_emit(mod, mov_mr(5, xa_slot_off(idx), reg))

# Resolve the data label for a top-level global variable slot in standalone or XAO mode.
def xa_glob_lbl_of(gid, gname, mod):
    if al_equal(al_len(xa_cmod_xcmobjpfx(mod)), 0):
        return ("xg_" + str(gid))
    else:
        return ("xg:" + gname)

# Materialize any quoted datum into a register, using immediate encodings for atoms and interned quote slots for aggregates.
def xa_cg_quote_into(qval, reg, mod):
    if (qval is None):
        return xa_emit(mod, mov_ri(reg, 7))
    elif numberp(qval):
        return xa_cg_int_into(qval, reg, mod)
    elif stringp(qval):
        return xa_cg_str_into(qval, reg, mod)
    elif symbolp(qval):
        return xa_cg_sym_lit_into(str(qval), reg, mod)
    else:
        pair = xa_cmod_add_quote(qval, mod)
        qid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xq_", qid, mod2)
        return xa_emit(mod2, mov_rrip(reg, lbl))

# Compile a `(quote ...)` expression into rax and apply tail-position finalization.
def xa_cg_quote(qval, intail, ctx, mod):
    __th_1 = mod
    __th_2 = xa_clear_mv_if2(intail, __th_1)
    __th_3 = xa_cg_quote_into(qval, 0, __th_2)
    __th_4 = xa_finish_tail(intail, ctx, __th_3)
    return cons(ctx, __th_4)

# Load a variable reference into a target register, resolving locals, `__xa_b_` builtin aliases, `t`/`nil`, functions, and builtins.
def xa_cg_var_into(vname, reg, ctx, mod):
    loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))
    if (al_bool((loc is None)) is None):
        return xa_emit_read_var(loc, reg, mod)
    elif al_truthy(xa_bi_alias_p(vname)):
        bn = al_sub(vname, 7, al_len(vname))
        binfo = xa_builtin_info(bn)
        if (al_bool((binfo is None)) is None):
            return xa_cg_var_builtin_into(nth(2, binfo), reg, xa_cg_cap_guard(bn, ctx, mod))
        else:
            raise RuntimeError(("Unbound variable: " + vname))
    elif al_equal(vname, "t"):
        return xa_emit(mod, mov_rrip(reg, "rt_val_t"))
    elif al_equal(vname, "nil"):
        return xa_emit(mod, mov_ri(reg, 7))
    else:
        frec = xa_sb_get_val(vname, xa_cmod_xcmfuns(mod))
        if (not (frec is None)):
            return xa_cg_var_fun_into(head(frec), vname, reg, mod)
        else:
            binfo = xa_builtin_info(vname)
            if (al_bool((binfo is None)) is None):
                return xa_cg_var_builtin_into(nth(2, binfo), reg, xa_cg_cap_guard(vname, ctx, mod))
            else:
                raise RuntimeError(("Unbound variable: " + vname))

# Direct calls must pass exactly the callee's parameters (missing arguments would otherwise be taken from whatever
# the argument registers still hold). Checked before any inlining / fast-path decision, identically at -O1 and -O2.
def xa_cg_arity_guard_fn(hname, frec, args, mod):
    ar = nth(1, frec)
    if (ar < 0):
        return mod
    else:
        ok = xa_arity_check(hname, cons(ar, ar), xa_list_len(args))
        return mod

# Enforce compile-time builtin call arity against the builtin's allowed range before any fast-path lowering.
def xa_cg_arity_guard_bi(hname, binfo, args, mod):
    ok = xa_arity_check(hname, xa_builtin_arity_range(hname, head(binfo)), xa_list_len(args))
    return mod

# Defense in depth: codegen itself refuses to emit a capability-gated builtin that the (pre-/post-optimizer)
# capability walk did not allow, so an optimizer bug can never turn into a capability bypass.
def xa_cg_cap_guard(hname, ctx, mod):
    cspec = xa_cmod_caps(mod)
    if (cspec is None):
        return mod
    else:
        rc = xa_op_required_cap(hname)
        if ((not (rc is None)) and (xa_cap_allowed_p(rc, tail(cspec)) is None)):
            raise RuntimeError(("Capability error in codegen: " + (hname + (" requires capability " + rc))))
        else:
            return mod

# Load a tagged first-class closure pointer (tag 4) for a top-level user function into a register.
def xa_cg_var_fun_into(fid, fname, reg, mod):
    lbl = xa_clo_lbl_of(fid, fname, mod)
    mod2 = xa_emit(mod, lea_rip(reg, lbl))
    return xa_emit(mod2, add_ri(reg, 4))

# Load a tagged first-class closure pointer (tag 4) for a runtime builtin stub into a register.
def xa_cg_var_builtin_into(clbl, reg, mod):
    mod2 = xa_emit(mod, lea_rip(reg, clbl))
    return xa_emit(mod2, add_ri(reg, 4))

# Compile a variable reference expression into rax and finish tail handling.
def xa_cg_var(vname, intail, ctx, mod):
    __th_1 = mod
    __th_2 = xa_clear_mv_if2(intail, __th_1)
    __th_3 = xa_cg_var_into(vname, 0, ctx, __th_2)
    __th_4 = xa_finish_tail(intail, ctx, __th_3)
    return cons(ctx, __th_4)

# Predicate for side-effect-free atomic expressions (literals, symbols, quotes, vector literals) evaluable without clobbering temporaries.
def xa_atom_p(expr):
    if (expr is None):
        return True
    elif numberp(expr):
        return True
    elif stringp(expr):
        return True
    elif symbolp(expr):
        return True
    elif (pairp(expr) is None):
        return True
    else:
        hd = head(expr)
        if (symbolp(hd) and al_equal(str(hd), "quote")):
            return True
        elif (symbolp(hd) and al_equal(str(hd), "__xa_vec_lit")):
            return True
        else:
            return None

# Context-aware atomic predicate that excludes unboxed XMM f64 locals because reading them allocates a heap box.
def xa_atom_in_p(expr, ctx):
    if symbolp(expr):
        loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
        if ((al_bool((loc is None)) is None) and al_equal(head(loc), 3)):
            return None
        else:
            return True
    else:
        return xa_atom_p(expr)

# Check that every expression in a list is context-atomically evaluable without clobbering calls.
def xa_all_atoms_in_p(xs, ctx):
    if (xs is None):
        return True
    elif (xa_atom_in_p(head(xs), ctx) is None):
        return None
    else:
        return xa_all_atoms_in_p(tail(xs), ctx)

# Emit code to load an atomic expression directly into a chosen register without touching stack spill slots.
def xa_emit_atom_into(expr, reg, ctx, mod):
    if (expr is None):
        return xa_emit(mod, mov_ri(reg, 7))
    elif numberp(expr):
        return xa_cg_int_into(expr, reg, mod)
    elif stringp(expr):
        return xa_cg_str_into(expr, reg, mod)
    elif symbolp(expr):
        return xa_cg_var_into(str(expr), reg, ctx, mod)
    elif (pairp(expr) is None):
        return xa_emit(mod, mov_ri(reg, 7))
    else:
        hd = head(expr)
        if (symbolp(hd) and al_equal(str(hd), "__xa_vec_lit")):
            return xa_cg_quote_into(expr, reg, mod)
        else:
            return xa_cg_quote_into(nth(1, expr), reg, mod)

# Return the GPR id (non-rax) holding an immutable, unboxed lexical symbol in `ctx`, or `nil`.
def xa_cg_reg_atom(expr, ctx):
    if (symbolp(expr) is None):
        return None
    else:
        sname = str(expr)
        loc = xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx))
        if ((al_bool((loc is None)) is None) and
            al_equal(head(loc), 0) and
            al_equal(nth(2, loc), 0) and
            (not al_equal(nth(1, loc), 0)) and
            (xa_avl_get(sname, xa_fnctx_xfcboxed(ctx)) is None) and
            (xa_avl_get(sname, xa_fnctx_xfcmut(ctx)) is None)):
            return nth(1, loc)
        else:
            return None

# Check whether a register id is callee-saved (`rbx`=3, `r14`=14, `r15`=15).
def xa_cg_callee_saved_p(r):
    return (al_equal(r, 3) or (al_equal(r, 14) or al_equal(r, 15)))

# Test whether an atomic expression is pure and immutable across subexpression evaluation.
def xa_cg_atom_pure_p(expr, ctx):
    if (expr is None):
        return True
    elif numberp(expr):
        return True
    elif stringp(expr):
        return True
    elif symbolp(expr):
        sname = str(expr)
        return (
            al_bool((xa_avl_get(sname, xa_fnctx_xfcmut(ctx)) is None)) and
            al_bool((xa_avl_get(sname, xa_fnctx_xfcboxed(ctx)) is None))
        )
    elif (pairp(expr) and symbolp(head(expr)) and al_equal(str(head(expr)), "quote")):
        return True
    else:
        return None

# Evaluate a two-argument expression pair into rdi (7) and rsi (6), spilling the first only when both operands are non-atomic.
def xa_cg_pair_args(e1, e2, ctx, mod):
    if al_truthy(xa_atom_in_p(e2, ctx)):
        return xa_cg_pair_args_atom(e1, e2, ctx, mod)
    elif (al_truthy(xa_atom_in_p(e1, ctx)) and al_truthy(xa_cg_atom_pure_p(e1, ctx))):
        saved = xa_fnctx_xfcslot(ctx)
        r2 = xa_cg_expr(e2, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r2)
        __th_1 = xa_emit(tail(r2), mov_rr(6, 0))
        __th_2 = xa_emit_atom_into(e1, 7, ctx1, __th_1)
        return cons(ctx1, __th_2)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slot(ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(e1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr(e2, None, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, r2)
        return cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(s0))))

# Check whether any active lexical binding in `env` lives in an unboxed XMM register (`kind 3`).
def xa_env_has_xmm_p(env):
    if (env is None):
        return None
    elif al_equal(head(tail(head(env))), 3):
        return True
    else:
        return xa_env_has_xmm_p(tail(env))

# Match an `-O2` typed `(i64-vec-ref v i)` or `(at v i)` where `v` is proven `i64-vec` and `i` is a fixnum.
def xa_o2_typed_i64vecref_p(expr, ctx, mod):
    return (
        (
            (
                (
                    lambda hn, args:
                        (
                            (
                                (
                                    (
                                        xa_expr_fixnum_p(nth(1, args), ctx, mod)
                                        if al_equal(xa_expr_type(head(args), ctx, mod), "i64-vec")
                                        else None
                                    )
                                    if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))
                                    else None
                                )
                                if al_equal(xa_list_len(args), 2)
                                else None
                            )
                            if (al_equal(hn, "i64-vec-ref") or al_equal(hn, "at"))
                            else None
                        )
                )(str(head(expr)), tail(expr))
                if symbolp(head(expr))
                else None
            )
            if pairp(expr)
            else None
        )
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )

# Match an `-O2` typed `u8-vec-ref`/`i32-vec-ref` or `(at v i)` on `u8-vec`/`i32-vec` with a fixnum index.
def xa_o2_typed_pvecref_p(hn, args, argc, ctx, mod):
    return (
        (
            (
                xa_expr_fixnum_p(nth(1, args), ctx, mod)
                if al_truthy((
                    True
                    if (al_equal(hn, "u8-vec-ref") and al_equal(xa_expr_type(head(args), ctx, mod), "u8-vec"))
                    else (
                        True
                        if (al_equal(hn, "i32-vec-ref") and al_equal(xa_expr_type(head(args), ctx, mod), "i32-vec"))
                        else (
                            (
                                lambda vt:
                                    (al_equal(vt, "u8-vec") or al_equal(vt, "i32-vec"))
                            )(xa_expr_type(head(args), ctx, mod))
                            if al_equal(hn, "at")
                            else None
                        )
                    )
                ))
                else None
            )
            if al_equal(argc, 2)
            else None
        )
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )

# Tail-recursive worklist verifier proving an expression tree consists solely of atoms and pure inline `fx*` or zero-call typed-load ops.
def xa_cg_fx_tree_loop(wl, steps, ctx, mod):
    if (wl is None):
        return True
    elif (steps <= 0):
        return None
    else:
        expr = head(wl)
        rem = tail(wl)
        if al_truthy(xa_atom_in_p(expr, ctx)):
            return xa_cg_fx_tree_loop(rem, (steps - 1), ctx, mod)
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            argc = xa_list_len(args)
            if (xa_unshadowed_builtin_p(hn, ctx, mod) is None):
                return None
            elif (al_equal(argc, 1) and al_equal(hn, "fx-")):
                a0 = head(args)
                if al_truthy(xa_o2_typed_i64vecref_p(a0, ctx, mod)):
                    return xa_cg_fx_tree_loop(cons(head(tail(a0)), cons(nth(1, tail(a0)), rem)), (steps - 1), ctx, mod)
                else:
                    return xa_cg_fx_tree_loop(cons(a0, rem), (steps - 1), ctx, mod)
            elif (al_equal(argc, 2) and
                (al_equal(hn, "fx+") or
                    al_equal(hn, "fx-") or
                    al_equal(hn, "fx*") or
                    al_equal(hn, "fxand") or
                    al_equal(hn, "fxor") or
                    al_equal(hn, "fxxor") or
                    al_equal(hn, "fxshl") or
                    al_equal(hn, "fxshr"))):
                a1 = head(args)
                a2 = nth(1, args)
                w1 = (
                    cons(head(tail(a2)), cons(nth(1, tail(a2)), rem))
                    if al_truthy(xa_o2_typed_i64vecref_p(a2, ctx, mod))
                    else cons(a2, rem)
                )
                w2 = (
                    cons(head(tail(a1)), cons(nth(1, tail(a1)), w1))
                    if (al_truthy(xa_atom_in_p(a2, ctx)) and al_truthy(xa_o2_typed_i64vecref_p(a1, ctx, mod)))
                    else cons(a1, w1)
                )
                return xa_cg_fx_tree_loop(w2, (steps - 1), ctx, mod)
            elif (al_truthy(xa_cmod_o2_p(mod)) and al_equal(argc, 2) and al_equal(hn, "bytes-u32-at")):
                return xa_cg_fx_tree_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod)
            elif al_truthy(xa_o2_typed_pvecref_p(hn, args, argc, ctx, mod)):
                return xa_cg_fx_tree_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod)
            else:
                return None

# Test whether an expression is a bounded pure `fx*` tree (or direct typed `i64-vec` load) safe while holding a temporary in `r10`/`r9`/`r11`.
def xa_cg_fx_tree_p(expr, ctx, mod):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    elif al_truthy(xa_o2_typed_i64vecref_p(expr, ctx, mod)):
        return xa_cg_fx_tree_loop([head(tail(expr)), nth(1, tail(expr))], 16, ctx, mod)
    else:
        return xa_cg_fx_tree_loop([expr], 16, ctx, mod)

# Pick the first unused temporary scratch register from `(r10, r9, r11)` not occupied in `env`.
def xa_cg_pick_alu_treg(env):
    if (xa_env_uses_reg_p(env, 10) is None):
        return 10
    elif (xa_env_uses_reg_p(env, 9) is None):
        return 9
    elif (xa_env_uses_reg_p(env, 11) is None):
        return 11
    else:
        return None

# Tail-recursive worklist verifier proving an expression compiles via atomic/linear `fx*` or zero-call typed-load ops without touching `r10`.
def xa_cg_r10_free_loop(wl, steps, ctx, mod):
    if (wl is None):
        return True
    elif (steps <= 0):
        return None
    else:
        expr = head(wl)
        rem = tail(wl)
        if al_truthy(xa_atom_in_p(expr, ctx)):
            return xa_cg_r10_free_loop(rem, (steps - 1), ctx, mod)
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            argc = xa_list_len(args)
            if (xa_unshadowed_builtin_p(hn, ctx, mod) is None):
                return None
            elif (al_equal(argc, 1) and al_equal(hn, "fx-")):
                a0 = head(args)
                if al_truthy(xa_o2_typed_i64vecref_p(a0, ctx, mod)):
                    return xa_cg_r10_free_loop(cons(head(tail(a0)), cons(nth(1, tail(a0)), rem)), (steps - 1), ctx, mod)
                else:
                    return xa_cg_r10_free_loop(cons(a0, rem), (steps - 1), ctx, mod)
            elif (al_equal(argc, 2) and
                (al_equal(hn, "fx+") or
                    al_equal(hn, "fx-") or
                    al_equal(hn, "fx*") or
                    al_equal(hn, "fxand") or
                    al_equal(hn, "fxor") or
                    al_equal(hn, "fxxor") or
                    al_equal(hn, "fxshl") or
                    al_equal(hn, "fxshr"))):
                a1 = head(args)
                a2 = nth(1, args)
                if al_truthy(xa_atom_in_p(a2, ctx)):
                    if al_truthy(xa_o2_typed_i64vecref_p(a1, ctx, mod)):
                        return xa_cg_r10_free_loop(cons(head(tail(a1)), cons(nth(1, tail(a1)), rem)), (steps - 1), ctx, mod)
                    else:
                        return xa_cg_r10_free_loop(cons(a1, rem), (steps - 1), ctx, mod)
                elif (al_truthy(xa_atom_in_p(a1, ctx)) and al_truthy(xa_cg_atom_pure_p(a1, ctx))):
                    if al_truthy(xa_o2_typed_i64vecref_p(a2, ctx, mod)):
                        return xa_cg_r10_free_loop(cons(head(tail(a2)), cons(nth(1, tail(a2)), rem)), (steps - 1), ctx, mod)
                    else:
                        return xa_cg_r10_free_loop(cons(a2, rem), (steps - 1), ctx, mod)
                else:
                    return None
            elif (al_truthy(xa_cmod_o2_p(mod)) and al_equal(argc, 2) and al_equal(hn, "bytes-u32-at")):
                return xa_cg_r10_free_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod)
            elif al_truthy(xa_o2_typed_pvecref_p(hn, args, argc, ctx, mod)):
                return xa_cg_r10_free_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod)
            else:
                return None

# Test whether an expression compiles via linear `fx*` or zero-call typed-load ops without clobbering `r10`.
def xa_cg_r10_free_e2_p(expr, ctx, mod):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        return xa_cg_r10_free_loop([expr], 8, ctx, mod)

# Evaluate an expression into rax, using zero-call direct-trap fixnum loading for `-O2` typed `i64-vec` indexing.
def xa_cg_expr_fx(expr, ctx, mod):
    if al_truthy(xa_o2_typed_i64vecref_p(expr, ctx, mod)):
        return xa_cg_inline_i64vecref_fx_over(tail(expr), None, ctx, mod)
    else:
        return xa_cg_expr(expr, None, ctx, mod)

# Evaluate a two-argument expression pair into rdi (7) and rsi (6) for fixnum-only ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
def xa_cg_pair_args_fx(e1, e2, ctx, mod):
    if al_truthy(xa_atom_in_p(e2, ctx)):
        if al_truthy(xa_atom_in_p(e1, ctx)):
            __th_1 = mod
            __th_2 = xa_emit_atom_into(e1, 7, ctx, __th_1)
            __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2)
            return cons(ctx, __th_3)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr_fx(e1, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            __th_1 = xa_emit(tail(r1), mov_rr(7, 0))
            __th_2 = xa_emit_atom_into(e2, 6, ctx1, __th_1)
            return cons(ctx1, __th_2)
    elif (al_truthy(xa_atom_in_p(e1, ctx)) and al_truthy(xa_cg_atom_pure_p(e1, ctx))):
        saved = xa_fnctx_xfcslot(ctx)
        r2 = xa_cg_expr_fx(e2, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r2)
        __th_1 = xa_emit(tail(r2), mov_rr(6, 0))
        __th_2 = xa_emit_atom_into(e1, 7, ctx1, __th_1)
        return cons(ctx1, __th_2)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slot(ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(e1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr_fx(e2, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, r2)
        return cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(s0))))

# Evaluate a two-argument pair into rax (0) and rsi (6) for binary fixnum ALU ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
def xa_cg_pair_args_alu_fx(e1, e2, ctx, mod):
    if al_truthy(xa_atom_in_p(e2, ctx)):
        if al_truthy(xa_atom_in_p(e1, ctx)):
            __th_1 = mod
            __th_2 = xa_emit_atom_into(e1, 0, ctx, __th_1)
            __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2)
            return cons(ctx, __th_3)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr_fx(e1, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit_atom_into(e2, 6, ctx1, tail(r1))
            return cons(ctx1, m1)
    elif (al_truthy(xa_atom_in_p(e1, ctx)) and al_truthy(xa_cg_atom_pure_p(e1, ctx))):
        saved = xa_fnctx_xfcslot(ctx)
        r2 = xa_cg_expr_fx(e2, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r2)
        __th_1 = xa_emit(tail(r2), mov_rr(6, 0))
        __th_2 = xa_emit_atom_into(e1, 0, ctx1, __th_1)
        return cons(ctx1, __th_2)
    elif (al_truthy(xa_cmod_o2_p(mod)) and
        (xa_fnctx_xfcleaf(ctx) is None) and
        (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), 10) is None) and
        al_truthy((
            xa_cg_r10_free_loop([head(tail(e2)), nth(1, tail(e2))], 8, ctx, mod)
            if al_truthy(xa_o2_typed_i64vecref_p(e2, ctx, mod))
            else xa_cg_r10_free_e2_p(e2, ctx, mod)
        ))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(10, 0))
        r2 = xa_cg_expr_fx(e2, ctx1, m1)
        ctx2 = xa_ctx_restore_car(saved, r2)
        return cons(ctx2, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rr(0, 10)))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slot(ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(e1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr_fx(e2, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, r2)
        return cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(s0))))

# Evaluate a two-argument pair directly into rax (0) and rsi (6) for binary ALU operations without mov-rr 0 7 trampolines.
def xa_cg_pair_args_alu(e1, e2, ctx, mod):
    if al_truthy(xa_atom_in_p(e2, ctx)):
        if al_truthy(xa_atom_in_p(e1, ctx)):
            __th_1 = mod
            __th_2 = xa_emit_atom_into(e1, 0, ctx, __th_1)
            __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2)
            return cons(ctx, __th_3)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(e1, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit_atom_into(e2, 6, ctx1, tail(r1))
            return cons(ctx1, m1)
    elif (al_truthy(xa_atom_in_p(e1, ctx)) and al_truthy(xa_cg_atom_pure_p(e1, ctx))):
        saved = xa_fnctx_xfcslot(ctx)
        r2 = xa_cg_expr(e2, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r2)
        __th_1 = xa_emit(tail(r2), mov_rr(6, 0))
        __th_2 = xa_emit_atom_into(e1, 0, ctx1, __th_1)
        return cons(ctx1, __th_2)
    elif (al_truthy(xa_cmod_o2_p(mod)) and
        (xa_fnctx_xfcleaf(ctx) is None) and
        (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), 10) is None) and
        al_truthy(xa_cg_r10_free_e2_p(e2, ctx, mod))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(10, 0))
        r2 = xa_cg_expr(e2, None, ctx1, m1)
        ctx2 = xa_ctx_restore_car(saved, r2)
        return cons(ctx2, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rr(0, 10)))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slot(ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(e1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr(e2, None, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, r2)
        return cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(s0))))

# Fast path for evaluating a binary argument pair into rdi/rsi when the second operand is atomic.
def xa_cg_pair_args_atom(e1, e2, ctx, mod):
    if al_truthy(xa_atom_p(e1)):
        return xa_cg_pair_args_bothatom(e1, e2, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        __th_1 = xa_emit(tail(r1), mov_rr(7, 0))
        __th_2 = xa_emit_atom_into(e2, 6, ctx1, __th_1)
        return cons(ctx1, __th_2)

# Fast path that loads two atomic operands directly into rdi and rsi without temporaries.
def xa_cg_pair_args_bothatom(e1, e2, ctx, mod):
    __th_1 = mod
    __th_2 = xa_emit_atom_into(e1, 7, ctx, __th_1)
    __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2)
    return cons(ctx, __th_3)

# Read the current lexical `with-arena` nesting depth tracked in the fixnum/type environment.
def xa_cg_arena_depth(ctx):
    d = xa_lex_lookup("__xa_arena_depth", xa_fnctx_xfcfix(ctx))
    if numberp(d):
        return d
    else:
        return 0

# Record or clear FBIP unique-ownership metadata (tagged with arena depth) for a newly bound variable.
def xa_uq_fix_extend(vn, rhs, adepth, fix):
    k = ("__u:" + vn)
    if al_truthy(xa_uq_wrap_p(rhs)):
        return cons(cons(k, cons(head(tail(rhs)), adepth)), fix)
    elif (xa_lex_lookup(k, fix) is None):
        return fix
    else:
        return cons(cons(k, None), fix)

# Invalidate any outer FBIP unique-ownership entry when a variable name is shadowed.
def xa_uq_shadow_fix1(vn, fix):
    k = ("__u:" + vn)
    if (xa_lex_lookup(k, fix) is None):
        return fix
    else:
        return cons(cons(k, None), fix)

# Invalidate outer FBIP unique-ownership entries for a list of newly bound parameter or pattern names.
def xa_uq_shadow_fix_vars(vars, fix):
    if (vars is None):
        return fix
    else:
        return xa_uq_shadow_fix_vars(tail(vars), xa_uq_shadow_fix1(str(head(vars)), fix))

# Return the FBIP container kind of a uniquely owned immutable local variable if it belongs to the current arena depth.
def xa_cg_unique_base(expr, ctx):
    if (symbolp(expr) is None):
        return None
    else:
        vn = str(expr)
        if ((not (xa_avl_get(vn, xa_fnctx_xfcmut(ctx)) is None)) or
            (not (xa_avl_get(vn, xa_fnctx_xfcboxed(ctx)) is None))):
            return None
        else:
            ent = xa_lex_lookup(("__u:" + vn), xa_fnctx_xfcfix(ctx))
            if (pairp(ent) and al_equal(tail(ent), xa_cg_arena_depth(ctx))):
                return head(ent)
            else:
                return None

# Identify builtins that always allocate a fresh unique container (vec, map, or typed numeric vec) eligible for FBIP reuse.
def xa_cg_fresh_prod_base(hn, argc):
    if al_equal(hn, "vec"):
        return "vec"
    elif ((al_equal(hn, "make-map") or al_equal(hn, "map")) and al_equal(argc, 0)):
        return "map"
    elif ((al_equal(argc, 2) and al_equal(hn, "i64-vec-make")) or
        (al_equal(argc, 1) and al_equal(hn, "i64-vec-from-list"))):
        return "i64-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "f64-vec-from-list")) or
        (al_equal(argc, 2) and
            (al_equal(hn, "f64-vec-add") or al_equal(hn, "f64-vec-mul") or al_equal(hn, "f64-vec-scale")))):
        return "f64-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "f32-vec-from-list")) or
        (al_equal(argc, 2) and
            (al_equal(hn, "f32-vec-make") or al_equal(hn, "f32-vec-add") or al_equal(hn, "f32-vec-scale")))):
        return "f32-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "i32-vec-from-list")) or
        (al_equal(argc, 2) and (al_equal(hn, "i32-vec-make") or al_equal(hn, "i32-vec-add")))):
        return "i32-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "u8-vec-from-list")) or
        (al_equal(argc, 2) and al_equal(hn, "u8-vec-make"))):
        return "u8-vec"
    else:
        return None

# Return the target container argument index for functional update builtins that preserve uniqueness along update chains.
def xa_cg_chain_upd_idx(hn, argc):
    if (al_equal(argc, 3) and al_equal(hn, "f64-vec-axpy")):
        return 2
    elif (al_equal(argc, 3) and
        (al_equal(hn, "put") or
            al_equal(hn, "vec-set") or
            al_equal(hn, "i64-vec-set") or
            al_equal(hn, "f64-vec-set") or
            al_equal(hn, "f32-vec-set") or
            al_equal(hn, "i32-vec-set") or
            al_equal(hn, "u8-vec-set") or
            al_equal(hn, "map-put"))):
        return 0
    else:
        return -1

# Infer whether an expression yields a uniquely owned container (via local ownership, unique-returning callees, or fresh/chained ops).
def xa_cg_unique_expr_base(expr, ctx, mod):
    if symbolp(expr):
        return xa_cg_unique_base(expr, ctx)
    elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        args = tail(expr)
        if al_equal(hn, "__xa_uniq"):
            if pairp(tail(args)):
                return xa_cg_unique_expr_base(nth(1, args), ctx, mod)
            else:
                return None
        elif (not (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx)) is None)):
            return None
        else:
            uhit = xa_uq_utbl_get(hn, xa_cmod_utbl(mod))
            if (not (uhit is None)):
                if ((tail(uhit) is None) or (tail(tail(uhit)) is None)):
                    return None
                else:
                    return tail(tail(uhit))
            elif al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod))):
                return None
            else:
                argc = xa_list_len(args)
                fp = xa_cg_fresh_prod_base(hn, argc)
                if (not (fp is None)):
                    return fp
                else:
                    ui = xa_cg_chain_upd_idx(hn, argc)
                    if (ui >= 0):
                        return xa_cg_unique_expr_base(nth(ui, args), ctx, mod)
                    else:
                        return None

# Map a uniquely owned container kind to its in-place FBIP runtime update entry point.
def xa_cg_fbip_put_lbl(ubase):
    if al_equal(ubase, "map"):
        return "rt_fbip_map_put"
    elif al_equal(ubase, "i64-vec"):
        return "rt_fbip_i64_vec_set"
    elif al_equal(ubase, "f64-vec"):
        return "rt_fbip_f64_vec_set"
    elif al_equal(ubase, "f32-vec"):
        return "rt_fbip_f32_vec_set"
    elif al_equal(ubase, "i32-vec"):
        return "rt_fbip_i32_vec_set"
    elif al_equal(ubase, "u8-vec"):
        return "rt_fbip_u8_vec_set"
    elif al_equal(ubase, "vec"):
        return "rt_fbip_vec_set"
    else:
        return None

# Select an in-place FBIP runtime entry point for 3-argument vector/map update builtins when the target is provably unique.
def xa_cg_fbip_3arg_lbl(hname, args, ctx, mod):
    if al_equal(hname, "f64-vec-axpy"):
        if (not (xa_cg_unique_expr_base(nth(2, args), ctx, mod) is None)):
            return "rt_fbip_f64_vec_axpy"
        else:
            return None
    elif ((al_equal(hname, "vec-set") or
            al_equal(hname, "i64-vec-set") or
            al_equal(hname, "f64-vec-set") or
            al_equal(hname, "f32-vec-set") or
            al_equal(hname, "i32-vec-set") or
            al_equal(hname, "u8-vec-set") or
            al_equal(hname, "map-put")) and
        (not (xa_cg_unique_expr_base(head(args), ctx, mod) is None))):
        if al_equal(hname, "vec-set"):
            return "rt_fbip_vec_set"
        elif al_equal(hname, "i64-vec-set"):
            return "rt_fbip_i64_vec_set"
        elif al_equal(hname, "f64-vec-set"):
            return "rt_fbip_f64_vec_set"
        elif al_equal(hname, "f32-vec-set"):
            return "rt_fbip_f32_vec_set"
        elif al_equal(hname, "i32-vec-set"):
            return "rt_fbip_i32_vec_set"
        elif al_equal(hname, "u8-vec-set"):
            return "rt_fbip_u8_vec_set"
        else:
            return "rt_fbip_map_put"
    else:
        return None

# Return the final expression in a sequence of forms to inspect a `with-arena` body's result shape.
def xa_arena_last_form(forms):
    if ((forms is None) or (pairp(forms) is None)):
        return None
    elif (tail(forms) is None):
        return head(forms)
    else:
        return xa_arena_last_form(tail(forms))

# Join two multi-value exit classifications (`single`, `mv`, `dyn`) across control-flow branches.
def xa_arena_mv_join(cur, prev):
    if (prev is None):
        return cur
    elif al_eq(cur, prev):
        return cur
    else:
        return sym("dyn")

# Iteratively classify whether a `with-arena` body exits with a single value, multiple values, or dynamically unknown arity.
def xa_arena_mv_kind_loop(stk, kind):
    if al_eq(kind, sym("dyn")):
        return sym("dyn")
    elif (stk is None):
        if (kind is None):
            return sym("single")
        else:
            return kind
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
        elif (symbolp(head(e)) is None):
            return sym("dyn")
        else:
            hn = str(head(e))
            eargs = tail(e)
            if al_equal(hn, "values"):
                nv = xa_list_len(eargs)
                return xa_arena_mv_kind_loop(rem, xa_arena_mv_join((sym("mv") if (nv >= 2) else sym("single")), kind))
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                if (eargs is None):
                    return xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                else:
                    return xa_arena_mv_kind_loop(cons(xa_arena_last_form(eargs), rem), kind)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                body = (tail(eargs) if pairp(eargs) else None)
                if (body is None):
                    return xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                else:
                    return xa_arena_mv_kind_loop(cons(xa_arena_last_form(body), rem), kind)
            elif al_equal(hn, "mv-let"):
                body = (tail(tail(eargs)) if (pairp(eargs) and pairp(tail(eargs))) else None)
                if (body is None):
                    return xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                else:
                    return xa_arena_mv_kind_loop(cons(xa_arena_last_form(body), rem), kind)
            elif al_equal(hn, "__xa_uniq"):
                inner = (nth(1, eargs) if pairp(tail(eargs)) else None)
                return xa_arena_mv_kind_loop(cons(inner, rem), kind)
            elif al_equal(hn, "if"):
                thn = (nth(1, eargs) if pairp(tail(eargs)) else None)
                els = (nth(2, eargs) if pairp(tail(tail(eargs))) else None)
                return xa_arena_mv_kind_loop(cons(thn, cons(els, rem)), kind)
            elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "lambda")):
                return xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
            else:
                return sym("dyn")

# Decide whether a `with-arena` block can use single-value exit, multi-value exit, or a runtime MV check.
def xa_arena_exit_kind(args, intail):
    if al_equal(intail, 3):
        return sym("mv")
    elif (al_equal(intail, True) or al_equal(intail, 2)):
        if (args is None):
            return sym("single")
        else:
            return xa_arena_mv_kind_loop([xa_arena_last_form(args)], None)
    else:
        return sym("single")

# Compile `(with-arena ...)`: enter the arena, compile body at incremented depth, scrub dead roots, and evacuate results on exit.
def xa_cg_with_arena(args, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    subt = xa_catch_sub_tail(intail)
    ekind = xa_arena_exit_kind(args, intail)
    m0 = xa_clear_mv_if2(subt, xa_emit(mod, call("rt_arena_enter")))
    actx = xa_ctx_with_fix(ctx, cons(cons("__xa_arena_depth", (xa_cg_arena_depth(ctx) + 1)), savedfix))
    rb = xa_cg_seq(args, subt, actx, m0)
    ctx1 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), savedfix)
    m1 = xa_emit(tail(rb), mov_rr(7, 0))
    m2 = xa_cg_arena_clear_regs(xa_fnctx_xfcfreeregs(ctx1), xa_cg_arena_clear_slots(xa_fnctx_xfcslot(ctx1), xa_fnctx_xfcmaxslot(head(rb)), xa_emit(m1, mov_ri(0, 7))))
    m3 = (xa_emit(m2, call("rt_arena_exit_mv")) if al_eq(ekind, sym("mv")) else (xa_emit(m2, mov_ri(11, 0), mov_gsr(224, 11), call("rt_arena_exit")) if al_eq(ekind, sym("single")) else (
        lambda lsvp:
            (
                lambda lsv:
                    (
                        lambda ldnp:
                            (
                                lambda ldn:
                                    xa_emit(
                                        tail(ldnp),
                                        mov_rgs(11, 224),
                                        cmp_rr(11, 4),
                                        jcc("ne", lsv),
                                        mov_rgs(11, 216),
                                        cmp_ri(11, 1),
                                        jcc("le", lsv),
                                        call("rt_arena_exit_mv"),
                                        jmp(ldn),
                                        label(lsv),
                                        mov_ri(11, 0),
                                        mov_gsr(224, 11),
                                        call("rt_arena_exit"),
                                        label(ldn)
                                    )
                            )(head(ldnp))
                    )(xa_cmod_label(".Laedn_", tail(lsvp)))
            )(head(lsvp))
    )(xa_cmod_label(".Laesv_", m2))))
    return xa_cg_catch_finish(intail, ctx1, m3)

# Zero dead frame slots with nil (7) before `rt_arena_exit` so stale pointers into the dying arena are not scanned by GC.
def xa_cg_arena_clear_slots(s, mx, mod):
    if (s >= mx):
        return mod
    else:
        return xa_cg_arena_clear_slots((s + 1), mx, xa_emit(mod, mov_mr(5, xa_slot_off(s), 0)))

# Scrub free callee-saved registers with nil (7) before `rt_arena_exit` to prevent stale arena references during evacuation.
def xa_cg_arena_clear_regs(regs, mod):
    if (regs is None):
        return mod
    else:
        return xa_cg_arena_clear_regs(tail(regs), xa_emit(mod, mov_ri(head(regs), 7)))

# Main expression codegen dispatcher handling literals, variables, special forms, purity rejections, and function/builtin calls.
def xa_cg_expr(expr, intail, ctx, mod):
    if (expr is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod), mov_ri(0, 7))))
    elif numberp(expr):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_cg_int(expr, xa_clear_mv_if2(intail, mod))))
    elif stringp(expr):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_cg_str(expr, xa_clear_mv_if2(intail, mod))))
    elif symbolp(expr):
        return xa_cg_var(str(expr), intail, ctx, mod)
    elif (pairp(expr) is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod), mov_ri(0, 7))))
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_cg_indirect_call(hd, args, intail, ctx, mod)
        else:
            hname = str(hd)
            if al_equal(hname, "__xa_contract_fail"):
                return xa_cg_variadic_builtin("rt_b_error", args, intail, ctx, mod)
            elif al_equal(hname, "__xa_contract_nonnegative"):
                return xa_cg_builtin(">=", xa_builtin_info(">="), args, intail, ctx, mod)
            elif al_equal(hname, "quote"):
                return xa_cg_quote(head(args), intail, ctx, mod)
            elif al_equal(hname, "__xa_vec_lit"):
                return xa_cg_quote(expr, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_f64_struct"):
                return xa_cg_raw_f64_struct(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_f64_ref"):
                return xa_cg_raw_f64_ref(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_i64_struct"):
                return xa_cg_raw_i64_struct(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_i64_ref"):
                return xa_cg_raw_i64_ref(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_plain_vec_p"):
                return xa_cg_plain_vec_p(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_f64_struct_p"):
                return xa_cg_raw_struct_p(120, args, intail, ctx, mod)
            elif al_equal(hname, "__xa_raw_i64_struct_p"):
                return xa_cg_raw_struct_p(152, args, intail, ctx, mod)
            elif al_equal(hname, "if"):
                return xa_cg_if(args, intail, ctx, mod)
            elif al_equal(hname, "let"):
                return xa_cg_let(args, intail, ctx, mod)
            elif al_equal(hname, "let*"):
                return xa_cg_letstar(args, intail, ctx, mod)
            elif al_equal(hname, "values"):
                return xa_cg_values(args, intail, ctx, mod)
            elif al_equal(hname, "mv-let"):
                return xa_cg_mvlet(args, intail, ctx, mod)
            elif al_equal(hname, "case"):
                return xa_cg_case(args, intail, ctx, mod)
            elif al_equal(hname, "progn"):
                return xa_cg_seq(args, intail, ctx, mod)
            elif al_equal(hname, "with-arena"):
                return xa_cg_with_arena(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_uniq"):
                return xa_cg_expr((nth(1, args) if pairp(tail(args)) else None), intail, ctx, mod)
            elif al_equal(hname, "and"):
                return xa_cg_and(args, intail, ctx, mod)
            elif al_equal(hname, "or"):
                return xa_cg_or(args, intail, ctx, mod)
            elif al_equal(hname, "cond"):
                return xa_cg_cond(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_setq"):
                return xa_cg_setq(args, intail, ctx, mod)
            elif al_equal(hname, "__xa_while"):
                return xa_cg_while(args, intail, ctx, mod)
            elif al_equal(hname, "setq"):
                raise RuntimeError("Pure error: Alien is strictly pure; setq is not supported")
            elif al_equal(hname, "while"):
                raise RuntimeError("Pure error: Alien is strictly pure; while is not supported")
            elif al_equal(hname, "catch-return"):
                return xa_cg_catch(args, intail, ctx, mod)
            elif al_equal(hname, "return-val"):
                return xa_cg_returnval(args, ctx, mod)
            elif al_equal(hname, "lambda"):
                return xa_cg_lambda(args, intail, ctx, mod)
            elif al_equal(hname, "defvar"):
                raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")
            else:
                return xa_cg_call(hname, args, intail, ctx, mod)

# Compile an implicit `progn` sequence, discarding intermediate values and forwarding tail mode only to the last form.
def xa_cg_seq(forms, intail, ctx, mod):
    if (forms is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 7))))
    elif (tail(forms) is None):
        return xa_cg_expr(head(forms), intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(head(forms), None, ctx, mod)
        ctx2 = xa_ctx_restore_car(saved, r1)
        return xa_cg_seq(tail(forms), intail, ctx2, tail(r1))

# Entry point for compiling `(if test then [else])`, supplying `nil` when the else branch is omitted.
def xa_cg_if(args, intail, ctx, mod):
    tst = head(args)
    thn = nth(1, args)
    haselse = al_bool((al_bool((tail(tail(args)) is None)) is None))
    if al_truthy(haselse):
        return xa_cg_if_full(tst, thn, nth(2, args), intail, ctx, mod)
    else:
        return xa_cg_if_full(tst, thn, None, intail, ctx, mod)

# Dispatch `(if ...)` to branchless CMOV selection when both arms are atomic, or to full conditional branching otherwise.
def xa_cg_if_full(tst, thn, els, intail, ctx, mod):
    if (al_truthy(xa_atom_in_p(thn, ctx)) and al_truthy(xa_atom_in_p(els, ctx))):
        return xa_cg_if_atom_try(tst, thn, els, intail, ctx, mod)
    else:
        return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)

# Return a copy of the function context with an updated flow-sensitive type/BCE fact table.
def xa_ctx_with_fix(ctx, fix):
    return xa_fnctx_upd(ctx, _fix, fix)

# Map a single-argument type-predicate builtin name to the narrowed runtime type tag it proves on the true branch.
def xa_narrow_pred_type(hn):
    if al_equal(hn, "pairp"):
        return "pair"
    elif al_equal(hn, "vecp"):
        return "vec"
    elif al_equal(hn, "stringp"):
        return "str"
    elif al_equal(hn, "mapp"):
        return "map"
    elif al_equal(hn, "slicep"):
        return "slice"
    elif al_equal(hn, "i64-vecp"):
        return "i64-vec"
    elif al_equal(hn, "f32-vecp"):
        return "f32-vec"
    elif al_equal(hn, "i32-vecp"):
        return "i32-vec"
    elif al_equal(hn, "u8-vecp"):
        return "u8-vec"
    elif al_equal(hn, "f64p"):
        return "f64"
    elif al_equal(hn, "f64-vecp"):
        return "f64-vec"
    elif al_equal(hn, "symbolp"):
        return "sym"
    else:
        return None

# Build a shadowing-safe identity stamp `(loc shadow-depth)` for an immutable local variable used in bounds-check elimination.
def xa_bce_var_stamp(vname, ctx):
    loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))
    if ((loc is None) or
        (not (xa_avl_get(vname, xa_fnctx_xfcmut(ctx)) is None)) or
        (not (xa_avl_get(vname, xa_fnctx_xfcboxed(ctx)) is None))):
        return None
    else:
        return [loc, xa_env_count_name(vname, xa_fnctx_xfcenv(ctx), 0)]

# Verify that a recorded BCE variable stamp still refers to the exact same unshadowed lexical binding.
def xa_bce_stamp_ok_p(vname, stamp, ctx):
    if (stamp is None):
        return None
    else:
        cur = xa_bce_var_stamp(vname, ctx)
        return (
            (
                al_equal(nth(1, cur), nth(1, stamp))
                if al_truthy(xa_loc_eq_p(head(cur), head(stamp)))
                else None
            )
            if (not (cur is None))
            else None
        )

# Recognize length-query builtins (`len`, `vec-len`, `string-length`, typed-vec/slice len) usable in BCE facts.
def xa_bce_len_builtin_p(hn):
    return (
        al_equal(hn, "len") or
        (
            al_equal(hn, "string-length") or
            (
                al_equal(hn, "vec-len") or
                (
                    al_equal(hn, "i64-vec-len") or
                    (
                        al_equal(hn, "f64-vec-len") or
                        (
                            al_equal(hn, "f32-vec-len") or
                            (al_equal(hn, "i32-vec-len") or (al_equal(hn, "u8-vec-len") or al_equal(hn, "slice-len")))
                        )
                    )
                )
            )
        )
    )

# Extract the target container variable name from an unshadowed unary length call `(len v)` for BCE tracking.
def xa_bce_len_arg(expr, ctx, mod):
    if (pairp(expr) and symbolp(head(expr)) and pairp(tail(expr)) and (tail(tail(expr)) is None)):
        hn = str(head(expr))
        if (al_truthy(xa_bce_len_builtin_p(hn)) and
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod)) and
            symbolp(nth(1, expr))):
            return str(nth(1, expr))
        else:
            return None
    else:
        return None

# Record a flow-sensitive BCE fact proving a local variable is a non-negative integer (`>= 0`).
def xa_bce_add_ge0(vname, fix, ctx):
    st = xa_bce_var_stamp(vname, ctx)
    if (st is None):
        return fix
    else:
        return cons(cons(cons(sym("bce_ge0"), vname), st), fix)

# Record a BCE fact proving index variable `i < (len v)` for a stamped pair of immutable locals.
def xa_bce_add_ltlen(iname, vname, fix, ctx):
    ist = xa_bce_var_stamp(iname, ctx)
    vst = xa_bce_var_stamp(vname, ctx)
    if ((ist is None) or (vst is None)):
        return fix
    else:
        return cons(cons(cons(sym("bce_ltlen"), cons(iname, vname)), cons(ist, vst)), fix)

# Record a relational BCE fact proving `i < n` between two stamped immutable locals.
def xa_bce_add_ltvar(iname, nname, fix, ctx):
    ist = xa_bce_var_stamp(iname, ctx)
    nst = xa_bce_var_stamp(nname, ctx)
    if ((ist is None) or (nst is None)):
        return fix
    else:
        return cons(cons(cons(sym("bce_ltvar"), cons(iname, nname)), cons(ist, nst)), fix)

# Compare two BCE variable stamps for identical lexical location and shadowing depth.
def xa_bce_stamp_eq_p(s1, s2):
    return (
        (
            (al_equal(nth(1, s1), nth(1, s2)) if al_truthy(xa_loc_eq_p(head(s1), head(s2))) else None)
            if (not (s2 is None))
            else None
        )
        if (not (s1 is None))
        else None
    )

# Record a constant lower bound on a container's length (`len v >= k`), keeping the strongest known bound.
def xa_bce_add_minlen(vname, k, fix, ctx):
    if ((numberp(k) is None) or (k < 1) or (k > 1000000)):
        return fix
    else:
        vst = xa_bce_var_stamp(vname, ctx)
        if (vst is None):
            return fix
        else:
            key = cons(sym("bce_minlen"), vname)
            old = xa_lex_lookup(key, fix)
            nk = (
                tail(old)
                if ((not (old is None)) and
                    al_truthy(xa_bce_stamp_ok_p(vname, head(old), ctx)) and
                    (tail(old) > k))
                else k
            )
            return cons(cons(key, cons(vst, nk)), fix)

# Propagate a constant lower bound on variable `n` to all containers known to satisfy `n <= len v`.
def xa_bce_minlen_for_n_loop(nname, k, scan, fix, ctx):
    if (scan is None):
        return fix
    else:
        ent = head(scan)
        ek = head(ent)
        if (pairp(ek) and
            (al_eq(head(ek), sym("bce_leneq")) or al_eq(head(ek), sym("bce_lelen"))) and
            al_equal(tail(ek), nname)):
            val = tail(ent)
            vn = nth(1, val)
            nf = (
                xa_bce_add_minlen(vn, k, fix, ctx)
                if (al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(vn, nth(2, val), ctx)))
                else fix
            )
            return xa_bce_minlen_for_n_loop(nname, k, tail(scan), nf, ctx)
        else:
            return xa_bce_minlen_for_n_loop(nname, k, tail(scan), fix, ctx)

# Record `n >= k` for a stamped variable and propagate resulting minimum-length facts to linked containers.
def xa_bce_add_geconst(nname, k, fix, ctx):
    if ((numberp(k) is None) or (k < 1) or (k > 1000000)):
        return fix
    else:
        nst = xa_bce_var_stamp(nname, ctx)
        if (nst is None):
            return fix
        else:
            key = cons(sym("bce_geconst"), nname)
            old = xa_lex_lookup(key, fix)
            nk = (
                tail(old)
                if ((not (old is None)) and
                    al_truthy(xa_bce_stamp_ok_p(nname, head(old), ctx)) and
                    (tail(old) > k))
                else k
            )
            f1 = cons(cons(key, cons(nst, nk)), fix)
            return xa_bce_minlen_for_n_loop(nname, nk, f1, f1, ctx)

# Apply any existing `n >= k` fact to derive a minimum-length bound when linking `n` to a container's length.
def xa_bce_apply_n_geconst(nname, nst, vname, fix, ctx):
    gc = xa_lex_lookup(cons(sym("bce_geconst"), nname), fix)
    if ((not (gc is None)) and al_truthy(xa_bce_stamp_eq_p(head(gc), nst))):
        return xa_bce_add_minlen(vname, tail(gc), fix, ctx)
    else:
        return fix

# Record a `bce_leneq` or `bce_lelen` link relating a variable to a container's length and propagate constant bounds.
def xa_bce_add_le_pair(tag, nname, vname, nst, fix, ctx):
    vst = xa_bce_var_stamp(vname, ctx)
    if ((nst is None) or (vst is None)):
        return fix
    else:
        f1 = cons(cons(cons(tag, nname), [nst, vname, vst]), fix)
        return xa_bce_apply_n_geconst(nname, nst, vname, f1, ctx)

# Record that a local variable equals `(len v)` for BCE bound propagation.
def xa_bce_add_leneq(nname, vname, nst, fix, ctx):
    return xa_bce_add_le_pair(sym("bce_leneq"), nname, vname, nst, fix, ctx)

# Record that a local variable is bounded above by `(len v)` for BCE bound propagation.
def xa_bce_add_lelen(nname, vname, nst, fix, ctx):
    return xa_bce_add_le_pair(sym("bce_lelen"), nname, vname, nst, fix, ctx)

# Record a constant upper bound `i < k` for a stamped local variable to prove fixnum range safety.
def xa_bce_add_ltconst(iname, k, fix, ctx):
    if ((numberp(k) is None) or (k < 1) or (k > 1000000)):
        return fix
    else:
        ist = xa_bce_var_stamp(iname, ctx)
        if (ist is None):
            return fix
        else:
            return cons(cons(cons(sym("bce_ltconst"), iname), cons(ist, k)), fix)

# Transitively copy `src <= len v` facts to `dst` when a branch proves `dst <= src`.
def xa_bce_copy_lelen_loop(dst, dstst, src, scan, fix, ctx):
    if (scan is None):
        return fix
    else:
        ent = head(scan)
        ek = head(ent)
        if (pairp(ek) and
            (al_eq(head(ek), sym("bce_leneq")) or al_eq(head(ek), sym("bce_lelen"))) and
            al_equal(tail(ek), src)):
            val = tail(ent)
            vn = nth(1, val)
            nf = (
                xa_bce_add_lelen(dst, vn, dstst, fix, ctx)
                if (al_truthy(xa_bce_stamp_ok_p(src, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(vn, nth(2, val), ctx)))
                else fix
            )
            return xa_bce_copy_lelen_loop(dst, dstst, src, tail(scan), nf, ctx)
        else:
            return xa_bce_copy_lelen_loop(dst, dstst, src, tail(scan), fix, ctx)

# Match an index-plus-small-offset expression `(+ i k)` or `(fx+ i k)` (`1 <= k <= 16`) for offset-BCE proofs.
def xa_bce_off_plus_k(expr, ctx, mod):
    if (pairp(expr) and symbolp(head(expr)) and al_equal(xa_list_len(tail(expr)), 2)):
        hn = str(head(expr))
        if ((al_equal(hn, "fx+") or al_equal(hn, "+")) and
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
            a0 = nth(1, expr)
            a1 = nth(2, expr)
            isfx = al_equal(hn, "fx+")
            if (symbolp(a0) and numberp(a1) and (a1 >= 1) and (a1 <= 16)):
                return [isfx, str(a0), a1]
            elif (numberp(a0) and (a0 >= 1) and (a0 <= 16) and symbolp(a1)):
                return [isfx, str(a1), a0]
            else:
                return None
        else:
            return None
    else:
        return None

# Record an offset BCE fact proving `i + k < len v` for loop unrolling and adjacent-element accesses.
def xa_bce_add_offltlen(iname, vname, k, isfx, fix, ctx):
    ist = xa_bce_var_stamp(iname, ctx)
    vst = xa_bce_var_stamp(vname, ctx)
    if ((ist is None) or (vst is None)):
        return fix
    else:
        return cons(cons(cons(sym("bce_offltlen"), [iname, vname, k]), [ist, vst, isfx]), fix)

# Record a relational offset BCE fact proving `i + k < n`.
def xa_bce_add_offltvar(iname, nname, k, isfx, fix, ctx):
    ist = xa_bce_var_stamp(iname, ctx)
    nst = xa_bce_var_stamp(nname, ctx)
    if ((ist is None) or (nst is None)):
        return fix
    else:
        return cons(cons(cons(sym("bce_offltvar"), [iname, nname, k]), [ist, nst, isfx]), fix)

# Match `(- (len v) k)` or `(- n k)` on the RHS of a comparison so `<` / `<=` still proves in-bounds access.
def xa_bce_rhs_len_minus_k(expr, fix, ctx, mod):
    if (pairp(expr) and symbolp(head(expr)) and al_equal(xa_list_len(tail(expr)), 2)):
        hn = str(head(expr))
        if ((al_equal(hn, "fx-") or al_equal(hn, "-")) and
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
            a0 = nth(1, expr)
            k = nth(2, expr)
            if (numberp(k) and (k >= 1) and (k <= 1000000)):
                lv = xa_bce_len_arg(a0, ctx, mod)
                if (not (lv is None)):
                    return cons(sym("len"), lv)
                elif (symbolp(a0) and al_truthy(xa_bce_ge0_p(str(a0), fix, ctx))):
                    return cons(sym("var"), str(a0))
                else:
                    return None
            else:
                return None
        else:
            return None
    else:
        return None

# Normalize a comparison builtin and branch polarity (true/false) into a canonical relational operator (`lt`/`le`/`gt`/`ge`/`eq`).
def xa_bce_cmp_op(hn, wt):
    if (al_equal(hn, "fx<") or al_equal(hn, "<")):
        if al_truthy(wt):
            return sym("lt")
        else:
            return sym("ge")
    elif (al_equal(hn, "fx<=") or al_equal(hn, "<=")):
        if al_truthy(wt):
            return sym("le")
        else:
            return sym("gt")
    elif (al_equal(hn, "fx>") or al_equal(hn, ">")):
        if al_truthy(wt):
            return sym("gt")
        else:
            return sym("le")
    elif (al_equal(hn, "fx>=") or al_equal(hn, ">=")):
        if al_truthy(wt):
            return sym("ge")
        else:
            return sym("lt")
    elif (al_truthy(wt) and (al_equal(hn, "fx=") or al_equal(hn, "="))):
        return sym("eq")
    else:
        return None

# Harvest BCE facts (`>= 0`, `< len`, `< var`, `< const`, `i+k < len`, minlen) from a strict `<` condition.
def xa_bce_apply_lt(e1, e2, fix, ctx, mod):
    if (numberp(e1) and al_truthy(xa_fixnum_fits(e1))):
        if ((e1 >= -1) and symbolp(e2)):
            f1 = xa_bce_add_ge0(str(e2), fix, ctx)
            if ((e1 >= 0) and (e1 < 1000000)):
                return xa_bce_add_geconst(str(e2), (e1 + 1), f1, ctx)
            else:
                return f1
        else:
            lv = (xa_bce_len_arg(e2, ctx, mod) if (e1 >= 0) else None)
            if (lv is None):
                return fix
            else:
                return xa_bce_add_minlen(lv, (e1 + 1), fix, ctx)
    elif symbolp(e1):
        inm = str(e1)
        lv = xa_bce_len_arg(e2, ctx, mod)
        if (not (lv is None)):
            ist = xa_bce_var_stamp(inm, ctx)
            return xa_bce_add_lelen(inm, lv, ist, xa_bce_add_ltlen(inm, lv, fix, ctx), ctx)
        elif symbolp(e2):
            return xa_bce_add_ltvar(inm, str(e2), fix, ctx)
        elif (numberp(e2) and (e2 >= 1) and (e2 <= 1000000)):
            return xa_bce_add_ltconst(inm, e2, fix, ctx)
        else:
            mk = xa_bce_rhs_len_minus_k(e2, fix, ctx, mod)
            if (mk is None):
                return fix
            elif al_eq(head(mk), sym("len")):
                ist = xa_bce_var_stamp(inm, ctx)
                return xa_bce_add_lelen(inm, tail(mk), ist, xa_bce_add_ltlen(inm, tail(mk), fix, ctx), ctx)
            else:
                return xa_bce_add_ltvar(inm, tail(mk), fix, ctx)
    else:
        okp = xa_bce_off_plus_k(e1, ctx, mod)
        if (okp is None):
            return fix
        else:
            isfx = nth(0, okp)
            inm = nth(1, okp)
            k = nth(2, okp)
            lv = xa_bce_len_arg(e2, ctx, mod)
            if (not (lv is None)):
                return xa_bce_add_offltlen(inm, lv, k, isfx, fix, ctx)
            elif symbolp(e2):
                return xa_bce_add_offltvar(inm, str(e2), k, isfx, fix, ctx)
            else:
                return fix

# Harvest BCE facts (`>= 0`, `<= len`, transitive `<=`, minlen, `< const`) from a non-strict `<=` condition.
def xa_bce_apply_le(e1, e2, fix, ctx, mod):
    if (numberp(e1) and al_truthy(xa_fixnum_fits(e1))):
        if ((e1 >= 0) and symbolp(e2)):
            f1 = xa_bce_add_ge0(str(e2), fix, ctx)
            if ((e1 >= 1) and (e1 <= 1000000)):
                return xa_bce_add_geconst(str(e2), e1, f1, ctx)
            else:
                return f1
        else:
            lv = (xa_bce_len_arg(e2, ctx, mod) if (e1 >= 1) else None)
            if (lv is None):
                return fix
            else:
                return xa_bce_add_minlen(lv, e1, fix, ctx)
    elif symbolp(e1):
        inm = str(e1)
        lv = xa_bce_len_arg(e2, ctx, mod)
        if (not (lv is None)):
            return xa_bce_add_lelen(inm, lv, xa_bce_var_stamp(inm, ctx), fix, ctx)
        elif symbolp(e2):
            return xa_bce_copy_lelen_loop(inm, xa_bce_var_stamp(inm, ctx), str(e2), fix, fix, ctx)
        elif (numberp(e2) and (e2 >= 0) and (e2 < 1000000)):
            return xa_bce_add_ltconst(inm, (e2 + 1), fix, ctx)
        else:
            mk = xa_bce_rhs_len_minus_k(e2, fix, ctx, mod)
            if (mk is None):
                return fix
            elif al_eq(head(mk), sym("len")):
                ist = xa_bce_var_stamp(inm, ctx)
                return xa_bce_add_lelen(inm, tail(mk), ist, xa_bce_add_ltlen(inm, tail(mk), fix, ctx), ctx)
            else:
                return xa_bce_add_ltvar(inm, tail(mk), fix, ctx)
    else:
        return fix

# Harvest non-negativity, constant lower bounds, and `n == len v` facts from an equality guard.
def xa_bce_apply_eq(e1, e2, fix, ctx, mod):
    if (symbolp(e1) and numberp(e2) and (e2 >= 0) and al_truthy(xa_fixnum_fits(e2))):
        f1 = xa_bce_add_ge0(str(e1), fix, ctx)
        if ((e2 >= 1) and (e2 <= 1000000)):
            return xa_bce_add_geconst(str(e1), e2, f1, ctx)
        else:
            return f1
    elif (symbolp(e2) and numberp(e1) and (e1 >= 0) and al_truthy(xa_fixnum_fits(e1))):
        f1 = xa_bce_add_ge0(str(e2), fix, ctx)
        if ((e1 >= 1) and (e1 <= 1000000)):
            return xa_bce_add_geconst(str(e2), e1, f1, ctx)
        else:
            return f1
    else:
        lv2 = (xa_bce_len_arg(e2, ctx, mod) if symbolp(e1) else None)
        if (not (lv2 is None)):
            nst = xa_bce_var_stamp(str(e1), ctx)
            return xa_bce_add_leneq(str(e1), lv2, nst, xa_bce_add_ge0(str(e1), fix, ctx), ctx)
        else:
            lv1 = (xa_bce_len_arg(e1, ctx, mod) if symbolp(e2) else None)
            if (not (lv1 is None)):
                nst = xa_bce_var_stamp(str(e2), ctx)
                return xa_bce_add_leneq(str(e2), lv1, nst, xa_bce_add_ge0(str(e2), fix, ctx), ctx)
            else:
                return fix

# Extract BCE bounds facts from an unshadowed binary comparison predicate under the given branch polarity.
def xa_bce_apply_cmp(hn, args, wt, fix, ctx, mod):
    if ((not al_equal(xa_list_len(args), 2)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
        return fix
    else:
        cop = xa_bce_cmp_op(hn, wt)
        if (cop is None):
            return fix
        else:
            e1 = head(args)
            e2 = nth(1, args)
            if al_eq(cop, sym("lt")):
                return xa_bce_apply_lt(e1, e2, fix, ctx, mod)
            elif al_eq(cop, sym("gt")):
                return xa_bce_apply_lt(e2, e1, fix, ctx, mod)
            elif al_eq(cop, sym("le")):
                return xa_bce_apply_le(e1, e2, fix, ctx, mod)
            elif al_eq(cop, sym("ge")):
                return xa_bce_apply_le(e2, e1, fix, ctx, mod)
            else:
                return xa_bce_apply_eq(e1, e2, fix, ctx, mod)

# Push a list of sub-conditions with a shared truth polarity onto the flow-narrowing worklist.
def xa_bce_push_list[A, B](xs: list[A], wt: B, wl: XaCompExprPairList[A, B]) -> XaCompExprPairList[A, B]:
    if (xs is None):
        return wl
    else:
        return xa_bce_push_list(tail(xs), wt, cons(cons(head(xs), wt), wl))

# Record a flow-sensitive fact proving an immutable unboxed local variable is non-nil (`!= 7`).
def xa_bce_add_nonnil(vname, fix, ctx):
    st = xa_bce_var_stamp(vname, ctx)
    if (st is None):
        return fix
    else:
        return cons(cons(cons(sym("bce_nonnil"), vname), st), fix)

# Check whether an expression is a stamped local variable currently proven non-nil (`!= 7`).
def xa_bce_nonnil_p(expr, ctx):
    fix = xa_fnctx_xfcfix(ctx)
    if ((symbolp(expr) is None) or (fix is None)):
        return None
    else:
        vn = str(expr)
        st = xa_lex_lookup(cons(sym("bce_nonnil"), vn), fix)
        return (xa_bce_stamp_ok_p(vn, st, ctx) if (not (st is None)) else None)

# Record a flow-sensitive fact proving an immutable unboxed local variable is a boxed vector (tag 5, subtag 104).
def xa_bce_add_bvec(vname, fix, ctx):
    st = xa_bce_var_stamp(vname, ctx)
    if (st is None):
        return fix
    else:
        return cons(cons(cons(sym("bce_bvec"), vname), st), fix)

# Check whether an expression is a stamped local variable proven to be a boxed vector (subtag 104) under `-O2`.
def xa_bce_bvec_p(expr, ctx, mod):
    if ((xa_cmod_o2_p(mod) is None) or (symbolp(expr) is None)):
        return None
    else:
        fix = xa_fnctx_xfcfix(ctx)
        if (fix is None):
            return None
        else:
            vn = str(expr)
            st = xa_lex_lookup(cons(sym("bce_bvec"), vn), fix)
            return (xa_bce_stamp_ok_p(vn, st, ctx) if (not (st is None)) else None)

# Check whether a builtin name is an unshadowed unary car/cdr accessor whose success on a non-nil value proves `pair`.
def xa_narrow_carcdr_p(hn):
    return (
        al_equal(hn, "car") or
        (
            al_equal(hn, "cdr") or
            (
                al_equal(hn, "caar") or
                (al_equal(hn, "cadr") or (al_equal(hn, "cdar") or al_equal(hn, "cddr")))
            )
        )
    )

# Check whether a builtin name is a unary predicate/accessor whose argument evaluates unconditionally.
def xa_narrow_uncond_unary_p(hn):
    return (
        al_equal(hn, "not") or
        (
            al_equal(hn, "null") or
            (
                al_equal(hn, "pairp") or
                (
                    al_equal(hn, "symbolp") or
                    (
                        al_equal(hn, "numberp") or
                        (al_equal(hn, "stringp") or (al_equal(hn, "vecp") or al_equal(hn, "mapp")))
                    )
                )
            )
        )
    )

# Check whether a builtin name is a binary comparison/arithmetic op whose both operands evaluate unconditionally.
def xa_narrow_uncond_bin_p(hn):
    return (
        al_equal(hn, "eq") or
        (
            al_equal(hn, "equal") or
            (
                al_equal(hn, "=") or
                (
                    al_equal(hn, "<") or
                    (
                        al_equal(hn, ">") or
                        (
                            al_equal(hn, "<=") or
                            (
                                al_equal(hn, ">=") or
                                (
                                    al_equal(hn, "fx=") or
                                    (
                                        al_equal(hn, "fx<") or
                                        (
                                            al_equal(hn, "fx>") or
                                            (
                                                al_equal(hn, "fx<=") or
                                                (
                                                    al_equal(hn, "fx>=") or
                                                    (
                                                        al_equal(hn, "+") or
                                                        (
                                                            al_equal(hn, "-") or
                                                            (al_equal(hn, "*") or (al_equal(hn, "fx+") or (al_equal(hn, "fx-") or al_equal(hn, "fx*"))))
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

# Tail-recursively narrow non-nil locals to `pair` when a test unconditionally evaluates `(car/cdr v)` before branching.
def xa_narrow_must_carcdr_loop(wl, fix, ctx, mod):
    if (wl is None):
        return fix
    else:
        e = head(wl)
        rem = tail(wl)
        if ((pairp(e) is None) or (symbolp(head(e)) is None)):
            return xa_narrow_must_carcdr_loop(rem, fix, ctx, mod)
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_truthy(xa_narrow_carcdr_p(hn)) and
                pairp(args) and
                (tail(args) is None) and
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
                a0 = head(args)
                nfix = (
                    (
                        lambda vn:
                            (
                                lambda cur:
                                    (cons(cons(vn, "pair"), fix) if ((cur is None) or al_equal(cur, 0)) else fix)
                            )(xa_lex_lookup(vn, fix))
                    )(str(a0))
                    if (symbolp(a0) and al_truthy(xa_bce_nonnil_p(a0, ctx)))
                    else fix
                )
                return xa_narrow_must_carcdr_loop(cons(a0, rem), nfix, ctx, mod)
            elif ((al_equal(hn, "and") or al_equal(hn, "or")) and pairp(args)):
                return xa_narrow_must_carcdr_loop(cons(head(args), rem), fix, ctx, mod)
            elif (al_truthy(xa_narrow_uncond_unary_p(hn)) and
                pairp(args) and
                (tail(args) is None) and
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
                return xa_narrow_must_carcdr_loop(cons(head(args), rem), fix, ctx, mod)
            elif (al_truthy(xa_narrow_uncond_bin_p(hn)) and
                pairp(args) and
                pairp(tail(args)) and
                (tail(tail(args)) is None) and
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
                return xa_narrow_must_carcdr_loop(cons(head(args), cons(nth(1, args), rem)), fix, ctx, mod)
            else:
                return xa_narrow_must_carcdr_loop(rem, fix, ctx, mod)

# Worklist pass that decomposes `and`/`or`/`not`/`null`, type predicates, and comparisons to narrow types and BCE facts.
def xa_narrow_fix_loop(wl, fix, ctx, mod):
    if (wl is None):
        return fix
    else:
        item = head(wl)
        rem = tail(wl)
        e = (head(item) if pairp(item) else item)
        wt = (tail(item) if pairp(item) else True)
        if (al_truthy(wt) and symbolp(e) and (not al_eq(e, True)) and (not (e is None))):
            vn = str(e)
            cur = xa_lex_lookup(vn, fix)
            nfix = (xa_bce_add_nonnil(vn, fix, ctx) if ((cur is None) or al_equal(cur, 0)) else fix)
            return xa_narrow_fix_loop(rem, nfix, ctx, mod)
        elif ((pairp(e) is None) or (symbolp(head(e)) is None)):
            return xa_narrow_fix_loop(rem, fix, ctx, mod)
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_truthy(wt) and al_equal(hn, "and")):
                return xa_narrow_fix_loop(xa_bce_push_list(reverse(args), True, rem), fix, ctx, mod)
            elif ((wt is None) and al_equal(hn, "or")):
                return xa_narrow_fix_loop(xa_bce_push_list(reverse(args), None, rem), fix, ctx, mod)
            elif ((al_equal(hn, "not") or al_equal(hn, "null")) and
                pairp(args) and
                (tail(args) is None) and
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))):
                return xa_narrow_fix_loop(cons(cons(head(args), al_bool((wt is None))), rem), fix, ctx, mod)
            else:
                nt = (
                    xa_narrow_pred_type(hn)
                    if (al_truthy(wt) and
                        pairp(args) and
                        (tail(args) is None) and
                        al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod)))
                    else None
                )
                if ((not (nt is None)) and symbolp(head(args))):
                    vn = str(head(args))
                    nfix = (
                        cons(cons(vn, nt), fix)
                        if ((al_bool((xa_lex_lookup(vn, xa_fnctx_xfcenv(ctx)) is None)) is None) and
                            (xa_avl_get(vn, xa_fnctx_xfcmut(ctx)) is None) and
                            al_truthy((lambda cur: (al_bool((cur is None)) or al_equal(cur, 0)))(xa_lex_lookup(vn, fix))))
                        else fix
                    )
                    return xa_narrow_fix_loop(rem, nfix, ctx, mod)
                else:
                    return xa_narrow_fix_loop(rem, xa_bce_apply_cmp(hn, args, wt, fix, ctx, mod), ctx, mod)

# Derive a narrowed context carrying type and BCE facts implied when a branch test evaluates truthy.
def xa_narrow_ctx_for_test(tst, ctx, mod):
    oldfix = xa_fnctx_xfcfix(ctx)
    fix1 = xa_narrow_fix_loop([cons(tst, True)], oldfix, ctx, mod)
    newfix = (
        xa_narrow_must_carcdr_loop([tst], fix1, ctx, mod)
        if (pairp(tst) and (not (oldfix is None)))
        else fix1
    )
    if al_eq(newfix, oldfix):
        return ctx
    else:
        return xa_ctx_with_fix(ctx, newfix)

# Derive a narrowed context carrying BCE facts implied when a branch test evaluates falsy.
def xa_narrow_ctx_for_false(tst, ctx, mod):
    oldfix = xa_fnctx_xfcfix(ctx)
    fix1 = xa_narrow_fix_loop([cons(tst, None)], oldfix, ctx, mod)
    newfix = (
        xa_narrow_must_carcdr_loop([tst], fix1, ctx, mod)
        if (pairp(tst) and (not (oldfix is None)))
        else fix1
    )
    if al_eq(newfix, oldfix):
        return ctx
    else:
        return xa_ctx_with_fix(ctx, newfix)

# Check whether a variable name appears among a list of `let` binding pairs (used to detect shadowing).
def xa_bce_name_in_bnds_p(nm, bnds):
    if (bnds is None):
        return None
    else:
        b = head(bnds)
        if (pairp(b) and symbolp(head(b)) and al_equal(str(head(b)), nm)):
            return True
        else:
            return xa_bce_name_in_bnds_p(nm, tail(bnds))

# Check whether a variable name appears in a list of normalized binding tuples.
def xa_bce_name_in_pairs_p(nm, pairs):
    if (pairs is None):
        return None
    elif al_equal(nth(0, head(pairs)), nm):
        return True
    else:
        return xa_bce_name_in_pairs_p(nm, tail(pairs))

# Detect an unshadowed indexed container read `(at/byte/vec-ref v i)` whose success proves `i < len v` afterward.
def xa_bce_add_bnd_read_pair(urhs, ctx, mod):
    if ((pairp(urhs) is None) or
        (symbolp(head(urhs)) is None) or
        (not al_equal(xa_list_len(tail(urhs)), 2))):
        return None
    else:
        hn = str(head(urhs))
        if (xa_unshadowed_builtin_p(hn, ctx, mod) is None):
            return None
        else:
            a0 = nth(1, urhs)
            a1 = nth(2, urhs)
            if ((symbolp(a0) is None) or (symbolp(a1) is None)):
                return None
            elif (al_equal(hn, "byte") or
                al_equal(hn, "char-code-at") or
                al_equal(hn, "vec-ref") or
                al_equal(hn, "i64-vec-ref") or
                al_equal(hn, "f64-vec-ref") or
                al_equal(hn, "f32-vec-ref") or
                al_equal(hn, "i32-vec-ref") or
                al_equal(hn, "u8-vec-ref")):
                return cons(str(a1), str(a0))
            elif al_equal(hn, "at"):
                t0 = xa_expr_type(a0, ctx, mod)
                if (al_equal(t0, "str") or
                    al_equal(t0, "vec") or
                    al_equal(t0, "i64-vec") or
                    al_equal(t0, "f64-vec") or
                    al_equal(t0, "f32-vec") or
                    al_equal(t0, "i32-vec") or
                    al_equal(t0, "u8-vec") or
                    al_truthy(xa_boxed_vec_type_p(t0, mod))):
                    return cons(str(a1), str(a0))
                else:
                    return None
            else:
                return None

# Transfer `i + k < len v` / `i + k < n` facts onto a new local bound to `i + k` when `i` is non-negative and bounded.
def xa_bce_inherit_off_loop(vname, vst, iname, k, scan, fix, ctx_rhs):
    if (scan is None):
        return fix
    else:
        ent = head(scan)
        ek = head(ent)
        if pairp(ek):
            if (al_eq(head(ek), sym("bce_offltlen")) and pairp(tail(ek)) and al_equal(nth(0, tail(ek)), iname)):
                kd = tail(ek)
                kp = nth(2, kd)
                val = tail(ent)
                nf = (
                    cons(
                        cons(cons(sym("bce_lelen"), vname), [vst, nth(1, kd), nth(1, val)]),
                        cons(cons(cons(sym("bce_ltlen"), cons(vname, nth(1, kd))), cons(vst, nth(1, val))), fix)
                    )
                    if ((kp >= k) and
                        al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx_rhs)) and
                        al_truthy(xa_bce_stamp_ok_p(nth(1, kd), nth(1, val), ctx_rhs)) and
                        ((nth(2, val) is None) or
                            al_truthy(xa_bce_var_bounded_p(iname, xa_fnctx_xfcfix(ctx_rhs), ctx_rhs))))
                    else fix
                )
                return xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), nf, ctx_rhs)
            elif (al_eq(head(ek), sym("bce_offltvar")) and pairp(tail(ek)) and al_equal(nth(0, tail(ek)), iname)):
                kd = tail(ek)
                kp = nth(2, kd)
                val = tail(ent)
                nf = (
                    cons(cons(cons(sym("bce_ltvar"), cons(vname, nth(1, kd))), cons(vst, nth(1, val))), fix)
                    if ((kp >= k) and
                        al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx_rhs)) and
                        al_truthy(xa_bce_stamp_ok_p(nth(1, kd), nth(1, val), ctx_rhs)) and
                        ((nth(2, val) is None) or
                            al_truthy(xa_bce_var_bounded_p(iname, xa_fnctx_xfcfix(ctx_rhs), ctx_rhs))))
                    else fix
                )
                return xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), nf, ctx_rhs)
            else:
                return xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), fix, ctx_rhs)
        else:
            return xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), fix, ctx_rhs)

# Augment the fix/BCE table on a new local binding from non-negative literals, `(len v)`, successful reads, or `i + k` offsets.
def xa_bce_add_bnd_chk(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, shadp, mod):
    fix0 = xa_uq_fix_extend(vname, rhs, xa_cg_arena_depth(ctx_rhs), cur_fix)
    urhs = (nth(1, tail(rhs)) if al_truthy(xa_uq_wrap_p(rhs)) else rhs)
    chkctx = xa_ctx_with_fix(xa_ctx_with_env(ctx_rhs, cur_env), fix0)
    vst = xa_bce_var_stamp(vname, chkctx)
    if (vst is None):
        return fix0
    elif (numberp(urhs) and (urhs >= 0) and al_truthy(xa_fixnum_fits(urhs))):
        return cons(cons(cons(sym("bce_ge0"), vname), vst), fix0)
    else:
        lv = xa_bce_len_arg(urhs, ctx_rhs, mod)
        if (not (lv is None)):
            f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0)
            if al_truthy(shadp):
                return f1
            else:
                return xa_bce_add_leneq(vname, lv, vst, f1, ctx_rhs)
        else:
            rp = xa_bce_add_bnd_read_pair(urhs, ctx_rhs, mod)
            if (not (rp is None)):
                return xa_bce_add_ltlen(head(rp), tail(rp), fix0, ctx_rhs)
            else:
                okp = xa_bce_off_plus_k(urhs, ctx_rhs, mod)
                if (okp is None):
                    return fix0
                else:
                    inm = nth(1, okp)
                    k = nth(2, okp)
                    rfix = xa_fnctx_xfcfix(ctx_rhs)
                    if (al_equal(xa_lex_lookup(inm, rfix), 1) and
                        al_truthy(xa_bce_ge0_p(inm, rfix, ctx_rhs)) and
                        ((nth(0, okp) is None) or al_truthy(xa_bce_var_bounded_p(inm, rfix, ctx_rhs)))):
                        f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0)
                        return xa_bce_inherit_off_loop(vname, vst, inm, k, rfix, f1, ctx_rhs)
                    else:
                        return fix0

# Convenience wrapper around `xa-bce-add-bnd-chk` when the bound length source is not shadowed in the same `let`.
def xa_bce_add_bnd(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, mod):
    return xa_bce_add_bnd_chk(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, None, mod)

# Iteratively propagate BCE and FBIP uniqueness facts for all parallel `let` bindings while respecting mutual shadowing.
def xa_bce_narrow_let_loop(bnds, allbnds, origctx, origfix, ctx, mod):
    if (bnds is None):
        return ctx
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None)):
            return xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, ctx, mod)
        else:
            vn = str(head(b))
            if al_truthy(xa_bce_name_in_bnds_p(vn, tail(bnds))):
                return xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, ctx, mod)
            else:
                loc = xa_lex_lookup(vn, xa_fnctx_xfcenv(ctx))
                rhsctx = xa_ctx_with_fix(origctx, origfix)
                rhs = nth(1, b)
                urhs = (nth(1, tail(rhs)) if al_truthy(xa_uq_wrap_p(rhs)) else rhs)
                lv = xa_bce_len_arg(urhs, rhsctx, mod)
                shadp = (None if (lv is None) else xa_bce_name_in_bnds_p(lv, allbnds))
                nfix = xa_bce_add_bnd_chk(vn, loc, rhs, rhsctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), shadp, mod)
                return xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, xa_ctx_with_fix(ctx, nfix), mod)

# Entry point to enrich a `let` body context with BCE and uniqueness facts derived from all binding RHS expressions.
def xa_bce_narrow_let(bnds, origctx, origfix, ctx, mod):
    return xa_bce_narrow_let_loop(bnds, bnds, origctx, origfix, ctx, mod)

# Query whether a local variable has a valid unshadowed BCE proof of non-negativity (`>= 0`).
def xa_bce_ge0_p(iname, fix, ctx):
    st = xa_lex_lookup(cons(sym("bce_ge0"), iname), fix)
    return xa_bce_stamp_ok_p(iname, st, ctx)

# Check whether variable `n` is proven to satisfy `n == len v` or `n <= len v` for target container `v`.
def xa_bce_n_has_v_loop(nname, vname, scan, ctx):
    if (scan is None):
        return None
    else:
        ent = head(scan)
        ek = head(ent)
        if (pairp(ek) and
            (al_eq(head(ek), sym("bce_leneq")) or al_eq(head(ek), sym("bce_lelen"))) and
            al_equal(tail(ek), nname)):
            val = tail(ent)
            if (al_equal(nth(1, val), vname) and
                al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) and
                al_truthy(xa_bce_stamp_ok_p(vname, nth(2, val), ctx))):
                return True
            else:
                return xa_bce_n_has_v_loop(nname, vname, tail(scan), ctx)
        else:
            return xa_bce_n_has_v_loop(nname, vname, tail(scan), ctx)

# Check whether a variable has any valid upper bound (container length or constant) preventing fixnum overflow on `+ k`.
def xa_bce_n_has_any_len_p(nname, scan, ctx):
    if (scan is None):
        return None
    else:
        ent = head(scan)
        ek = head(ent)
        if pairp(ek):
            tag = head(ek)
            if ((al_eq(tag, sym("bce_leneq")) or al_eq(tag, sym("bce_lelen"))) and al_equal(tail(ek), nname)):
                val = tail(ent)
                if (al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(nth(1, val), nth(2, val), ctx))):
                    return True
                else:
                    return xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
            elif (al_eq(tag, sym("bce_ltlen")) and pairp(tail(ek)) and al_equal(head(tail(ek)), nname)):
                val = tail(ent)
                if (al_truthy(xa_bce_stamp_ok_p(nname, head(val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(tail(tail(ek)), tail(val), ctx))):
                    return True
                else:
                    return xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
            elif (al_eq(tag, sym("bce_ltconst")) and al_equal(tail(ek), nname)):
                if al_truthy(xa_bce_stamp_ok_p(nname, head(tail(ent)), ctx)):
                    return True
                else:
                    return xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
            else:
                return xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
        else:
            return xa_bce_n_has_any_len_p(nname, tail(scan), ctx)

# Scan BCE facts to prove a variable has a small upper bound (direct length, constant, or via a bounded variable).
def xa_bce_var_bounded_loop(iname, scan, allfix, ctx):
    if (scan is None):
        return None
    else:
        ent = head(scan)
        ek = head(ent)
        if pairp(ek):
            tag = head(ek)
            if ((al_eq(tag, sym("bce_leneq")) or al_eq(tag, sym("bce_lelen"))) and al_equal(tail(ek), iname)):
                val = tail(ent)
                if (al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(nth(1, val), nth(2, val), ctx))):
                    return True
                else:
                    return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
            elif (al_eq(tag, sym("bce_ltlen")) and pairp(tail(ek)) and al_equal(head(tail(ek)), iname)):
                val = tail(ent)
                if (al_truthy(xa_bce_stamp_ok_p(iname, head(val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(tail(tail(ek)), tail(val), ctx))):
                    return True
                else:
                    return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
            elif (al_eq(tag, sym("bce_ltconst")) and al_equal(tail(ek), iname)):
                if al_truthy(xa_bce_stamp_ok_p(iname, head(tail(ent)), ctx)):
                    return True
                else:
                    return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
            elif (al_eq(tag, sym("bce_ltvar")) and pairp(tail(ek)) and al_equal(head(tail(ek)), iname)):
                nnm = tail(tail(ek))
                pair = tail(ent)
                if (al_truthy(xa_bce_stamp_ok_p(iname, head(pair), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(nnm, tail(pair), ctx)) and
                    al_truthy(xa_bce_n_has_any_len_p(nnm, allfix, ctx))):
                    return True
                else:
                    return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
            else:
                return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
        else:
            return xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)

# Predicate proving an index variable is bounded above so `fx+ i k` cannot wrap around fixnum limits.
def xa_bce_var_bounded_p(iname, fix, ctx):
    return xa_bce_var_bounded_loop(iname, fix, fix, ctx)

# Prove `i < len v` transitively by matching `i < n` against a recorded `n <= len v` fact.
def xa_bce_ltvar_matches_v_loop(vname, iname, scan, allfix, ctx):
    if (scan is None):
        return None
    else:
        ent = head(scan)
        k = head(ent)
        if (pairp(k) and
            al_eq(head(k), sym("bce_ltvar")) and
            pairp(tail(k)) and
            al_equal(head(tail(k)), iname)):
            nnm = tail(tail(k))
            pair = tail(ent)
            if (al_truthy(xa_bce_stamp_ok_p(iname, head(pair), ctx)) and
                al_truthy(xa_bce_stamp_ok_p(nnm, tail(pair), ctx)) and
                al_truthy(xa_bce_n_has_v_loop(nnm, vname, allfix, ctx))):
                return True
            else:
                return xa_bce_ltvar_matches_v_loop(vname, iname, tail(scan), allfix, ctx)
        else:
            return xa_bce_ltvar_matches_v_loop(vname, iname, tail(scan), allfix, ctx)

# Prove `i + k < len v` from `bce_offltlen` or transitive `bce_offltvar` facts with stronger-or-equal offset.
def xa_bce_off_inbounds_loop(vname, iname, k, scan, allfix, ctx):
    if (scan is None):
        return None
    else:
        ent = head(scan)
        ek = head(ent)
        if pairp(ek):
            tag = head(ek)
            if (al_eq(tag, sym("bce_offltlen")) and pairp(tail(ek)) and al_equal(nth(0, tail(ek)), iname)):
                kd = tail(ek)
                val = tail(ent)
                if (al_equal(nth(1, kd), vname) and
                    (nth(2, kd) >= k) and
                    al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(vname, nth(1, val), ctx)) and
                    ((nth(2, val) is None) or al_truthy(xa_bce_var_bounded_p(iname, allfix, ctx)))):
                    return True
                else:
                    return xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
            elif (al_eq(tag, sym("bce_offltvar")) and pairp(tail(ek)) and al_equal(nth(0, tail(ek)), iname)):
                kd = tail(ek)
                nnm = nth(1, kd)
                val = tail(ent)
                if ((nth(2, kd) >= k) and
                    al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) and
                    al_truthy(xa_bce_stamp_ok_p(nnm, nth(1, val), ctx)) and
                    ((nth(2, val) is None) or al_truthy(xa_bce_var_bounded_p(iname, allfix, ctx))) and
                    al_truthy(xa_bce_n_has_v_loop(nnm, vname, allfix, ctx))):
                    return True
                else:
                    return xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
            else:
                return xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
        else:
            return xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)

# Top-level BCE query proving a container access `(v, i)` is provably in-bounds for constant, variable, or `i + k` indices.
def xa_bce_inbounds_p(vexpr, iexpr, ctx, mod):
    if (symbolp(vexpr) is None):
        return None
    else:
        vname = str(vexpr)
        if (xa_bce_var_stamp(vname, ctx) is None):
            return None
        else:
            fix = xa_fnctx_xfcfix(ctx)
            if (numberp(iexpr) and (iexpr >= 0) and (iexpr <= 1000000)):
                ml = xa_lex_lookup(cons(sym("bce_minlen"), vname), fix)
                return (
                    (al_bool((iexpr < tail(ml))) if al_truthy(xa_bce_stamp_ok_p(vname, head(ml), ctx)) else None)
                    if (not (ml is None))
                    else None
                )
            elif symbolp(iexpr):
                if (xa_expr_fixnum_p(iexpr, ctx, mod) is None):
                    return None
                else:
                    iname = str(iexpr)
                    if (xa_bce_ge0_p(iname, fix, ctx) is None):
                        return None
                    else:
                        lt = xa_lex_lookup(cons(sym("bce_ltlen"), cons(iname, vname)), fix)
                        if ((not (lt is None)) and
                            al_truthy(xa_bce_stamp_ok_p(iname, head(lt), ctx)) and
                            al_truthy(xa_bce_stamp_ok_p(vname, tail(lt), ctx))):
                            return True
                        else:
                            return xa_bce_ltvar_matches_v_loop(vname, iname, fix, fix, ctx)
            else:
                okp = xa_bce_off_plus_k(iexpr, ctx, mod)
                if (okp is None):
                    return None
                else:
                    iname = nth(1, okp)
                    k = nth(2, okp)
                    if ((xa_lex_lookup(iname, xa_fnctx_xfcenv(ctx)) is None) or
                        (not al_equal(xa_lex_lookup(iname, fix), 1))):
                        return None
                    elif (xa_bce_ge0_p(iname, fix, ctx) is None):
                        return None
                    else:
                        return xa_bce_off_inbounds_loop(vname, iname, k, fix, fix, ctx)

# Tail-recursively count AST pairs and `vec-len`/`vec-ref`/`at`/`len` uses of `vn` inside `thn` to gate `-O2` `vecp` splitting.
def xa_cg_vecp_split_scan(wl, vn, pairs, uses):
    if (pairs > 200):
        return None
    elif (wl is None):
        return al_bool((uses >= 2))
    else:
        e = head(wl)
        rem = tail(wl)
        if pairp(e):
            hd = head(e)
            tl = tail(e)
            isvop = (
                (
                    (
                        (
                            (
                                lambda hn:
                                    (
                                        al_equal(hn, "vec-len") or
                                        (al_equal(hn, "vec-ref") or (al_equal(hn, "len") or al_equal(hn, "at")))
                                    )
                            )(str(hd))
                            if al_equal(str(head(tl)), vn)
                            else None
                        )
                        if symbolp(head(tl))
                        else None
                    )
                    if pairp(tl)
                    else None
                )
                if symbolp(hd)
                else None
            )
            return xa_cg_vecp_split_scan(cons(hd, cons(tl, rem)), vn, (pairs + 1), ((uses + 1) if al_truthy(isvop) else uses))
        else:
            return xa_cg_vecp_split_scan(rem, vn, pairs, uses)

# Extract immutable unboxed local symbol `v` when `tst` is `(vecp v)` eligible for `-O2` subtag-104 fast-path splitting.
def xa_cg_if_vecp_split_var(tst, thn, ctx, mod):
    if (al_truthy(xa_cmod_o2_p(mod)) and
        (xa_lex_lookup(sym("__vecp_nosplit"), xa_fnctx_xfcfix(ctx)) is None) and
        pairp(tst) and
        symbolp(head(tst)) and
        al_equal(str(head(tst)), "vecp") and
        pairp(tail(tst)) and
        (tail(tail(tst)) is None) and
        symbolp(nth(1, tst)) and
        al_truthy(xa_unshadowed_builtin_p("vecp", ctx, mod))):
        v = nth(1, tst)
        if (al_truthy(xa_atom_in_p(v, ctx)) and
            (xa_static_tag5p_fold(104, v, ctx, mod) is None) and
            (not (xa_bce_var_stamp(str(v), ctx) is None)) and
            al_truthy(xa_cg_vecp_split_scan([thn], str(v), 0, 0))):
            return v
        else:
            return None
    else:
        return None

# Compile `(if (vecp v) thn els)` with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
def xa_cg_if_vecp_split(v, tst, thn, els, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    lp1 = xa_cmod_label(".Le", mod)
    lels = head(lp1)
    lp2 = xa_cmod_label(".Lvr", tail(lp1))
    lraw = head(lp2)
    lp3 = xa_cmod_label(".Lvt", tail(lp2))
    lrawthn = head(lp3)
    m0 = xa_emit_atom_into(v, 0, ctx, tail(lp3))
    m1 = xa_emit(
        m0,
        lea_rm(1, 0, -5),
        test_ri(1, 7),
        jcc("ne", lels),
        mov_rm(1, 0, -5),
        and_ri(1, 248),
        cmp_ri(1, 104),
        jcc("ne", lraw)
    )
    ctx_thn = xa_narrow_ctx_for_test(tst, ctx, m1)
    fix_ns = cons(cons(sym("__vecp_nosplit"), True), xa_fnctx_xfcfix(ctx_thn))
    ctx_bvec = xa_ctx_with_fix(ctx_thn, xa_bce_add_bvec(str(v), fix_ns, ctx_thn))
    rthn = xa_cg_expr(thn, intail, ctx_bvec, m1)
    ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), xa_fnctx_xfcfix(ctx))
    if al_equal(intail, True):
        mraw = xa_emit(
            tail(rthn),
            label(lraw),
            cmp_ri(1, 120),
            jcc("e", lrawthn),
            cmp_ri(1, 152),
            jcc("ne", lels),
            label(lrawthn)
        )
        ctx_raw = xa_ctx_with_fix(ctx2, fix_ns)
        rraw = xa_cg_expr(thn, intail, ctx_raw, mraw)
        ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx))
        ctx_els = xa_narrow_ctx_for_false(tst, ctx3, tail(rraw))
        rels = xa_cg_if_tail_alt(els, lels, ctx_els, tail(rraw))
        return cons(xa_ctx_with_fix(head(rels), xa_fnctx_xfcfix(ctx)), tail(rels))
    else:
        ldp = xa_cmod_label(".Ld", tail(rthn))
        ldone = head(ldp)
        mraw = xa_emit(
            tail(ldp),
            jmp(ldone),
            label(lraw),
            cmp_ri(1, 120),
            jcc("e", lrawthn),
            cmp_ri(1, 152),
            jcc("ne", lels),
            label(lrawthn)
        )
        ctx_raw = xa_ctx_with_fix(ctx2, fix_ns)
        rraw = xa_cg_expr(thn, intail, ctx_raw, mraw)
        ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx))
        m2 = xa_emit(tail(rraw), jmp(ldone), label(lels))
        ctx_els = xa_narrow_ctx_for_false(tst, ctx3, m2)
        rels = xa_cg_expr(els, intail, ctx_els, m2)
        ctx4 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), xa_fnctx_xfcfix(ctx))
        return cons(ctx4, xa_emit(tail(rels), label(ldone)))

# Compile `(if ...)` with conditional jump, applying flow-sensitive type/BCE narrowing separately to then and else arms.
def xa_cg_if_branch(tst, thn, els, intail, ctx, mod):
    vsplit = xa_cg_if_vecp_split_var(tst, thn, ctx, mod)
    if (not (vsplit is None)):
        return xa_cg_if_vecp_split(vsplit, tst, thn, els, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        lepair = xa_cmod_label(".Le", mod)
        lels = head(lepair)
        mod2 = tail(lepair)
        rtst = xa_cg_branch(tst, None, lels, ctx, mod2)
        ctx1 = xa_ctx_restore_car(saved, rtst)
        mod5 = tail(rtst)
        ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, mod5)
        rthn = xa_cg_expr(thn, intail, ctx_thn, mod5)
        ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), xa_fnctx_xfcfix(ctx1))
        mod6 = tail(rthn)
        ctx_els = xa_narrow_ctx_for_false(tst, ctx2, mod6)
        if al_equal(intail, True):
            res = xa_cg_if_tail_alt(els, lels, ctx_els, mod6)
            return cons(xa_ctx_with_fix(head(res), xa_fnctx_xfcfix(ctx1)), tail(res))
        else:
            ldpair = xa_cmod_label(".Ld", mod6)
            ldone = head(ldpair)
            mod7 = tail(ldpair)
            mod8 = xa_emit(mod7, jmp(ldone))
            mod9 = xa_emit(mod8, label(lels))
            rels = xa_cg_expr(els, intail, ctx_els, mod9)
            ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), xa_fnctx_xfcfix(ctx1))
            mod10 = xa_emit(tail(rels), label(ldone))
            return cons(ctx3, mod10)

# Emit branchless CMOV selection comparing an expression against a small immediate.
def xa_cg_if_cmov_imm(expr, imm, cc, thn, els, intail, ctx, mod):
    if al_truthy(xa_atom_p(expr)):
        return xa_cg_if_cmov_imm_finish(xa_emit_atom_into(expr, 7, ctx, mod), imm, cc, thn, els, intail, ctx)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(expr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        return xa_cg_if_cmov_imm_finish(m1, imm, cc, thn, els, intail, ctx1)

# Emit the atomic-arm loads, `cmp reg, imm`, and `cmovcc` sequence for immediate-tested branchless `if`.
def xa_cg_if_cmov_imm_finish(m1, imm, cc, thn, els, intail, ctx):
    return cons(
        ctx,
        xa_emit(
            m1,
            xa_emit_atom_into(els, 0, ctx),
            xa_emit_atom_into(thn, 1, ctx),
            cmp_ri(7, imm),
            cmovcc(cc, 0, 1),
            xa_finish_tail(intail, ctx)
        )
    )

# Emit branchless CMOV selection comparing two evaluated operands in rdi/rsi.
def xa_cg_if_cmov_pair(cc, e1, e2, thn, els, intail, ctx, mod):
    pr = xa_cg_pair_args(e1, e2, ctx, mod)
    ctx1 = head(pr)
    __th_1 = pr
    __th_2 = tail(__th_1)
    __th_3 = xa_emit_atom_into(els, 0, ctx1, __th_2)
    __th_4 = xa_emit_atom_into(thn, 1, ctx1, __th_3)
    __th_5 = xa_cmod_emit([22, 7, 6], __th_4)
    __th_6 = xa_cmod_emit([76, cc, 0, 1], __th_5)
    __th_7 = xa_finish_tail(intail, ctx1, __th_6)
    return cons(ctx1, __th_7)

# Emit branchless CMOV selection testing a 3-bit low runtime value tag on an expression.
def xa_cg_if_cmov_tagp(tag, expr, thn, els, intail, ctx, mod):
    if al_truthy(xa_atom_p(expr)):
        return xa_cg_if_cmov_tagp_finish(tag, xa_emit_atom_into(expr, 7, ctx, mod), thn, els, intail, ctx)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(expr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        return xa_cg_if_cmov_tagp_finish(tag, m1, thn, els, intail, ctx1)

# Emit the low-tag subtraction/test and `cmovcc` sequence for tag-predicate branchless `if`.
def xa_cg_if_cmov_tagp_finish(tag, m1, thn, els, intail, ctx):
    return cons(
        ctx,
        xa_emit(
            m1,
            lea_rm(7, 7, (0 - tag)),
            xa_emit_atom_into(els, 0, ctx),
            xa_emit_atom_into(thn, 1, ctx),
            test_ri(7, 7),
            cmovcc("e", 0, 1),
            xa_finish_tail(intail, ctx)
        )
    )

# Compile branchless CMOV for `(eq a b)`, folding small immediate operands to avoid register-register comparisons.
def xa_cg_if_cmov_eq(e1, e2, thn, els, intail, ctx, mod):
    imm2 = xa_small_eq_imm(e2, ctx)
    if (al_bool((imm2 is None)) is None):
        return xa_cg_if_cmov_imm(e1, tail(imm2), "e", thn, els, intail, ctx, mod)
    else:
        imm1 = xa_small_eq_imm(e1, ctx)
        if (al_bool((imm1 is None)) is None):
            return xa_cg_if_cmov_imm(e2, tail(imm1), "e", thn, els, intail, ctx, mod)
        else:
            return xa_cg_if_cmov_pair("e", e1, e2, thn, els, intail, ctx, mod)

# Compile branchless CMOV for fixnum comparisons (`fx<`, `fx=`, etc.) when operands are proven fixnums.
def xa_cg_if_cmov_fxcmp(cc, tst, e1, e2, thn, els, intail, ctx, mod):
    if (al_truthy(xa_small_fix_imm_p(e2)) and al_truthy(xa_expr_fixnum_p(e1, ctx, mod))):
        return xa_cg_if_cmov_imm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod)
    elif (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_if_cmov_pair(cc, e1, e2, thn, els, intail, ctx, mod)
    else:
        return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)

# Compile branchless CMOV for generic numeric comparisons when operands are proven fixnums, else fall back to branching.
def xa_cg_if_cmov_cmp(cc, tst, e1, e2, thn, els, intail, ctx, mod):
    if (al_truthy(xa_small_fix_imm_p(e2)) and al_truthy(xa_expr_fixnum_p(e1, ctx, mod))):
        return xa_cg_if_cmov_imm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod)
    elif (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_if_cmov_pair(cc, e1, e2, thn, els, intail, ctx, mod)
    else:
        return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)

# Compile branchless CMOV for a bare symbol test against `nil` (7), avoiding literal `t`/`nil`.
def xa_cg_if_atom_sym(tst, thn, els, intail, ctx, mod):
    vname = str(tst)
    loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))
    if ((loc is None) and (al_equal(vname, "t") or al_equal(vname, "nil"))):
        return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)
    else:
        return xa_cg_if_cmov_imm(tst, 7, "ne", thn, els, intail, ctx, mod)

# Match simple predicates and comparisons in `(if ...)` with atomic arms to lower into branchless CMOV instructions.
def xa_cg_if_atom_try(tst, thn, els, intail, ctx, mod):
    if symbolp(tst):
        return xa_cg_if_atom_sym(tst, thn, els, intail, ctx, mod)
    elif (pairp(tst) is None):
        return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)
    else:
        hd = head(tst)
        args = tail(tst)
        if (symbolp(hd) is None):
            return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)
        else:
            hname = str(hd)
            if (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)
            else:
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and (al_equal(hname, "null") or al_equal(hname, "not"))):
                    return xa_cg_if_cmov_imm(head(args), 7, "e", thn, els, intail, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "pairp")):
                    return xa_cg_if_cmov_tagp(1, head(args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "stringp")):
                    return xa_cg_if_cmov_tagp(2, head(args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "symbolp")):
                    return xa_cg_if_cmov_tagp(3, head(args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "functionp")):
                    return xa_cg_if_cmov_tagp(4, head(args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "eq")):
                    return xa_cg_if_cmov_eq(head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and
                    al_equal(hname, "equal") and
                    (al_truthy(xa_eq_only_lit_p(nth(1, args), ctx)) or al_truthy(xa_eq_only_lit_p(head(args), ctx)))):
                    return xa_cg_if_cmov_eq(head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx<")):
                    return xa_cg_if_cmov_fxcmp("l", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx>")):
                    return xa_cg_if_cmov_fxcmp("g", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx<=")):
                    return xa_cg_if_cmov_fxcmp("le", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx>=")):
                    return xa_cg_if_cmov_fxcmp("ge", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx=")):
                    return xa_cg_if_cmov_fxcmp("e", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "<")):
                    return xa_cg_if_cmov_cmp("l", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, ">")):
                    return xa_cg_if_cmov_cmp("g", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "<=")):
                    return xa_cg_if_cmov_cmp("le", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, ">=")):
                    return xa_cg_if_cmov_cmp("ge", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "=")):
                    return xa_cg_if_cmov_cmp("e", tst, head(args), nth(1, args), thn, els, intail, ctx, mod)
                else:
                    return xa_cg_if_branch(tst, thn, els, intail, ctx, mod)

# Emit the else label and tail-compile the else branch when the then arm already returned.
def xa_cg_if_tail_alt(els, lels, ctx, mod):
    mod2 = xa_emit(mod, label(lels))
    return xa_cg_expr(els, True, ctx, mod2)

# Return the final expression of a non-empty body sequence for static type inference.
def xa_type_last_expr(forms):
    if (tail(forms) is None):
        return head(forms)
    else:
        return xa_type_last_expr(tail(forms))

# Extend a context's static type map with inferred types of parallel `let` bindings for downstream type inference.
def xa_expr_type_bind_let(bnds, origctx, env, fix, mod):
    if (bnds is None):
        return xa_fnctx_upd(origctx, _env, env, _fix, fix)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None)):
            return xa_expr_type_bind_let(tail(bnds), origctx, env, fix, mod)
        else:
            vn = str(head(b))
            ismut = al_bool((al_bool((xa_avl_get(vn, xa_fnctx_xfcmut(origctx)) is None)) is None))
            vt = (0 if al_truthy(ismut) else xa_expr_type(nth(1, b), origctx, mod))
            nenv = cons(cons(vn, [0, 0, 0]), env)
            nfix = cons(cons(vn, vt), fix)
            return xa_expr_type_bind_let(tail(bnds), origctx, nenv, nfix, mod)

# Sequentially extend a context's static type map across `let*` bindings for downstream type inference.
def xa_expr_type_bind_letstar(bnds, ctx, mod):
    if (bnds is None):
        return ctx
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None)):
            return xa_expr_type_bind_letstar(tail(bnds), ctx, mod)
        else:
            vn = str(head(b))
            ismut = al_bool((al_bool((xa_avl_get(vn, xa_fnctx_xfcmut(ctx)) is None)) is None))
            vt = (0 if al_truthy(ismut) else xa_expr_type(nth(1, b), ctx, mod))
            nenv = cons(cons(vn, [0, 0, 0]), xa_fnctx_xfcenv(ctx))
            nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(ctx))
            nctx = xa_fnctx_upd(ctx, _env, nenv, _fix, nfix)
            return xa_expr_type_bind_letstar(tail(bnds), nctx, mod)

# Infer the static runtime type tag of a quoted literal datum (fixnum `1`, `str`, `sym`, `f64`, or dynamic `0`).
def xa_expr_type_qval(qv):
    if numberp(qv):
        if al_truthy(xa_fixnum_fits(qv)):
            return 1
        else:
            return 0
    elif stringp(qv):
        return "str"
    elif symbolp(qv):
        return "sym"
    elif f64p(qv):
        return "f64"
    else:
        return 0

# Verify every field argument of a candidate `(vec '__struct_foo ...)` statically matches its declared field type.
def xa_expr_type_vec_fields_ok(es, st, idx, nf, ctx, mod):
    if ((es is None) or (idx > nf)):
        return True
    else:
        ft = xa_typ_struct_field_type(st, idx, mod)
        if ((ft is None) or
            al_equal(ft, 0) or
            al_equal(ft, "bool") or
            al_equal(xa_expr_type(head(es), ctx, mod), ft)):
            return xa_expr_type_vec_fields_ok(tail(es), st, (idx + 1), nf, ctx, mod)
        else:
            return None

# Recognize `(vec '__struct_foo ...)` struct constructors and infer their concrete `struct:foo` type when arity and field types match.
def xa_expr_type_vec(args, ctx, mod):
    if (pairp(args) and
        pairp(head(args)) and
        symbolp(head(head(args))) and
        al_equal(str(head(head(args))), "quote") and
        pairp(tail(head(args))) and
        (tail(tail(head(args))) is None) and
        symbolp(nth(1, head(args)))):
        qs = string_downcase(str(nth(1, head(args))))
        if ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
            st = ("struct:" + al_sub(qs, 9, al_len(qs)))
            nf = xa_typ_struct_nf(st, mod)
            if (numberp(nf) and
                al_equal(xa_list_len(args), (nf + 1)) and
                (xa_raw_f64_struct_p(st, mod) is None) and
                (xa_raw_i64_struct_p(st, mod) is None) and
                al_truthy(xa_expr_type_vec_fields_ok(tail(args), st, 1, nf, ctx, mod))):
                return st
            else:
                return "vec"
        else:
            return "vec"
    else:
        return "vec"

# Preserve a concrete struct type across `(vec-set s idx val)` when the updated field value satisfies the struct's field type.
def xa_expr_type_vecset_ret(vt, args, ctx, mod):
    if (stringp(vt) and numberp(xa_typ_struct_nf(vt, mod))):
        nf = xa_typ_struct_nf(vt, mod)
        if (pairp(tail(args)) and
            pairp(tail(tail(args))) and
            numberp(nth(1, args)) and
            (nth(1, args) >= 1) and
            (nth(1, args) <= nf)):
            if al_truthy(xa_raw_f64_struct_p(vt, mod)):
                if al_equal(xa_expr_type(nth(2, args), ctx, mod), "f64"):
                    return vt
                else:
                    return "vec"
            elif al_truthy(xa_raw_i64_struct_p(vt, mod)):
                if al_equal(xa_expr_type(nth(2, args), ctx, mod), 1):
                    return vt
                else:
                    return "vec"
            else:
                ft = xa_typ_struct_field_type(vt, nth(1, args), mod)
                if (al_equal(ft, 0) or al_equal(xa_expr_type(nth(2, args), ctx, mod), ft)):
                    return vt
                else:
                    return "vec"
        else:
            return "vec"
    else:
        return "vec"

# Infer the return type of a `vec-set` call from its target vector/struct expression.
def xa_expr_type_vecset(args, ctx, mod):
    return xa_expr_type_vecset_ret(xa_expr_type(head(args), ctx, mod), args, ctx, mod)

# Infer `f64` when `vec-ref` reads a valid field from a raw all-f64 struct.
def xa_expr_type_vecref(vexpr, idx, ctx, mod):
    vt = xa_expr_type(vexpr, ctx, mod)
    if (stringp(vt) and al_truthy(xa_raw_f64_struct_p(vt, mod))):
        nf = xa_typ_struct_nf(vt, mod)
        if (numberp(nf) and (idx >= 1) and (idx <= nf)):
            return "f64"
        else:
            return 0
    else:
        return 0

# Infer the element type returned by polymorphic `(at container idx)`, leaving packed i64 reads potentially boxed.
def xa_expr_type_at(args, ctx, mod):
    ct = xa_expr_type(head(args), ctx, mod)
    if (al_equal(ct, "str") or
        al_equal(ct, "slice") or
        al_equal(ct, "i32-vec") or
        al_equal(ct, "u8-vec")):
        return 1
    elif (al_equal(ct, "f64-vec") or al_equal(ct, "f32-vec")):
        return "f64"
    elif (stringp(ct) and
        al_truthy(xa_raw_f64_struct_p(ct, mod)) and
        numberp(nth(1, args)) and
        (nth(1, args) >= 1)):
        nf = xa_typ_struct_nf(ct, mod)
        if (numberp(nf) and (nth(1, args) <= nf)):
            return "f64"
        else:
            return 0
    else:
        return 0

# Infer the container type returned by polymorphic `(put container k v)` across maps, typed vectors, and structs.
def xa_expr_type_put(args, ctx, mod):
    ct = xa_expr_type(head(args), ctx, mod)
    if al_equal(ct, "map"):
        return "map"
    elif al_equal(ct, "i64-vec"):
        return "i64-vec"
    elif al_equal(ct, "f64-vec"):
        return "f64-vec"
    elif al_equal(ct, "f32-vec"):
        return "f32-vec"
    elif al_equal(ct, "i32-vec"):
        return "i32-vec"
    elif al_equal(ct, "u8-vec"):
        return "u8-vec"
    elif (al_equal(ct, "vec") or (stringp(ct) and numberp(xa_typ_struct_nf(ct, mod)))):
        return xa_expr_type_vecset_ret(ct, args, ctx, mod)
    else:
        return 0

# Infer fixnum type `1` for `(int x)` when its argument is already statically known to be a fixnum.
def xa_expr_type_int(args, ctx, mod):
    at = xa_expr_type(head(args), ctx, mod)
    if al_equal(at, 1):
        return 1
    else:
        return 0

# Check whether every argument expression in a call is statically inferred as `f64`.
def xa_all_f64_p(args, ctx, mod):
    if (args is None):
        return True
    elif al_equal(xa_expr_type(head(args), ctx, mod), "f64"):
        return xa_all_f64_p(tail(args), ctx, mod)
    else:
        return None

# Infer return types for polymorphic and overloaded builtins (`len`, `at`, `put`, `cat`, f64 arithmetic, etc.).
def xa_expr_type_poly(hname, args, argc, ctx, mod):
    if (al_equal(argc, 1) and al_equal(hname, "len")):
        return 1
    elif (al_equal(argc, 2) and al_equal(hname, "byte")):
        return 1
    elif al_equal(hname, "cat"):
        return "str"
    elif (al_equal(argc, 3) and al_equal(hname, "sub")):
        return "str"
    elif (al_equal(argc, 1) and al_equal(hname, "str")):
        return "str"
    elif (al_equal(argc, 1) and al_equal(hname, "sym")):
        return "sym"
    elif (al_equal(argc, 2) and al_equal(hname, "has")):
        return "bool"
    elif (al_equal(argc, 2) and al_equal(hname, "del")):
        return "map"
    elif (al_equal(argc, 2) and al_equal(hname, "at")):
        return xa_expr_type_at(args, ctx, mod)
    elif (al_equal(argc, 3) and al_equal(hname, "put")):
        return xa_expr_type_put(args, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "int")):
        return xa_expr_type_int(args, ctx, mod)
    elif (((al_equal(argc, 2) and
                (al_equal(hname, "+") or al_equal(hname, "-") or al_equal(hname, "*") or al_equal(hname, "/"))) or
            ((argc >= 3) and (al_equal(hname, "+") or al_equal(hname, "*") or al_equal(hname, "-")))) and
        al_truthy(xa_all_f64_p(args, ctx, mod))):
        return "f64"
    else:
        return None

# Infer the concrete `struct:<name>` type of an internal `__xa_raw_f64_struct` or `__xa_raw_i64_struct` constructor call.
def xa_raw_f64_struct_type(hname, args, mod):
    if (pairp(args) and
        pairp(head(args)) and
        symbolp(head(head(args))) and
        al_equal(str(head(head(args))), "quote") and
        pairp(tail(head(args))) and
        (tail(tail(head(args))) is None) and
        symbolp(nth(1, head(args)))):
        qs = string_downcase(str(nth(1, head(args))))
        if ((al_len(qs) >= 10) and al_equal(al_sub(qs, 0, 9), "__struct_")):
            st = ("struct:" + al_sub(qs, 9, al_len(qs)))
            nf = xa_typ_struct_nf(st, mod)
            if (numberp(nf) and
                al_equal(xa_list_len(args), (nf + 1)) and
                al_truthy((
                    xa_raw_f64_struct_p(st, mod)
                    if al_equal(hname, "__xa_raw_f64_struct")
                    else xa_raw_i64_struct_p(st, mod)
                ))):
                return st
            else:
                return 0
        else:
            return 0
    else:
        return 0

# Infer the static result type of a function or builtin call using module return-type summaries and builtin rules.
def xa_expr_type_call(hname, args, ctx, mod):
    if (al_equal(hname, "__xa_par_vec") or al_equal(hname, "__xa_par_run")):
        return "vec"
    elif (al_equal(hname, "__xa_par_ref") or al_equal(hname, "__xa_future")):
        return 0
    elif (al_bool((xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)) is None):
        return 0
    elif (al_equal(hname, "xa-std-lparen") or al_equal(hname, "xa-std-rparen")):
        return "str"
    elif al_equal(hname, "__xa_str_range_to_sym"):
        return "sym"
    elif al_equal(hname, "__xa_str_range_to_str"):
        return "str"
    elif (al_equal(hname, "__xa_raw_f64_struct") or al_equal(hname, "__xa_raw_i64_struct")):
        return xa_raw_f64_struct_type(hname, args, mod)
    elif al_equal(hname, "__xa_raw_f64_ref"):
        return "f64"
    elif al_equal(hname, "__xa_raw_i64_ref"):
        return 0
    elif (al_equal(hname, "__xa_plain_vec_p") or
        al_equal(hname, "__xa_raw_f64_struct_p") or
        al_equal(hname, "__xa_raw_i64_struct_p")):
        return "bool"
    elif al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod))):
        rt = xa_typ_fn_ret(hname, mod)
        if (rt is None):
            return 0
        elif (al_equal(rt, 1) and al_truthy(xa_fn_returns_raw_i64_p(hname, mod))):
            return 0
        else:
            return rt
    else:
        hname_2 = xa_bi_name(hname)
        if (xa_builtin_info(hname_2) is None):
            return 0
        else:
            argc = xa_list_len(args)
            prt = xa_expr_type_poly(hname_2, args, argc, ctx, mod)
            if (al_bool((prt is None)) is None):
                return prt
            elif (al_equal(hname_2, "cons") and al_equal(argc, 2)):
                return "pair"
            elif (al_equal(hname_2, "list") and (argc > 0)):
                return "list"
            elif al_equal(hname_2, "vec"):
                if (argc >= 1):
                    return xa_expr_type_vec(args, ctx, mod)
                else:
                    return "vec"
            elif (al_equal(hname_2, "vec-set") and (argc >= 1)):
                return xa_expr_type_vecset(args, ctx, mod)
            elif (al_equal(hname_2, "f64-vec-set") and al_equal(argc, 3)):
                return "f64-vec"
            elif (al_equal(hname_2, "vec-ref") and
                al_equal(argc, 2) and
                numberp(nth(1, args)) and
                (nth(1, args) >= 1)):
                return xa_expr_type_vecref(head(args), nth(1, args), ctx, mod)
            elif al_equal(hname_2, "f64->int"):
                return 0
            elif (al_equal(argc, 2) and (al_equal(hname_2, "/") or al_equal(hname_2, "mod"))):
                if al_truthy(xa_expr_fixnum_divmod_p(args, ctx, mod)):
                    return 1
                else:
                    rt = xa_typ_builtin_ret(hname_2, argc)
                    if (rt is None):
                        return 0
                    else:
                        return rt
            else:
                rt = xa_typ_builtin_ret(hname_2, argc)
                if ((not (rt is None)) and (not al_equal(rt, 0))):
                    return rt
                elif al_truthy(xa_expr_fixnum_builtin_p(hname_2, args, argc, ctx, mod)):
                    return 1
                else:
                    return 0

# Infer the static type of `(if ...)` when both then and else branches agree on the exact same type.
def xa_expr_type_if(args, ctx, mod):
    if al_equal(xa_list_len(args), 3):
        t1 = xa_expr_type(nth(1, args), ctx, mod)
        t2 = xa_expr_type(nth(2, args), ctx, mod)
        if al_equal(t1, t2):
            return t1
        else:
            return 0
    else:
        return 0

# Join branch result types across `cond` clauses, requiring a catch-all clause and identical non-dynamic branch types.
def xa_expr_type_cond_loop(cls, acc, ctx, mod):
    if (cls is None):
        return 0
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (tail(cl) is None)):
            return 0
        else:
            tst = head(cl)
            bty = xa_expr_type(xa_type_last_expr(tail(cl)), ctx, mod)
            if al_equal(bty, 0):
                return 0
            else:
                nacc = (bty if al_equal(acc, -1) else (acc if al_equal(acc, bty) else 0))
                if al_equal(nacc, 0):
                    return 0
                elif ((al_equal(tst, True) and (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)) is None)) or
                    (al_equal(tst, sym("else")) and al_truthy(xa_cg_kw_free_p("else", ctx, mod))) or
                    (al_equal(tst, sym("otherwise")) and al_truthy(xa_cg_kw_free_p("otherwise", ctx, mod)))):
                    return nacc
                else:
                    return xa_expr_type_cond_loop(tail(cls), nacc, ctx, mod)

# Entry point to infer a uniform static result type for a `cond` expression.
def xa_expr_type_cond(cls, ctx, mod):
    if (cls is None):
        return 0
    else:
        return xa_expr_type_cond_loop(cls, -1, ctx, mod)

# Flow-sensitive static expression type inferrer returning `1` (fixnum), type-name string, or `0` (dynamic/unknown).
def xa_expr_type(expr, ctx, mod):
    if (expr is None):
        return 0
    elif f64p(expr):
        return "f64"
    elif numberp(expr):
        if al_truthy(xa_fixnum_fits(expr)):
            return 1
        else:
            return 0
    elif stringp(expr):
        return "str"
    elif symbolp(expr):
        vname = str(expr)
        if (xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx)) is None):
            return 0
        else:
            hit = xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx))
            if (hit is None):
                return 0
            else:
                return hit
    elif (pairp(expr) is None):
        return 0
    else:
        hd = head(expr)
        if (symbolp(hd) is None):
            return 0
        else:
            hname = str(hd)
            args = tail(expr)
            if al_equal(hname, "quote"):
                if pairp(args):
                    return xa_expr_type_qval(head(args))
                else:
                    return 0
            elif al_equal(hname, "__xa_vec_lit"):
                return "vec"
            elif al_equal(hname, "if"):
                return xa_expr_type_if(args, ctx, mod)
            elif al_equal(hname, "cond"):
                return xa_expr_type_cond(args, ctx, mod)
            elif (al_equal(hname, "progn") or al_equal(hname, "with-arena")):
                if (args is None):
                    return 0
                else:
                    return xa_expr_type(xa_type_last_expr(args), ctx, mod)
            elif al_equal(hname, "__xa_uniq"):
                if pairp(tail(args)):
                    return xa_expr_type(nth(1, args), ctx, mod)
                else:
                    return 0
            elif al_equal(hname, "let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return 0
                else:
                    ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod)
                    return xa_expr_type(xa_type_last_expr(tail(args)), ctx2, mod)
            elif al_equal(hname, "let*"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return 0
                else:
                    ctx2 = xa_expr_type_bind_letstar(head(args), ctx, mod)
                    return xa_expr_type(xa_type_last_expr(tail(args)), ctx2, mod)
            else:
                return xa_expr_type_call(hname, args, ctx, mod)

# Determine whether a builtin call is guaranteed to return a tagged fixnum (never promoting to a bignum).
def xa_expr_fixnum_builtin_p(hname, args, argc, ctx, mod):
    if (al_equal(argc, 1) and (al_equal(hname, "string-length") or al_equal(hname, "len"))):
        return True
    elif (al_equal(argc, 1) and al_equal(hname, "char-code")):
        return True
    elif (al_equal(argc, 1) and al_equal(hname, "length")):
        return True
    elif (al_equal(argc, 1) and al_equal(hname, "vec-len")):
        return True
    elif (al_equal(argc, 1) and
        (al_equal(hname, "map-len") or
            al_equal(hname, "i64-vec-len") or
            al_equal(hname, "f32-vec-len") or
            al_equal(hname, "i32-vec-len") or
            al_equal(hname, "u8-vec-len") or
            al_equal(hname, "u8-vec-sum"))):
        return True
    elif (al_equal(argc, 2) and
        (al_equal(hname, "char-code-at") or
            al_equal(hname, "byte") or
            al_equal(hname, "bytes-u32-at") or
            al_equal(hname, "i32-vec-ref") or
            al_equal(hname, "u8-vec-ref"))):
        return True
    elif (al_equal(argc, 2) and al_equal(hname, "at")):
        return al_equal(xa_expr_type_at(args, ctx, mod), 1)
    elif (al_equal(argc, 1) and al_equal(hname, "int")):
        return al_equal(xa_expr_type_int(args, ctx, mod), 1)
    elif (al_equal(argc, 3) and (al_equal(hname, "string-find") or al_equal(hname, "u8-vec-find"))):
        return True
    elif (al_equal(hname, "fx+") or
        al_equal(hname, "fx-") or
        al_equal(hname, "fx*") or
        al_equal(hname, "fx/") or
        al_equal(hname, "fxmod")):
        return True
    elif (al_equal(hname, "fxand") or
        al_equal(hname, "fxor") or
        al_equal(hname, "fxxor") or
        al_equal(hname, "fxshl") or
        al_equal(hname, "fxshr")):
        return True
    elif (al_equal(hname, "bytes-skip-ws") or
        al_equal(hname, "bytes-scan-atom") or
        al_equal(hname, "bytes-find-byte") or
        al_equal(hname, "slice-len") or
        al_equal(hname, "slice-ref") or
        al_equal(hname, "f64-vec-len") or
        al_truthy(None)):
        return True
    elif (al_equal(hname, "f64->int") or al_equal(hname, "__xa_raw_i64_ref")):
        return None
    elif (al_equal(argc, 2) and al_equal(hname, "/")):
        return xa_expr_fixnum_divmod_p(args, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "mod")):
        return xa_expr_fixnum_divmod_p(args, ctx, mod)
    elif (al_equal(argc, 2) and
        al_equal(hname, "vec-ref") and
        numberp(nth(1, args)) and
        (nth(1, args) >= 1)):
        return (
            al_bool((xa_raw_i64_struct_p(xa_expr_type(head(args), ctx, mod), mod) is None)) and
            al_equal(xa_expr_type_vecref(head(args), nth(1, args), ctx, mod), 1)
        )
    else:
        return al_equal(xa_typ_builtin_ret(hname, argc), 1)

# Predicate checking whether an expression is statically guaranteed to evaluate to a tagged fixnum.
def xa_expr_fixnum_p(expr, ctx, mod):
    if numberp(expr):
        return xa_fixnum_fits(expr)
    elif symbolp(expr):
        return al_equal(xa_lex_lookup(str(expr), xa_fnctx_xfcfix(ctx)), 1)
    elif (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) is None):
            return None
        else:
            hname = str(hd)
            if al_equal(hname, "quote"):
                return xa_expr_fixnum_qval_p(nth(1, expr))
            elif (al_equal(hname, "if") or
                al_equal(hname, "cond") or
                al_equal(hname, "let") or
                al_equal(hname, "let*") or
                al_equal(hname, "progn") or
                al_equal(hname, "with-arena") or
                al_equal(hname, "__xa_uniq")):
                return al_equal(xa_expr_type(expr, ctx, mod), 1)
            elif (al_bool((xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)) is None):
                return None
            elif al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod))):
                return (
                    al_equal(xa_typ_fn_ret(hname, mod), 1) and
                    al_bool((xa_fn_returns_raw_i64_p(hname, mod) is None))
                )
            else:
                hname_2 = xa_bi_name(hname)
                if (xa_builtin_info(hname_2) is None):
                    return None
                else:
                    args = tail(expr)
                    return xa_expr_fixnum_builtin_p(hname_2, args, xa_list_len(args), ctx, mod)

# Check whether a quoted datum is a number that fits within the tagged fixnum range.
def xa_expr_fixnum_qval_p(qv):
    if numberp(qv):
        return xa_fixnum_fits(qv)
    else:
        return None

# Prove `(/ a d)` or `(mod a d)` stays a fixnum when `a` is a fixnum and `d` is a positive 32-bit integer literal.
def xa_expr_fixnum_divmod_p(args, ctx, mod):
    d = nth(1, args)
    if (numberp(d) is None):
        return None
    elif ((d < 1) or (d > 2147483647)):
        return None
    else:
        return xa_expr_fixnum_p(head(args), ctx, mod)

# Compute the static type entry to record for a new binding, conservatively returning `0` for boxed or mutable variables.
def xa_fix_flag(isbox, ismut, rhs, ctx, mod):
    if (al_truthy(isbox) or al_truthy(ismut)):
        return 0
    else:
        return xa_expr_type(rhs, ctx, mod)

# Map callee-saved register ids (`rbx`=3, `r14`=14, `r15`=15) to their 3-bit liveness bitmask positions.
def xa_o2_reg_bit(r: int) -> int:
    if al_equal(r, 3):
        return 1
    elif al_equal(r, 14):
        return 2
    elif al_equal(r, 15):
        return 4
    else:
        return 0

# Membership test for an integer register id in a list.
def xa_int_in_list_p(x: int, xs: XaCompExprRegList) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), x):
        return True
    else:
        return xa_int_in_list_p(x, tail(xs))

# Compute the bitmask of callee-saved registers (`rbx`/`r14`/`r15`) holding lexical variables still referenced in remaining expressions.
def xa_o2_live_reg_mask(env, remexprs, seen, mask):
    if (env is None):
        return mask
    elif al_equal(mask, 7):
        return 7
    else:
        ent = head(env)
        vname = head(ent)
        if (stringp(vname) is None):
            loc = tail(ent)
            if al_equal(head(loc), 0):
                return xa_o2_live_reg_mask(tail(env), remexprs, seen, (mask | xa_o2_reg_bit(nth(1, loc))))
            else:
                return xa_o2_live_reg_mask(tail(env), remexprs, seen, mask)
        elif (al_bool((xa_avl_get(vname, seen) is None)) is None):
            return xa_o2_live_reg_mask(tail(env), remexprs, seen, mask)
        else:
            nseen = xa_avl_put(vname, True, seen)
            loc = tail(ent)
            if al_equal(head(loc), 0):
                bit = xa_o2_reg_bit(nth(1, loc))
                if ((not al_equal(bit, 0)) and al_truthy(xa_exprs_use_var_p(remexprs, vname))):
                    return xa_o2_live_reg_mask(tail(env), remexprs, nseen, (mask | bit))
                else:
                    return xa_o2_live_reg_mask(tail(env), remexprs, nseen, mask)
            else:
                return xa_o2_live_reg_mask(tail(env), remexprs, nseen, mask)

# Append callee-saved registers not present in the live bitmask to the available free-register pool.
def xa_o2_add_dead_regs(cands: XaCompExprRegList, mask: int, freeregs: XaCompExprRegList, acc: XaCompExprRegList) -> XaCompExprRegList:
    if (cands is None):
        return xa_append_fast(freeregs, reverse(acc))
    else:
        r = head(cands)
        bit = xa_o2_reg_bit(r)
        if (al_equal((mask & bit), 0) and (xa_int_in_list_p(r, freeregs) is None)):
            return xa_o2_add_dead_regs(tail(cands), mask, freeregs, cons(r, acc))
        else:
            return xa_o2_add_dead_regs(tail(cands), mask, freeregs, acc)

# Reclaim dead callee-saved registers for reuse in `-O2` tail-position `let` bindings, respecting an already-claimed mask.
def xa_o2_reclaim_tail_regs_mask(env, freeregs, remexprs, initmask):
    mask = xa_o2_live_reg_mask(env, remexprs, None, initmask)
    if al_equal(mask, 7):
        return freeregs
    else:
        return xa_o2_add_dead_regs([3, 14, 15], mask, freeregs, None)

# Reclaim dead callee-saved registers with an empty initial reserved mask.
def xa_o2_reclaim_tail_regs(env, freeregs, rem_exprs):
    return xa_o2_reclaim_tail_regs_mask(env, freeregs, rem_exprs, 0)

# Collect the register bitmask already assigned to earlier bindings in an in-progress `let` accumulator.
def xa_o2_acc_reg_mask(acc, mask):
    if (acc is None):
        return mask
    else:
        loc = nth(1, head(acc))
        if al_equal(head(loc), 0):
            return xa_o2_acc_reg_mask(tail(acc), (mask | xa_o2_reg_bit(nth(1, loc))))
        else:
            return xa_o2_acc_reg_mask(tail(acc), mask)

# Extract the RHS expressions from a list of `let` binding pairs for liveness and call-free analysis.
def xa_bnds_rhss(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        return xa_bnds_rhss(tail(bnds), cons(nth(1, head(bnds)), acc))

# Return a copy of the function context with an updated free callee-saved register list.
def xa_ctx_with_freeregs(ctx, freeregs):
    return xa_fnctx_upd(ctx, _freeregs, freeregs)

# Return a copy of the function context with an updated lexical environment alist.
def xa_ctx_with_env(ctx, env):
    return xa_fnctx_upd(ctx, _env, env)

# Check whether every field type in a struct descriptor is `f64`.
def xa_all_eq_f64_p(ts):
    if (ts is None):
        return True
    elif al_equal(head(ts), "f64"):
        return xa_all_eq_f64_p(tail(ts))
    else:
        return None

# Predicate identifying non-generic structs with 1-6 all-`f64` fields eligible for unboxed raw-f64 representation.
def xa_raw_f64_struct_p(sname, mod):
    if ((stringp(sname) is None) or al_truthy(xa_typ_struct_generic_p(sname, mod))):
        return None
    else:
        rec = xa_typ_struct_rec(sname, mod)
        if (rec is None):
            return None
        else:
            nf = head(rec)
            if ((nf >= 1) and (nf <= 6)):
                return xa_all_eq_f64_p(tail(rec))
            else:
                return None

# Check whether every field type in a struct descriptor is fixnum (`1`) or `i64`.
def xa_all_eq_i64_p(ts):
    if (ts is None):
        return True
    elif (al_equal(head(ts), 1) or al_equal(head(ts), "i64")):
        return xa_all_eq_i64_p(tail(ts))
    else:
        return None

# Predicate identifying non-generic structs with 1-6 all-`i64` fields eligible for unboxed raw-i64 representation.
def xa_raw_i64_struct_p(sname, mod):
    if ((stringp(sname) is None) or al_truthy(xa_typ_struct_generic_p(sname, mod))):
        return None
    else:
        rec = xa_typ_struct_rec(sname, mod)
        if (rec is None):
            return None
        else:
            nf = head(rec)
            if ((nf >= 1) and (nf <= 6)):
                return xa_all_eq_i64_p(tail(rec))
            else:
                return None

# Check whether a struct type uses either the raw all-f64 or raw all-i64 unboxed heap layout.
def xa_raw_struct_p(sname, mod):
    return al_or(xa_raw_f64_struct_p(sname, mod), lambda: xa_raw_i64_struct_p(sname, mod))

# Check whether a type name denotes a registered algebraic data type (`data`).
def xa_adt_type_p(ty, mod):
    if stringp(ty):
        return al_bool((al_bool((xa_typ_data_rec(ty, mod) is None)) is None))
    else:
        return None

# Check whether a type is a tagged vector-backed aggregate (ADT or non-raw struct) supporting inline vector length/field ops.
def xa_boxed_vec_type_p(ty, mod):
    if (stringp(ty) is None):
        return None
    elif al_truthy(xa_adt_type_p(ty, mod)):
        return True
    else:
        return (numberp(xa_typ_struct_nf(ty, mod)) and al_bool((xa_raw_struct_p(ty, mod) is None)))

# Check whether any active lexical binding in an environment currently occupies a specific register.
def xa_env_uses_reg_p(env, r):
    if (env is None):
        return None
    else:
        loc = tail(head(env))
        if (al_equal(head(loc), 0) and al_equal(nth(1, loc), r)):
            return True
        else:
            return xa_env_uses_reg_p(tail(env), r)

# Compare two lexical location tuples `(kind index extra)` for equality.
def xa_loc_eq_p(l1, l2):
    return (
        al_equal(head(l1), head(l2)) and
        (al_equal(nth(1, l1), nth(1, l2)) and al_equal(nth(2, l1), nth(2, l2)))
    )

# Pick the first unused caller-saved scratch register from `r8`, `r9`, `r11` for a call-free `-O2` binding.
def xa_o2_pick_scratch_reg(env):
    if (xa_env_uses_reg_p(env, 8) is None):
        return 8
    elif (xa_env_uses_reg_p(env, 9) is None):
        return 9
    elif (xa_env_uses_reg_p(env, 11) is None):
        return 11
    else:
        return None

# Check whether an expression is a non-negative fixnum literal (used to know whether `char-code-at` needs dynamic register `r8`).
def xa_o2_nonneg_fixlit_p(expr):
    return ((xa_fixnum_fits(expr) if (expr >= 0) else None) if numberp(expr) else None)

# Tag worklist `(expr . ctx)` items as non-tail for the extended call-free/self-TCO analyzer.
def xa_o2_cf_wrap_nontail(items, rem):
    if (items is None):
        return rem
    else:
        it = head(items)
        return xa_o2_cf_wrap_nontail(tail(items), cons([head(it), tail(it), None], rem))

# Push a list of non-tail expressions onto the extended call-free analysis worklist.
def xa_o2_cf2_push_nontail(es, ctx, wl):
    if (es is None):
        return wl
    else:
        return xa_o2_cf2_push_nontail(tail(es), ctx, cons([head(es), ctx, None], wl))

# Push an expression sequence onto the extended call-free worklist, preserving tail flag only on the final expression.
def xa_o2_cf2_push_seq(es, ctx, tail_2, wl):
    if (es is None):
        return wl
    elif (tail(es) is None):
        return cons([head(es), ctx, tail_2], wl)
    else:
        return xa_o2_cf2_push_seq(tail(es), ctx, tail_2, cons([head(es), ctx, None], wl))

# Push parallel `let` binding RHS expressions as non-tail items onto the extended call-free worklist.
def xa_o2_cf2_push_bnds(bnds, ctx, wl):
    if (bnds is None):
        return cons(True, wl)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None) or (pairp(tail(b)) is None)):
            return None
        else:
            return xa_o2_cf2_push_bnds(tail(bnds), ctx, cons([nth(1, b), ctx, None], wl))

# Walk `let*` bindings for extended call-free analysis, threading inferred types while queuing each RHS.
def xa_o2_cf2_letstar_step(bnds, curctx, mod, wl):
    if (bnds is None):
        return cons(curctx, wl)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None) or (pairp(tail(b)) is None)):
            return None
        else:
            vn = str(head(b))
            ismut = al_bool((al_bool((xa_avl_get(vn, xa_fnctx_xfcmut(curctx)) is None)) is None))
            vt = (0 if al_truthy(ismut) else xa_expr_type(nth(1, b), curctx, mod))
            nenv = cons(cons(vn, [0, 0, 0]), xa_fnctx_xfcenv(curctx))
            nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(curctx))
            nctx = xa_ctx_with_fix(xa_ctx_with_env(curctx, nenv), nfix)
            return xa_o2_cf2_letstar_step(tail(bnds), nctx, mod, cons([nth(1, b), curctx, None], wl))

# Queue all tests and clause bodies of a `cond` expression onto the extended call-free worklist.
def xa_o2_cf2_cond_loop(cls, ctx, tail_2, wl):
    if (cls is None):
        return cons(True, wl)
    elif (pairp(cls) is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            tst = head(cl)
            isdef = xa_cond_is_default_p(tst, xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)))
            wl1 = (wl if al_truthy(isdef) else cons([tst, ctx, None], wl))
            return xa_o2_cf2_cond_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl1))

# Validate that a `case` form uses only immediate/symbol datums and queue its clause bodies for extended call-free analysis.
def xa_o2_cf2_case_loop(cls, ctx, tail_2, wl):
    if (cls is None):
        return cons(True, wl)
    elif (pairp(cls) is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            hd = head(cl)
            if al_truthy(xa_case_is_def_head_p(hd)):
                return xa_o2_cf2_case_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl))
            elif (xa_o2_cf_case_datums_p(xa_case_norm_datums(hd)) is None):
                return None
            else:
                return xa_o2_cf2_case_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl))

# Check whether a builtin compiles without clobbering caller-saved scratch registers, flagging `'dyn-cca` when `r8` is needed.
def xa_o2_cf2_builtin(hname, args, argc, ctx, mod, allowcca, mode, rem):
    br = xa_o2_cf_builtin_p(hname, args, argc, ctx, mod, None)
    if (al_bool((br is None)) is None):
        return cons(mode, xa_o2_cf_wrap_nontail(tail(br), rem))
    elif (al_truthy(allowcca) and
        al_equal(argc, 2) and
        (al_equal(hname, "byte") or al_equal(hname, "char-code-at") or al_equal(hname, "at")) and
        al_equal(xa_expr_type(head(args), ctx, mod), "str") and
        al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod))):
        nmode = (mode if al_truthy(xa_o2_nonneg_fixlit_p(nth(1, args))) else sym("dyn-cca"))
        return cons(nmode, cons([head(args), ctx, None], cons([nth(1, args), ctx, None], rem)))
    else:
        return None

# Check whether any binding in a `let`/`let*` list requires a heap-allocated mutable/captured cell.
def xa_bnds_any_boxed_p(bnds, boxed):
    if ((bnds is None) or (boxed is None)):
        return None
    elif (pairp(bnds) is None):
        return True
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None)):
            return True
        elif (al_bool((xa_avl_get(str(head(b)), boxed) is None)) is None):
            return True
        else:
            return xa_bnds_any_boxed_p(tail(bnds), boxed)

# Check whether any accumulated `let` binding requires heap boxing.
def xa_acc_any_boxed_p(acc, boxed):
    if ((acc is None) or (boxed is None)):
        return None
    elif (al_bool((xa_avl_get(head(head(acc)), boxed) is None)) is None):
        return True
    else:
        return xa_acc_any_boxed_p(tail(acc), boxed)

# Extended call-free worklist analyzer proving a region (including self tail-loops) makes no runtime calls that clobber scratch regs.
def xa_o2_cf_ext_loop(wl, selffn, allowcca, mod, mode):
    if (wl is None):
        return mode
    else:
        item = head(wl)
        rem = tail(wl)
        expr = nth(0, item)
        ctx = nth(1, item)
        tail_2 = nth(2, item)
        if ((expr is None) or numberp(expr) or stringp(expr)):
            return xa_o2_cf_ext_loop(rem, selffn, allowcca, mod, mode)
        elif symbolp(expr):
            loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
            if ((al_bool((loc is None)) is None) and al_equal(head(loc), 3)):
                return None
            else:
                return xa_o2_cf_ext_loop(rem, selffn, allowcca, mod, mode)
        elif (pairp(expr) is None):
            return xa_o2_cf_ext_loop(rem, selffn, allowcca, mod, mode)
        else:
            hd = head(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hname = str(hd)
                args = tail(expr)
                if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
                    return xa_o2_cf_ext_loop(rem, selffn, allowcca, mod, mode)
                elif al_equal(hname, "__xa_uniq"):
                    return xa_o2_cf_ext_loop((cons([nth(1, args), ctx, tail_2], rem) if pairp(tail(args)) else rem), selffn, allowcca, mod, mode)
                elif (al_equal(hname, "and") or al_equal(hname, "or") or al_equal(hname, "progn")):
                    return xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(args, ctx, tail_2, rem), selffn, allowcca, mod, mode)
                elif al_equal(hname, "if"):
                    argc = xa_list_len(args)
                    if ((argc < 2) or (argc > 3)):
                        return None
                    else:
                        ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod)
                        wl1 = cons([head(args), ctx, None], cons([nth(1, args), ctx_thn, tail_2], rem))
                        wl2 = (cons([nth(2, args), ctx, tail_2], wl1) if al_equal(argc, 3) else wl1)
                        return xa_o2_cf_ext_loop(wl2, selffn, allowcca, mod, mode)
                elif al_equal(hname, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))):
                        return None
                    else:
                        pr = xa_o2_cf2_push_bnds(head(args), ctx, rem)
                        if (pr is None):
                            return None
                        else:
                            ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod)
                            return xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(tail(args), ctx2, tail_2, tail(pr)), selffn, allowcca, mod, mode)
                elif al_equal(hname, "let*"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))):
                        return None
                    else:
                        pr = xa_o2_cf2_letstar_step(head(args), ctx, mod, rem)
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(tail(args), head(pr), tail_2, tail(pr)), selffn, allowcca, mod, mode)
                elif al_equal(hname, "cond"):
                    pr = xa_o2_cf2_cond_loop(args, ctx, tail_2, rem)
                    if (pr is None):
                        return None
                    else:
                        return xa_o2_cf_ext_loop(tail(pr), selffn, allowcca, mod, mode)
                elif al_equal(hname, "case"):
                    if (pairp(args) is None):
                        return None
                    else:
                        pr = xa_o2_cf2_case_loop(tail(args), ctx, tail_2, cons([head(args), ctx, None], rem))
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_cf_ext_loop(tail(pr), selffn, allowcca, mod, mode)
                elif (al_equal(hname, "values") and
                    al_equal(tail_2, True) and
                    (xa_list_len(args) <= 8) and
                    (xa_lex_lookup("values", xa_fnctx_xfcenv(ctx)) is None)):
                    return xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod, mode)
                else:
                    argc = xa_list_len(args)
                    if ((al_len(selffn) > 0) and
                        al_equal(hname, selffn) and
                        al_equal(tail_2, True) and
                        (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None) and
                        al_equal(argc, xa_list_len(xa_fnctx_xfcparams(ctx)))):
                        return xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod, mode)
                    elif (al_equal(tail_2, True) and
                        al_equal(xa_fnctx_xfcinlinedepth(ctx), 0) and
                        al_equal(xa_cg_arena_depth(ctx), 0) and
                        (xa_cmod_xcmprof(mod) is None) and
                        (xa_fnctx_xfcleaf(ctx) is None) and
                        (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None) and
                        al_truthy((
                            lambda frec:
                                (
                                    al_bool((not (frec is None))) and
                                    (
                                        al_equal(argc, nth(1, frec)) and
                                        (
                                            al_bool((xa_o2_fn_f64abi_p(hname, mod) is None)) and
                                            (
                                                al_equal(xa_cmod_declared_retcnt(hname, mod), 1) or
                                                al_bool((xa_sb_get(hname, xa_cmod_xcminline(mod)) is None))
                                            )
                                        )
                                    )
                                )
                        )(xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))))):
                        return xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod, mode)
                    elif (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                        return None
                    else:
                        br = xa_o2_cf2_builtin(hname, args, argc, ctx, mod, allowcca, mode, rem)
                        if (br is None):
                            return None
                        else:
                            return xa_o2_cf_ext_loop(tail(br), selffn, allowcca, mod, head(br))

# Return the extended register pool (`rbx/r14/r15` plus caller-saved `r11/r9/[r8]`) safe to allocate in a call-free self-TCO loop.
def xa_o2_cf_loop_ext_regs(fname, body, ctx, mod):
    res = xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(body, ctx, True, None), fname, True, mod, sym("safe"))
    if (res is None):
        return None
    elif al_equal(res, sym("dyn-cca")):
        return [3, 14, 15, 11, 9]
    else:
        return [3, 14, 15, 11, 9, 8]

# Push expressions with a shared context onto the basic call-free analysis worklist.
def xa_o2_cf_push_list[A, B](es: list[A], ctx: B, wl: XaCompExprPairList[A, B]) -> XaCompExprPairList[A, B]:
    if (es is None):
        return wl
    else:
        return xa_o2_cf_push_list(tail(es), ctx, cons(cons(head(es), ctx), wl))

# Push `let` binding RHS expressions onto the basic call-free analysis worklist.
def xa_o2_cf_push_bnds(bnds, ctx, wl):
    if (bnds is None):
        return cons(True, wl)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None) or (pairp(tail(b)) is None)):
            return None
        else:
            return xa_o2_cf_push_bnds(tail(bnds), ctx, cons(cons(nth(1, b), ctx), wl))

# Thread static types through `let*` bindings while queuing RHS forms for basic call-free analysis.
def xa_o2_cf_letstar_step(bnds, curctx, mod, wl):
    if (bnds is None):
        return cons(curctx, wl)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None) or (pairp(tail(b)) is None)):
            return None
        else:
            vn = str(head(b))
            ismut = al_bool((al_bool((xa_avl_get(vn, xa_fnctx_xfcmut(curctx)) is None)) is None))
            vt = (0 if al_truthy(ismut) else xa_expr_type(nth(1, b), curctx, mod))
            nenv = cons(cons(vn, [0, 0, 0]), xa_fnctx_xfcenv(curctx))
            nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(curctx))
            nctx = xa_ctx_with_fix(xa_ctx_with_env(curctx, nenv), nfix)
            return xa_o2_cf_letstar_step(tail(bnds), nctx, mod, cons(cons(nth(1, b), curctx), wl))

# Queue non-default `cond` tests and clause bodies onto the basic call-free analysis worklist.
def xa_o2_cf_cond_loop(cls, ctx, wl):
    if (cls is None):
        return cons(True, wl)
    elif (pairp(cls) is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            tst = head(cl)
            isdef = xa_cond_is_default_p(tst, xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)))
            wl1 = (wl if al_truthy(isdef) else cons(cons(tst, ctx), wl))
            return xa_o2_cf_cond_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl1))

# Verify that all `case` datums are nil, symbols, or fixnums so comparison needs no runtime helper call.
def xa_o2_cf_case_datums_p(ds):
    if (ds is None):
        return True
    elif (pairp(ds) is None):
        return None
    else:
        d = head(ds)
        if ((d is None) or symbolp(d) or (numberp(d) and al_truthy(xa_fixnum_fits(d)))):
            return xa_o2_cf_case_datums_p(tail(ds))
        else:
            return None

# Validate `case` datums and queue clause bodies for basic call-free analysis.
def xa_o2_cf_case_loop(cls, ctx, wl):
    if (cls is None):
        return cons(True, wl)
    elif (pairp(cls) is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            hd = head(cl)
            if al_truthy(xa_case_is_def_head_p(hd)):
                return xa_o2_cf_case_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl))
            elif (xa_o2_cf_case_datums_p(xa_case_norm_datums(hd)) is None):
                return None
            else:
                return xa_o2_cf_case_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl))

# Recognize fixnum arithmetic, comparison, and bitwise builtins that emit inline instructions with no runtime calls.
def xa_o2_cf_fxop_p(hname, argc):
    if (al_equal(hname, "fx-") and (al_equal(argc, 1) or al_equal(argc, 2))):
        return True
    elif (not al_equal(argc, 2)):
        return None
    else:
        return (
            al_equal(hname, "fx+") or
            (
                al_equal(hname, "fx*") or
                (
                    al_equal(hname, "fx<") or
                    (
                        al_equal(hname, "fx<=") or
                        (
                            al_equal(hname, "fx>") or
                            (
                                al_equal(hname, "fx>=") or
                                (
                                    al_equal(hname, "fx=") or
                                    (
                                        al_equal(hname, "fxand") or
                                        (
                                            al_equal(hname, "fxor") or
                                            (al_equal(hname, "fxxor") or (al_equal(hname, "fxshl") or al_equal(hname, "fxshr")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Recognize inline type-predicate builtins that never emit runtime calls.
def xa_o2_cf_pred_p(hname):
    return (
        al_equal(hname, "null") or
        (
            al_equal(hname, "not") or
            (
                al_equal(hname, "pairp") or
                (
                    al_equal(hname, "symbolp") or
                    (
                        al_equal(hname, "stringp") or
                        (
                            al_equal(hname, "numberp") or
                            (
                                al_equal(hname, "vecp") or
                                (
                                    al_equal(hname, "mapp") or
                                    (
                                        al_equal(hname, "slicep") or
                                        (
                                            al_equal(hname, "f64p") or
                                            (
                                                al_equal(hname, "f64-vecp") or
                                                (
                                                    al_equal(hname, "i64-vecp") or
                                                    (al_equal(hname, "f32-vecp") or (al_equal(hname, "i32-vecp") or al_equal(hname, "u8-vecp")))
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

# Queue arguments of a fixnum builtin for call-free analysis, unwrapping zero-call terminal typed `i64-vec` loads.
def xa_o2_cf_push_fxargs(args, argc, ctx, mod, wl):
    if al_equal(argc, 1):
        e1 = head(args)
        if al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod)):
            return xa_o2_cf_push_list(tail(e1), ctx, wl)
        else:
            return cons(cons(e1, ctx), wl)
    else:
        e1 = head(args)
        e2 = nth(1, args)
        wl1 = (
            xa_o2_cf_push_list(tail(e2), ctx, wl)
            if al_truthy(xa_o2_typed_i64vecref_p(e2, ctx, mod))
            else cons(cons(e2, ctx), wl)
        )
        if (al_truthy(xa_atom_in_p(e2, ctx)) and al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod))):
            return xa_o2_cf_push_list(tail(e1), ctx, wl1)
        else:
            return cons(cons(e1, ctx), wl1)

# Check whether a builtin call compiles completely inline (call-free) under current inferred argument types.
def xa_o2_cf_builtin_p(hname, args, argc, ctx, mod, wl):
    if al_truthy(xa_o2_cf_fxop_p(hname, argc)):
        return cons(True, xa_o2_cf_push_fxargs(args, argc, ctx, mod, wl))
    elif al_truthy(xa_o2_typed_pvecref_p(hname, args, argc, ctx, mod)):
        return cons(True, xa_o2_cf_push_list(args, ctx, wl))
    elif (al_equal(argc, 2) and al_equal(hname, "eq")):
        return cons(True, xa_o2_cf_push_list(args, ctx, wl))
    elif (al_equal(argc, 1) and al_truthy(xa_o2_cf_pred_p(hname))):
        return cons(True, xa_o2_cf_push_list(args, ctx, wl))
    elif (al_equal(argc, 1) and al_equal(hname, "string-length")):
        if al_equal(xa_expr_type(head(args), ctx, mod), "str"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "vec-len")):
        vt = xa_expr_type(head(args), ctx, mod)
        if al_truthy(xa_boxed_vec_type_p(vt, mod)):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "i64-vec-len")):
        if al_equal(xa_expr_type(head(args), ctx, mod), "i64-vec"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "f32-vec-len")):
        if al_equal(xa_expr_type(head(args), ctx, mod), "f32-vec"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "i32-vec-len")):
        if al_equal(xa_expr_type(head(args), ctx, mod), "i32-vec"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "u8-vec-len")):
        if al_equal(xa_expr_type(head(args), ctx, mod), "u8-vec"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and al_equal(hname, "len")):
        xt = xa_expr_type(head(args), ctx, mod)
        if (al_equal(xt, "str") or
            al_equal(xt, "i64-vec") or
            al_equal(xt, "f32-vec") or
            al_equal(xt, "i32-vec") or
            al_equal(xt, "u8-vec") or
            al_truthy(xa_boxed_vec_type_p(xt, mod))):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 1) and (al_equal(hname, "car") or al_equal(hname, "cdr"))):
        if al_equal(xa_expr_type(head(args), ctx, mod), "pair"):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_equal(argc, 2) and (al_equal(hname, "vec-ref") or al_equal(hname, "at"))):
        vt = xa_expr_type(head(args), ctx, mod)
        nf = (xa_typ_struct_nf(vt, mod) if stringp(vt) else None)
        if ((numberp(nf) and
                (xa_raw_struct_p(vt, mod) is None) and
                numberp(nth(1, args)) and
                (nth(1, args) >= 0) and
                (nth(1, args) <= nf)) or
            (al_truthy(xa_adt_type_p(vt, mod)) and al_equal(nth(1, args), 0))):
            return cons(True, cons(cons(head(args), ctx), wl))
        else:
            return None
    elif (al_truthy(xa_cmod_o2_p(mod)) and al_equal(argc, 2) and al_equal(hname, "bytes-u32-at")):
        return cons(True, xa_o2_cf_push_list(args, ctx, wl))
    elif (al_equal(argc, 2) and
        (al_equal(hname, "<") or
            al_equal(hname, "<=") or
            al_equal(hname, ">") or
            al_equal(hname, ">=") or
            al_equal(hname, "=")) and
        al_truthy(xa_expr_fixnum_p(head(args), ctx, mod)) and
        al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod))):
        return cons(True, xa_o2_cf_push_list(args, ctx, wl))
    else:
        return None

# Worklist analyzer verifying an expression subtree emits zero function or runtime-helper calls.
def xa_o2_callfree_loop(wl, mod):
    if (wl is None):
        return True
    else:
        item = head(wl)
        rem = tail(wl)
        expr = head(item)
        ctx = tail(item)
        if ((expr is None) or numberp(expr) or stringp(expr)):
            return xa_o2_callfree_loop(rem, mod)
        elif symbolp(expr):
            loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
            if ((al_bool((loc is None)) is None) and al_equal(head(loc), 3)):
                return None
            else:
                return xa_o2_callfree_loop(rem, mod)
        elif (pairp(expr) is None):
            return xa_o2_callfree_loop(rem, mod)
        else:
            hd = head(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hname = str(hd)
                args = tail(expr)
                if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
                    return xa_o2_callfree_loop(rem, mod)
                elif al_equal(hname, "__xa_uniq"):
                    return xa_o2_callfree_loop((cons(cons(nth(1, args), ctx), rem) if pairp(tail(args)) else rem), mod)
                elif (al_equal(hname, "and") or al_equal(hname, "or") or al_equal(hname, "progn")):
                    return xa_o2_callfree_loop(xa_o2_cf_push_list(args, ctx, rem), mod)
                elif al_equal(hname, "if"):
                    argc = xa_list_len(args)
                    if ((argc < 2) or (argc > 3)):
                        return None
                    else:
                        ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod)
                        wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem))
                        wl2 = (cons(cons(nth(2, args), ctx), wl1) if al_equal(argc, 3) else wl1)
                        return xa_o2_callfree_loop(wl2, mod)
                elif al_equal(hname, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))):
                        return None
                    else:
                        pr = xa_o2_cf_push_bnds(head(args), ctx, rem)
                        if (pr is None):
                            return None
                        else:
                            ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod)
                            return xa_o2_callfree_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod)
                elif al_equal(hname, "let*"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))):
                        return None
                    else:
                        pr = xa_o2_cf_letstar_step(head(args), ctx, mod, rem)
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_callfree_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod)
                elif al_equal(hname, "cond"):
                    pr = xa_o2_cf_cond_loop(args, ctx, rem)
                    if (pr is None):
                        return None
                    else:
                        return xa_o2_callfree_loop(tail(pr), mod)
                elif al_equal(hname, "case"):
                    if (pairp(args) is None):
                        return None
                    else:
                        pr = xa_o2_cf_case_loop(tail(args), ctx, cons(cons(head(args), ctx), rem))
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_callfree_loop(tail(pr), mod)
                elif (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                    return None
                else:
                    br = xa_o2_cf_builtin_p(hname, args, xa_list_len(args), ctx, mod, rem)
                    if (br is None):
                        return None
                    else:
                        return xa_o2_callfree_loop(tail(br), mod)

# Entry point testing whether a list of expressions compiles without any function or runtime calls.
def xa_o2_callfree_exprs_p(exprs, ctx, mod):
    return xa_o2_callfree_loop(xa_o2_cf_push_list(exprs, ctx, None), mod)

# Add already-evaluated `let` sibling names as opaque entries so scratch-register call-free checks respect shadowing.
def xa_env_add_acc_sibs(acc, env, fix):
    if (acc is None):
        return cons(env, fix)
    else:
        aname = head(head(acc))
        return xa_env_add_acc_sibs(tail(acc), cons(cons(aname, [0, 0, 0]), env), cons(cons(aname, 0), fix))

# Add remaining `let` binding names as opaque entries to preserve shadowing during call-free analysis.
def xa_env_add_bnd_sibs(bnds, env, fix):
    if (bnds is None):
        return cons(env, fix)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None)):
            return xa_env_add_bnd_sibs(tail(bnds), env, fix)
        else:
            bn = str(head(b))
            return xa_env_add_bnd_sibs(tail(bnds), cons(cons(bn, [0, 0, 0]), env), cons(cons(bn, 0), fix))

# Find `(first-free . first-non8)` unused candidate scratch registers in one scan so call-free analysis runs at most once.
def xa_pick_free_scratch_pair(cands, env, first_free):
    if (cands is None):
        return cons(first_free, None)
    else:
        r = head(cands)
        if (xa_env_uses_reg_p(env, r) is None):
            ff = (r if (first_free is None) else first_free)
            if (not al_equal(r, 8)):
                return cons(ff, r)
            else:
                return xa_pick_free_scratch_pair(tail(cands), env, ff)
        else:
            return xa_pick_free_scratch_pair(tail(cands), env, first_free)

# Run call-free analysis once for a `let` binding's remaining scope, returning `nil`, `'dyn-cca`, or `'safe`.
def xa_cg_let_scratch_res(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod):
    boxed = xa_fnctx_xfcboxed(outerctx)
    if ((not (xa_avl_get(vname, boxed) is None)) or
        al_truthy(xa_acc_any_boxed_p(acc, boxed)) or
        al_truthy(xa_bnds_any_boxed_p(rembnds, boxed))):
        return None
    else:
        wl1 = xa_o2_cf2_push_nontail(xa_bnds_rhss(rembnds, None), outerctx, None)
        p1 = xa_env_add_acc_sibs(reverse(acc), xa_fnctx_xfcenv(outerctx), xa_fnctx_xfcfix(outerctx))
        nenv1 = cons(cons(vname, [0, sreg, 0]), head(p1))
        nfix1 = cons(cons(vname, isfix), tail(p1))
        p2 = xa_env_add_bnd_sibs(rembnds, nenv1, nfix1)
        chkctx = xa_ctx_with_fix(xa_ctx_with_env(outerctx, head(p2)), tail(p2))
        wl2 = xa_o2_cf2_push_seq(body, chkctx, tailo2, wl1)
        selffn = (
            xa_fnctx_xfcfn(outerctx)
            if (al_truthy(tailo2) and (al_len(xa_fnctx_xfcbodylbl(outerctx)) > 0))
            else ""
        )
        return xa_o2_cf_ext_loop(wl2, selffn, True, mod, sym("safe"))

# Prove it is safe to home a `let` variable in a caller-saved scratch register (`r8`/`r9`/`r11`) across remaining RHSs and body.
def xa_cg_let_scratch_ok_p(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod):
    if (sreg is None):
        return None
    else:
        res = xa_cg_let_scratch_res(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod)
        if (res is None):
            return None
        elif (al_equal(sreg, 8) and al_equal(res, sym("dyn-cca"))):
            return None
        else:
            return True

# Choose the first free caller-saved scratch register proven safe for a `let` binding across the remaining scope.
def xa_cg_let_pick_scratch(cands, vname, isfix, acc, rembnds, body, outerctx, tailo2, mod):
    fp = xa_pick_free_scratch_pair(cands, xa_fnctx_xfcenv(outerctx), None)
    ff = head(fp)
    fn8 = tail(fp)
    if (ff is None):
        return None
    else:
        res = xa_cg_let_scratch_res(vname, isfix, ff, acc, rembnds, body, outerctx, tailo2, mod)
        if (res is None):
            return None
        elif al_equal(res, sym("dyn-cca")):
            return fn8
        else:
            return ff

# Evaluate parallel `let` binding RHSs into callee-saved regs, reclaimed tail regs, call-free scratch regs, or stack spill slots.
def xa_cg_let_eval(bnds, outerctx, ctx, mod, acc, tailo2, allowscr, body):
    if (bnds is None):
        return [reverse(acc), ctx, mod]
    else:
        b = head(bnds)
        vname = str(head(b))
        rhs = nth(1, b)
        fregs = xa_fnctx_xfcfreeregs(ctx)
        isbox = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcboxed(ctx)) is None)) is None))
        ismut = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcmut(ctx)) is None)) is None))
        if ((al_bool((fregs is None)) is None) and (isbox is None) and (ismut is None)):
            return xa_cg_let_eval_reg(vname, rhs, head(fregs), tail(fregs), tail(bnds), outerctx, ctx, mod, acc, tailo2, allowscr, body)
        elif (al_truthy(tailo2) and (isbox is None) and (ismut is None)):
            return xa_cg_let_eval_reclaim(vname, rhs, tail(bnds), outerctx, ctx, mod, acc, allowscr, body)
        else:
            iscapt = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfccapt(ctx)) is None)) is None))
            isfix = xa_fix_flag(isbox, ismut, rhs, outerctx, mod)
            sreg = (
                xa_cg_let_pick_scratch([8, 9, 11], vname, isfix, acc, tail(bnds), body, outerctx, tailo2, mod)
                if (al_truthy(allowscr) and (isbox is None) and (ismut is None) and (iscapt is None))
                else None
            )
            if (al_bool((sreg is None)) is None):
                return xa_cg_let_eval_scratch(vname, rhs, isfix, sreg, tail(bnds), outerctx, ctx, mod, acc, tailo2, allowscr, body)
            else:
                sp = xa_ctx_alloc_slot(ctx)
                sl = head(sp)
                ctx1 = tail(sp)
                evctx = xa_fnctx_upd(
                    outerctx,
                    _slot,
                    xa_fnctx_xfcslot(ctx1),
                    _maxslot,
                    xa_fnctx_xfcmaxslot(ctx1),
                    _freeregs,
                    xa_fnctx_xfcfreeregs(ctx1)
                )
                rr = xa_cg_expr(rhs, None, evctx, mod)
                ctx2 = xa_fnctx_upd(ctx1, _maxslot, xa_fnctx_xfcmaxslot(head(rr)))
                mod2 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0))
                loc = [1, sl, 0]
                ent = [vname, loc, isfix]
                return xa_cg_let_eval(tail(bnds), outerctx, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)

# Insert an unforgeable non-string placeholder binding into the context env to prevent inner allocations from reusing a claimed register.
def xa_ctx_reserve_reg(ctx, reg):
    return xa_ctx_with_env(ctx, cons(cons(sym("__xa_reg_rsv"), [0, reg, 0]), xa_fnctx_xfcenv(ctx)))

# Evaluate a `let` binding RHS directly into a proven-safe caller-saved scratch register and reserve it in outerctx.
def xa_cg_let_eval_scratch(vname, rhs, isfix, sreg, rembnds, outerctx, ctx, mod, acc, tailo2, allowscr, body):
    evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    )
    ev = (
        cons(xa_fnctx_xfcmaxslot(ctx), xa_emit_atom_into(rhs, sreg, evctx, mod))
        if al_truthy(xa_atom_p(rhs))
        else (
            lambda rr:
                cons(xa_fnctx_xfcmaxslot(head(rr)), xa_emit(tail(rr), mov_rr(sreg, 0)))
        )(xa_cg_expr(rhs, None, evctx, mod))
    )
    ctx2 = xa_fnctx_upd(ctx, _maxslot, head(ev))
    outerctx2 = xa_ctx_reserve_reg(outerctx, sreg)
    ent = [vname, [0, sreg, 0], isfix]
    return xa_cg_let_eval(rembnds, outerctx2, ctx2, tail(ev), cons(ent, acc), tailo2, allowscr, body)

# Evaluate a tail-position `-O2` `let` binding and place it into a reclaimed dead callee-saved register, scratch register, or stack slot.
def xa_cg_let_eval_reclaim(vname, rhs, rembnds, outerctx, ctx, mod, acc, allowscr, body):
    isfix = xa_fix_flag(None, None, rhs, outerctx, mod)
    evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    )
    ev = (
        cons(xa_fnctx_xfcmaxslot(ctx), xa_emit_atom_into(rhs, 0, evctx, mod))
        if al_truthy(xa_atom_p(rhs))
        else (lambda rr: cons(xa_fnctx_xfcmaxslot(head(rr)), tail(rr)))(xa_cg_expr(rhs, None, evctx, mod))
    )
    mx = head(ev)
    mod1 = tail(ev)
    remexprs = xa_append_fast(xa_bnds_rhss(rembnds, None), body)
    accmask = xa_o2_acc_reg_mask(acc, 0)
    nfregs = xa_o2_reclaim_tail_regs_mask(xa_fnctx_xfcenv(outerctx), None, remexprs, accmask)
    if (al_bool((nfregs is None)) is None):
        reg = head(nfregs)
        ctx2 = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, tail(nfregs))
        outerctx2 = xa_ctx_reserve_reg(outerctx, reg)
        mod2 = xa_emit(mod1, mov_rr(reg, 0))
        ent = [vname, [0, reg, 0], isfix]
        return xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), True, allowscr, body)
    else:
        iscapt = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfccapt(ctx)) is None)) is None))
        sreg = (
            xa_cg_let_pick_scratch([8, 9, 11], vname, isfix, acc, rembnds, body, outerctx, True, mod1)
            if (al_truthy(allowscr) and (iscapt is None))
            else None
        )
        if (al_bool((sreg is None)) is None):
            ctx2 = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, None)
            outerctx2 = xa_ctx_reserve_reg(outerctx, sreg)
            mod2 = xa_emit(mod1, mov_rr(sreg, 0))
            ent = [vname, [0, sreg, 0], isfix]
            return xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), True, allowscr, body)
        else:
            ctxm = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, None)
            sp = xa_ctx_alloc_slot(ctxm)
            sl = head(sp)
            ctx2 = tail(sp)
            mod2 = xa_emit(mod1, mov_mr(5, xa_slot_off(sl), 0))
            ent = [vname, [1, sl, 0], isfix]
            return xa_cg_let_eval(rembnds, outerctx, ctx2, mod2, cons(ent, acc), True, allowscr, body)

# Evaluate a `let` binding RHS into a free callee-saved register, dispatching to the atomic fast path when possible.
def xa_cg_let_eval_reg(vname, rhs, reg, remregs, rembnds, outerctx, ctx, mod, acc, tailo2, allowscr, body):
    evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    )
    if al_truthy(xa_atom_p(rhs)):
        return xa_cg_let_eval_reg_atom(vname, rhs, reg, remregs, rembnds, outerctx, ctx, evctx, mod, acc, tailo2, allowscr, body)
    else:
        isfix = xa_fix_flag(None, None, rhs, outerctx, mod)
        rr = xa_cg_expr(rhs, None, evctx, mod)
        ctx2 = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rr)), _freeregs, remregs)
        outerctx2 = xa_ctx_reserve_reg(outerctx, reg)
        mod2 = xa_emit(tail(rr), mov_rr(reg, 0))
        loc = [0, reg, 0]
        ent = [vname, loc, isfix]
        return xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)

# Fast path that loads an atomic `let` binding RHS directly into a free callee-saved register without using rax.
def xa_cg_let_eval_reg_atom(vname, rhs, reg, remregs, rembnds, outerctx, ctx, evctx, mod, acc, tailo2, allowscr, body):
    isfix = xa_fix_flag(None, None, rhs, outerctx, mod)
    mod2 = xa_emit_atom_into(rhs, reg, evctx, mod)
    ctx2 = xa_fnctx_upd(ctx, _freeregs, remregs)
    outerctx2 = xa_ctx_reserve_reg(outerctx, reg)
    loc = [0, reg, 0]
    ent = [vname, loc, isfix]
    return xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)

# Install evaluated parallel `let` binding locations and static type flags into the body context.
def xa_cg_let_bind(pairs, ctx, mod):
    if (pairs is None):
        return cons(ctx, mod)
    else:
        p = head(pairs)
        vname = head(p)
        loc = nth(1, p)
        isfix = nth(2, p)
        return xa_cg_let_bind_direct(vname, loc, isfix, tail(pairs), ctx, mod)

# Bind one evaluated `let` variable into the lexical environment and static type table before continuing.
def xa_cg_let_bind_direct(vname, loc, isfix, rem, ctx, mod):
    nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx))
    nfix = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx))
    ctx2 = xa_fnctx_upd(ctx, _env, nenv, _fix, nfix)
    return xa_cg_let_bind(rem, ctx2, mod)

# Compile `(let ((v e) ...) body ...)` with `-O2` tail-register reclamation, call-free scratch regs, and BCE/FBIP narrowing.
def xa_cg_let(args, intail, ctx, mod):
    bnds = head(args)
    body = tail(args)
    savedenv = xa_fnctx_xfcenv(ctx)
    savedslot = xa_fnctx_xfcslot(ctx)
    savedregs = xa_fnctx_xfcfreeregs(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    tailo2 = (
        (al_equal(intail, True) and al_bool((xa_fnctx_xfcleaf(ctx) is None)))
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )
    allowscr = (
        (al_bool((xa_fnctx_xfcleaf(ctx) is None)) and al_bool((not al_equal(intail, 2))))
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )
    initregs = (
        xa_o2_reclaim_tail_regs(savedenv, savedregs, xa_append_fast(xa_bnds_rhss(bnds, None), body))
        if al_truthy(tailo2)
        else savedregs
    )
    ctx0 = (xa_ctx_with_freeregs(ctx, initregs) if al_truthy(tailo2) else ctx)
    ev = xa_cg_let_eval(bnds, ctx, ctx0, mod, None, tailo2, allowscr, body)
    pairs = head(ev)
    ctx1 = nth(1, ev)
    mod1 = nth(2, ev)
    bd = xa_cg_let_bind(pairs, ctx1, mod1)
    ctx2 = xa_bce_narrow_let(bnds, ctx, savedfix, head(bd), tail(bd))
    mod2 = tail(bd)
    rb = xa_cg_seq(body, intail, ctx2, mod2)
    ctx3 = (
        lambda __rec:
            xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    )(head(rb))
    return cons(ctx3, tail(rb))

# Check whether any active (unshadowed) binding in `env` currently occupying register `r` is referenced in `remexprs`.
def xa_o2_reg_live_in_env_p(env, r, remexprs, seen):
    if (env is None):
        return None
    else:
        ent = head(env)
        nm = head(ent)
        loc = tail(ent)
        if (stringp(nm) is None):
            if (al_equal(head(loc), 0) and al_equal(nth(1, loc), r)):
                return True
            else:
                return xa_o2_reg_live_in_env_p(tail(env), r, remexprs, seen)
        elif (not (xa_avl_get(nm, seen) is None)):
            return xa_o2_reg_live_in_env_p(tail(env), r, remexprs, seen)
        else:
            nseen = xa_avl_put(nm, True, seen)
            if (al_equal(head(loc), 0) and
                al_equal(nth(1, loc), r) and
                al_truthy(xa_exprs_use_var_p(remexprs, nm))):
                return True
            else:
                return xa_o2_reg_live_in_env_p(tail(env), r, remexprs, nseen)

# Report whether scratch register `r` is free or holds only bindings dead in `remexprs` (reclaiming dead `savedenv` regs in tail position).
def xa_o2_scratch_reg_free_p(r, ctx, savedenv, remexprs, tailo2):
    if (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), r) is None):
        return True
    elif ((al_equal(tailo2, True) is None) and al_truthy(xa_env_uses_reg_p(savedenv, r))):
        return None
    else:
        return al_bool((xa_o2_reg_live_in_env_p(xa_fnctx_xfcenv(ctx), r, remexprs, None) is None))

# Find `(first-free . first-non8)` available scratch registers (including dead intra-`let*` and tail `savedenv` regs) in one scan.
def xa_pick_free_scratch_pair_dead(cands, ctx, savedenv, remexprs, tailo2, first_free):
    if (cands is None):
        return cons(first_free, None)
    else:
        r = head(cands)
        if al_truthy(xa_o2_scratch_reg_free_p(r, ctx, savedenv, remexprs, tailo2)):
            ff = (r if (first_free is None) else first_free)
            if (not al_equal(r, 8)):
                return cons(ff, r)
            else:
                return xa_pick_free_scratch_pair_dead(tail(cands), ctx, savedenv, remexprs, tailo2, ff)
        else:
            return xa_pick_free_scratch_pair_dead(tail(cands), ctx, savedenv, remexprs, tailo2, first_free)

# Check whether a `let*` binding `vname` remains unshadowed through `rembnds` and is referenced in `body`.
def xa_cg_letstar_live_to_body_p(vname, rembnds, body):
    if (rembnds is None):
        return xa_exprs_use_var_p(body, vname)
    elif (pairp(head(rembnds)) and
        symbolp(head(head(rembnds))) and
        al_equal(str(head(head(rembnds))), vname)):
        return None
    else:
        return xa_cg_letstar_live_to_body_p(vname, tail(rembnds), body)

# Extract the shortest prefix of `rembnds` (stopping before any shadow of `vname`) containing all references to `vname`.
def xa_cg_letstar_live_prefix_loop(vname, rembnds, cur, best):
    if (rembnds is None):
        return reverse(best)
    else:
        b = head(rembnds)
        if ((pairp(b) is None) or (symbolp(head(b)) is None) or (pairp(tail(b)) is None)):
            return reverse(best)
        else:
            ncur = cons(b, cur)
            nbest = (ncur if al_truthy(xa_exprs_use_var_p([nth(1, b)], vname)) else best)
            if al_equal(str(head(b)), vname):
                return reverse(nbest)
            else:
                return xa_cg_letstar_live_prefix_loop(vname, tail(rembnds), ncur, nbest)

# Recognize a terminal unshadowed 3-arg container-update builtin (`put`/`*-vec-set`/`map-put`) with atomic args so `sreg` is read into `rdi/rsi/rdx` before any call.
def xa_cg_atomic_call_rhs_p(rhs, ctx, mod):
    if ((pairp(rhs) is None) or (symbolp(head(rhs)) is None)):
        return None
    else:
        hn = str(head(rhs))
        args = tail(rhs)
        return (
            (
                (xa_all_atoms_in_p(args, ctx) if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod)) else None)
                if (al_equal(hn, "put") or
                    al_equal(hn, "i64-vec-set") or
                    al_equal(hn, "vec-set") or
                    al_equal(hn, "f64-vec-set") or
                    al_equal(hn, "f32-vec-set") or
                    al_equal(hn, "i32-vec-set") or
                    al_equal(hn, "u8-vec-set") or
                    al_equal(hn, "map-put"))
                else None
            )
            if al_equal(xa_list_len(args), 3)
            else None
        )

# Split a non-empty list into `(init . last)` via tail-recursive accumulation.
def xa_list_init_last(xs, acc):
    if (tail(xs) is None):
        return cons(reverse(acc), head(xs))
    else:
        return xa_list_init_last(tail(xs), cons(head(xs), acc))

# Run call-free analysis once over a `let*` binding's live range (full scope or live prefix), returning `nil`, `'dyn-cca`, or `'safe`.
def xa_cg_letstar_scratch_res(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod):
    boxed = xa_fnctx_xfcboxed(ctx)
    if ((not (xa_avl_get(vname, boxed) is None)) or al_truthy(xa_bnds_any_boxed_p(rembnds, boxed))):
        return None
    else:
        nenv = cons(cons(vname, [0, sreg, 0]), xa_fnctx_xfcenv(ctx))
        nfix = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx))
        chkctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix)
        to_body = xa_cg_letstar_live_to_body_p(vname, rembnds, body)
        if al_truthy(to_body):
            wexpr = [sym("let*"), rembnds, cons(sym("progn"), body)]
            selffn = (xa_fnctx_xfcfn(ctx) if (al_truthy(tailo2) and (al_len(xa_fnctx_xfcbodylbl(ctx)) > 0)) else "")
            return xa_o2_cf_ext_loop([[wexpr, chkctx, tailo2]], selffn, True, mod, sym("safe"))
        else:
            pref = xa_cg_letstar_live_prefix_loop(vname, rembnds, None, None)
            if (pref is None):
                return sym("safe")
            else:
                il = xa_list_init_last(pref, None)
                initb = head(il)
                lastb = tail(il)
                step = xa_o2_cf2_letstar_step(initb, chkctx, mod, None)
                lastctx = (None if (step is None) else head(step))
                chk_pref = (
                    initb
                    if ((not (lastctx is None)) and al_truthy(xa_cg_atomic_call_rhs_p(nth(1, lastb), lastctx, mod)))
                    else pref
                )
                if (chk_pref is None):
                    return sym("safe")
                else:
                    return xa_o2_cf_ext_loop([[[sym("let*"), chk_pref, 0], chkctx, None]], "", True, mod, sym("safe"))

# Prove a `let*` binding can safely live in a caller-saved scratch register across its live range (or full remaining scope).
def xa_cg_letstar_scratch_ok_p(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod):
    if (sreg is None):
        return None
    else:
        res = xa_cg_letstar_scratch_res(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod)
        if (res is None):
            return None
        elif (al_equal(sreg, 8) and al_equal(res, sym("dyn-cca"))):
            return None
        else:
            return True

# Select the first available caller-saved scratch register (including dead intra-`let*` and tail regs) proven call-free over `vname`'s live range.
def xa_cg_letstar_pick_scratch(cands, vname, isfix, rembnds, body, ctx, savedenv, remexprs, tailo2, mod):
    fp = xa_pick_free_scratch_pair_dead(cands, ctx, savedenv, remexprs, tailo2, None)
    ff = head(fp)
    fn8 = tail(fp)
    if (ff is None):
        return None
    else:
        res = xa_cg_letstar_scratch_res(vname, isfix, ff, rembnds, body, ctx, tailo2, mod)
        if (res is None):
            return None
        elif al_equal(res, sym("dyn-cca")):
            return fn8
        else:
            return ff

# Sequentially evaluate and bind `let*` bindings into free regs, reclaimed regs, scratch regs, or stack slots with BCE facts.
def xa_cg_letstar_loop(bnds, tailo2, allowscr, body, savedenv, ctx, mod):
    if (bnds is None):
        return cons(ctx, mod)
    else:
        b = head(bnds)
        vname = str(head(b))
        rhs = nth(1, b)
        fregs = xa_fnctx_xfcfreeregs(ctx)
        isbox = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcboxed(ctx)) is None)) is None))
        ismut = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcmut(ctx)) is None)) is None))
        if ((al_bool((fregs is None)) is None) and (isbox is None) and (ismut is None)):
            return xa_cg_letstar_reg(vname, rhs, head(fregs), tail(fregs), tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod)
        elif (al_truthy(tailo2) and (isbox is None) and (ismut is None)):
            return xa_cg_letstar_reclaim(vname, rhs, tail(bnds), allowscr, body, savedenv, ctx, mod)
        else:
            iscapt = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfccapt(ctx)) is None)) is None))
            isfix = xa_fix_flag(isbox, ismut, rhs, ctx, mod)
            remexprs = (
                cons(rhs, xa_append_fast(xa_bnds_rhss(tail(bnds), None), body))
                if (al_truthy(allowscr) and (isbox is None) and (ismut is None) and (iscapt is None))
                else None
            )
            sreg = (
                xa_cg_letstar_pick_scratch([8, 9, 11], vname, isfix, tail(bnds), body, ctx, savedenv, remexprs, tailo2, mod)
                if (al_truthy(allowscr) and (isbox is None) and (ismut is None) and (iscapt is None))
                else None
            )
            if (al_bool((sreg is None)) is None):
                return xa_cg_letstar_scratch(vname, rhs, isfix, sreg, tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod)
            else:
                sp = xa_ctx_alloc_slot(ctx)
                sl = head(sp)
                ctx1 = tail(sp)
                rr = xa_cg_expr(rhs, None, ctx1, mod)
                ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rr)
                mod2 = tail(rr)
                mod3 = xa_emit(mod2, mov_mr(5, xa_slot_off(sl), 0))
                loc = [1, sl, 0]
                nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx2))
                nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx2))
                nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
                ctx3 = xa_fnctx_upd(ctx2, _env, nenv, _fix, nfix)
                return xa_cg_letstar_loop(tail(bnds), tailo2, allowscr, body, savedenv, ctx3, mod3)

# Evaluate a `let*` binding into a caller-saved scratch register and install it immediately into the lexical environment.
def xa_cg_letstar_scratch(vname, rhs, isfix, sreg, rembnds, tailo2, allowscr, body, savedenv, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    ev = (
        cons(ctx, xa_emit_atom_into(rhs, sreg, ctx, mod))
        if al_truthy(xa_atom_p(rhs))
        else (
            lambda rr:
                cons(xa_ctx_restore_car(saved, rr), xa_emit(tail(rr), mov_rr(sreg, 0)))
        )(xa_cg_expr(rhs, None, ctx, mod))
    )
    ctx1 = head(ev)
    loc = [0, sreg, 0]
    nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1))
    nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1))
    nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, tail(ev))
    ctx2 = xa_ctx_with_fix(xa_ctx_with_env(ctx1, nenv), nfix)
    return xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, tail(ev))

# Evaluate a tail-position `-O2` `let*` binding and place it in a reclaimed dead register, scratch register, or stack slot.
def xa_cg_letstar_reclaim(vname, rhs, rembnds, allowscr, body, savedenv, ctx, mod):
    isfix = xa_fix_flag(None, None, rhs, ctx, mod)
    saved = xa_fnctx_xfcslot(ctx)
    ev = (
        cons(ctx, xa_emit_atom_into(rhs, 0, ctx, mod))
        if al_truthy(xa_atom_p(rhs))
        else (lambda rr: cons(xa_ctx_restore_car(saved, rr), tail(rr)))(xa_cg_expr(rhs, None, ctx, mod))
    )
    ctx1 = head(ev)
    mod1 = tail(ev)
    remexprs = xa_append_fast(xa_bnds_rhss(rembnds, None), body)
    nfregs = xa_o2_reclaim_tail_regs(xa_fnctx_xfcenv(ctx1), None, remexprs)
    if (al_bool((nfregs is None)) is None):
        reg = head(nfregs)
        mod2 = xa_emit(mod1, mov_rr(reg, 0))
        loc = [0, reg, 0]
        nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1))
        nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1))
        nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
        ctx2 = xa_fnctx_upd(ctx1, _env, nenv, _freeregs, tail(nfregs), _fix, nfix)
        return xa_cg_letstar_loop(rembnds, True, allowscr, body, savedenv, ctx2, mod2)
    else:
        iscapt = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfccapt(ctx1)) is None)) is None))
        sreg = (
            xa_cg_letstar_pick_scratch([8, 9, 11], vname, isfix, rembnds, body, ctx1, savedenv, remexprs, True, mod1)
            if (al_truthy(allowscr) and (iscapt is None))
            else None
        )
        if (al_bool((sreg is None)) is None):
            mod2 = xa_emit(mod1, mov_rr(sreg, 0))
            loc = [0, sreg, 0]
            nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1))
            nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1))
            nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
            ctx2 = xa_ctx_with_fix(xa_ctx_with_env(ctx1, nenv), nfix)
            return xa_cg_letstar_loop(rembnds, True, allowscr, body, savedenv, ctx2, mod2)
        else:
            sp = xa_ctx_alloc_slot(ctx1)
            sl = head(sp)
            ctx2 = tail(sp)
            mod2 = xa_emit(mod1, mov_mr(5, xa_slot_off(sl), 0))
            loc = [1, sl, 0]
            nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx2))
            nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx2))
            nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
            ctx3 = xa_fnctx_upd(ctx2, _env, nenv, _freeregs, None, _fix, nfix)
            return xa_cg_letstar_loop(rembnds, True, allowscr, body, savedenv, ctx3, mod2)

# Evaluate a `let*` binding into a free callee-saved register, using the atomic fast path when possible.
def xa_cg_letstar_reg(vname, rhs, reg, remregs, rembnds, tailo2, allowscr, body, savedenv, ctx, mod):
    if al_truthy(xa_atom_p(rhs)):
        return xa_cg_letstar_reg_atom(vname, rhs, reg, remregs, rembnds, tailo2, allowscr, body, savedenv, ctx, mod)
    else:
        isfix = xa_fix_flag(None, None, rhs, ctx, mod)
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_cg_expr(rhs, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rr)
        mod2 = xa_emit(tail(rr), mov_rr(reg, 0))
        loc = [0, reg, 0]
        nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1))
        nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1))
        nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
        ctx2 = xa_fnctx_upd(ctx1, _env, nenv, _freeregs, remregs, _fix, nfix)
        return xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)

# Fast path loading an atomic `let*` RHS directly into a callee-saved register and recording its BCE/type facts.
def xa_cg_letstar_reg_atom(vname, rhs, reg, remregs, rembnds, tailo2, allowscr, body, savedenv, ctx, mod):
    isfix = xa_fix_flag(None, None, rhs, ctx, mod)
    mod2 = xa_emit_atom_into(rhs, reg, ctx, mod)
    loc = [0, reg, 0]
    nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx))
    nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx))
    nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
    ctx2 = xa_fnctx_upd(ctx, _env, nenv, _freeregs, remregs, _fix, nfix)
    return xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)

# Compile `(let* ((v e) ...) body ...)` with sequential scoping, `-O2` register reclamation, and scope restoration on exit.
def xa_cg_letstar(args, intail, ctx, mod):
    bnds = head(args)
    body = tail(args)
    savedenv = xa_fnctx_xfcenv(ctx)
    savedslot = xa_fnctx_xfcslot(ctx)
    savedregs = xa_fnctx_xfcfreeregs(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    tailo2 = (
        (al_equal(intail, True) and al_bool((xa_fnctx_xfcleaf(ctx) is None)))
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )
    allowscr = (
        (al_bool((xa_fnctx_xfcleaf(ctx) is None)) and al_bool((not al_equal(intail, 2))))
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )
    initregs = (
        xa_o2_reclaim_tail_regs(savedenv, savedregs, xa_append_fast(xa_bnds_rhss(bnds, None), body))
        if al_truthy(tailo2)
        else savedregs
    )
    ctx0 = (xa_ctx_with_freeregs(ctx, initregs) if al_truthy(tailo2) else ctx)
    bd = xa_cg_letstar_loop(bnds, tailo2, allowscr, body, savedenv, ctx0, mod)
    ctx1 = head(bd)
    mod1 = tail(bd)
    rb = xa_cg_seq(body, intail, ctx1, mod1)
    ctx2 = (
        lambda __rec:
            xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    )(head(rb))
    return cons(ctx2, tail(rb))

# Compile short-circuiting `(and ...)` with flow-sensitive narrowing across successive operands.
def xa_cg_and(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_rrip(0, "rt_val_t"))))
    elif (tail(args) is None):
        return xa_cg_expr(head(args), intail, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Land_d_", mod)
        ldone = head(lp)
        mod2 = tail(lp)
        sp = (xa_cmod_label(".Land_s_", mod2) if al_equal(intail, 2) else cons(ldone, mod2))
        lshort = head(sp)
        mod2s = tail(sp)
        res = xa_cg_and_loop(args, lshort, intail, ctx, mod2s)
        ctxf = xa_ctx_with_fix(head(res), savedfix)
        return xa_cg_short_end(ldone, lshort, intail, ctxf, tail(res))

# Emit the shared short-circuit exit label and tail epilogue for tail-position `and`/`or` expressions.
def xa_cg_and_tail_end(ldone, ctx, mod):
    mod2 = xa_emit(mod, label(ldone))
    return cons(ctx, xa_finish_tail(True, ctx, mod2))

# Emit the short-circuit exit for `and`/`or`, clearing stale MV state on non-final short-circuits when `intail` is 2.
def xa_cg_short_end(ldone, lshort, intail, ctx, mod):
    if al_equal(intail, True):
        return xa_cg_and_tail_end(ldone, ctx, mod)
    elif al_equal(intail, 2):
        m1 = xa_emit(mod, jmp(ldone), label(lshort))
        m2 = xa_clear_mv_if2(2, m1)
        return cons(ctx, xa_emit(m2, label(ldone)))
    else:
        return cons(ctx, xa_emit(mod, label(ldone)))

# Emit sequential short-circuit checks for `(and ...)`, branching out on `nil` (7) and narrowing subsequent operands.
def xa_cg_and_loop(args, ldone, intail, ctx, mod):
    if (tail(args) is None):
        return xa_cg_expr(head(args), intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(head(args), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        mod2 = xa_emit(tail(r1), cmp_ri(0, 7))
        mod3 = xa_emit(mod2, jcc("e", ldone))
        ctx2 = xa_narrow_ctx_for_test(head(args), ctx1, mod3)
        return xa_cg_and_loop(tail(args), ldone, intail, ctx2, mod3)

# Compile short-circuiting `(or ...)`, returning the first truthy operand and narrowing false branches as it advances.
def xa_cg_or(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod), mov_ri(0, 7))))
    elif (tail(args) is None):
        return xa_cg_expr(head(args), intail, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Lor_d_", mod)
        ldone = head(lp)
        mod2 = tail(lp)
        sp = (xa_cmod_label(".Lor_s_", mod2) if al_equal(intail, 2) else cons(ldone, mod2))
        lshort = head(sp)
        mod2s = tail(sp)
        res = xa_cg_or_loop(args, lshort, intail, ctx, mod2s)
        ctxf = xa_ctx_with_fix(head(res), savedfix)
        return xa_cg_short_end(ldone, lshort, intail, ctxf, tail(res))

# Emit sequential short-circuit checks for `(or ...)`, branching out on non-`nil` and narrowing falsy facts for remaining terms.
def xa_cg_or_loop(args, ldone, intail, ctx, mod):
    if (tail(args) is None):
        return xa_cg_expr(head(args), intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(head(args), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        mod2 = xa_emit(tail(r1), cmp_ri(0, 7))
        mod3 = xa_emit(mod2, jcc("ne", ldone))
        ctx2 = xa_narrow_ctx_for_false(head(args), ctx1, mod3)
        return xa_cg_or_loop(tail(args), ldone, intail, ctx2, mod3)

# Compile `(cond (test body ...) ...)` with short-circuit branch fusion and flow-sensitive false-branch narrowing.
def xa_cg_cond(cls, intail, ctx, mod):
    if (cls is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod), mov_ri(0, 7))))
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Lcond_d_", mod)
        ldone = head(lp)
        mod2 = tail(lp)
        res = xa_cg_cond_loop(cls, ldone, intail, ctx, mod2)
        ctxf = xa_ctx_with_fix(head(res), savedfix)
        if al_equal(intail, True):
            return cons(ctxf, tail(res))
        else:
            mod3 = xa_emit(tail(res), label(ldone))
            return cons(ctxf, mod3)

# else/otherwise act as the catch-all clause only when not bound as a local, global or function.
def xa_cg_kw_free_p(nm, ctx, mod):
    return (
        al_bool((xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None)) and
        (
            al_bool((xa_sb_has_p(nm, xa_cmod_xcmglobs(mod)) is None)) and
            al_bool((xa_sb_has_p(nm, xa_cmod_xcmfuns(mod)) is None))
        )
    )

# Emit `cond` clauses in order, handling catch-all `t`/`else`/`otherwise`, test-only clauses, and fused-branch clauses.
def xa_cg_cond_loop(cls, ldone, intail, ctx, mod):
    if (cls is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 7))))
    else:
        cl = head(cls)
        tst = head(cl)
        body = tail(cl)
        if ((al_equal(tst, True) and (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)) is None)) or
            (al_equal(tst, sym("else")) and al_truthy(xa_cg_kw_free_p("else", ctx, mod))) or
            (al_equal(tst, sym("otherwise")) and al_truthy(xa_cg_kw_free_p("otherwise", ctx, mod)))):
            return xa_cg_cond_tclause(body, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            np = xa_cmod_label(".Ln", mod)
            lnxt = head(np)
            mod2 = tail(np)
            if (al_bool((body is None)) is None):
                return xa_cg_cond_fused(tst, body, tail(cls), lnxt, ldone, intail, ctx, mod2)
            else:
                rtst = xa_cg_expr(tst, None, ctx, mod2)
                ctx1 = xa_ctx_restore_car(saved, rtst)
                mod3 = xa_emit(tail(rtst), cmp_ri(0, 7))
                mod4 = xa_emit(mod3, jcc("e", lnxt))
                mod5 = xa_finish_tail(intail, ctx1, mod4)
                mod6 = xa_cg_cond_jmpdone(intail, ldone, mod5)
                mod7 = xa_emit(mod6, label(lnxt))
                ctx_nx = xa_narrow_ctx_for_false(tst, ctx1, mod7)
                return xa_cg_cond_loop(tail(cls), ldone, intail, ctx_nx, mod7)

# Compile a `cond` `(vecp v)` clause with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
def xa_cg_cond_vecp_split(v, tst, body, remcls, lnxt, ldone, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    lp1 = xa_cmod_label(".Lvr", mod)
    lraw = head(lp1)
    lp2 = xa_cmod_label(".Lvt", tail(lp1))
    lrawthn = head(lp2)
    m0 = xa_emit_atom_into(v, 0, ctx, tail(lp2))
    m1 = xa_emit(
        m0,
        lea_rm(1, 0, -5),
        test_ri(1, 7),
        jcc("ne", lnxt),
        mov_rm(1, 0, -5),
        and_ri(1, 248),
        cmp_ri(1, 104),
        jcc("ne", lraw)
    )
    ctx_thn = xa_narrow_ctx_for_test(tst, ctx, m1)
    fix_ns = cons(cons(sym("__vecp_nosplit"), True), xa_fnctx_xfcfix(ctx_thn))
    ctx_bvec = xa_ctx_with_fix(ctx_thn, xa_bce_add_bvec(str(v), fix_ns, ctx_thn))
    rb = xa_cg_seq(body, intail, ctx_bvec, m1)
    ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx))
    m2 = xa_cg_cond_jmpdone(intail, ldone, tail(rb))
    mraw = xa_emit(
        m2,
        label(lraw),
        cmp_ri(1, 120),
        jcc("e", lrawthn),
        cmp_ri(1, 152),
        jcc("ne", lnxt),
        label(lrawthn)
    )
    ctx_raw = xa_ctx_with_fix(ctx2, fix_ns)
    rraw = xa_cg_seq(body, intail, ctx_raw, mraw)
    ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx))
    m3 = xa_cg_cond_jmpdone(intail, ldone, tail(rraw))
    m4 = xa_emit(m3, label(lnxt))
    ctx_nx = xa_narrow_ctx_for_false(tst, ctx3, m4)
    return xa_cg_cond_loop(remcls, ldone, intail, ctx_nx, m4)

# Compile a `cond` clause with a body by fusing its test directly into `xa-cg-branch` and narrowing both true and false paths.
def xa_cg_cond_fused(tst, body, remcls, lnxt, ldone, intail, ctx, mod):
    vsplit = xa_cg_if_vecp_split_var(tst, body, ctx, mod)
    if (not (vsplit is None)):
        return xa_cg_cond_vecp_split(vsplit, tst, body, remcls, lnxt, ldone, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rtst = xa_cg_branch(tst, None, lnxt, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rtst)
        ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst))
        rb = xa_cg_seq(body, intail, ctx_thn, tail(rtst))
        ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1))
        mod6 = xa_cg_cond_jmpdone(intail, ldone, tail(rb))
        mod7 = xa_emit(mod6, label(lnxt))
        ctx_nx = xa_narrow_ctx_for_false(tst, ctx2, mod7)
        return xa_cg_cond_loop(remcls, ldone, intail, ctx_nx, mod7)

# Compile a catch-all `cond` clause, returning `rt_val_t` when the clause has no body expressions.
def xa_cg_cond_tclause(body, intail, ctx, mod):
    if (body is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_rrip(0, "rt_val_t"))))
    else:
        return xa_cg_seq(body, intail, ctx, mod)

# Compile a `cond` clause body sequence, defaulting to `rt_val_t` when empty.
def xa_cg_cond_body(body, intail, ctx, mod):
    if (body is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_rrip(0, "rt_val_t"))))
    else:
        return xa_cg_seq(body, intail, ctx, mod)

# Emit a jump to the `cond` join label for non-tail clauses while omitting it in tail position.
def xa_cg_cond_jmpdone(intail, ldone, mod):
    if al_equal(intail, True):
        return mod
    else:
        return xa_emit(mod, jmp(ldone))

# Compile internal `__xa_setq` mutation for unboxed local loop slots (user-level `setq` is rejected as impure).
def xa_cg_setq(args, intail, ctx, mod):
    vname = str(head(args))
    rhs = nth(1, args)
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_cg_expr(rhs, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rr)
    mod1 = tail(rr)
    loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx1))
    if ((loc is None) or (not al_equal(nth(2, loc), 0)) or al_equal(head(loc), 4)):
        raise RuntimeError(("Pure error: __xa_setq requires unboxed local slot: " + vname))
    else:
        mod2 = xa_emit_store_loc(loc, 0, xa_clear_mv_if2(intail, mod1))
        return cons(ctx1, xa_finish_tail(intail, ctx1, mod2))

# Emit per-iteration sandbox fuel decrement and stack-limit guard checks inside loops when compiling for sandbox execution.
def xa_cg_emit_sandbox_fuel(mod):
    if (xa_cmod_sandbox_p(mod) is None):
        return mod
    else:
        return xa_emit(
            mod,
            mov_rgs(0, 328),
            sub_ri(0, 1),
            mov_gsr(328, 0),
            jcc("l", "rt_sandbox_fuel_err"),
            mov_rgs(0, 504),
            cmp_rr(4, 0),
            jcc("be", "rt_sb_stack_err")
        )

# Compile internal `__xa_while` loop with 16-byte loop-header alignment, sandbox fuel checks, and branch narrowing.
def xa_cg_while(args, intail, ctx, mod):
    cond = head(args)
    body = tail(args)
    saved = xa_fnctx_xfcslot(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    lp1 = xa_cmod_label(".Lwt", mod)
    ltop = head(lp1)
    lp2 = xa_cmod_label(".Lwd", tail(lp1))
    ldone = head(lp2)
    mod0 = xa_emit(tail(lp2), align16())
    mod1 = xa_emit(mod0, label(ltop))
    mod1f = xa_cg_emit_sandbox_fuel(mod1)
    rc = xa_cg_branch(cond, None, ldone, ctx, mod1f)
    ctx1 = xa_ctx_restore_car(saved, rc)
    ctx_b = xa_narrow_ctx_for_test(cond, ctx1, tail(rc))
    rb = xa_cg_seq(body, None, ctx_b, tail(rc))
    ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), savedfix)
    return cons(
        ctx2,
        xa_emit(xa_emit(tail(rb), jmp(ltop)), label(ldone), mov_ri(0, 7), xa_finish_tail(intail, ctx2))
    )

# Compile `(catch-return ...)`, pushing a frame onto the thread-local unwind stack (`gs:[208]`) and saving callee-saved regs.
def xa_cg_catch(args, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    sp = xa_ctx_alloc_slots(3, ctx)
    sb = head(sp)
    ctx1 = tail(sp)
    lp1 = xa_cmod_label(".Lct_h_", mod)
    lhnd = head(lp1)
    lp2 = xa_cmod_label(".Lct_d_", tail(lp1))
    ldone = head(lp2)
    lp3 = xa_cmod_label(".Lct_z_", tail(lp2))
    lzer = head(lp3)
    lp4 = xa_cmod_label(".Lct_p_", tail(lp3))
    lpush = head(lp4)
    m0 = tail(lp4)
    o0 = xa_slot_off(sb)
    sb1 = (sb + 1)
    o1 = xa_slot_off(sb1)
    sb2 = (sb + 2)
    o2 = xa_slot_off(sb2)
    m1 = xa_emit(m0, mov_mr(5, o0, 3))
    m2 = xa_emit(m1, mov_mr(5, o1, 14))
    m3 = xa_emit(m2, mov_mr(5, o2, 15))
    m4 = xa_emit(m3, mov_rgs(1, 208))
    m5 = xa_emit(m4, cmp_ri(1, 0))
    m6 = xa_emit(m5, jcc("e", lzer))
    m7 = xa_emit(m6, lea_rm(2, 1, 32))
    m7a = xa_emit(m7, mov_rgs(0, 0))
    m7b = xa_emit(m7a, add_ri(0, 63392))
    m7c = xa_emit(m7b, cmp_rr(2, 0))
    m7d = xa_emit(m7c, jcc("ae", "rt_err_catch_depth"))
    m8 = xa_emit(m7d, jmp(lpush))
    m9 = xa_emit(m8, label(lzer))
    m10 = xa_emit(m9, mov_rgs(2, 0))
    m11 = xa_emit(m10, add_ri(2, 8704))
    m12 = xa_emit(m11, label(lpush))
    m13 = xa_emit(m12, mov_mr(2, 0, 1))
    m14 = xa_emit(m13, mov_mr(2, 8, 5))
    m15 = xa_emit(m14, mov_mr(2, 16, 4))
    m16 = xa_emit(m15, lea_rip(0, lhnd))
    m17 = xa_emit(m16, mov_mr(2, 24, 0))
    m18 = xa_emit(m17, mov_gsr(208, 2))
    rb = xa_cg_seq(args, xa_catch_sub_tail(intail), ctx1, m18)
    ctx2 = xa_ctx_restore_car(saved, rb)
    return xa_emit(
        xa_emit(tail(rb), mov_rgs(9, 208)),
        mov_rm(9, 9, 0),
        mov_gsr(208, 9),
        jmp(ldone),
        label(lhnd),
        mov_rm(3, 5, o0),
        mov_rm(14, 5, o1),
        mov_rm(15, 5, o2),
        label(ldone),
        xa_cg_catch_finish(intail, ctx2)
    )

# Map outer tail mode into mv-let preservation mode (`2`) inside `catch-return`/`with-arena` bodies so cleanup still runs.
def xa_catch_sub_tail(intail):
    if (al_equal(intail, True) or al_equal(intail, 2)):
        return 2
    else:
        return None

# Finalize a `catch-return` or `with-arena` block in tail position, relocating the thread-local MV marker (`gs:[224]`) before epilogue.
def xa_cg_catch_finish(intail, ctx, mod):
    if (not al_equal(intail, True)):
        return cons(ctx, mod)
    elif al_truthy(xa_cg_scalar_return_p(ctx, mod)):
        return cons(ctx, xa_finish_tail(True, ctx, mod))
    else:
        rg = xa_cmod_retguard(mod)
        mg = (mod if (rg is None) else xa_cg_emit_type_guard(rg, 0, 11, 10, None, mod))
        lp = xa_cmod_label(".Lcf", mg)
        lskip = head(lp)
        m0 = xa_emit_prof_exit_in(ctx, tail(lp))
        m1 = xa_emit(m0, mov_rgs(9, 224))
        m2 = xa_emit(m1, cmp_rr(9, 4))
        m3 = xa_emit(m2, jcc("ne", lskip))
        m4 = xa_emit(m3, lea_rm(9, 5, 16))
        m5 = xa_emit(m4, mov_gsr(224, 9))
        m6 = xa_emit(m5, label(lskip))
        nc = xa_rt_epi_onto(xa_cmod_xcmcode(m6))
        return cons(ctx, xa_cmod_upd(m6, _code, nc))

# Compile `(return-val [expr])`, forwarding multi-value state to the enclosing catch frame and jumping to `rt_unwind_return`.
def xa_cg_returnval(args, ctx, mod):
    if (args is None):
        return xa_cg_returnval_nil_in(ctx, mod)
    else:
        rr = xa_cg_expr(head(args), 2, ctx, mod)
        lp = xa_cmod_label(".Lrv", tail(rr))
        lskip = head(lp)
        __th_1 = lp
        __th_2 = tail(__th_1)
        __th_3 = xa_cmod_emit([70, 9, 224], __th_2)
        __th_4 = xa_cmod_emit([22, 9, 4], __th_3)
        __th_5 = xa_cmod_emit([5, "ne", lskip], __th_4)
        __th_6 = xa_cmod_emit([70, 9, 208], __th_5)
        __th_7 = xa_cmod_emit([10, 9, 0], __th_6)
        __th_8 = xa_cmod_emit([5, "e", lskip], __th_7)
        __th_9 = xa_cmod_emit([2, 10, 9, 16], __th_8)
        __th_10 = xa_cmod_emit([71, 224, 10], __th_9)
        __th_11 = xa_cmod_emit([0, lskip], __th_10)
        __th_12 = xa_cmod_emit([1, 7, 0], __th_11)
        __th_13 = xa_cmod_emit([7, "rt_unwind_return"], __th_12)
        return cons(head(rr), __th_13)

# Fast path for 0-argument `(return-val)` that unwinds directly with `nil` (7).
def xa_cg_returnval_nil_in(ctx, mod):
    return cons(ctx, xa_emit(mod, mov_ri(7, 7), jmp("rt_unwind_return")))

# Pair each lambda free-variable name with its boxed flag from the enclosing lexical environment.
def xa_make_fvar_specs(fvars, lexenv, acc):
    if (fvars is None):
        return reverse(acc)
    else:
        nm = head(fvars)
        loc = xa_lex_lookup(nm, lexenv)
        box = nth(2, loc)
        spec = cons(nm, box)
        return xa_make_fvar_specs(tail(fvars), lexenv, cons(spec, acc))

# Compile `(lambda params body ...)` by registering its lifted body and emitting `rt_alloc_clo` plus environment capture stores.
def xa_cg_lambda(args, intail, ctx, mod):
    ps = head(args)
    body = tail(args)
    fvars = xa_lambda_free_vars(ps, body, xa_fnctx_xfcenv(ctx))
    fspecs = xa_make_fvar_specs(fvars, xa_fnctx_xfcenv(ctx), None)
    idp = xa_cmod_next_id(mod)
    lid = head(idp)
    m1 = tail(idp)
    lrec = [lid, ps, body, fspecs]
    m2 = xa_cmod_upd(m1, _lams, cons(lrec, xa_cmod_xcmlams(m1)))
    llbl = xa_obj_sym("xlam_", lid, m2)
    arity = xa_list_len(ps)
    nenv = xa_list_len(fvars)
    return cons(
        ctx,
        xa_emit(
            m2,
            lea_rip(7, llbl),
            mov_ri(6, arity),
            mov_ri(2, nenv),
            mov_ri(1, 7),
            call("rt_alloc_clo"),
            xa_cg_fill_cloenv(fvars, 0, ctx),
            xa_finish_tail(intail, ctx)
        )
    )

# Populate a freshly allocated closure's environment slots via write-barriered `rt_rem_slot` calls.
def xa_cg_fill_cloenv(fvars, idx, ctx, mod):
    if (fvars is None):
        return mod
    else:
        nm = head(fvars)
        loc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))
        m1 = xa_emit_load_loc(loc, 6, mod)
        i8 = (idx * 8)
        off = (36 + i8)
        return xa_emit(
            m1,
            push(0),
            push(0),
            lea_rm(7, 0, off),
            call("rt_rem_slot"),
            pop(0),
            pop(0),
            xa_cg_fill_cloenv(tail(fvars), (idx + 1), ctx)
        )

# Compile `(vec ...)` inline for up to 12 elements or via the variadic `rt_b_vec` runtime helper for larger vectors.
def xa_cg_vec(args, intail, ctx, mod):
    argc = xa_list_len(args)
    if (argc <= 12):
        return xa_cg_inline_vec(args, argc, intail, ctx, mod)
    else:
        return xa_cg_variadic_builtin("rt_b_vec", args, intail, ctx, mod)

# Dispatch a named call form to internal intrinsics, local closure calls, `__xa_b_` aliases, direct defuns, builtins, or indirect calls.
def xa_cg_call(hname, args, intail, ctx, mod):
    if al_equal(hname, "__xa_par_vec"):
        return xa_cg_vec(args, intail, ctx, mod)
    elif al_equal(hname, "__xa_par_ref"):
        prbi = [2, "rt_b_vec_ref", "rt_clo_vec_ref"]
        return xa_cg_builtin(hname, prbi, args, intail, ctx, xa_cg_arity_guard_bi(hname, prbi, args, xa_cg_cap_guard(hname, ctx, mod)))
    elif (al_equal(hname, "__xa_par_run") or al_equal(hname, "__xa_future")):
        pbi = xa_builtin_info(hname)
        return xa_cg_builtin(hname, pbi, args, intail, ctx, xa_cg_arity_guard_bi(hname, pbi, args, xa_cg_cap_guard(hname, ctx, mod)))
    else:
        lhit = xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))
        if (al_bool((lhit is None)) is None):
            return xa_cg_indirect_call(string_to_symbol(hname), args, intail, ctx, mod)
        elif al_truthy(xa_bi_alias_p(hname)):
            return xa_cg_bi_alias_call(xa_bi_name(hname), args, intail, ctx, mod)
        elif (al_equal(hname, "xa-std-lparen") and (args is None)):
            return xa_cg_charstr(33600, intail, ctx, mod)
        elif (al_equal(hname, "xa-std-rparen") and (args is None)):
            return xa_cg_charstr(33608, intail, ctx, mod)
        elif (al_equal(hname, "__xa_str_range_to_sym") and al_equal(xa_list_len(args), 3)):
            return xa_cg_fixed3("rt_str_range_to_sym", args, intail, ctx, mod)
        elif (al_equal(hname, "__xa_str_range_to_str") and al_equal(xa_list_len(args), 3)):
            return xa_cg_fixed3("rt_str_range_to_str", args, intail, ctx, mod)
        elif (al_equal(hname, "__xa_slice_chk") and al_equal(xa_list_len(args), 3)):
            return xa_cg_fixed3("rt_slice_chk", args, intail, ctx, mod)
        elif (al_equal(hname, "__xa_map_get_str_range") and al_equal(xa_list_len(args), 4)):
            return xa_cg_fixed4("rt_map_get_str_range", args, intail, ctx, mod)
        elif (al_equal(hname, "__xa_str_range_eq") and al_equal(xa_list_len(args), 4)):
            return xa_cg_fixed4("rt_str_range_eq", args, intail, ctx, mod)
        else:
            frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))
            if (not (frec is None)):
                return xa_cg_defun_call(hname, frec, args, intail, ctx, xa_cg_arity_guard_fn(hname, frec, args, mod))
            else:
                binfo = xa_builtin_info(hname)
                if (al_bool((binfo is None)) is None):
                    return xa_cg_builtin(hname, binfo, args, intail, ctx, xa_cg_arity_guard_bi(hname, binfo, args, xa_cg_cap_guard(hname, ctx, mod)))
                else:
                    return xa_cg_indirect_call(string_to_symbol(hname), args, intail, ctx, mod)

# Embedded-stdlib call sites that a user definition would otherwise hijack are spelled __xa_b_<builtin> (see
# xa-prep-std-forms); they always resolve to the real builtin, never to a user function of the same name.
def xa_cg_bi_alias_call(bn, args, intail, ctx, mod):
    binfo = xa_builtin_info(bn)
    if (binfo is None):
        return xa_cg_indirect_call(string_to_symbol(bn), args, intail, ctx, mod)
    else:
        return xa_cg_builtin(bn, binfo, args, intail, ctx, xa_cg_arity_guard_bi(bn, binfo, args, xa_cg_cap_guard(bn, ctx, mod)))

# Load a pre-initialized singleton character string (`xa-std-lparen`/`xa-std-rparen`) from its fixed offset in `xa_bss_base`.
def xa_cg_charstr(bssoff, intail, ctx, mod):
    return cons(
        ctx,
        xa_emit(mod, lea_rip(0, "xa_bss_base"), mov_rm(0, 0, bssoff), xa_finish_tail(intail, ctx))
    )

# Evaluate call arguments left-to-right and spill each result into consecutive stack frame slots.
def xa_cg_eval_args_to_slots(args, curslot, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_cg_expr(head(args), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rr)
        m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(curslot), 0))
        return xa_cg_eval_args_to_slots(tail(args), (curslot + 1), ctx1, m1)

# Evaluate indirect-call arguments left-to-right into descending stack slots matching `rt_call_clo`'s reverse-order argv layout.
def xa_cg_eval_args_rev_slots(args, topslot, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_cg_expr(head(args), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rr)
        m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(topslot), 0))
        return xa_cg_eval_args_rev_slots(tail(args), (topslot - 1), ctx1, m1)

# Map 0-based call argument index (0..5) to the System V x86-64 register id (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`).
def xa_arg_reg(idx: int) -> int:
    if al_equal(idx, 0):
        return 7
    elif al_equal(idx, 1):
        return 6
    elif al_equal(idx, 2):
        return 2
    elif al_equal(idx, 3):
        return 1
    elif al_equal(idx, 4):
        return 8
    else:
        return 9

# Reload the first up to 6 spilled call arguments from stack slots into System V argument registers.
def xa_cg_load_call_regs_from(base, argc, idx, mod):
    if ((idx >= argc) or (idx >= 6)):
        return mod
    else:
        sl = (base + idx)
        reg = xa_arg_reg(idx)
        m1 = xa_emit(mod, mov_rm(reg, 5, xa_slot_off(sl)))
        return xa_cg_load_call_regs_from(base, argc, (idx + 1), m1)

# Copy spilled call arguments beyond index 5 into the thread-local extra-argument buffer at `gs:[512+]`.
def xa_cg_store_extra_args_from(base, argc, idx, mod):
    if (idx >= argc):
        return mod
    else:
        sl = (base + idx)
        xidx = (idx - 6)
        x8 = (xidx * 8)
        xoff = (512 + x8)
        return xa_emit(
            mod,
            mov_rm(0, 5, xa_slot_off(sl)),
            mov_mr(11, xoff, 0),
            xa_cg_store_extra_args_from(base, argc, (idx + 1))
        )

# Stage arguments beyond 6 into the thread-local extra-arg area and record the extra-arg count in `gs:[200]` (max 1030 args).
def xa_cg_setup_extra_args_from(base, argc, mod):
    if (argc <= 6):
        return mod
    else:
        xcnt = (argc - 6)
        if (xcnt > 1024):
            raise RuntimeError("Too many call arguments (max 1030)")
        else:
            return xa_emit(
                mod,
                mov_rgs(11, 0),
                xa_cg_store_extra_args_from(base, argc, 6),
                mov_ri(0, xcnt),
                mov_gsr(200, 0)
            )

# Copy spilled self-TCO argument values from temporary stack slots directly into parameter registers or home slots.
def xa_cg_self_move_direct(locs, base, idx, mod):
    if (locs is None):
        return mod
    else:
        loc = head(locs)
        sl = (base + idx)
        off = xa_slot_off(sl)
        kind = head(loc)
        lidx = nth(1, loc)
        if al_equal(kind, 0):
            return xa_cg_self_move_direct(tail(locs), base, (idx + 1), xa_emit(mod, mov_rm(lidx, 5, off)))
        else:
            return xa_emit(
                mod,
                mov_rm(0, 5, off),
                mov_mr(5, xa_slot_off(lidx), 0),
                xa_cg_self_move_direct(tail(locs), base, (idx + 1))
            )

# Detect self-tail-call arguments that pass an unshadowed immutable parameter back to itself unchanged so no move is needed.
def xa_self_unchanged_p(arg, pname, loc, ctx):
    if (symbolp(arg) is None):
        return None
    elif (al_equal(str(arg), pname) is None):
        return None
    elif (al_bool((xa_avl_get(pname, xa_fnctx_xfcmut(ctx)) is None)) is None):
        return None
    else:
        curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx))
        if (curloc is None):
            return None
        else:
            return (
                al_equal(head(curloc), head(loc)) and
                (al_equal(nth(1, curloc), nth(1, loc)) and al_equal(nth(2, curloc), nth(2, loc)))
            )

# Filter self-tail-call arguments down to `(arg pname loc)` triples whose parameter value actually changes on the recursive step.
def xa_self_collect_changed(args, pnames, parlocs, ctx, acc):
    if (args is None):
        return reverse(acc)
    else:
        arg = head(args)
        pname = head(pnames)
        loc = head(parlocs)
        if al_truthy(xa_self_unchanged_p(arg, pname, loc, ctx)):
            return xa_self_collect_changed(tail(args), tail(pnames), tail(parlocs), ctx, acc)
        else:
            item = [arg, pname, loc]
            return xa_self_collect_changed(tail(args), tail(pnames), tail(parlocs), ctx, cons(item, acc))

# Emit a parameter store instruction into the module's cold code buffer (used by FBIP slow-path fallback).
def xa_emit_store_loc_cold(loc, reg, mod):
    kind = head(loc)
    idx = nth(1, loc)
    if al_equal(kind, 0):
        return xa_cmod_emit_cold([1, idx, reg], mod)
    elif al_equal(kind, 2):
        raise RuntimeError("Compiler error: unboxed closure slot store")
    else:
        return xa_cmod_emit_cold([3, 5, xa_slot_off(idx), reg], mod)

# Recognize an unshadowed `(cdr p)` expression targeting the same parameter `p` for FBIP cons-cell reuse.
def xa_fbip_cdr_self_p(expr, pname, ctx, mod):
    if (pairp(expr) and
        symbolp(head(expr)) and
        al_equal(str(head(expr)), "cdr") and
        al_equal(xa_list_len(tail(expr)), 1)):
        sym_2 = nth(1, expr)
        if (symbolp(sym_2) and al_equal(str(sym_2), pname)):
            return xa_unshadowed_builtin_p("cdr", ctx, mod)
        else:
            return None
    else:
        return None

# Match `-O2` linear-parameter self-TCO updates of the form `(cons newcar (cdr p))` eligible for in-place cons-car overwrite.
def xa_fbip_cons_cdr_match(arg, pname, loc, ctx, mod):
    if ((xa_cmod_o2_p(mod) is None) or (not al_equal(xa_cg_arena_depth(ctx), 0))):
        return None
    elif al_truthy(xa_fnctx_xfcleaf(ctx)):
        return None
    elif (xa_o2_param_linear_p(xa_fnctx_xfcfn(ctx), pname, mod) is None):
        return None
    elif ((pairp(arg) and symbolp(head(arg))) is None):
        return None
    elif ((al_equal(str(head(arg)), "cons") and al_equal(xa_list_len(tail(arg)), 2)) is None):
        return None
    elif ((not (xa_lex_lookup("cons", xa_fnctx_xfcenv(ctx)) is None)) or
        (not (xa_lex_lookup("cdr", xa_fnctx_xfcenv(ctx)) is None)) or
        (not (xa_lex_lookup(xa_fnctx_xfcfn(ctx), xa_fnctx_xfcenv(ctx)) is None))):
        return None
    elif (xa_unshadowed_builtin_p("cons", ctx, mod) is None):
        return None
    elif (xa_fbip_cdr_self_p(nth(2, arg), pname, ctx, mod) is None):
        return None
    elif (al_equal(xa_env_count_name(pname, xa_fnctx_xfcenv(ctx), 0), 1) is None):
        return None
    elif (al_bool((xa_avl_get(pname, xa_fnctx_xfcmut(ctx)) is None)) is None):
        return None
    else:
        curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx))
        if (curloc is None):
            return None
        else:
            return (
                al_equal(head(curloc), head(loc)) and
                (al_equal(nth(1, curloc), nth(1, loc)) and al_equal(nth(2, curloc), nth(2, loc)))
            )

# Emit in-place FBIP cons-car update on young pairs ([TLS[16], TLS[24]) above the arena mark) with a cold-path
# write-barrier (`rt_rem_slot`) and `nil`-allocation fallback.
def xa_cg_self_store_fbip(newcar, loc, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_cg_expr(newcar, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rr)
    lp1 = xa_cmod_label(".Lfbo", tail(rr))
    lold = head(lp1)
    lp2 = xa_cmod_label(".Lfbn", tail(lp1))
    lnil = head(lp2)
    lp3 = xa_cmod_label(".Lfbd", tail(lp2))
    ldone = head(lp3)
    return cons(
        ctx1,
        xa_emit(
            tail(lp3),
            xa_emit_load_loc(loc, 9),
            mov_rgs(10, 16),
            cmp_rr(9, 10),
            jcc("b", lold),
            mov_rgs(10, 24),
            cmp_rr(9, 10),
            jcc("ae", lold),
            mov_rgs(10, 65488),
            cmp_rr(9, 10),
            jcc("b", lold),
            mov_mr(9, 7, 0),
            label(ldone),
            xa_cmod_emit_cold([0, lold]),
            xa_cmod_emit_cold([10, 9, 7]),
            xa_cmod_emit_cold([5, "e", lnil]),
            xa_cmod_emit_cold([14, 7, 9, 7]),
            xa_cmod_emit_cold([1, 6, 0]),
            xa_cmod_emit_cold([9, "rt_rem_slot"]),
            xa_cmod_emit_cold([7, ldone]),
            xa_cmod_emit_cold([0, lnil]),
            xa_cmod_emit_cold([1, 7, 0]),
            xa_cmod_emit_cold([4, 6, 7]),
            xa_cmod_emit_cold([9, "rt_b_cons"]),
            xa_emit_store_loc_cold(loc, 0),
            xa_cmod_emit_cold([7, ldone])
        )
    )

# Map a statically typed vector/struct parameter to its in-place FBIP vector-update runtime label for polymorphic `put`.
def xa_o2_vlin_put_rtlbl(v, ctx, mod):
    vt = xa_expr_type(v, ctx, mod)
    if al_equal(vt, "i64-vec"):
        return "rt_fbip_i64_vec_set"
    elif al_equal(vt, "f64-vec"):
        return "rt_fbip_f64_vec_set"
    elif al_equal(vt, "f32-vec"):
        return "rt_fbip_f32_vec_set"
    elif al_equal(vt, "i32-vec"):
        return "rt_fbip_i32_vec_set"
    elif al_equal(vt, "u8-vec"):
        return "rt_fbip_u8_vec_set"
    elif (al_equal(vt, "vec") or al_truthy(xa_boxed_vec_type_p(vt, mod))):
        return "rt_fbip_vec_set"
    else:
        return None

# Match `-O2` linear vector parameter updates (`vec-set`, typed `*-vec-set`, `f64-vec-axpy`, `put`) in self-TCO position.
def xa_o2_vlin_match(arg, pname, loc, ctx, mod):
    if ((xa_cmod_o2_p(mod) is None) or (not al_equal(xa_cg_arena_depth(ctx), 0))):
        return None
    elif al_truthy(xa_fnctx_xfcleaf(ctx)):
        return None
    elif (xa_o2_param_vlin_p(xa_fnctx_xfcfn(ctx), pname, mod) is None):
        return None
    elif ((pairp(arg) and symbolp(head(arg))) is None):
        return None
    elif (al_bool((xa_avl_get(pname, xa_fnctx_xfcmut(ctx)) is None)) is None):
        return None
    else:
        curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx))
        if ((curloc is None) or (not al_truthy(xa_loc_eq_p(curloc, loc)))):
            return None
        else:
            op = str(head(arg))
            args = tail(arg)
            if ((not al_equal(xa_list_len(args), 3)) or (xa_unshadowed_builtin_p(op, ctx, mod) is None)):
                return None
            elif al_equal(op, "f64-vec-axpy"):
                if al_truthy(xa_o2_is_var_p(nth(2, args), pname)):
                    return cons("rt_fbip_f64_vec_axpy", args)
                else:
                    return None
            elif (not al_truthy(xa_o2_is_var_p(head(args), pname))):
                return None
            elif al_equal(op, "i64-vec-set"):
                return cons("rt_fbip_i64_vec_set", args)
            elif al_equal(op, "vec-set"):
                return cons("rt_fbip_vec_set", args)
            elif al_equal(op, "f64-vec-set"):
                return cons("rt_fbip_f64_vec_set", args)
            elif al_equal(op, "f32-vec-set"):
                return cons("rt_fbip_f32_vec_set", args)
            elif al_equal(op, "i32-vec-set"):
                return cons("rt_fbip_i32_vec_set", args)
            elif al_equal(op, "u8-vec-set"):
                return cons("rt_fbip_u8_vec_set", args)
            elif al_equal(op, "put"):
                rlbl = xa_o2_vlin_put_rtlbl(head(args), ctx, mod)
                if (rlbl is None):
                    return None
                else:
                    return cons(rlbl, args)
            else:
                return None

# Match `-O2` linear map parameter updates (`map-put`, `put`) in self-TCO position for in-place `rt_fbip_map_put`.
def xa_o2_mlin_match(arg, pname, loc, ctx, mod):
    if ((xa_cmod_o2_p(mod) is None) or (not al_equal(xa_cg_arena_depth(ctx), 0))):
        return None
    elif al_truthy(xa_fnctx_xfcleaf(ctx)):
        return None
    elif (xa_o2_param_mlin_p(xa_fnctx_xfcfn(ctx), pname, mod) is None):
        return None
    elif ((pairp(arg) and symbolp(head(arg))) is None):
        return None
    elif (al_bool((xa_avl_get(pname, xa_fnctx_xfcmut(ctx)) is None)) is None):
        return None
    else:
        curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx))
        if ((curloc is None) or (not al_truthy(xa_loc_eq_p(curloc, loc)))):
            return None
        else:
            op = str(head(arg))
            args = tail(arg)
            if ((not al_equal(xa_list_len(args), 3)) or (xa_unshadowed_builtin_p(op, ctx, mod) is None)):
                return None
            elif ((al_equal(op, "map-put") or al_equal(op, "put")) and
                al_truthy(xa_o2_is_var_p(head(args), pname))):
                return cons("rt_fbip_map_put", args)
            else:
                return None

# Attempt either vector-linear or map-linear FBIP matching on a self-TCO argument update.
def xa_o2_lin_match_any(arg, pname, loc, ctx, mod):
    vm = xa_o2_vlin_match(arg, pname, loc, ctx, mod)
    if (vm is None):
        return xa_o2_mlin_match(arg, pname, loc, ctx, mod)
    else:
        return vm

# Emit an in-place FBIP 3-argument runtime call and store its returned container handle back into the parameter home.
def xa_cg_self_store_vlin(vmatch, loc, ctx, mod):
    rr = xa_cg_fixed3(head(vmatch), tail(vmatch), None, ctx, mod)
    return cons(head(rr), xa_emit_store_loc(loc, 0, tail(rr)))

# Emit one self-TCO parameter update, selecting cons FBIP, vector/map linear FBIP, or general expression evaluation.
# The written register leaves `:freeregs` (see `xa-self-claim-param-reg`) before any later update is generated.
def xa_cg_self_store_param(arg, pname, loc, ctx, mod):
    return xa_self_claim_param_reg(loc, (
        xa_cg_self_store_fbip(nth(1, arg), loc, ctx, mod)
        if al_truthy(xa_fbip_cons_cdr_match(arg, pname, loc, ctx, mod))
        else (
            lambda vm:
                (
                    xa_cg_self_store_expr(arg, loc, ctx, mod)
                    if (vm is None)
                    else xa_cg_self_store_vlin(vm, loc, ctx, mod)
                )
        )(xa_o2_lin_match_any(arg, pname, loc, ctx, mod))
    ))

# A tail `let*` may hand a dead parameter's home register back to `:freeregs`; once a self-TCO update has written
# the new value there, drop and reserve it so an inlined callee or scratch binding in a later update cannot clobber it.
def xa_self_claim_param_reg(loc, r):
    if al_equal(head(loc), 0):
        reg = nth(1, loc)
        c = head(r)
        if al_truthy(xa_int_in_list_p(reg, xa_fnctx_xfcfreeregs(c))):
            return cons(
                xa_ctx_reserve_reg(xa_ctx_with_freeregs(c, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(c), reg, None)), reg),
                tail(r)
            )
        else:
            return r
    else:
        return r

# Evaluate a self-TCO argument and write it into the parameter's register or stack slot, using atomic direct load when possible.
def xa_cg_self_store_expr(arg, loc, ctx, mod):
    kind = head(loc)
    lidx = nth(1, loc)
    if (al_equal(kind, 0) and al_truthy(xa_atom_p(arg))):
        return cons(ctx, xa_emit_atom_into(arg, lidx, ctx, mod))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rr)
        m1 = xa_emit_store_loc(loc, 0, tail(rr))
        return cons(ctx1, m1)

# Check whether any parameter of the current function lives unboxed in an XMM register (location kind 3).
def xa_parlocs_has_kind3_p(parlocs):
    if (parlocs is None):
        return None
    elif al_equal(head(head(parlocs)), 3):
        return True
    else:
        return xa_parlocs_has_kind3_p(tail(parlocs))

# Partition changed self-TCO parameter updates into unboxed XMM (`kind 3`) updates and GPR/slot updates.
def xa_self_split_k3(chg, k3acc, gpracc):
    if (chg is None):
        return cons(reverse(k3acc), reverse(gpracc))
    else:
        it = head(chg)
        if al_equal(head(nth(2, it)), 3):
            return xa_self_split_k3(tail(chg), cons(it, k3acc), gpracc)
        else:
            return xa_self_split_k3(tail(chg), k3acc, cons(it, gpracc))

# Verify all changed XMM f64 self-TCO arguments can be evaluated directly into scratch XMM registers without boxing.
def xa_self_k3_all_unboxable_p(k3s, idx, ctx, mod):
    if (k3s is None):
        return True
    elif al_truthy(xa_f64_unboxable_p(head(head(k3s)), ctx, mod, idx)):
        return xa_self_k3_all_unboxable_p(tail(k3s), (idx + 1), ctx, mod)
    else:
        return None

# Evaluate unboxed f64 self-TCO arguments sequentially into scratch registers `xmm0..xmmN`.
def xa_cg_self_k3_eval_xmm(k3s, idx, ctx, mod):
    if (k3s is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(head(head(k3s)), idx, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_self_k3_eval_xmm(tail(k3s), (idx + 1), ctx1, tail(r1))

# Move evaluated scratch XMM values into their final unboxed parameter XMM home registers.
def xa_cg_self_k3_copy_xmm(k3s, idx, mod):
    if (k3s is None):
        return mod
    else:
        txmm = nth(1, nth(2, head(k3s)))
        m1 = (mod if al_equal(txmm, idx) else xa_emit(mod, movsd_xx(txmm, idx)))
        return xa_cg_self_k3_copy_xmm(tail(k3s), (idx + 1), m1)

# Identify typed parameters in a self-TCO step whose new argument is not statically proven to match the declared parameter type.
def xa_self_collect_guards(args, pnames, parlocs, ptypes, ctx, mod, acc):
    if (args is None):
        return reverse(acc)
    else:
        arg = head(args)
        pname = head(pnames)
        loc = head(parlocs)
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
            return xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc)
        elif (al_truthy(xa_self_unchanged_p(arg, pname, loc, ctx)) and
            (xa_avl_get(pname, xa_fnctx_xfcmut(ctx)) is None)):
            return xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc)
        elif al_equal(xa_expr_type(arg, ctx, mod), pt):
            return xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc)
        else:
            return xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, cons(cons(pt, loc), acc))

# Emit a runtime parameter type guard on a register or stack-slot parameter before jumping back to the self-TCO loop header.
def xa_cg_emit_self_loc_guard(pt, loc, mod):
    kind = head(loc)
    lidx = nth(1, loc)
    if al_equal(kind, 0):
        return xa_cg_emit_type_guard(pt, lidx, 0, 7, None, mod)
    elif al_equal(kind, 1):
        m1 = xa_emit(mod, mov_rm(0, 5, xa_slot_off(lidx)))
        return xa_cg_emit_type_guard(pt, 0, 7, 6, None, m1)
    else:
        return mod

# Emit all required parameter type guards for changed self-TCO arguments.
def xa_cg_emit_self_guards(guards, mod):
    if (guards is None):
        return mod
    else:
        g = head(guards)
        return xa_cg_emit_self_guards(tail(guards), xa_cg_emit_self_loc_guard(head(g), tail(g), mod))

# Pop leaf-function self-TCO arguments off the stack, unboxing and type-checking kind-3 XMM f64 parameters.
def xa_cg_self_pop_k3_or_gpr(revlocs, mod):
    if (revlocs is None):
        return mod
    else:
        loc = head(revlocs)
        kind = head(loc)
        lidx = nth(1, loc)
        if al_equal(kind, 3):
            m1 = xa_emit(mod, pop(0))
            m1g = xa_cg_emit_type_guard("f64", 0, 7, 6, None, m1)
            return xa_cg_self_pop_k3_or_gpr(tail(revlocs), xa_emit(m1g, movsd_xm(lidx, 0, 3)))
        else:
            return xa_cg_self_pop_k3_or_gpr(tail(revlocs), xa_emit(mod, pop(lidx)))

# Reload spilled non-leaf self-TCO arguments into XMM (with f64 guard/unbox), GPR, or stack-slot parameter homes.
def xa_cg_self_move_k3_or_gpr(locs, base, idx, mod):
    if (locs is None):
        return mod
    else:
        loc = head(locs)
        sl = (base + idx)
        off = xa_slot_off(sl)
        kind = head(loc)
        lidx = nth(1, loc)
        if al_equal(kind, 3):
            return xa_emit(
                mod,
                mov_rm(0, 5, off),
                xa_cg_emit_type_guard("f64", 0, 7, 6, None),
                movsd_xm(lidx, 0, 3),
                xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1))
            )
        elif al_equal(kind, 0):
            return xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1), xa_emit(mod, mov_rm(lidx, 5, off)))
        else:
            return xa_emit(
                mod,
                mov_rm(0, 5, off),
                mov_mr(5, xa_slot_off(lidx), 0),
                xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1))
            )

# General spill-and-reload fallback for self-TCO functions that have unboxed XMM parameters when direct XMM evaluation cannot apply.
def xa_cg_self_tco_k3_fallback(chg, guards, ctx, mod):
    cargs = xa_self_extract_args(chg, None)
    clocs = xa_self_extract_locs(chg, None)
    if al_truthy(xa_fnctx_xfcleaf(ctx)):
        ev = xa_cg_self_push_args(cargs, ctx, mod)
        m1 = xa_cg_self_pop_k3_or_gpr(reverse(clocs), tail(ev))
        m2 = xa_cg_emit_self_guards(guards, m1)
        return cons(head(ev), xa_emit(m2, jmp(xa_fnctx_xfcbodylbl(head(ev)))))
    else:
        cnt = xa_list_len(chg)
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(cnt, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        ev = (
            xa_cg_self_eval_chg_to_slots(chg, base, xa_fnctx_xfcslot(ctx1), ctx1, mod)
            if (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(xa_self_has_vlin_or_mlin_p(chg, ctx1, mod)))
            else xa_cg_eval_args_to_slots(cargs, base, ctx1, mod)
        )
        ctx2 = xa_ctx_restore_car(saved, ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_self_move_k3_or_gpr(clocs, base, 0, __th_2)
        __th_4 = xa_cg_emit_self_guards(guards, __th_3)
        __th_5 = xa_cmod_emit([7, xa_fnctx_xfcbodylbl(ctx2)], __th_4)
        return cons(ctx2, __th_5)

# Compile self-TCO jumps for functions with unboxed XMM f64 parameters, avoiding heap boxing when GPR updates are call-free.
def xa_cg_self_tco_k3(chg, guards, ctx, mod):
    sp = xa_self_split_k3(chg, None, None)
    k3s = head(sp)
    gprs = tail(sp)
    if (k3s is None):
        r1 = xa_cg_self_tco_gpr_body(gprs, ctx, mod)
        m1 = xa_cg_emit_self_guards(guards, tail(r1))
        return cons(head(r1), xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(head(r1)))))
    elif ((xa_list_len(k3s) <= 4) and
        al_truthy(xa_self_k3_all_unboxable_p(k3s, 0, ctx, mod)) and
        al_truthy(xa_o2_callfree_exprs_p(xa_self_extract_args(gprs, None), ctx, mod))):
        ek = xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod)
        rg = (ek if (gprs is None) else xa_cg_self_tco_gpr_body(gprs, head(ek), tail(ek)))
        m1 = xa_cg_self_k3_copy_xmm(k3s, 0, tail(rg))
        m2 = xa_cg_emit_self_guards(guards, m1)
        return cons(head(rg), xa_emit(m2, jmp(xa_fnctx_xfcbodylbl(head(rg)))))
    else:
        return xa_cg_self_tco_k3_fallback(chg, guards, ctx, mod)

# Dispatch changed GPR/slot self-TCO parameter updates to the 1-arg, 2-arg conflict-aware, or multi-arg peeling emitters.
def xa_cg_self_tco_gpr_body(chg, ctx, mod):
    nchg = xa_list_len(chg)
    if al_equal(nchg, 1):
        return xa_cg_self_tco1_body(head(chg), ctx, mod)
    elif al_equal(nchg, 2):
        return xa_cg_self_tco2_body(head(chg), nth(1, chg), ctx, mod)
    else:
        return xa_cg_self_tco_multi_body(chg, ctx, mod)

# Compile a self-recursive tail call into an in-place parameter update and jump to the loop body label with required type guards.
def xa_cg_self_tco_smart(args, ctx, mod):
    chg = xa_self_collect_changed(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None)
    if (chg is None):
        return cons(ctx, xa_emit(mod, jmp(xa_fnctx_xfcbodylbl(ctx))))
    else:
        ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(ctx), mod)
        guards = (
            None
            if (ptypes is None)
            else xa_self_collect_guards(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ptypes, ctx, mod, None)
        )
        if al_truthy(xa_parlocs_has_kind3_p(xa_fnctx_xfcparlocs(ctx))):
            return xa_cg_self_tco_k3(chg, guards, ctx, mod)
        else:
            r1 = xa_cg_self_tco_gpr_body(chg, ctx, mod)
            m1 = xa_cg_emit_self_guards(guards, tail(r1))
            return cons(head(r1), xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(head(r1)))))

# Emit a single changed parameter update for self-TCO.
def xa_cg_self_tco1_body(c1, ctx, mod):
    return xa_cg_self_store_param(head(c1), nth(1, c1), nth(2, c1), ctx, mod)

# Collect all currently visible lexical variable names aliased to a given register or stack slot location.
def xa_env_vars_at_loc(env, kind, lidx, seen, acc):
    if (env is None):
        return acc
    else:
        ent = head(env)
        vname = head(ent)
        if ((stringp(vname) is None) or (al_bool((xa_avl_get(vname, seen) is None)) is None)):
            return xa_env_vars_at_loc(tail(env), kind, lidx, seen, acc)
        else:
            nseen = xa_avl_put(vname, True, seen)
            vloc = tail(ent)
            if (al_equal(head(vloc), kind) and al_equal(nth(1, vloc), lidx)):
                return xa_env_vars_at_loc(tail(env), kind, lidx, nseen, cons(vname, acc))
            else:
                return xa_env_vars_at_loc(tail(env), kind, lidx, nseen, acc)

# Check whether an expression references any variable name from a given list.
def xa_expr_uses_any_var_p(expr, vnames):
    if (vnames is None):
        return None
    elif al_truthy(xa_expr_uses_var_p(expr, head(vnames))):
        return True
    else:
        return xa_expr_uses_any_var_p(expr, tail(vnames))

# Determine whether evaluating an expression reads the parameter or any lexical alias sharing its target location.
def xa_expr_conflicts_loc_p(expr, pname, loc, ctx):
    aliases = xa_env_vars_at_loc(xa_fnctx_xfcenv(ctx), head(loc), nth(1, loc), None, None)
    return xa_expr_uses_any_var_p(expr, cons(pname, aliases))

# Emit two changed self-TCO updates without spilling whenever one order avoids location clobbering (reordering pure expressions).
def xa_cg_self_tco2_body(c1, c2, ctx, mod):
    a1 = head(c1)
    p1 = nth(1, c1)
    l1 = nth(2, c1)
    a2 = head(c2)
    p2 = nth(1, c2)
    l2 = nth(2, c2)
    if (xa_expr_conflicts_loc_p(a2, p1, l1, ctx) is None):
        return xa_cg_self_tco2_seq_body(a1, p1, l1, a2, p2, l2, ctx, mod)
    elif ((xa_expr_conflicts_loc_p(a1, p2, l2, ctx) is None) and
        al_truthy(xa_pure_expr_p(a1, ctx, mod)) and
        al_truthy(xa_pure_expr_p(a2, ctx, mod))):
        return xa_cg_self_tco2_seq_body(a2, p2, l2, a1, p1, l1, ctx, mod)
    else:
        return xa_cg_self_tco_spill_body([c1, c2], ctx, mod)

# Emit two non-conflicting self-TCO parameter updates directly in sequence.
def xa_cg_self_tco2_seq_body(e1, p1, l1, e2, p2, l2, ctx, mod):
    r1 = xa_cg_self_store_param(e1, p1, l1, ctx, mod)
    return xa_cg_self_store_param(e2, p2, l2, head(r1), tail(r1))

# Project the argument expressions out of a list of changed self-TCO `(arg pname loc)` items.
def xa_self_extract_args(chg, acc):
    if (chg is None):
        return reverse(acc)
    else:
        return xa_self_extract_args(tail(chg), cons(head(head(chg)), acc))

# Project the destination locations out of a list of changed self-TCO `(arg pname loc)` items.
def xa_self_extract_locs(chg, acc):
    if (chg is None):
        return reverse(acc)
    else:
        return xa_self_extract_locs(tail(chg), cons(nth(2, head(chg)), acc))

# Check whether any remaining self-TCO update expression depends on a location about to be overwritten.
def xa_self_items_conflict_loc_p(items, pname, loc, ctx):
    if (items is None):
        return None
    elif al_truthy(xa_expr_conflicts_loc_p(head(head(items)), pname, loc, ctx)):
        return True
    else:
        return xa_self_items_conflict_loc_p(tail(items), pname, loc, ctx)

# Pick a conflict-free self-TCO parameter update that can be written directly in place (only reordering pure expressions).
def xa_self_pick_peel(rem, prev, ctx, mod):
    if (rem is None):
        return None
    else:
        it = head(rem)
        tail_2 = tail(rem)
        arg = head(it)
        pname = nth(1, it)
        loc = nth(2, it)
        if (prev is None):
            if (xa_self_items_conflict_loc_p(tail_2, pname, loc, ctx) is None):
                return cons(it, tail_2)
            elif al_truthy(xa_pure_expr_p(arg, ctx, mod)):
                return xa_self_pick_peel(tail_2, cons(it, prev), ctx, mod)
            else:
                return None
        elif (xa_pure_expr_p(arg, ctx, mod) is None):
            return None
        elif ((xa_self_items_conflict_loc_p(prev, pname, loc, ctx) is None) and
            (xa_self_items_conflict_loc_p(tail_2, pname, loc, ctx) is None)):
            return cons(it, xa_rev_prepend(prev, tail_2))
        else:
            return xa_self_pick_peel(tail_2, cons(it, prev), ctx, mod)

# Repeatedly peel conflict-free self-TCO updates in place and spill only the remaining cyclic/conflicting subset.
def xa_cg_self_tco_multi_body(chg, ctx, mod):
    if (chg is None):
        return cons(ctx, mod)
    elif (tail(chg) is None):
        return xa_cg_self_tco1_body(head(chg), ctx, mod)
    else:
        pick = xa_self_pick_peel(chg, None, ctx, mod)
        if (pick is None):
            return xa_cg_self_tco_spill_body(chg, ctx, mod)
        else:
            it = head(pick)
            nrem = tail(pick)
            r1 = xa_cg_self_store_param(head(it), nth(1, it), nth(2, it), ctx, mod)
            return xa_cg_self_tco_multi_body(nrem, head(r1), tail(r1))

# Evaluate leaf-function self-TCO arguments and push them onto the hardware stack to resolve cycles without frame slots.
def xa_cg_self_push_args(cargs, ctx, mod):
    if (cargs is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_cg_expr(head(cargs), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rr)
        m1 = xa_emit(tail(rr), push(0))
        return xa_cg_self_push_args(tail(cargs), ctx1, m1)

# Pop pushed leaf-function self-TCO values in reverse order into their destination parameter registers.
def xa_cg_self_pop_locs(revlocs, mod):
    if (revlocs is None):
        return mod
    else:
        loc = head(revlocs)
        lidx = nth(1, loc)
        return xa_cg_self_pop_locs(tail(revlocs), xa_emit(mod, pop(lidx)))

# Check whether every expression in a list has the exact static type `ty`.
def xa_o2_all_type_p(args, ty, ctx, mod):
    if (args is None):
        return True
    elif al_equal(xa_expr_type(head(args), ctx, mod), ty):
        return xa_o2_all_type_p(tail(args), ty, ctx, mod)
    else:
        return None

# Check whether a static type supports `len` without throwing a runtime type error.
def xa_o2_len_safe_type_p(ty, mod):
    if (stringp(ty) is None):
        return None
    elif (al_equal(ty, "str") or
        al_equal(ty, "vec") or
        al_equal(ty, "map") or
        al_equal(ty, "i64-vec") or
        al_equal(ty, "f64-vec") or
        al_equal(ty, "slice") or
        al_equal(ty, "f32-vec") or
        al_equal(ty, "i32-vec") or
        al_equal(ty, "u8-vec")):
        return True
    else:
        return al_or(xa_adt_type_p(ty, mod), lambda: numberp(xa_typ_struct_nf(ty, mod)))

# Recognize fixnum arithmetic/bitwise/comparison builtins that cannot throw once operands are proven fixnums.
def xa_o2_spill_fx_op_p(hname, argc):
    if (al_equal(hname, "fx-") and (al_equal(argc, 1) or al_equal(argc, 2))):
        return True
    elif (not al_equal(argc, 2)):
        return None
    else:
        return (
            al_equal(hname, "fx+") or
            (
                al_equal(hname, "fx*") or
                (
                    al_equal(hname, "fxand") or
                    (
                        al_equal(hname, "fxor") or
                        (
                            al_equal(hname, "fxxor") or
                            (
                                al_equal(hname, "fxshl") or
                                (
                                    al_equal(hname, "fxshr") or
                                    (
                                        al_equal(hname, "fx<") or
                                        (
                                            al_equal(hname, "fx>") or
                                            (al_equal(hname, "fx<=") or (al_equal(hname, "fx>=") or al_equal(hname, "fx=")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Recognize generic numeric builtins that are total/error-free once operands are proven fixnums or f64s.
def xa_o2_spill_num_op_p(hname, argc):
    if (al_equal(hname, "-") and (al_equal(argc, 1) or al_equal(argc, 2))):
        return True
    elif (not al_equal(argc, 2)):
        return None
    else:
        return (
            al_equal(hname, "+") or
            (
                al_equal(hname, "*") or
                (
                    al_equal(hname, "<") or
                    (
                        al_equal(hname, ">") or
                        (al_equal(hname, "<=") or (al_equal(hname, ">=") or al_equal(hname, "=")))
                    )
                )
            )
        )

# Recognize `f64` arithmetic and comparison builtins that are total once operands are proven `f64`.
def xa_o2_spill_f64_op_p(hname, argc):
    if (not al_equal(argc, 2)):
        return None
    else:
        return (
            al_equal(hname, "f64+") or
            (
                al_equal(hname, "f64-") or
                (
                    al_equal(hname, "f64*") or
                    (
                        al_equal(hname, "f64<") or
                        (
                            al_equal(hname, "f64>") or
                            (al_equal(hname, "f64<=") or (al_equal(hname, "f64>=") or al_equal(hname, "f64=")))
                        )
                    )
                )
            )
        )

# Recognize pure, total type-predicate and equality builtins safe to reorder across FBIP spills.
def xa_o2_spill_pred_op_p(hname, argc):
    if (al_equal(argc, 2) and (al_equal(hname, "eq") or al_equal(hname, "equal"))):
        return True
    elif (not al_equal(argc, 1)):
        return None
    else:
        return (
            al_equal(hname, "not") or
            (
                al_equal(hname, "null") or
                (
                    al_equal(hname, "pairp") or
                    (
                        al_equal(hname, "numberp") or
                        (
                            al_equal(hname, "stringp") or
                            (
                                al_equal(hname, "symbolp") or
                                (
                                    al_equal(hname, "vecp") or
                                    (
                                        al_equal(hname, "mapp") or
                                        (
                                            al_equal(hname, "f64p") or
                                            (
                                                al_equal(hname, "i64-vecp") or
                                                (
                                                    al_equal(hname, "f64-vecp") or
                                                    (
                                                        al_equal(hname, "f32-vecp") or
                                                        (
                                                            al_equal(hname, "i32-vecp") or
                                                            (
                                                                al_equal(hname, "u8-vecp") or
                                                                (al_equal(hname, "functionp") or (al_equal(hname, "pidp") or al_equal(hname, "slicep")))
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

# Verify a builtin call is pure and cannot raise a runtime error under the current inferred operand types.
def xa_o2_spill_safe_op_p(hname, args, argc, ctx, mod):
    if al_truthy(xa_o2_spill_pred_op_p(hname, argc)):
        return True
    elif al_truthy(xa_o2_spill_fx_op_p(hname, argc)):
        return xa_o2_all_type_p(args, 1, ctx, mod)
    elif al_truthy(xa_o2_spill_num_op_p(hname, argc)):
        if al_truthy(xa_o2_all_type_p(args, 1, ctx, mod)):
            return True
        elif (al_equal(argc, 2) and
            (al_equal(hname, "+") or
                al_equal(hname, "-") or
                al_equal(hname, "*") or
                al_equal(hname, "<") or
                al_equal(hname, ">") or
                al_equal(hname, "="))):
            return xa_o2_all_type_p(args, "f64", ctx, mod)
        else:
            return None
    elif al_truthy(xa_o2_spill_f64_op_p(hname, argc)):
        return xa_o2_all_type_p(args, "f64", ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "len")):
        return xa_o2_len_safe_type_p(xa_expr_type(head(args), ctx, mod), mod)
    elif (al_equal(argc, 1) and al_equal(hname, "string-length")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "str")
    elif (al_equal(argc, 1) and al_equal(hname, "vec-len")):
        ty = xa_expr_type(head(args), ctx, mod)
        return (
            True
            if al_equal(ty, "vec")
            else al_or(xa_adt_type_p(ty, mod), lambda: (stringp(ty) and numberp(xa_typ_struct_nf(ty, mod))))
        )
    elif (al_equal(argc, 1) and al_equal(hname, "i64-vec-len")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "i64-vec")
    elif (al_equal(argc, 1) and al_equal(hname, "f64-vec-len")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "f64-vec")
    elif (al_equal(argc, 1) and al_equal(hname, "f32-vec-len")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "f32-vec")
    elif (al_equal(argc, 1) and al_equal(hname, "i32-vec-len")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "i32-vec")
    elif (al_equal(argc, 1) and al_equal(hname, "u8-vec-len")):
        return al_equal(xa_expr_type(head(args), ctx, mod), "u8-vec")
    else:
        return None

# Worklist verifier proving expressions are side-effect-free and error-free so reordering around linear FBIP updates is sound.
def xa_o2_spill_safe_loop(stk, mod):
    if (stk is None):
        return True
    else:
        item = head(stk)
        rem = tail(stk)
        expr = head(item)
        ctx = tail(item)
        if ((expr is None) or numberp(expr) or stringp(expr)):
            return xa_o2_spill_safe_loop(rem, mod)
        elif symbolp(expr):
            sn = str(expr)
            if (al_equal(sn, "t") or (al_bool((xa_lex_lookup(sn, xa_fnctx_xfcenv(ctx)) is None)) is None)):
                return xa_o2_spill_safe_loop(rem, mod)
            else:
                return None
        elif (pairp(expr) is None):
            return None
        else:
            hd = head(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hname = str(hd)
                args = tail(expr)
                if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
                    return xa_o2_spill_safe_loop(rem, mod)
                elif al_equal(hname, "__xa_uniq"):
                    return xa_o2_spill_safe_loop((cons(cons(nth(1, args), ctx), rem) if pairp(tail(args)) else rem), mod)
                elif (al_equal(hname, "and") or al_equal(hname, "or") or al_equal(hname, "progn")):
                    return xa_o2_spill_safe_loop(xa_o2_cf_push_list(args, ctx, rem), mod)
                elif al_equal(hname, "if"):
                    argc = xa_list_len(args)
                    if ((argc < 2) or (argc > 3)):
                        return None
                    else:
                        ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod)
                        wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem))
                        wl2 = (cons(cons(nth(2, args), ctx), wl1) if al_equal(argc, 3) else wl1)
                        return xa_o2_spill_safe_loop(wl2, mod)
                elif al_equal(hname, "let"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        pr = xa_o2_cf_push_bnds(head(args), ctx, rem)
                        if (pr is None):
                            return None
                        else:
                            ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod)
                            return xa_o2_spill_safe_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod)
                elif al_equal(hname, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        pr = xa_o2_cf_letstar_step(head(args), ctx, mod, rem)
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_spill_safe_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod)
                elif (al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod)) and
                    al_truthy(xa_o2_spill_safe_op_p(hname, args, xa_list_len(args), ctx, mod))):
                    return xa_o2_spill_safe_loop(xa_o2_cf_push_list(args, ctx, rem), mod)
                else:
                    return None

# Check that every expression in a list is pure and error-free for safe self-TCO spill reordering.
def xa_o2_spill_safe_exprs_p(exprs, ctx, mod):
    return xa_o2_spill_safe_loop(xa_o2_cf_push_list(exprs, ctx, None), mod)

# Check that a single expression is pure and error-free for safe reordering.
def xa_o2_spill_safe_expr_p(expr, ctx, mod):
    return xa_o2_spill_safe_loop([cons(expr, ctx)], mod)

# Alias for `xa-o2-spill-safe-exprs-p` proving total purity across a list of expressions.
def xa_o2_truly_pure_exprs_p(exprs, ctx, mod):
    return xa_o2_spill_safe_exprs_p(exprs, ctx, mod)

# Alias for `xa-o2-spill-safe-expr-p` proving total purity for a single expression.
def xa_o2_truly_pure_expr_p(expr, ctx, mod):
    return xa_o2_spill_safe_expr_p(expr, ctx, mod)

# Check whether a linear-update target location is the final item in the changed self-TCO list.
def xa_vlin_is_last_chg_p(chg, vloc):
    if (chg is None):
        return None
    elif (tail(chg) is None):
        return xa_loc_eq_p(nth(2, head(chg)), vloc)
    else:
        return xa_vlin_is_last_chg_p(tail(chg), vloc)

# Verify both the linear-update operands and sibling self-TCO arguments are pure/error-free before reordering.
def xa_vlin_args_pure_p(vp, nvs, ctx, mod):
    return xa_o2_spill_safe_exprs_p(xa_append_fast(tail(head(vp)), xa_self_extract_args(nvs, None)), ctx, mod)

# Gate deciding whether a linear vector/map FBIP update can be deferred after evaluating sibling self-TCO arguments.
def xa_vlin_spill_reorder_ok_p(vp, nvs, ctx, mod):
    return xa_vlin_args_pure_p(vp, nvs, ctx, mod)

# Partition changed self-TCO updates into ordinary updates and linear vector/map FBIP updates.
def xa_self_split_vlin(chg, ctx, mod, nvacc, vacc):
    if (chg is None):
        return cons(reverse(nvacc), reverse(vacc))
    else:
        it = head(chg)
        vm = xa_o2_lin_match_any(head(it), nth(1, it), nth(2, it), ctx, mod)
        if (vm is None):
            return xa_self_split_vlin(tail(chg), ctx, mod, cons(it, nvacc), vacc)
        else:
            return xa_self_split_vlin(tail(chg), ctx, mod, nvacc, cons(cons(vm, nth(2, it)), vacc))

# Check whether a self-TCO update list contains any vector-linear or map-linear FBIP candidate.
def xa_self_has_vlin_or_mlin_p(chg, ctx, mod):
    if (chg is None):
        return None
    else:
        it = head(chg)
        if (al_bool((xa_o2_lin_match_any(head(it), nth(1, it), nth(2, it), ctx, mod) is None)) is None):
            return True
        else:
            return xa_self_has_vlin_or_mlin_p(tail(chg), ctx, mod)

# Check whether any self-TCO argument appearing after a linear FBIP update reads the linear parameter's location.
def xa_self_vp_conflicts_after_p(vloc, chg, ctx):
    if (chg is None):
        return None
    else:
        it = head(chg)
        if al_truthy(xa_loc_eq_p(nth(2, it), vloc)):
            return xa_self_items_conflict_loc_p(tail(chg), nth(1, it), vloc, ctx)
        else:
            return xa_self_vp_conflicts_after_p(vloc, tail(chg), ctx)

# Evaluate spilled self-TCO updates into temp slots, firing linear FBIP in place once no later argument reads that location.
def xa_cg_self_eval_chg_to_slots(chg, curslot, guard_slot, ctx, mod):
    if (chg is None):
        return cons(ctx, mod)
    else:
        it = head(chg)
        rest = tail(chg)
        arg = nth(0, it)
        pname = nth(1, it)
        loc = nth(2, it)
        lm = (
            xa_o2_lin_match_any(arg, pname, loc, ctx, mod)
            if (al_truthy(xa_cmod_o2_p(mod)) and (xa_fnctx_xfcleaf(ctx) is None))
            else None
        )
        rr = (
            xa_cg_fixed3(head(lm), tail(lm), None, ctx, mod)
            if ((al_bool((lm is None)) is None) and
                (xa_self_items_conflict_loc_p(rest, pname, loc, ctx) is None))
            else xa_cg_expr(arg, None, ctx, mod)
        )
        ctx1 = xa_ctx_restore_car(guard_slot, rr)
        m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(curslot), 0))
        return xa_cg_self_eval_chg_to_slots(rest, (curslot + 1), guard_slot, ctx1, m1)

# Standard non-leaf self-TCO spill path: evaluate changed arguments to temp slots, then copy into parameter homes.
def xa_cg_self_tco_spill_std(cargs, clocs, chg, ctx, mod):
    cnt = xa_list_len(chg)
    saved = xa_fnctx_xfcslot(ctx)
    sp = xa_ctx_alloc_slots(cnt, ctx)
    base = head(sp)
    ctx1 = tail(sp)
    ev = (
        xa_cg_self_eval_chg_to_slots(chg, base, xa_fnctx_xfcslot(ctx1), ctx1, mod)
        if (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(xa_self_has_vlin_or_mlin_p(chg, ctx1, mod)))
        else xa_cg_eval_args_to_slots(cargs, base, ctx1, mod)
    )
    ctx2 = xa_ctx_restore_car(saved, ev)
    m1 = xa_cg_self_move_direct(clocs, base, 0, tail(ev))
    return cons(ctx2, m1)

# Handle cyclic or conflicting self-TCO updates via leaf push/pop, reordered linear-FBIP spill, or standard temp-slot spill.
def xa_cg_self_tco_spill_body(chg, ctx, mod):
    cargs = xa_self_extract_args(chg, None)
    clocs = xa_self_extract_locs(chg, None)
    if al_truthy(xa_fnctx_xfcleaf(ctx)):
        ev = xa_cg_self_push_args(cargs, ctx, mod)
        m1 = xa_cg_self_pop_locs(reverse(clocs), tail(ev))
        return cons(head(ev), m1)
    else:
        spv = (xa_self_split_vlin(chg, ctx, mod, None, None) if al_truthy(xa_cmod_o2_p(mod)) else None)
        if ((al_bool((spv is None)) is None) and pairp(tail(spv)) and (tail(tail(spv)) is None)):
            nvs = head(spv)
            vp = head(tail(spv))
            if (nvs is None):
                return xa_cg_self_store_vlin(head(vp), tail(vp), ctx, mod)
            elif (al_truthy(xa_self_vp_conflicts_after_p(tail(vp), chg, ctx)) and
                al_truthy(xa_vlin_spill_reorder_ok_p(vp, nvs, ctx, mod))):
                cnt = xa_list_len(nvs)
                saved = xa_fnctx_xfcslot(ctx)
                sp = xa_ctx_alloc_slots(cnt, ctx)
                base = head(sp)
                ctx1 = tail(sp)
                ev = xa_cg_eval_args_to_slots(xa_self_extract_args(nvs, None), base, ctx1, mod)
                ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), ev)
                vr = xa_cg_self_store_vlin(head(vp), tail(vp), ctx2, tail(ev))
                ctx3 = xa_ctx_restore_car(saved, vr)
                m1 = xa_cg_self_move_direct(xa_self_extract_locs(nvs, None), base, 0, tail(vr))
                return cons(ctx3, m1)
            else:
                return xa_cg_self_tco_spill_std(cargs, clocs, chg, ctx, mod)
        else:
            return xa_cg_self_tco_spill_std(cargs, clocs, chg, ctx, mod)

# Tear down the callee-saved frame and jump through `rt_tail_guard` with target label `flbl` and guard code `tg`.
def xa_emit_tail_guard_jmp_to(flbl, tg, mod):
    return xa_emit(
        mod,
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5),
        lea_rip(11, flbl),
        mov_ri(0, tg),
        jmp("rt_tail_guard")
    )

# Emit the final call or tail-call jump (restoring callee-saved frame) to a direct user function label.
def xa_cg_defun_finish(flbl, intail, ctx, mod):
    if (al_eq(intail, sym("tail-jmp")) or (al_equal(intail, True) and (xa_cmod_retguard(mod) is None))):
        return cons(ctx, xa_emit_tail_jmp_to(flbl, xa_emit_prof_exit_in(ctx, mod)))
    elif (al_equal(intail, True) or al_eq(intail, sym("scalar-tail"))):
        tg = xa_cg_tail_guard_code(xa_cmod_retguard(mod), xa_cg_scalar_return_p(ctx, mod))
        if (numberp(tg) and (xa_fnctx_xfcleaf(ctx) is None)):
            return cons(ctx, xa_emit_tail_guard_jmp_to(flbl, tg, xa_emit_prof_exit_in(ctx, mod)))
        else:
            return cons(ctx, xa_finish_tail(True, ctx, xa_emit(mod, call(flbl))))
    else:
        m0 = xa_clear_mv_if2(intail, mod)
        return cons(ctx, xa_emit(m0, call(flbl)))

# Fast-path direct 1-argument user function call loading the argument into rdi (7) without spill slots.
def xa_cg_defun_call1(flbl, arg0, intail, ctx, mod):
    if al_truthy(xa_atom_p(arg0)):
        return xa_cg_defun_finish(flbl, intail, ctx, xa_emit_atom_into(arg0, 7, ctx, mod))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg0, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        return xa_cg_defun_finish(flbl, intail, ctx1, m1)

# Check whether an atomic expression is a local variable living in a specific GPR `reg`.
def xa_cg_atom_reads_reg_p(expr, reg, ctx):
    if (symbolp(expr) is None):
        return None
    else:
        loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
        return (al_bool((not (loc is None))) and (al_equal(head(loc), 0) and al_equal(nth(1, loc), reg)))

# Check whether an atomic expression is pure, immutable, and survives arbitrary subexpression evaluation without clobber.
def xa_cg_atom_call_safe_p(expr, ctx):
    if (al_truthy(xa_atom_in_p(expr, ctx)) and al_truthy(xa_cg_atom_pure_p(expr, ctx))):
        if symbolp(expr):
            loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
            if ((not (loc is None)) and al_equal(head(loc), 0)):
                return xa_cg_callee_saved_p(nth(1, loc))
            else:
                return True
        else:
            return True
    else:
        return None

# Scan call arguments returning `nil` if all are atomic, the sole non-atomic index `0..argc-1`, or `-1` if 2+ are non-atomic.
def xa_cg_find_nonatom_idx(args, idx, nonidx, ctx):
    if (args is None):
        return nonidx
    elif al_truthy(xa_atom_in_p(head(args), ctx)):
        return xa_cg_find_nonatom_idx(tail(args), (idx + 1), nonidx, ctx)
    elif (nonidx is None):
        return xa_cg_find_nonatom_idx(tail(args), (idx + 1), idx, ctx)
    else:
        return -1

# Verify that every leading argument before index `k` is pure and call-safe so evaluating argument `k` first preserves semantics.
def xa_cg_leading_call_safe_p(args, idx, k, ctx):
    if ((args is None) or (idx >= k)):
        return True
    elif (xa_cg_atom_call_safe_p(head(args), ctx) is None):
        return None
    else:
        return xa_cg_leading_call_safe_p(tail(args), (idx + 1), k, ctx)

# Load all atomic arguments (skipping index `skipidx` if non-nil) directly into System V argument registers `0..argc-1`.
def xa_cg_load_fast_atoms(args, idx, skipidx, ctx, mod):
    if (args is None):
        return mod
    elif ((not (skipidx is None)) and al_equal(idx, skipidx)):
        return xa_cg_load_fast_atoms(tail(args), (idx + 1), skipidx, ctx, mod)
    else:
        return xa_cg_load_fast_atoms(tail(args), (idx + 1), skipidx, ctx, xa_emit_atom_into(head(args), xa_arg_reg(idx), ctx, mod))

# Zero-spill direct call fast path for `2..6` arguments when at most one argument (at index `0..3`) is non-atomic.
def xa_cg_defun_call_fast(flbl, args, nonidx, intail, ctx, mod):
    if (nonidx is None):
        return xa_cg_defun_finish(flbl, intail, ctx, xa_cg_load_fast_atoms(args, 0, None, ctx, mod))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rk = xa_cg_expr(nth(nonidx, args), None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, rk)
        __th_1 = xa_emit(tail(rk), mov_rr(xa_arg_reg(nonidx), 0))
        __th_2 = xa_cg_load_fast_atoms(args, 0, nonidx, ctx1, __th_1)
        return xa_cg_defun_finish(flbl, intail, ctx1, __th_2)

# Evaluate arguments for an inlined callee, aliasing immutable local symbols directly and binding expressions to regs/slots.
def xa_cg_inline_eval_args(params, args, outerctx, curctx, ienv, mod):
    if (params is None):
        return [ienv, curctx, mod]
    else:
        pname = str(head(params))
        arg = head(args)
        if symbolp(arg):
            return xa_cg_inline_arg_sym(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod)
        else:
            return xa_cg_inline_arg_expr(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod)

# Zero-copy fast path aliasing an inlined parameter directly to an unboxed immutable caller variable's location.
def xa_cg_inline_arg_sym(pname, arg, remp, rema, outerctx, curctx, ienv, mod):
    aname = str(arg)
    aloc = xa_lex_lookup(aname, xa_fnctx_xfcenv(outerctx))
    isbox = al_bool((al_bool((xa_avl_get(aname, xa_fnctx_xfcboxed(outerctx)) is None)) is None))
    ismut = al_bool((al_bool((xa_avl_get(aname, xa_fnctx_xfcmut(outerctx)) is None)) is None))
    if ((al_bool((aloc is None)) is None) and (isbox is None) and (ismut is None)):
        return xa_cg_inline_eval_args(remp, rema, outerctx, curctx, cons(cons(pname, aloc), ienv), mod)
    else:
        return xa_cg_inline_arg_expr(pname, arg, remp, rema, outerctx, curctx, ienv, mod)

# Evaluate a non-aliased argument of an inlined callee into a free callee-saved register or a stack slot.
def xa_cg_inline_arg_expr(pname, arg, remp, rema, outerctx, curctx, ienv, mod):
    fregs = xa_fnctx_xfcfreeregs(curctx)
    if (al_bool((fregs is None)) is None):
        return xa_cg_inline_arg_reg(pname, arg, head(fregs), tail(fregs), remp, rema, outerctx, curctx, ienv, mod)
    else:
        sp = xa_ctx_alloc_slot(curctx)
        sl = head(sp)
        ctx1 = tail(sp)
        evctx = xa_fnctx_upd(
            outerctx,
            _slot,
            xa_fnctx_xfcslot(ctx1),
            _maxslot,
            xa_fnctx_xfcmaxslot(ctx1),
            _freeregs,
            xa_fnctx_xfcfreeregs(ctx1)
        )
        rr = xa_cg_expr(arg, None, evctx, mod)
        ctx2 = xa_fnctx_upd(ctx1, _maxslot, xa_fnctx_xfcmaxslot(head(rr)))
        mod2 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0))
        nenv = cons(cons(pname, [1, sl, 0]), ienv)
        return xa_cg_inline_eval_args(remp, rema, outerctx, ctx2, nenv, mod2)

# Evaluate an inlined argument expression into a free callee-saved register and reserve it against subsequent arguments.
def xa_cg_inline_arg_reg(pname, arg, reg, remregs, remp, rema, outerctx, curctx, ienv, mod):
    evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(curctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(curctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(curctx)
    )
    if al_truthy(xa_atom_p(arg)):
        return xa_cg_inline_arg_reg_atom(pname, arg, reg, remregs, remp, rema, outerctx, curctx, evctx, ienv, mod)
    else:
        rr = xa_cg_expr(arg, None, evctx, mod)
        ctx2 = xa_fnctx_upd(curctx, _maxslot, xa_fnctx_xfcmaxslot(head(rr)), _freeregs, remregs)
        outerctx2 = xa_ctx_reserve_reg(outerctx, reg)
        mod2 = xa_emit(tail(rr), mov_rr(reg, 0))
        nenv = cons(cons(pname, [0, reg, 0]), ienv)
        return xa_cg_inline_eval_args(remp, rema, outerctx2, ctx2, nenv, mod2)

# Atomic fast path loading an inlined argument directly into a free callee-saved register.
def xa_cg_inline_arg_reg_atom(pname, arg, reg, remregs, remp, rema, outerctx, curctx, evctx, ienv, mod):
    mod2 = xa_emit_atom_into(arg, reg, evctx, mod)
    ctx2 = xa_fnctx_upd(curctx, _freeregs, remregs)
    outerctx2 = xa_ctx_reserve_reg(outerctx, reg)
    nenv = cons(cons(pname, [0, reg, 0]), ienv)
    return xa_cg_inline_eval_args(remp, rema, outerctx2, ctx2, nenv, mod2)

# Seed the inlined callee's static type and FBIP unique-ownership table from the caller's argument expressions.
def xa_inline_fix_env(params, args, pu, ctx, mod, acc):
    if (params is None):
        return acc
    else:
        pname = str(head(params))
        arg = head(args)
        flg = xa_fix_flag(None, None, arg, ctx, mod)
        pt = (None if (pu is None) else head(pu))
        rpu = (None if (pu is None) else tail(pu))
        acc1 = cons(cons(pname, flg), acc)
        acc2 = (
            cons(cons(("__u:" + pname), cons(pt, xa_cg_arena_depth(ctx))), acc1)
            if ((not (pt is None)) and (not (xa_cg_unique_expr_base(arg, ctx, mod) is None)))
            else acc1
        )
        return xa_inline_fix_env(tail(params), tail(args), rpu, ctx, mod, acc2)

# Inline a small user function directly at an expression call site in a fresh child `xa-fnctx`.
def xa_cg_inline_call_expr(hname, irec, args, intail, ctx, mod):
    params = nth(1, irec)
    bexpr = nth(2, irec)
    ispeel = (True if (pairp(tail(tail(tail(irec)))) and al_truthy(nth(3, irec))) else None)
    ad = xa_cg_arena_depth(ctx)
    uhit = xa_uq_utbl_get(hname, xa_cmod_utbl(mod))
    pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
    initfix = (None if al_equal(ad, 0) else [cons("__xa_arena_depth", ad)])
    ifix = xa_inline_fix_env(params, args, pu, ctx, mod, initfix)
    ev = xa_cg_inline_eval_args(params, args, ctx, ctx, None, mod)
    ienv = head(ev)
    ctx1 = nth(1, ev)
    mod1 = nth(2, ev)
    ndepth = (4 if al_truthy(ispeel) else (xa_fnctx_xfcinlinedepth(ctx) + 1))
    ictx = make_xa_fnctx(
        "",
        "",
        ienv,
        None,
        xa_fnctx_xfcslot(ctx1),
        xa_fnctx_xfcmaxslot(ctx1),
        None,
        None,
        None,
        None,
        None,
        xa_fnctx_xfcfreeregs(ctx1),
        ndepth,
        ifix
    )
    rb = xa_cg_expr(bexpr, intail, ictx, mod1)
    ctxf = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rb)))
    return cons(ctxf, tail(rb))

# Inline a small user predicate directly into branch-context (`xa-cg-branch`) to eliminate intermediate boolean materialization.
def xa_cg_inline_call_branch(hname, irec, args, wanttrue, lbl, ctx, mod):
    params = nth(1, irec)
    bexpr = nth(2, irec)
    ispeel = (True if (pairp(tail(tail(tail(irec)))) and al_truthy(nth(3, irec))) else None)
    ad = xa_cg_arena_depth(ctx)
    uhit = xa_uq_utbl_get(hname, xa_cmod_utbl(mod))
    pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
    initfix = (None if al_equal(ad, 0) else [cons("__xa_arena_depth", ad)])
    ifix = xa_inline_fix_env(params, args, pu, ctx, mod, initfix)
    ev = xa_cg_inline_eval_args(params, args, ctx, ctx, None, mod)
    ienv = head(ev)
    ctx1 = nth(1, ev)
    mod1 = nth(2, ev)
    ndepth = (4 if al_truthy(ispeel) else (xa_fnctx_xfcinlinedepth(ctx) + 1))
    ictx = make_xa_fnctx(
        "",
        "",
        ienv,
        None,
        xa_fnctx_xfcslot(ctx1),
        xa_fnctx_xfcmaxslot(ctx1),
        None,
        None,
        None,
        None,
        None,
        xa_fnctx_xfcfreeregs(ctx1),
        ndepth,
        ifix
    )
    rb = xa_cg_branch(bexpr, wanttrue, lbl, ictx, mod1)
    ctxf = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rb)))
    return cons(ctxf, tail(rb))

# Compile a direct user function call, enforcing arity and choosing between inlining and direct/tail invocation.
def xa_cg_defun_call(hname, frec, args, intail, ctx, mod):
    fid = head(frec)
    expected = nth(1, frec)
    argc = xa_list_len(args)
    if (not al_equal(argc, expected)):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, call("rt_err_arity"))))
    else:
        flbl = xa_fn_lbl_of(fid, hname, mod)
        maxd = (4 if al_truthy(xa_cmod_o2_p(mod)) else 2)
        caninl = (
            al_bool((xa_cmod_xcmprof(mod) is None)) and
            (
                al_bool((xa_fnctx_xfcleaf(ctx) is None)) and
                (
                    al_bool((not al_eq(xa_cg_call_tail_mode(hname, intail, ctx, mod), sym("scalar-tail")))) and
                    (
                        (
                            (al_bool((not al_equal(intail, True))) and al_bool((not al_equal(intail, 2)))) or
                            al_bool((not al_equal(xa_cmod_declared_retcnt(hname, mod), 1)))
                        ) and
                        (
                            al_bool((xa_fnctx_xfcinlinedepth(ctx) < maxd)) and
                            al_bool((not al_equal(hname, xa_fnctx_xfcfn(ctx))))
                        )
                    )
                )
            )
        )
        if al_truthy(caninl):
            return xa_cg_defun_try_inline(hname, flbl, argc, args, intail, ctx, mod)
        else:
            return xa_cg_defun_call_direct(hname, flbl, argc, args, intail, ctx, mod)

# Check whether a function's parameter-type list contains any non-trivial runtime type guard.
def xa_ptypes_has_guard_p(ptypes):
    if (ptypes is None):
        return None
    else:
        pt = head(ptypes)
        if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
            return xa_ptypes_has_guard_p(tail(ptypes))
        else:
            return True

# Check whether `--trace` instrumentation is currently active in the compilation module.
def xa_trace_active_p(mod):
    tfn = xa_cmod_trace_fn(mod)
    if (tfn is None):
        return None
    else:
        return al_bool((al_len(tfn) > 0))

# Recognize literal `nil` or `'nil` (when `nil` is not lexically shadowed) for `list` parameter-type satisfaction.
def xa_nil_lit_p(arg, ctx):
    if (arg is None):
        return True
    elif (symbolp(arg) and al_equal(str(arg), "nil")):
        return al_bool((xa_lex_lookup("nil", xa_fnctx_xfcenv(ctx)) is None))
    else:
        return (
            pairp(arg) and
            (
                symbolp(head(arg)) and
                (
                    al_equal(str(head(arg)), "quote") and
                    (pairp(tail(arg)) and (al_bool((tail(tail(arg)) is None)) and al_bool((nth(1, arg) is None))))
                )
            )
        )

# Check whether a call argument's static type satisfies a callee parameter's declared type without a runtime guard.
def xa_arg_typed_match_p(pt, arg, allowbig, ctx, mod):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return True
    elif al_equal(pt, 1):
        if al_truthy(allowbig):
            return al_equal(xa_expr_type(arg, ctx, mod), 1)
        else:
            return xa_expr_fixnum_p(arg, ctx, mod)
    else:
        at = xa_expr_type(arg, ctx, mod)
        if al_equal(pt, "vec"):
            return (
                True
                if al_equal(at, "vec")
                else al_or(xa_boxed_vec_type_p(at, mod), lambda: xa_raw_struct_p(at, mod))
            )
        elif al_equal(pt, "list"):
            return (True if al_equal(at, "list") else (True if al_equal(at, "pair") else xa_nil_lit_p(arg, ctx)))
        else:
            return al_equal(at, pt)

# Verify every argument in a call statically satisfies the callee's declared parameter types.
def xa_args_unchecked_ok_p(ptypes, args, allowbig, ctx, mod):
    if ((ptypes is None) or (args is None)):
        return True
    elif al_truthy(xa_arg_typed_match_p(head(ptypes), head(args), allowbig, ctx, mod)):
        return xa_args_unchecked_ok_p(tail(ptypes), tail(args), allowbig, ctx, mod)
    else:
        return None

# Verify arguments statically satisfy declared parameter types so an inlined callee can omit entry type guards.
def xa_inline_args_typed_ok_p(ptypes, args, ctx, mod):
    return xa_args_unchecked_ok_p(ptypes, args, None, ctx, mod)

# Select the unchecked `$u` entry point of a typed callee at `-O2` when all arguments statically satisfy its parameter guards.
def xa_call_u_lbl(hname, flbl, argc, args, ctx, mod):
    if (al_truthy(xa_cmod_o2_p(mod)) and
        (argc <= 6) and
        (xa_cmod_xcmprof(mod) is None) and
        (xa_cmod_sandbox_p(mod) is None) and
        (xa_trace_active_p(mod) is None)):
        frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))
        if (frec is None):
            return flbl
        elif (nth(3, frec) is None):
            return flbl
        else:
            ptypes = xa_typ_fn_params(hname, mod)
            if (xa_ptypes_has_guard_p(ptypes) is None):
                return flbl
            else:
                allowbig = xa_body_is_raw_i64_ctor_p(hname, nth(3, frec), mod)
                if al_truthy(xa_args_unchecked_ok_p(ptypes, args, allowbig, ctx, mod)):
                    return (flbl + "$u")
                else:
                    return flbl
    else:
        return flbl

# Inline a direct call if the callee is in the inline table and passes argument-type and return-guard checks; else call directly.
def xa_cg_defun_try_inline(hname, flbl, argc, args, intail, ctx, mod):
    ihit = xa_sb_get(hname, xa_cmod_xcminline(mod))
    if ((al_bool((ihit is None)) is None) and
        al_equal(head(tail(ihit)), argc) and
        al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(hname, mod), args, ctx, mod)) and
        (xa_fn_needs_ret_guard_p(hname, mod) is None)):
        return xa_cg_inline_call_expr(hname, tail(ihit), args, intail, ctx, mod)
    else:
        return xa_cg_defun_call_direct(hname, flbl, argc, args, intail, ctx, mod)

# Count how many parameters of a typed function pass in GPRs versus unboxed XMM registers under the `$f64` ABI.
def xa_f64abi_count_parts(ptypes, ng, nf):
    if (ptypes is None):
        return cons(ng, nf)
    elif al_equal(head(ptypes), "f64"):
        return xa_f64abi_count_parts(tail(ptypes), ng, (nf + 1))
    else:
        return xa_f64abi_count_parts(tail(ptypes), (ng + 1), nf)

# Check whether every call argument is unboxable (`f64`) or type-matched (GPR) for calling a `$f64` unboxed-ABI entry.
def xa_f64abi_call_args_unbox_ok_p(ptypes, args, ctx, mod, depth):
    if ((ptypes is None) or (args is None)):
        return (al_bool((ptypes is None)) and al_bool((args is None)))
    else:
        pt = head(ptypes)
        arg = head(args)
        ok = (
            al_or(
                (xa_f64_unboxable_p(arg, ctx, mod, depth) if (depth <= 7) else None),
                lambda: al_equal(xa_expr_type(arg, ctx, mod), "f64")
            )
            if al_equal(pt, "f64")
            else xa_arg_typed_match_p(pt, arg, None, ctx, mod)
        )
        if al_truthy(ok):
            return xa_f64abi_call_args_unbox_ok_p(tail(ptypes), tail(args), ctx, mod, depth)
        else:
            return None

# Spill live caller XMM scratch registers `xmm0..cnt-1` onto the stack before evaluating a nested `$f64` ABI call.
def xa_cg_save_xmms_loop(idx, cnt, mod):
    if (idx >= cnt):
        return mod
    else:
        return xa_cg_save_xmms_loop((idx + 1), cnt, xa_emit(mod, movsd_mx(4, (idx * 8), idx)))

# Restore previously saved caller XMM scratch registers `xmm0..cnt-1` after a nested `$f64` ABI call.
def xa_cg_rest_xmms_loop(idx, cnt, mod):
    if (idx >= cnt):
        return mod
    else:
        return xa_cg_rest_xmms_loop((idx + 1), cnt, xa_emit(mod, movsd_xm(idx, 4, (idx * 8))))

# Load staged unboxed `f64` call arguments from stack slots into `xmm0..nf64-1` right before calling `$f64`.
def xa_cg_load_f64_rsp_loop(base, idx, cnt, mod):
    if (idx >= cnt):
        return mod
    else:
        return xa_cg_load_f64_rsp_loop(base, (idx + 1), cnt, xa_emit(mod, movsd_xm(idx, 4, ((base + idx) * 8))))

# Load staged GPR call arguments from frame slots into System V argument registers before calling `$f64`.
def xa_cg_load_gpr_rbp_loop(base, idx, cnt, mod):
    if (idx >= cnt):
        return mod
    else:
        return xa_cg_load_gpr_rbp_loop(base, (idx + 1), cnt, xa_emit(mod, mov_rm(xa_arg_reg(idx), 5, xa_slot_off((base + idx)))))

# Evaluate mixed GPR and unboxed `f64` arguments left-to-right into their respective staging slots for a `$f64` ABI call.
def xa_cg_f64abi_eval_call_args(ptypes, args, savecnt, fi, gprbase, gi, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        pt = head(ptypes)
        arg = head(args)
        saved = xa_fnctx_xfcslot(ctx)
        if al_equal(pt, "f64"):
            rr = (
                xa_cg_f64_unboxed(arg, 0, ctx, mod)
                if al_truthy(xa_f64_unboxable_p(arg, ctx, mod, 0))
                else (
                    lambda er:
                        cons(head(er), xa_emit(tail(er), movsd_xm(0, 0, 3)))
                )(xa_cg_expr(arg, None, ctx, mod))
            )
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_emit(tail(rr), movsd_mx(4, ((savecnt + fi) * 8), 0))
            return xa_cg_f64abi_eval_call_args(tail(ptypes), tail(args), savecnt, (fi + 1), gprbase, gi, ctx1, m1)
        else:
            rr = xa_cg_expr(arg, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off((gprbase + gi)), 0))
            return xa_cg_f64abi_eval_call_args(tail(ptypes), tail(args), savecnt, fi, gprbase, (gi + 1), ctx1, m1)

# Emit a full `$f64` unboxed-ABI call sequence, preserving caller XMMs, staging args, calling `flbl$f64`, and optionally boxing `xmm0`.
def xa_cg_f64abi_call_emit(flbl, ptypes, args, savecnt, dstxmm, intail, isboxed, ctx, mod):
    cts = xa_f64abi_count_parts(ptypes, 0, 0)
    ngpr = head(cts)
    nf64 = tail(cts)
    totstack = (savecnt + nf64)
    evstack = (totstack if al_equal((totstack % 2), 0) else (totstack + 1))
    stackbytes = (evstack * 8)
    saved = xa_fnctx_xfcslot(ctx)
    sp = (xa_ctx_alloc_slots(ngpr, ctx) if (ngpr > 0) else cons(saved, ctx))
    gprbase = head(sp)
    ctx1 = tail(sp)
    m0 = (xa_emit(mod, sub_ri(4, stackbytes)) if (stackbytes > 0) else mod)
    m1 = xa_cg_save_xmms_loop(0, savecnt, m0)
    ev = xa_cg_f64abi_eval_call_args(ptypes, args, savecnt, 0, gprbase, 0, ctx1, m1)
    ctx2 = xa_ctx_restore_car(saved, ev)
    m2 = xa_cg_load_f64_rsp_loop(savecnt, 0, nf64, tail(ev))
    m3 = (xa_emit(m2, add_ri(4, stackbytes)) if (al_equal(savecnt, 0) and (stackbytes > 0)) else m2)
    m4 = xa_cg_load_gpr_rbp_loop(gprbase, 0, ngpr, m3)
    m5 = (xa_clear_mv_if2(intail, m4) if al_truthy(isboxed) else m4)
    m6 = xa_emit(m5, call((flbl + "$f64")))
    if al_truthy(isboxed):
        m7 = xa_cg_f64_box_xmm0(m6)
        return cons(ctx2, xa_finish_tail(intail, ctx2, m7))
    else:
        m7 = (xa_emit(m6, movsd_xx(dstxmm, 0)) if (dstxmm > 0) else m6)
        m8 = xa_cg_rest_xmms_loop(0, savecnt, m7)
        m9 = (xa_emit(m8, add_ri(4, stackbytes)) if ((savecnt > 0) and (stackbytes > 0)) else m8)
        return cons(ctx2, m9)

# Compile a direct non-inlined user call via self-TCO, `$f64` unboxed ABI, `$u` unchecked entry, fast 1-6 arg paths, or general spill.
def xa_cg_defun_call_direct(hname, flbl, argc, args, intail, ctx, mod):
    if al_equal(argc, 0):
        return xa_cg_defun_call0(hname, flbl, intail, ctx, mod)
    else:
        isself = (
            al_equal(intail, True) and
            (al_equal(hname, xa_fnctx_xfcfn(ctx)) and al_bool((al_len(xa_fnctx_xfcbodylbl(ctx)) > 0)))
        )
        if al_truthy(isself):
            return xa_cg_self_tco_smart(args, ctx, mod)
        elif (al_truthy(xa_cmod_o2_p(mod)) and
            (xa_fnctx_xfcleaf(ctx) is None) and
            (xa_cmod_xcmprof(mod) is None) and
            (xa_cmod_sandbox_p(mod) is None) and
            (xa_trace_active_p(mod) is None) and
            al_truthy(xa_o2_fn_f64abi_p(hname, mod)) and
            al_truthy(xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(hname, mod), args, ctx, mod, 0))):
            return xa_cg_f64abi_call_emit(flbl, xa_typ_fn_params(hname, mod), args, 0, 0, intail, True, ctx, mod)
        else:
            tflbl = xa_call_u_lbl(hname, flbl, argc, args, ctx, mod)
            tail_mode = xa_cg_call_tail_mode(hname, intail, ctx, mod)
            if al_equal(argc, 1):
                return xa_cg_defun_call1(tflbl, head(args), tail_mode, ctx, mod)
            elif (argc <= 6):
                nonidx = xa_cg_find_nonatom_idx(args, 0, None, ctx)
                if ((not al_equal(nonidx, -1)) and
                    ((argc < 6) or (xa_cg_atom_reads_reg_p(nth(5, args), 8, ctx) is None)) and
                    ((nonidx is None) or
                        al_equal(nonidx, 0) or
                        ((nonidx <= 3) and al_truthy(xa_cg_leading_call_safe_p(args, 0, nonidx, ctx))))):
                    return xa_cg_defun_call_fast(tflbl, args, nonidx, tail_mode, ctx, mod)
                else:
                    saved = xa_fnctx_xfcslot(ctx)
                    sp = xa_ctx_alloc_slots(argc, ctx)
                    base = head(sp)
                    ctx1 = tail(sp)
                    ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod)
                    ctx2 = xa_ctx_restore_car(saved, ev)
                    __th_1 = ev
                    __th_2 = tail(__th_1)
                    __th_3 = xa_cg_setup_extra_args_from(base, argc, __th_2)
                    __th_4 = xa_cg_load_call_regs_from(base, argc, 0, __th_3)
                    return xa_cg_defun_finish(tflbl, tail_mode, ctx2, __th_4)
            else:
                saved = xa_fnctx_xfcslot(ctx)
                sp = xa_ctx_alloc_slots(argc, ctx)
                base = head(sp)
                ctx1 = tail(sp)
                ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod)
                ctx2 = xa_ctx_restore_car(saved, ev)
                __th_1 = ev
                __th_2 = tail(__th_1)
                __th_3 = xa_cg_setup_extra_args_from(base, argc, __th_2)
                __th_4 = xa_cg_load_call_regs_from(base, argc, 0, __th_3)
                return xa_cg_defun_finish(tflbl, tail_mode, ctx2, __th_4)

# Compile a 0-argument direct user function call as a self-TCO loop jump or standard call/tail-jump.
def xa_cg_defun_call0(hname, flbl, intail, ctx, mod):
    isself = (
        al_equal(intail, True) and
        (al_equal(hname, xa_fnctx_xfcfn(ctx)) and al_bool((al_len(xa_fnctx_xfcbodylbl(ctx)) > 0)))
    )
    if al_truthy(isself):
        return cons(ctx, xa_emit(mod, jmp(xa_fnctx_xfcbodylbl(ctx))))
    else:
        return xa_cg_defun_finish(flbl, xa_cg_call_tail_mode(hname, intail, ctx, mod), ctx, mod)

# Tear down the current stack frame (restoring `r15`, `r14`, `rbx`, `rbp`) and emit a tail `jmp` to the callee.
def xa_emit_tail_jmp_to(flbl, mod):
    return xa_emit(
        mod,
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5),
        jmp(flbl)
    )

# Compile a higher-order closure call, lowering unshadowed known-fn tail calls directly and using `rt_tail_guard` for O(1) tail calls.
def xa_cg_indirect_call(fnexpr, args, intail, ctx, mod):
    if (al_equal(intail, True) and
        symbolp(fnexpr) and
        (not (fnexpr is None)) and
        (not al_eq(fnexpr, True)) and
        al_truthy((
            lambda fnm:
                (
                    (
                        (
                            lambda frec:
                                (al_bool((not (frec is None))) and al_equal(xa_list_len(args), nth(1, frec)))
                        )(xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod)))
                        if (xa_lex_lookup(fnm, xa_fnctx_xfcenv(ctx)) is None)
                        else None
                    )
                    if (not al_truthy(xa_bi_alias_p(fnm)))
                    else None
                )
        )(str(fnexpr)))):
        fnm = str(fnexpr)
        return xa_cg_defun_call(fnm, xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod)), args, intail, ctx, mod)
    else:
        argc = xa_list_len(args)
        saved = xa_fnctx_xfcslot(ctx)
        tot = (argc + 1)
        sp = xa_ctx_alloc_slots(tot, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        fnslot = (base + argc)
        arg0sl = (fnslot - 1)
        rfn = xa_cg_expr(fnexpr, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rfn)
        m1 = xa_emit(tail(rfn), mov_mr(5, xa_slot_off(fnslot), 0))
        ev = xa_cg_eval_args_rev_slots(args, arg0sl, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, ev)
        m2 = tail(ev)
        m3 = xa_emit(m2, mov_rm(7, 5, xa_slot_off(fnslot)))
        m4 = xa_emit(m3, mov_ri(6, argc))
        aoff = xa_slot_off(arg0sl)
        m5 = xa_emit(m4, lea_rm(2, 5, aoff))
        if al_equal(intail, True):
            tg = xa_cg_tail_guard_code(xa_cmod_retguard(m5), xa_cg_scalar_return_p(ctx3, m5))
            if ((not al_eq(tg, sym("unsupported"))) and (argc <= 1030) and (xa_fnctx_xfcleaf(ctx3) is None)):
                return xa_cg_indirect_tail(argc, fnslot, tg, ctx3, m5)
            else:
                m6 = xa_emit(m5, call("rt_call_clo"))
                return cons(ctx3, xa_finish_tail(True, ctx3, m6))
        else:
            return cons(ctx3, xa_emit(m5, xa_clear_mv_if2(intail), call("rt_call_clo")))

# Emit tail-call dispatch for indirect calls: jump directly (or via `rt_tail_guard`) on tag-4 exact-arity match, else call `rt_call_clo`.
def xa_cg_indirect_tail(argc, fnslot, tg, ctx, mod):
    lp = xa_cmod_label(".Lit_v_", mod)
    lvar = head(lp)
    m1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (lambda __th_18: xa_cmod_emit([19, 5], __th_18))(xa_cmod_emit([1, 4, 5], __th_17))
                                                                                                                                    )(xa_cmod_emit([2, 3, 5, -16], __th_16))
                                                                                                                            )(xa_cmod_emit([2, 14, 5, -24], __th_15))
                                                                                                                    )(xa_cmod_emit([2, 15, 5, -32], __th_14))
                                                                                                            )(xa_cmod_emit([2, 11, 10, 4], __th_13))
                                                                                                    )(xa_cg_ind_tail_regs(argc, fnslot, 0, __th_12))
                                                                                            )(xa_cg_ind_tail_extra(argc, fnslot, __th_11))
                                                                                    )(xa_cmod_emit([1, 10, 7], __th_10))
                                                                            )(xa_emit_prof_exit_in(ctx, __th_9))
                                                                    )(xa_cmod_emit([5, "ne", lvar], __th_8))
                                                            )(xa_cmod_emit([10, 0, argc], __th_7))
                                                    )(xa_cmod_emit([2, 0, 7, 12], __th_6))
                                            )(xa_cmod_emit([5, "ne", lvar], __th_5))
                                    )(xa_cmod_emit([10, 0, 4], __th_4))
                            )(xa_cmod_emit([31, 0, 7], __th_3))
                    )(xa_cmod_emit([1, 0, 7], __th_2))
            )(tail(__th_1))
    )(lp)
    m2 = (
        xa_cmod_emit([60, 11], m1)
        if (tg is None)
        else (
            lambda __th_1:
                (lambda __th_2: xa_cmod_emit([7, "rt_tail_guard"], __th_2))(xa_cmod_emit([4, 0, tg], __th_1))
        )(m1)
    )
    __th_1 = m2
    __th_2 = xa_cmod_emit([0, lvar], __th_1)
    __th_3 = xa_cmod_emit([9, "rt_call_clo"], __th_2)
    __th_4 = xa_finish_tail(True, ctx, __th_3)
    return cons(ctx, __th_4)

# Stage arguments beyond index 5 into `gs:[512+]` for an indirect fixed-arity tail jump.
def xa_cg_ind_tail_extra(argc, fnslot, mod):
    if (argc <= 6):
        return mod
    else:
        xcnt = (argc - 6)
        if (xcnt > 1024):
            raise RuntimeError("Too many call arguments (max 1030)")
        else:
            return xa_emit(
                mod,
                mov_rgs(11, 0),
                xa_cg_ind_tail_xloop(argc, fnslot, 6),
                mov_ri(0, xcnt),
                mov_gsr(200, 0)
            )

# Copy extra indirect-tail arguments from reverse-order frame slots into the thread-local extra-arg buffer.
def xa_cg_ind_tail_xloop(argc, fnslot, idx, mod):
    if (idx >= argc):
        return mod
    else:
        sl = ((fnslot - 1) - idx)
        xidx = (idx - 6)
        x8 = (xidx * 8)
        xoff = (512 + x8)
        return xa_emit(
            mod,
            mov_rm(0, 5, xa_slot_off(sl)),
            mov_mr(11, xoff, 0),
            xa_cg_ind_tail_xloop(argc, fnslot, (idx + 1))
        )

# Load the first up to 6 indirect-tail arguments from reverse-order frame slots into System V argument registers.
def xa_cg_ind_tail_regs(argc, fnslot, idx, mod):
    if ((idx >= argc) or (idx >= 6)):
        return mod
    else:
        sl = ((fnslot - 1) - idx)
        reg = xa_arg_reg(idx)
        m1 = xa_emit(mod, mov_rm(reg, 5, xa_slot_off(sl)))
        return xa_cg_ind_tail_regs(argc, fnslot, (idx + 1), m1)

# Check whether a symbol is an unshadowed `t` or `nil` whose `equal` check reduces to pointer `eq`.
def xa_eq_only_sym_lit_p(nm, ctx):
    if ((not al_equal(nm, "t")) and (not al_equal(nm, "nil"))):
        return None
    else:
        return al_bool((xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None))

# Check whether an expression is an immediate/symbol literal for which structural `equal` is equivalent to bitwise `eq`.
def xa_eq_only_lit_p(expr, ctx):
    if (expr is None):
        return True
    elif numberp(expr):
        return xa_fixnum_fits(expr)
    elif symbolp(expr):
        return xa_eq_only_sym_lit_p(str(expr), ctx)
    elif (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) and al_equal(str(hd), "quote")):
            return xa_eq_only_qval_p(nth(1, expr))
        else:
            return None

# Check whether a quoted datum (nil, symbol, or fixnum) can be compared with bitwise `eq` instead of structural `equal`.
def xa_eq_only_qval_p(qv):
    if (qv is None):
        return True
    elif symbolp(qv):
        return True
    elif numberp(qv):
        return xa_fixnum_fits(qv)
    else:
        return None

# Extract a 32-bit immediate representation (`7` for nil or `n*8` for small fixnums) for `cmp reg, imm` equality tests.
def xa_small_eq_imm(expr, ctx):
    if (expr is None):
        return cons(True, 7)
    elif (symbolp(expr) and
        al_equal(str(expr), "nil") and
        (xa_lex_lookup("nil", xa_fnctx_xfcenv(ctx)) is None)):
        return cons(True, 7)
    elif al_truthy(xa_small_fix_imm_p(expr)):
        return cons(True, (expr * 8))
    elif (pairp(expr) and symbolp(head(expr)) and al_equal(str(head(expr)), "quote")):
        return xa_small_eq_qimm(nth(1, expr))
    else:
        return None

# Extract a 32-bit immediate encoding for a quoted `nil` or small fixnum.
def xa_small_eq_qimm(qv):
    if (qv is None):
        return cons(True, 7)
    elif al_truthy(xa_small_fix_imm_p(qv)):
        return cons(True, (qv * 8))
    else:
        return None

# Iteratively compute `log2(n)` for a positive integer, returning `nil` if `n` is not a power of two <= 2^31.
def xa_pow2_exp_loop(n, k):
    if al_equal(n, 1):
        return k
    elif (k >= 32):
        return None
    elif (not al_equal((n % 2), 0)):
        return None
    else:
        return xa_pow2_exp_loop(al_div(n, 2), (k + 1))

# Return the integer exponent `k` when `n == 2^k` (`n >= 2`), enabling shift/mask lowering for multiply, divide, and mod.
def xa_pow2_exp(n):
    if (numberp(n) is None):
        return None
    elif (n < 2):
        return None
    else:
        return xa_pow2_exp_loop(n, 0)

# Invert an x86-64 condition code string (`e`<->`ne`, `l`<->`ge`, `g`<->`le`).
def xa_inv_cc(cc):
    if al_equal(cc, "e"):
        return "ne"
    elif al_equal(cc, "ne"):
        return "e"
    elif al_equal(cc, "l"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "l"
    elif al_equal(cc, "g"):
        return "le"
    else:
        return "g"

# Select a condition code or its inverse according to whether the branch jumps on true or false.
def xa_pick_cc(cc, wanttrue):
    if al_truthy(wanttrue):
        return cc
    else:
        return xa_inv_cc(cc)

# Verify a builtin name is neither lexically bound nor shadowed by a top-level user function in the module.
def xa_unshadowed_builtin_p(hname, ctx, mod):
    if (al_bool((xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)) is None):
        return None
    elif al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod))):
        return None
    else:
        return True

# Fused conditional-branch codegen jumping directly to `lbl` without materializing `t`/`nil` for predicates, `and`/`or`, and comparisons.
def xa_cg_branch(expr, wanttrue, lbl, ctx, mod):
    if (expr is None):
        return xa_cg_branch_const(None, wanttrue, lbl, ctx, mod)
    elif (numberp(expr) or stringp(expr)):
        return xa_cg_branch_const(True, wanttrue, lbl, ctx, mod)
    elif symbolp(expr):
        return xa_cg_branch_sym(str(expr), wanttrue, lbl, ctx, mod)
    elif (pairp(expr) is None):
        return xa_cg_branch_const(None, wanttrue, lbl, ctx, mod)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)
        else:
            hname = str(hd)
            if al_equal(hname, "quote"):
                return xa_cg_branch_const(nth(1, expr), wanttrue, lbl, ctx, mod)
            elif al_equal(hname, "and"):
                return xa_cg_branch_and(args, wanttrue, lbl, ctx, mod)
            elif al_equal(hname, "or"):
                return xa_cg_branch_or(args, wanttrue, lbl, ctx, mod)
            elif (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                return xa_cg_branch_user_or_fallback(expr, hname, args, wanttrue, lbl, ctx, mod)
            else:
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and al_equal(hname, "null")):
                    return xa_cg_branch_flip(head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "not")):
                    return xa_cg_branch_flip(head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "pairp")):
                    return xa_cg_branch_tagp(1, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "stringp")):
                    return xa_cg_branch_tagp(2, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "symbolp")):
                    return xa_cg_branch_tagp(3, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "functionp")):
                    return xa_cg_branch_tagp(4, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "numberp")):
                    return xa_cg_branch_nump_on(head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "vecp")):
                    return xa_cg_branch_tag5p(104, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "mapp")):
                    return xa_cg_branch_tag5p(168, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "pidp")):
                    return xa_cg_branch_tag5p(72, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "slicep")):
                    return xa_cg_branch_tag5p(200, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "f64p")):
                    return xa_cg_branch_tag5p(216, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "i64-vecp")):
                    return xa_cg_branch_tag5p(136, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "f32-vecp")):
                    return xa_cg_branch_tag5p(88, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and al_equal(hname, "i32-vecp")):
                    return xa_cg_branch_tag5p(184, head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 1) and (al_equal(hname, "u8-vecp") or al_equal(hname, "f64-vecp"))):
                    return xa_cg_branch_tag5p((56 if al_equal(hname, "f64-vecp") else 248), head(args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "eq")):
                    return xa_cg_branch_eq(head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "equal")):
                    return xa_cg_branch_equal(head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "<")):
                    if al_truthy(xa_all_f64_p(args, ctx, mod)):
                        return xa_cg_branch_f64_cmp(expr, "f64<", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                    else:
                        return xa_cg_branch_cmp("l", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, ">")):
                    if al_truthy(xa_all_f64_p(args, ctx, mod)):
                        return xa_cg_branch_f64_cmp(expr, "f64>", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                    else:
                        return xa_cg_branch_cmp("g", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "<=")):
                    return xa_cg_branch_cmp("le", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, ">=")):
                    return xa_cg_branch_cmp("ge", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "=")):
                    if al_truthy(xa_all_f64_p(args, ctx, mod)):
                        return xa_cg_branch_f64_cmp(expr, "f64=", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                    else:
                        return xa_cg_branch_cmp("e", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx<")):
                    return xa_cg_branch_fx_cmp("l", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx>")):
                    return xa_cg_branch_fx_cmp("g", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx<=")):
                    return xa_cg_branch_fx_cmp("le", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx>=")):
                    return xa_cg_branch_fx_cmp("ge", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and al_equal(hname, "fx=")):
                    return xa_cg_branch_fx_cmp("e", head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                elif (al_equal(argc, 2) and
                    (al_equal(hname, "f64<") or al_equal(hname, "f64>") or al_equal(hname, "f64="))):
                    return xa_cg_branch_f64_cmp(expr, hname, head(args), nth(1, args), wanttrue, lbl, ctx, mod)
                else:
                    return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)

# Emit unboxed `ucomisd` floating-point comparison branches (preserving NaN semantics) when both operands unbox to XMM.
def xa_cg_branch_f64_cmp(expr, hname, e1, e2, wanttrue, lbl, ctx, mod):
    if (al_truthy(xa_f64_unboxable_p(e1, ctx, mod, 0)) and
        al_truthy(xa_f64_unboxable_p(e2, ctx, mod, 1))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(e1, 0, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        r2 = xa_cg_f64_unboxed(e2, 1, ctx1, tail(r1))
        ctx2 = xa_ctx_restore_car(saved, r2)
        m0 = tail(r2)
        if al_equal(hname, "f64<"):
            m1 = xa_emit(m0, ucomisd_xx(1, 0))
            cc = ("a" if al_truthy(wanttrue) else "be")
            return cons(ctx2, xa_emit(m1, jcc(cc, lbl)))
        elif al_equal(hname, "f64>"):
            m1 = xa_emit(m0, ucomisd_xx(0, 1))
            cc = ("a" if al_truthy(wanttrue) else "be")
            return cons(ctx2, xa_emit(m1, jcc(cc, lbl)))
        else:
            m1 = xa_emit(m0, ucomisd_xx(0, 1))
            if al_truthy(wanttrue):
                lp = xa_cmod_label(".Lfe", m1)
                lskip = head(lp)
                return cons(ctx2, xa_emit(xa_emit(tail(lp), jcc("b", lskip)), jcc("e", lbl), label(lskip)))
            else:
                m2 = xa_emit(m1, jcc("b", lbl))
                return cons(ctx2, xa_emit(m2, jcc("ne", lbl)))
    else:
        return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)

# Attempt to inline a small user predicate directly into branch context before falling back to value-then-test.
def xa_cg_branch_user_or_fallback(expr, hname, args, wanttrue, lbl, ctx, mod):
    if (al_bool((xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)) is None):
        return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)
    else:
        maxd = (4 if al_truthy(xa_cmod_o2_p(mod)) else 2)
        caninl = (
            al_bool((xa_cmod_xcmprof(mod) is None)) and
            (
                al_bool((xa_fnctx_xfcleaf(ctx) is None)) and
                (
                    al_bool((xa_fnctx_xfcinlinedepth(ctx) < maxd)) and
                    al_bool((not al_equal(hname, xa_fnctx_xfcfn(ctx))))
                )
            )
        )
        if (caninl is None):
            return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)
        else:
            ihit = xa_sb_get(hname, xa_cmod_xcminline(mod))
            if (ihit is None):
                return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)
            else:
                irec = tail(ihit)
                if (al_equal(head(irec), xa_list_len(args)) and
                    al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(hname, mod), args, ctx, mod)) and
                    (xa_fn_needs_ret_guard_p(hname, mod) is None)):
                    return xa_cg_inline_call_branch(hname, irec, args, wanttrue, lbl, ctx, mod)
                else:
                    return xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod)

# Compile `(not x)` / `(null x)` in branch context by inverting `wanttrue` without emitting extra instructions.
def xa_cg_branch_flip(arg, wanttrue, lbl, ctx, mod):
    inv = al_bool((wanttrue is None))
    return xa_cg_branch(arg, inv, lbl, ctx, mod)

# Constant-fold a known truthy/falsy branch condition into either an unconditional `jmp` or a no-op fallthrough.
def xa_cg_branch_const(val, wanttrue, lbl, ctx, mod):
    truthy = al_bool((al_bool((val is None)) is None))
    if (al_equal(truthy, wanttrue) is None):
        return cons(ctx, mod)
    else:
        return cons(ctx, xa_emit(mod, jmp(lbl)))

# Fold unshadowed `t`/`nil` symbols in branch context and delegate bound variables to the general branch test.
def xa_cg_branch_sym(vname, wanttrue, lbl, ctx, mod):
    loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))
    if ((loc is None) and al_equal(vname, "t")):
        return xa_cg_branch_const(True, wanttrue, lbl, ctx, mod)
    elif ((loc is None) and al_equal(vname, "nil")):
        return xa_cg_branch_const(None, wanttrue, lbl, ctx, mod)
    else:
        return xa_cg_branch_fallback(string_to_symbol(vname), wanttrue, lbl, ctx, mod)

# General fallback for branch context: evaluate the expression into rax, compare against `nil` (7), and emit `jcc`.
def xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rr)
    m1 = xa_emit(tail(rr), cmp_ri(0, 7))
    cc = xa_pick_cc("ne", wanttrue)
    m2 = xa_emit(m1, jcc(cc, lbl))
    return cons(ctx1, m2)

# Short-circuit `(and ...)` directly in branch context while propagating narrowed facts across conjuncts.
def xa_cg_branch_and(args, wanttrue, lbl, ctx, mod):
    if (args is None):
        return xa_cg_branch_const(True, wanttrue, lbl, ctx, mod)
    elif (tail(args) is None):
        return xa_cg_branch(head(args), wanttrue, lbl, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        if (wanttrue is None):
            r1 = xa_cg_branch_and_false_loop(args, lbl, ctx, mod)
            return cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        else:
            lp = xa_cmod_label(".Ls", mod)
            lskip = head(lp)
            r1 = xa_cg_branch_and_true_loop(args, lbl, lskip, ctx, tail(lp))
            m2 = xa_emit(tail(r1), label(lskip))
            return cons(xa_ctx_with_fix(head(r1), savedfix), m2)

# Emit jump-on-false short-circuit tests for `(and ...)`, narrowing each subsequent conjunct on the fallthrough path.
def xa_cg_branch_and_false_loop(args, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_branch(head(args), None, lbl, ctx, mod)
        ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_branch_and_false_loop(tail(args), lbl, ctx1, tail(r1))

# Emit jump-on-true short-circuit tests for `(and ...)`, bailing to a local skip label on any false conjunct.
def xa_cg_branch_and_true_loop(args, lbl, lskip, ctx, mod):
    if (tail(args) is None):
        return xa_cg_branch(head(args), True, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_branch(head(args), None, lskip, ctx, mod)
        ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_branch_and_true_loop(tail(args), lbl, lskip, ctx1, tail(r1))

# Short-circuit `(or ...)` directly in branch context while propagating false-branch facts across disjuncts.
def xa_cg_branch_or(args, wanttrue, lbl, ctx, mod):
    if (args is None):
        return xa_cg_branch_const(None, wanttrue, lbl, ctx, mod)
    elif (tail(args) is None):
        return xa_cg_branch(head(args), wanttrue, lbl, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        if al_truthy(wanttrue):
            r1 = xa_cg_branch_or_true_loop(args, lbl, ctx, mod)
            return cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        else:
            lp = xa_cmod_label(".Ls", mod)
            lskip = head(lp)
            r1 = xa_cg_branch_or_false_loop(args, lbl, lskip, ctx, tail(lp))
            m2 = xa_emit(tail(r1), label(lskip))
            return cons(xa_ctx_with_fix(head(r1), savedfix), m2)

# Emit jump-on-true short-circuit tests for `(or ...)`, narrowing falsy facts for each remaining disjunct.
def xa_cg_branch_or_true_loop(args, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_branch(head(args), True, lbl, ctx, mod)
        ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_branch_or_true_loop(tail(args), lbl, ctx1, tail(r1))

# Emit jump-on-false short-circuit tests for `(or ...)`, bailing to a local skip label on any true disjunct.
def xa_cg_branch_or_false_loop(args, lbl, lskip, ctx, mod):
    if (tail(args) is None):
        return xa_cg_branch(head(args), None, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_branch(head(args), True, lskip, ctx, mod)
        ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_branch_or_false_loop(tail(args), lbl, lskip, ctx1, tail(r1))

# Emit a 3-bit low-tag branch check (with static folding when the operand's type is already known).
def xa_cg_branch_tagp(tag, arg, wanttrue, lbl, ctx, mod):
    fold = xa_static_tagp_fold(tag, arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_branch_const(al_equal(fold, 1), wanttrue, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), lea_rm(1, 0, (0 - tag)))
        m2 = xa_emit(m1, test_ri(1, 7))
        cc = xa_pick_cc("e", wanttrue)
        m3 = xa_emit(m2, jcc(cc, lbl))
        return cons(ctx1, m3)

# Emit a branch check for `numberp` (fixnum low tag 0 or bignum low tag 6), folding statically when type is known.
def xa_cg_branch_nump_on(arg, wanttrue, lbl, ctx, mod):
    fold = xa_static_nump_fold(arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_branch_const(al_equal(fold, 1), wanttrue, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m0 = tail(r1)
        if al_truthy(wanttrue):
            return xa_cg_branch_nump_true_to(lbl, ctx1, m0)
        else:
            lp = xa_cmod_label(".Ln", m0)
            lok = head(lp)
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(lp), test_ri(0, 7)),
                    jcc("e", lok),
                    lea_rm(1, 0, -6),
                    test_ri(1, 7),
                    jcc("ne", lbl),
                    label(lok)
                )
            )

# Emit the jump-on-true sequence for `numberp` testing both fixnum (tag 0) and bignum (tag 6).
def xa_cg_branch_nump_true_to(lbl, ctx, mod):
    return cons(
        ctx,
        xa_emit(mod, test_ri(0, 7), jcc("e", lbl), lea_rm(1, 0, -6), test_ri(1, 7), jcc("e", lbl))
    )

# Emit a fused `(eq a b)` conditional branch using immediate, register-direct, or single-load compares before falling back to `pair-args`.
def xa_cg_branch_eq(e1, e2, wanttrue, lbl, ctx, mod):
    imm2 = xa_small_eq_imm(e2, ctx)
    if (al_bool((imm2 is None)) is None):
        return xa_cg_branch_eq_imm(e1, tail(imm2), wanttrue, lbl, ctx, mod)
    else:
        imm1 = xa_small_eq_imm(e1, ctx)
        if (al_bool((imm1 is None)) is None):
            return xa_cg_branch_eq_imm(e2, tail(imm1), wanttrue, lbl, ctx, mod)
        else:
            r1 = xa_cg_reg_atom(e1, ctx)
            r2 = xa_cg_reg_atom(e2, ctx)
            cc = xa_pick_cc("e", wanttrue)
            if ((not (r1 is None)) and (not (r2 is None))):
                return cons(ctx, xa_emit(mod, cmp_rr(r1, r2), jcc(cc, lbl)))
            elif (not (r2 is None)):
                saved = xa_fnctx_xfcslot(ctx)
                res1 = xa_cg_expr(e1, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res1)
                return cons(ctx1, xa_emit(tail(res1), cmp_rr(0, r2), jcc(cc, lbl)))
            elif ((not (r1 is None)) and al_truthy(xa_cg_callee_saved_p(r1))):
                saved = xa_fnctx_xfcslot(ctx)
                res2 = xa_cg_expr(e2, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res2)
                return cons(ctx1, xa_emit(tail(res2), cmp_rr(0, r1), jcc(cc, lbl)))
            elif al_truthy(xa_atom_in_p(e2, ctx)):
                saved = xa_fnctx_xfcslot(ctx)
                res1 = xa_cg_expr(e1, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res1)
                m1 = xa_emit_atom_into(e2, 1, ctx1, tail(res1))
                return cons(ctx1, xa_emit(m1, cmp_rr(0, 1), jcc(cc, lbl)))
            else:
                pr = xa_cg_pair_args(e1, e2, ctx, mod)
                m1 = xa_emit(tail(pr), cmp_rr(7, 6))
                m2 = xa_emit(m1, jcc(cc, lbl))
                return cons(head(pr), m2)

# Emit a fused immediate equality branch (`cmp rax, imm` + `jcc`).
def xa_cg_branch_eq_imm(expr, imm, wanttrue, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m1 = xa_emit(tail(r1), cmp_ri(0, imm))
    cc = xa_pick_cc("e", wanttrue)
    m2 = xa_emit(m1, jcc(cc, lbl))
    return cons(ctx1, m2)

# Emit a fused `(equal a b)` branch, specializing for `eq`-only literals, empty/1-char/constant strings, or `rt_equal_bool`.
def xa_cg_branch_equal(e1, e2, wanttrue, lbl, ctx, mod):
    if (al_truthy(xa_eq_only_lit_p(e2, ctx)) or al_truthy(xa_eq_only_lit_p(e1, ctx))):
        return xa_cg_branch_eq(e1, e2, wanttrue, lbl, ctx, mod)
    elif (stringp(e2) and al_equal(al_len(e2), 1)):
        return xa_cg_branch_eq_ch1(e1, char_code(e2), wanttrue, lbl, ctx, mod)
    elif (stringp(e1) and al_equal(al_len(e1), 1)):
        return xa_cg_branch_eq_ch1(e2, char_code(e1), wanttrue, lbl, ctx, mod)
    elif (stringp(e2) and al_equal(al_len(e2), 0)):
        return xa_cg_branch_eq_str0(e1, wanttrue, lbl, ctx, mod)
    elif (stringp(e1) and al_equal(al_len(e1), 0)):
        return xa_cg_branch_eq_str0(e2, wanttrue, lbl, ctx, mod)
    elif stringp(e2):
        return xa_cg_branch_eq_cstr(e1, e2, wanttrue, lbl, ctx, mod)
    elif stringp(e1):
        return xa_cg_branch_eq_cstr(e2, e1, wanttrue, lbl, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        return cons(
            head(pr),
            xa_emit(tail(pr), call("rt_equal_bool"), cmp_ri(0, 0), jcc(xa_pick_cc("ne", wanttrue), lbl))
        )

# Emit an inline empty-string equality branch checking string low tag (2) and zero byte length without calling `rt_equal_bool`.
def xa_cg_branch_eq_str0(expr, wanttrue, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = tail(r1)
    if (wanttrue is None):
        return xa_cg_branch_eq_str0_false_to(lbl, ctx1, m0)
    else:
        lp = xa_cmod_label(".Lf", m0)
        lfail = head(lp)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp), lea_rm(1, 0, -2)),
                test_ri(1, 7),
                jcc("ne", lfail),
                mov_rm(1, 0, 6),
                cmp_ri(1, 0),
                jcc("e", lbl),
                label(lfail)
            )
        )

# Emit the jump-on-false sequence for empty-string equality (jump if non-string tag or non-zero byte length).
def xa_cg_branch_eq_str0_false_to(lbl, ctx, mod):
    return cons(
        ctx,
        xa_emit(
            mod,
            lea_rm(1, 0, -2),
            test_ri(1, 7),
            jcc("ne", lbl),
            mov_rm(1, 0, 6),
            cmp_ri(1, 0),
            jcc("ne", lbl)
        )
    )

# Emit a fast-reject constant-string equality branch checking pointer eq, string tag, length, and first byte before `rt_equal_bool`.
def xa_cg_branch_eq_cstr(expr, lit, wanttrue, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = xa_cg_str_into(lit, 6, tail(r1))
    slen = al_len(lit)
    c0 = char_code(string_ref(lit, 0))
    if al_truthy(wanttrue):
        return xa_cg_branch_eq_cstr_true_with(slen, c0, lbl, ctx1, m0)
    else:
        lp = xa_cmod_label(".Lk", m0)
        lok = head(lp)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp), cmp_rr(0, 6)),
                jcc("e", lok),
                lea_rm(1, 0, -2),
                test_ri(1, 7),
                jcc("ne", lbl),
                mov_rm(1, 0, 6),
                cmp_ri(1, slen),
                jcc("ne", lbl),
                movzx_rm8(1, 0, 14),
                cmp_ri(1, c0),
                jcc("ne", lbl),
                mov_rr(7, 0),
                call("rt_equal_bool"),
                cmp_ri(0, 0),
                jcc("e", lbl),
                label(lok)
            )
        )

# Emit the jump-on-true path of a constant-string equality branch using pointer, length, and first-byte prefilters.
def xa_cg_branch_eq_cstr_true_with(slen, c0, lbl, ctx, mod):
    lp = xa_cmod_label(".Lf", mod)
    lfail = head(lp)
    return cons(
        ctx,
        xa_emit(
            xa_emit(tail(lp), cmp_rr(0, 6)),
            jcc("e", lbl),
            lea_rm(1, 0, -2),
            test_ri(1, 7),
            jcc("ne", lfail),
            mov_rm(1, 0, 6),
            cmp_ri(1, slen),
            jcc("ne", lfail),
            movzx_rm8(1, 0, 14),
            cmp_ri(1, c0),
            jcc("ne", lfail),
            mov_rr(7, 0),
            call("rt_equal_bool"),
            cmp_ri(0, 0),
            jcc("ne", lbl),
            label(lfail)
        )
    )

# Emit a completely inline equality branch against a 1-byte string literal (checking string tag, len == 1, and byte 0).
def xa_cg_branch_eq_ch1(expr, chcode, wanttrue, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = tail(r1)
    if (wanttrue is None):
        return xa_cg_branch_eq_ch1_false_against(chcode, lbl, ctx1, m0)
    else:
        lp = xa_cmod_label(".Lf", m0)
        lfail = head(lp)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp), lea_rm(1, 0, -2)),
                test_ri(1, 7),
                jcc("ne", lfail),
                mov_rm(1, 0, 6),
                cmp_ri(1, 1),
                jcc("ne", lfail),
                movzx_rm8(1, 0, 14),
                cmp_ri(1, chcode),
                jcc("e", lbl),
                label(lfail)
            )
        )

# Emit the jump-on-false path for 1-byte string equality without calling `rt_equal_bool`.
def xa_cg_branch_eq_ch1_false_against(chcode, lbl, ctx, mod):
    return cons(
        ctx,
        xa_emit(
            mod,
            lea_rm(1, 0, -2),
            test_ri(1, 7),
            jcc("ne", lbl),
            mov_rm(1, 0, 6),
            cmp_ri(1, 1),
            jcc("ne", lbl),
            movzx_rm8(1, 0, 14),
            cmp_ri(1, chcode),
            jcc("ne", lbl)
        )
    )

# <= and >= never accept a pair of boxed f64 (typed f64 <= / >= is an error), so they use rt_cmp_i; < > = use rt_cmp.
def xa_cmp_callee(cc):
    if (al_equal(cc, "le") or al_equal(cc, "ge")):
        return "rt_cmp_i"
    else:
        return "rt_cmp"

# Emit a fused numeric comparison branch with inline fixnum fast path and cold-path `rt_cmp`/`rt_cmp_i` fallback (handling NaN).
def xa_cg_branch_cmp(cc, e1, e2, wanttrue, lbl, ctx, mod):
    jccuse = xa_pick_cc(cc, wanttrue)
    if al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_branch_cmp_imm(jccuse, e1, e2, lbl, ctx, mod)
    elif (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_branch_cmp_fast(jccuse, e1, e2, lbl, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        ctx1 = head(pr)
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Lp", tail(lp1))
        lpass = head(lp2)
        lp3 = xa_cmod_label(".Ln", tail(lp2))
        lnan = head(lp3)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp3), mov_rr(0, 7)),
                or_rr(0, 6),
                test_ri(0, 7),
                jcc("ne", lslow),
                cmp_rr(7, 6),
                jcc(jccuse, lbl),
                label(lpass),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([9, xa_cmp_callee(cc)]),
                xa_cmod_emit_cold([10, 0, 2]),
                xa_cmod_emit_cold([5, "e", lnan]),
                xa_cmod_emit_cold([10, 0, 0]),
                xa_cmod_emit_cold([5, jccuse, lbl]),
                xa_cmod_emit_cold([7, lpass]),
                xa_cmod_emit_cold([0, lnan]),
                xa_cmod_emit_cold([7, (lpass if al_truthy(wanttrue) else lbl)])
            )
        )

# Fast path for fused comparison branches when both operands are statically proven fixnums.
def xa_cg_branch_cmp_fast(jccuse, e1, e2, lbl, ctx, mod):
    r1 = xa_cg_reg_atom(e1, ctx)
    r2 = xa_cg_reg_atom(e2, ctx)
    if ((al_bool((r1 is None)) is None) and (al_bool((r2 is None)) is None)):
        return cons(ctx, xa_emit(mod, cmp_rr(r1, r2), jcc(jccuse, lbl)))
    elif ((al_bool((r2 is None)) is None) and
        (al_truthy(xa_atom_in_p(e1, ctx)) or al_truthy(xa_cg_callee_saved_p(r2)))):
        saved = xa_fnctx_xfcslot(ctx)
        ev = (
            cons(ctx, xa_emit_atom_into(e1, 0, ctx, mod))
            if al_truthy(xa_atom_in_p(e1, ctx))
            else (lambda rr: cons(xa_ctx_restore_car(saved, rr), tail(rr)))(xa_cg_expr(e1, None, ctx, mod))
        )
        return cons(head(ev), xa_emit(tail(ev), cmp_rr(0, r2), jcc(jccuse, lbl)))
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        return cons(head(pr), xa_emit(xa_emit(tail(pr), cmp_rr(7, 6)), jcc(jccuse, lbl)))

# Emit a fused comparison branch against a small fixnum immediate with a cold `rt_cmp` slow path for non-fixnums.
def xa_cg_branch_cmp_imm(jccuse, e1, k, lbl, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_branch_cmp_imm_fast(jccuse, e1, k, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Lp", tail(lp1))
        lpass = head(lp2)
        k8 = (k * 8)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), test_ri(0, 7)),
                jcc("ne", lslow),
                cmp_ri(0, k8),
                jcc(jccuse, lbl),
                label(lpass),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([1, 7, 0]),
                xa_cmod_emit_cold([4, 6, k8]),
                xa_cmod_emit_cold([9, "rt_cmp"]),
                xa_cmod_emit_cold([10, 0, 0]),
                xa_cmod_emit_cold([5, jccuse, lbl]),
                xa_cmod_emit_cold([7, lpass])
            )
        )

# Fast path for immediate comparison branches when the operand is statically proven to be a fixnum.
def xa_cg_branch_cmp_imm_fast(jccuse, e1, k, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    k8 = (k * 8)
    return cons(ctx1, xa_emit(xa_emit(tail(r1), cmp_ri(0, k8)), jcc(jccuse, lbl)))

# Left-fold an n-ary `f64` arithmetic call into nested binary calls so unboxed XMM codegen can compile it.
def xa_f64_left_fold(fsym, acc, rem):
    if (rem is None):
        return acc
    else:
        return xa_f64_left_fold(fsym, [fsym, acc, head(rem)], tail(rem))

# Compile an n-ary all-`f64` `+`, `*`, or `-` call by left-folding it into binary `f64` builtin expressions.
def xa_cg_f64_arith_fold(fop, args, intail, ctx, mod):
    folded = xa_f64_left_fold(string_to_symbol(fop), head(args), tail(args))
    return xa_cg_f64_builtin(fop, xa_builtin_info(fop), tail(folded), 2, intail, ctx, mod)

# Specialize polymorphic `(len x)` by static operand type into inline string/vec/typed-vec/map/slice length loads or runtime calls.
def xa_cg_poly_len(a0, args, intail, ctx, mod):
    ty = xa_expr_type(a0, ctx, mod)
    if al_equal(ty, "str"):
        return xa_cg_inline_strlen_on(a0, intail, ctx, mod)
    elif (al_equal(ty, "vec") or
        al_truthy(xa_adt_type_p(ty, mod)) or
        (stringp(ty) and numberp(xa_typ_struct_nf(ty, mod)))):
        return xa_cg_inline_veclen_on(a0, intail, ctx, mod)
    elif al_equal(ty, "i64-vec"):
        return xa_cg_inline_i64veclen_on(a0, intail, ctx, mod)
    elif al_equal(ty, "f32-vec"):
        return xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", a0, intail, ctx, mod)
    elif al_equal(ty, "i32-vec"):
        return xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", a0, intail, ctx, mod)
    elif al_equal(ty, "u8-vec"):
        return xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", a0, intail, ctx, mod)
    elif al_equal(ty, "map"):
        return xa_cg_inline_tag5len(168, "rt_b_map_len", a0, intail, ctx, mod)
    elif al_equal(ty, "slice"):
        return xa_cg_inline_tag5len_off(200, 19, "rt_b_slice_len", a0, intail, ctx, mod)
    elif al_equal(ty, "f64-vec"):
        return xa_cg_fixed1("rt_b_f64_vec_len", args, intail, ctx, mod)
    elif (al_equal(ty, "pair") or al_equal(ty, "list")):
        return xa_cg_fixed1("rt_b_length", args, intail, ctx, mod)
    else:
        return xa_cg_fixed1("rt_b_len", args, intail, ctx, mod)

# Specialize polymorphic `(at c i)` by static container type into inline byte, vector, typed-vec, slice, `f64-vec`, or `nth` indexing.
def xa_cg_poly_at(args, intail, ctx, mod):
    c = head(args)
    i = nth(1, args)
    ty = xa_expr_type(c, ctx, mod)
    if al_equal(ty, "str"):
        return xa_cg_inline_cca_over(args, intail, ctx, mod)
    elif (al_equal(ty, "vec") or
        al_truthy(xa_adt_type_p(ty, mod)) or
        (stringp(ty) and numberp(xa_typ_struct_nf(ty, mod)))):
        return xa_cg_inline_vecref_over(args, intail, ctx, mod)
    elif al_equal(ty, "i64-vec"):
        return xa_cg_inline_i64vecref_over(args, intail, ctx, mod)
    elif al_equal(ty, "f32-vec"):
        return xa_cg_fixed2("rt_b_f32_vec_ref", args, intail, ctx, mod)
    elif al_equal(ty, "i32-vec"):
        return xa_cg_inline_pvecref_over("i32-vec", 184, True, "rt_b_i32_vec_ref", args, intail, ctx, mod)
    elif al_equal(ty, "u8-vec"):
        return xa_cg_inline_pvecref_over("u8-vec", 248, None, "rt_b_u8_vec_ref", args, intail, ctx, mod)
    elif al_equal(ty, "slice"):
        return xa_cg_inline_sliceref_over(args, intail, ctx, mod)
    elif al_equal(ty, "f64-vec"):
        return xa_cg_f64_builtin("f64-vec-ref", xa_builtin_info("f64-vec-ref"), args, 2, intail, ctx, mod)
    elif (al_equal(ty, "pair") or al_equal(ty, "list")):
        return xa_cg_try_inline_nth_over([i, c], intail, ctx, mod)
    else:
        return xa_cg_fixed2("rt_b_at", args, intail, ctx, mod)

# Specialize polymorphic `(put c k v)` to FBIP in-place updates when uniquely owned, or to type-specific map/vector update helpers.
def xa_cg_poly_put(args, intail, ctx, mod):
    flbl = xa_cg_fbip_put_lbl(xa_cg_unique_expr_base(head(args), ctx, mod))
    if (not (flbl is None)):
        return xa_cg_fixed3(flbl, args, intail, ctx, mod)
    else:
        ty = xa_expr_type(head(args), ctx, mod)
        if al_equal(ty, "map"):
            return xa_cg_fixed3("rt_b_map_put", args, intail, ctx, mod)
        elif al_equal(ty, "i64-vec"):
            return xa_cg_fixed3("rt_b_i64_vec_set", args, intail, ctx, mod)
        elif al_equal(ty, "f64-vec"):
            return xa_cg_fixed3("rt_b_f64_vec_set", args, intail, ctx, mod)
        elif al_equal(ty, "f32-vec"):
            return xa_cg_fixed3("rt_b_f32_vec_set", args, intail, ctx, mod)
        elif al_equal(ty, "i32-vec"):
            return xa_cg_fixed3("rt_b_i32_vec_set", args, intail, ctx, mod)
        elif al_equal(ty, "u8-vec"):
            return xa_cg_fixed3("rt_b_u8_vec_set", args, intail, ctx, mod)
        elif (al_equal(ty, "vec") or
            al_truthy(xa_adt_type_p(ty, mod)) or
            (stringp(ty) and numberp(xa_typ_struct_nf(ty, mod)))):
            return xa_cg_fixed3("rt_b_vec_set", args, intail, ctx, mod)
        else:
            return xa_cg_fixed3("rt_b_put", args, intail, ctx, mod)

# Specialize polymorphic `(str x)` by static type (no-op for strings, direct int/f64/sym/slice converters otherwise).
def xa_cg_poly_str(a0, args, intail, ctx, mod):
    ty = xa_expr_type(a0, ctx, mod)
    if al_equal(ty, "str"):
        return xa_cg_expr(a0, intail, ctx, mod)
    elif al_equal(ty, 1):
        return xa_cg_fixed1("rt_b_number_to_string", args, intail, ctx, mod)
    elif al_equal(ty, "f64"):
        return xa_cg_fixed1("rt_b_f64_to_str", args, intail, ctx, mod)
    elif al_equal(ty, "sym"):
        return xa_cg_fixed1("rt_b_symbol_to_string", args, intail, ctx, mod)
    elif al_equal(ty, "slice"):
        return xa_cg_fixed1("rt_b_slice_to_string", args, intail, ctx, mod)
    else:
        return xa_cg_fixed1("rt_b_str", args, intail, ctx, mod)

# Specialize polymorphic `(sym x)` by static type (no-op for symbols, direct string/slice-to-symbol converters otherwise).
def xa_cg_poly_sym(a0, args, intail, ctx, mod):
    ty = xa_expr_type(a0, ctx, mod)
    if al_equal(ty, "sym"):
        return xa_cg_expr(a0, intail, ctx, mod)
    elif al_equal(ty, "str"):
        return xa_cg_fixed1("rt_b_string_to_symbol", args, intail, ctx, mod)
    elif al_equal(ty, "slice"):
        return xa_cg_fixed1("rt_b_slice_to_symbol", args, intail, ctx, mod)
    else:
        return xa_cg_fixed1("rt_b_sym", args, intail, ctx, mod)

# Specialize polymorphic `(int x)` by static type (no-op for fixnums, inline `f64->int`, or string parser).
def xa_cg_poly_int(a0, args, intail, ctx, mod):
    ty = xa_expr_type(a0, ctx, mod)
    if al_equal(ty, 1):
        return xa_cg_expr(a0, intail, ctx, mod)
    elif al_equal(ty, "f64"):
        return xa_cg_f64_builtin("f64->int", xa_builtin_info("f64->int"), args, 1, intail, ctx, mod)
    elif al_equal(ty, "str"):
        return xa_cg_fixed1("rt_b_string_to_number", args, intail, ctx, mod)
    else:
        return xa_cg_fixed1("rt_b_int", args, intail, ctx, mod)

# Dispatch overloaded numeric operators (`+`, `-`, `*`, `/`, `<`, `>`, `=`) to unboxed `f64` codegen when all arguments are `f64`.
def xa_cg_builtin_poly_f64(hname, args, argc, intail, ctx, mod):
    if (al_equal(hname, "+") and (argc >= 2) and al_truthy(xa_all_f64_p(args, ctx, mod))):
        return xa_cg_f64_arith_fold("f64+", args, intail, ctx, mod)
    elif (al_equal(hname, "*") and (argc >= 2) and al_truthy(xa_all_f64_p(args, ctx, mod))):
        return xa_cg_f64_arith_fold("f64*", args, intail, ctx, mod)
    elif (al_equal(hname, "-") and (argc >= 3) and al_truthy(xa_all_f64_p(args, ctx, mod))):
        return xa_cg_f64_arith_fold("f64-", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_truthy(xa_all_f64_p(args, ctx, mod))):
        if al_equal(hname, "-"):
            return xa_cg_f64_builtin("f64-", xa_builtin_info("f64-"), args, 2, intail, ctx, mod)
        elif al_equal(hname, "/"):
            return xa_cg_f64_builtin("f64/", xa_builtin_info("f64/"), args, 2, intail, ctx, mod)
        elif al_equal(hname, "<"):
            return xa_cg_f64_builtin("f64<", xa_builtin_info("f64<"), args, 2, intail, ctx, mod)
        elif al_equal(hname, ">"):
            return xa_cg_f64_builtin("f64>", xa_builtin_info("f64>"), args, 2, intail, ctx, mod)
        elif al_equal(hname, "="):
            return xa_cg_f64_builtin("f64=", xa_builtin_info("f64="), args, 2, intail, ctx, mod)
        else:
            return None
    else:
        return None

# Dispatch polymorphic and short-alias builtins (`cat`, `byte`, `sub`, `get`, `has`, `del`, `len`, `at`, `put`, `str`, `sym`, `int`, f64 ops).
def xa_cg_builtin_poly(hname, args, argc, intail, ctx, mod):
    if al_equal(hname, "cat"):
        if al_equal(argc, 0):
            return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_rrip(0, "rt_val_empty_str"))))
        elif al_equal(argc, 1):
            return xa_cg_cat1(head(args), intail, ctx, mod)
        elif al_equal(argc, 2):
            return xa_cg_fixed2("rt_str_append2", args, intail, ctx, mod)
        else:
            return xa_cg_variadic_builtin("rt_b_string_append", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "byte")):
        return xa_cg_inline_cca_over(args, intail, ctx, mod)
    elif (al_equal(argc, 3) and al_equal(hname, "sub")):
        return xa_cg_fixed3("rt_b_substring", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "get")):
        if (al_truthy(xa_cmod_o2_p(mod)) and al_equal(xa_expr_type(head(args), ctx, mod), "map")):
            return xa_cg_inline_map_get_has("rt_b_map_get_raw", args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_map_get", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "has")):
        if (al_truthy(xa_cmod_o2_p(mod)) and al_equal(xa_expr_type(head(args), ctx, mod), "map")):
            return xa_cg_inline_map_get_has("rt_b_map_has_raw", args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_map_has", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "del")):
        return xa_cg_fixed2("rt_b_map_del", args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "len")):
        return xa_cg_poly_len(head(args), args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "at")):
        return xa_cg_poly_at(args, intail, ctx, mod)
    elif (al_equal(argc, 3) and al_equal(hname, "put")):
        return xa_cg_poly_put(args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "str")):
        return xa_cg_poly_str(head(args), args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "sym")):
        return xa_cg_poly_sym(head(args), args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "int")):
        return xa_cg_poly_int(head(args), args, intail, ctx, mod)
    else:
        return xa_cg_builtin_poly_f64(hname, args, argc, intail, ctx, mod)

# Entry point for builtin call codegen: enforce fixed arity (emitting `rt_err_arity` on mismatch) before specialized lowering.
def xa_cg_builtin(hname, binfo, args, intail, ctx, mod):
    argc = xa_list_len(args)
    barity = head(binfo)
    if (numberp(barity) and (barity >= 0) and (not al_equal(argc, barity))):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, call("rt_err_arity"))))
    else:
        return xa_cg_builtin_checked(hname, binfo, args, argc, intail, ctx, mod)

# Main builtin codegen dispatcher routing each builtin to its inline fast path, FBIP variant, `f64` path, or fixed/variadic runtime call.
def xa_cg_builtin_checked(hname, binfo, args, argc, intail, ctx, mod):
    _chk_argc = argc
    poly = xa_cg_builtin_poly(hname, args, argc, intail, ctx, mod)
    if (al_bool((poly is None)) is None):
        return poly
    elif al_equal(hname, "list"):
        return xa_cg_inline_list(args, intail, ctx, mod)
    elif al_equal(hname, "vec"):
        return xa_cg_vec(args, intail, ctx, mod)
    elif al_equal(hname, "+"):
        return xa_cg_arith_add(args, intail, ctx, mod)
    elif al_equal(hname, "-"):
        return xa_cg_arith_sub(args, intail, ctx, mod)
    elif al_equal(hname, "*"):
        return xa_cg_arith_mul(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "/")):
        return xa_cg_arith_divmod(None, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "mod")):
        return xa_cg_arith_divmod(True, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "string-append") and al_equal(argc, 0)):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_rrip(0, "rt_val_empty_str"))))
    elif (al_equal(hname, "string-append") and al_equal(argc, 1)):
        return xa_cg_cat1(head(args), intail, ctx, mod)
    elif (al_equal(hname, "string-append") and al_equal(argc, 2)):
        return xa_cg_fixed2("rt_str_append2", args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "car")):
        return xa_cg_inline_carcdr(7, "rt_b_car", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "cdr")):
        return xa_cg_inline_carcdr(15, "rt_b_cdr", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "cadr")):
        return xa_cg_inline_carcdr2(15, "rt_b_cdr", 7, "rt_b_car", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "cddr")):
        return xa_cg_inline_carcdr2(15, "rt_b_cdr", 15, "rt_b_cdr", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "caar")):
        return xa_cg_inline_carcdr2(7, "rt_b_car", 7, "rt_b_car", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "cdar")):
        return xa_cg_inline_carcdr2(7, "rt_b_car", 15, "rt_b_cdr", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "null")):
        return xa_cg_inline_null_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "not")):
        return xa_cg_inline_null_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "pairp")):
        return xa_cg_inline_tagp(1, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "symbolp")):
        return xa_cg_inline_tagp(3, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "stringp")):
        return xa_cg_inline_tagp(2, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "numberp")):
        return xa_cg_inline_nump_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "functionp")):
        return xa_cg_inline_tagp(4, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "string-length")):
        return xa_cg_inline_strlen_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "char-code")):
        return xa_cg_inline_charcode_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "nth")):
        return xa_cg_try_inline_nth_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "string-ref")):
        return xa_cg_inline_sref_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "cons")):
        return xa_cg_inline_cons_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "eq")):
        return xa_cg_inline_eq_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "equal")):
        return xa_cg_inline_equal_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "<")):
        return xa_cg_inline_cmp("l", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, ">")):
        return xa_cg_inline_cmp("g", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "<=")):
        return xa_cg_inline_cmp("le", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, ">=")):
        return xa_cg_inline_cmp("ge", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "=")):
        return xa_cg_inline_cmp("e", args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "vecp")):
        return xa_cg_inline_tag5p(104, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "mapp")):
        return xa_cg_inline_tag5p(168, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "pidp")):
        return xa_cg_inline_tag5p(72, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "slicep")):
        return xa_cg_inline_tag5p(200, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "f64p")):
        return xa_cg_inline_tag5p(216, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "i64-vecp")):
        return xa_cg_inline_tag5p(136, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "f32-vecp")):
        return xa_cg_inline_tag5p(88, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "i32-vecp")):
        return xa_cg_inline_tag5p(184, head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and (al_equal(hname, "u8-vecp") or al_equal(hname, "f64-vecp"))):
        return xa_cg_inline_tag5p((56 if al_equal(hname, "f64-vecp") else 248), head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "vec-len")):
        return xa_cg_inline_veclen_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "i64-vec-len")):
        return xa_cg_inline_i64veclen_on(head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "f32-vec-len")):
        return xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "i32-vec-len")):
        return xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "u8-vec-len")):
        return xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "map-len")):
        return xa_cg_inline_tag5len(168, "rt_b_map_len", head(args), intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "slice-len")):
        return xa_cg_inline_tag5len_off(200, 19, nth(1, binfo), head(args), intail, ctx, mod)
    elif (al_equal(argc, 2) and (al_equal(hname, "vec-ref") or al_equal(hname, "__xa_par_ref"))):
        return xa_cg_inline_vecref_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "i64-vec-ref")):
        return xa_cg_inline_i64vecref_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "i32-vec-ref")):
        return xa_cg_inline_pvecref_over("i32-vec", 184, True, "rt_b_i32_vec_ref", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "u8-vec-ref")):
        return xa_cg_inline_pvecref_over("u8-vec", 248, None, "rt_b_u8_vec_ref", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and
        al_equal(hname, "map-get") and
        al_truthy(xa_cmod_o2_p(mod)) and
        al_equal(xa_expr_type(head(args), ctx, mod), "map")):
        return xa_cg_inline_map_get_has("rt_b_map_get_raw", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and
        al_equal(hname, "map-has") and
        al_truthy(xa_cmod_o2_p(mod)) and
        al_equal(xa_expr_type(head(args), ctx, mod), "map")):
        return xa_cg_inline_map_get_has("rt_b_map_has_raw", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "slice-ref")):
        return xa_cg_inline_sliceref_over(args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "char-code-at")):
        return xa_cg_inline_cca_over(args, intail, ctx, mod)
    elif (al_equal(argc, 3) and al_equal(hname, "string-eq-at")):
        return xa_cg_fixed3("rt_b_string_eq_at", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "slice-eq")):
        return xa_cg_fixed2("rt_b_slice_eq", args, intail, ctx, mod)
    elif (al_equal(hname, "fx+") and al_equal(argc, 2)):
        return xa_cg_inline_fxaddsub(23, 11, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fx-") and al_equal(argc, 1)):
        return xa_cg_inline_fxneg_on(head(args), intail, ctx, mod)
    elif (al_equal(hname, "fx-") and al_equal(argc, 2)):
        return xa_cg_inline_fxaddsub(24, 12, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fx*") and al_equal(argc, 2)):
        return xa_cg_inline_fxmul_on(head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fx/") and al_equal(argc, 2)):
        return xa_cg_inline_fxdivmod(None, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fxmod") and al_equal(argc, 2)):
        return xa_cg_inline_fxdivmod(True, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fx<") and al_equal(argc, 2)):
        return xa_cg_inline_fxcmp("l", args, intail, ctx, mod)
    elif (al_equal(hname, "fx>") and al_equal(argc, 2)):
        return xa_cg_inline_fxcmp("g", args, intail, ctx, mod)
    elif (al_equal(hname, "fx<=") and al_equal(argc, 2)):
        return xa_cg_inline_fxcmp("le", args, intail, ctx, mod)
    elif (al_equal(hname, "fx>=") and al_equal(argc, 2)):
        return xa_cg_inline_fxcmp("ge", args, intail, ctx, mod)
    elif (al_equal(hname, "fx=") and al_equal(argc, 2)):
        return xa_cg_inline_fxcmp("e", args, intail, ctx, mod)
    elif (al_equal(hname, "fxand") and al_equal(argc, 2)):
        return xa_cg_inline_fxbit(26, 31, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fxor") and al_equal(argc, 2)):
        return xa_cg_inline_fxbit(25, 32, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fxxor") and al_equal(argc, 2)):
        return xa_cg_inline_fxbit(27, 33, head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fxshl") and al_equal(argc, 2)):
        return xa_cg_inline_fxshl_on(head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(hname, "fxshr") and al_equal(argc, 2)):
        return xa_cg_inline_fxshr_on(head(args), nth(1, args), intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "bytes-skip-ws")):
        if al_truthy(xa_cmod_o2_p(mod)):
            return xa_cg_inline_bytes_skip_ws_over(args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_bytes_skip_ws", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "bytes-u32-at")):
        if al_truthy(xa_cmod_o2_p(mod)):
            return xa_cg_inline_bytes_at_over(4, 0, args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_bytes_u32_at", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "bytes-u64-at")):
        if al_truthy(xa_cmod_o2_p(mod)):
            return xa_cg_inline_bytes_at_over(8, 1, args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_bytes_u64_at", args, intail, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "bytes-i64-at")):
        if al_truthy(xa_cmod_o2_p(mod)):
            return xa_cg_inline_bytes_at_over(8, 2, args, intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_b_bytes_i64_at", args, intail, ctx, mod)
    elif (al_equal(argc, 3) and al_equal(hname, "bytes-find-byte")):
        if ((xa_env_has_xmm_p(xa_fnctx_xfcenv(ctx)) is None) and
            al_equal(xa_expr_type(head(args), ctx, mod), "str") and
            al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod)) and
            al_truthy(xa_expr_fixnum_p(nth(2, args), ctx, mod))):
            return xa_cg_fixed3("rt_b_bytes_find_byte_raw", args, intail, ctx, mod)
        else:
            return xa_cg_fixed3("rt_b_bytes_find_byte", args, intail, ctx, mod)
    elif (al_equal(argc, 1) and al_equal(hname, "reverse")):
        if (al_truthy(xa_cmod_o2_p(mod)) and
            symbolp(head(args)) and
            al_truthy(xa_unshadowed_builtin_p("reverse", ctx, mod)) and
            al_truthy((
                lambda pname:
                    (
                        al_equal(xa_env_count_name(pname, xa_fnctx_xfcenv(ctx), 0), 1)
                        if al_truthy(xa_o2_param_rlin_p(xa_fnctx_xfcfn(ctx), pname, mod))
                        else None
                    )
            )(str(head(args))))):
            return xa_cg_fixed1("rt_fbip_reverse", args, intail, ctx, mod)
        else:
            return xa_cg_fixed1("rt_b_reverse", args, intail, ctx, mod)
    elif (al_equal(hname, "funcall") and (argc >= 1)):
        return xa_cg_indirect_call(head(args), tail(args), intail, ctx, mod)
    elif al_equal(hname, "apply"):
        return xa_cg_apply_builtin_over(args, intail, ctx, mod)
    elif al_truthy(xa_f64_builtin_name_p(hname)):
        return xa_cg_f64_builtin(hname, binfo, args, argc, intail, ctx, mod)
    else:
        barity = head(binfo)
        flbl = nth(1, binfo)
        if al_equal(barity, -1):
            return xa_cg_variadic_builtin(flbl, args, intail, ctx, mod)
        elif al_equal(argc, 0):
            return xa_cg_fixed0(flbl, intail, ctx, mod)
        elif al_equal(argc, 1):
            return xa_cg_fixed1(flbl, args, intail, ctx, mod)
        elif al_equal(argc, 2):
            return xa_cg_fixed2(flbl, args, intail, ctx, mod)
        elif al_equal(argc, 4):
            return xa_cg_fixed4(flbl, args, intail, ctx, mod)
        else:
            fblbl = xa_cg_fbip_3arg_lbl(hname, args, ctx, mod)
            return xa_cg_fixed3((flbl if (fblbl is None) else fblbl), args, intail, ctx, mod)

# Emit an inline HAMT root-level symbol-key probe for `-O2` `map-get`/`map-has` with cold-path fallbacks for collisions/non-symbols.
def xa_cg_inline_map_get_has(rawlbl, args, intail, ctx, mod):
    isget = al_equal(rawlbl, "rt_b_map_get_raw")
    symlbl = ("rt_b_map_get_sym_raw" if al_truthy(isget) else "rt_b_map_has_sym_raw")
    issym = al_equal(xa_expr_type(nth(1, args), ctx, mod), "sym")
    pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod)
    ctx1 = head(pr)
    lp1 = xa_cmod_label(".Lme", tail(pr))
    lempty = head(lp1)
    lp2 = xa_cmod_label(".Lms", tail(lp1))
    lslows = head(lp2)
    lp3 = xa_cmod_label(".Lmd", tail(lp2))
    ldone = head(lp3)
    lp4 = (cons(None, tail(lp3)) if al_truthy(issym) else xa_cmod_label(".Lma", tail(lp3)))
    lslowa = head(lp4)
    m0 = xa_emit(tail(lp4), mov_rm(8, 7, 11))
    m1 = xa_emit(m0, cmp_ri(8, 7))
    m2 = xa_emit(m1, jcc("e", lempty))
    m3 = (
        m2
        if al_truthy(issym)
        else xa_emit(m2, mov_rr(10, 6), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", lslowa))
    )
    m4 = xa_emit(m3, mov_rm(9, 6, 13))
    m5 = xa_emit(m4, mov_rm(11, 8, 3))
    m6 = xa_emit(m5, mov_ri(10, 4294967296))
    m7 = xa_emit(m6, test_rr(11, 10))
    m8 = xa_emit(m7, jcc("ne", lslows))
    m9 = xa_emit(m8, mov_rr(1, 9))
    m10 = xa_emit(m9, and_ri(1, 31))
    m11 = xa_emit(m10, mov_ri(2, 1))
    m12 = xa_emit(m11, shl_rcl(2))
    m13 = xa_emit(m12, test_rr(11, 2))
    m14 = xa_emit(m13, jcc("e", lempty))
    m15 = xa_emit(m14, sub_ri(2, 1))
    m16 = xa_emit(m15, and_rr(2, 11))
    m17 = xa_emit(m16, popcnt_rr(2, 2))
    m18 = xa_emit(m17, lea_rm(0, 8, 11))
    m19 = xa_emit(m18, mov_rx64(2, 0, 2))
    m20 = xa_emit(m19, mov_rr(0, 2))
    m21 = xa_emit(m20, and_ri(0, 7))
    m22 = xa_emit(m21, cmp_ri(0, 1))
    m23 = xa_emit(m22, jcc("ne", lslows))
    m24 = xa_emit(m23, mov_rm(0, 2, 7))
    m25 = xa_emit(m24, cmp_rr(0, 6))
    m26 = xa_emit(m25, jcc("ne", lempty))
    m27 = (xa_emit(m26, mov_rm(0, 2, 15)) if al_truthy(isget) else xa_emit(m26, mov_rrip(0, "rt_val_t")))
    m28 = xa_emit(m27, label(ldone))
    mc1 = xa_cmod_emit_cold([0, lempty], m28)
    mc2 = xa_cmod_emit_cold([4, 0, 7], mc1)
    mc3 = xa_cmod_emit_cold([7, ldone], mc2)
    mc4 = xa_cmod_emit_cold([0, lslows], mc3)
    mc5 = xa_cmod_emit_cold([9, symlbl], mc4)
    mc6 = xa_cmod_emit_cold([7, ldone], mc5)
    mc7 = (
        mc6
        if al_truthy(issym)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_cmod_emit_cold([7, ldone], __th_3))(xa_cmod_emit_cold([9, rawlbl], __th_2))
                )(xa_cmod_emit_cold([0, lslowa], __th_1))
        )(mc6)
    )
    return cons(ctx1, xa_finish_tail(intail, ctx1, mc7))

# Emit inline `vec-len`: constant-fold raw structs, load raw length directly on proven boxed vectors, skip tag-5 on `"vec"`, or check tag-5 subtag 104.
def xa_cg_inline_veclen_on(arg, intail, ctx, mod):
    vt = xa_expr_type(arg, ctx, mod)
    nf = (xa_typ_struct_nf(vt, mod) if stringp(vt) else None)
    if (numberp(nf) and al_truthy(xa_raw_struct_p(vt, mod)) and al_truthy(xa_atom_in_p(arg, ctx))):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_cg_int((nf + 1), mod)))
    else:
        isvec = al_or(xa_boxed_vec_type_p(vt, mod), lambda: xa_bce_bvec_p(arg, ctx, mod))
        if al_truthy(isvec):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(arg, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
        else:
            return xa_cg_inline_tag5len(104, "rt_b_vec_len", arg, intail, ctx, mod)

# Emit inline `i64-vec-len` (direct length load when statically proven `i64-vec`, else tag-5 subtag 136 guard).
def xa_cg_inline_i64veclen_on(arg, intail, ctx, mod):
    vt = xa_expr_type(arg, ctx, mod)
    if al_equal(vt, "i64-vec"):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    else:
        return xa_cg_inline_tag5len(136, "rt_b_i64_vec_len", arg, intail, ctx, mod)

# Emit a runtime tag-5 + subtag-136 (`i64-vec`) check jumping to `lslow` unless already statically proven.
def xa_cg_i64vec_tag5_chk(isi64v, reg, lslow, mod):
    if al_truthy(isi64v):
        return mod
    else:
        return xa_emit(
            mod,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, 136),
            jcc("ne", lslow)
        )

# Emit inline length load for packed numeric vectors (`f32-vec`, `i32-vec`, `u8-vec`), skipping the tag check when statically typed.
def xa_cg_inline_pveclen_on(ty, sub, slowlbl, arg, intail, ctx, mod):
    vt = xa_expr_type(arg, ctx, mod)
    if al_equal(vt, ty):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    else:
        return xa_cg_inline_tag5len(sub, slowlbl, arg, intail, ctx, mod)

# Emit a runtime tag-5 + packed-vector subtag guard jumping to `lslow` unless statically proven.
def xa_cg_pvec_tag5_chk(ispv, sub, reg, lslow, mod):
    if al_truthy(ispv):
        return mod
    else:
        return xa_emit(
            mod,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, sub),
            jcc("ne", lslow)
        )

# Emit `-O2` zero-call inline `i32-vec-ref` / `u8-vec-ref` load for proven typed vector and fixnum index, handling negative wraparound in a cold stub.
def xa_cg_inline_pvecref_body_o2(isi32, vreg, ireg, inb, intail, ctx, mod):
    if al_truthy(inb):
        return cons(
            ctx,
            xa_emit(
                mod,
                mov_rr(1, ireg),
                sar_ri(1, 3),
                lea_rm(2, vreg, 11),
                xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                shl_ri(0, 3),
                xa_finish_tail(intail, ctx)
            )
        )
    else:
        lp1 = xa_cmod_label(".Ln", mod)
        lneg = head(lp1)
        lp2 = xa_cmod_label(".Ll", tail(lp1))
        lload = head(lp2)
        return cons(
            ctx,
            xa_emit(
                tail(lp2),
                mov_rr(1, ireg),
                sar_ri(1, 3),
                mov_rm(2, vreg, 3),
                cmp_rr(1, 2),
                jcc("ae", lneg),
                label(lload),
                lea_rm(2, vreg, 11),
                xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                shl_ri(0, 3),
                xa_cmod_emit_cold([0, lneg]),
                xa_cmod_emit_cold([10, 1, 0]),
                xa_cmod_emit_cold([5, "ge", "rt_prim_oob"]),
                xa_cmod_emit_cold([23, 1, 2]),
                xa_cmod_emit_cold([10, 1, 0]),
                xa_cmod_emit_cold([5, "l", "rt_prim_oob"]),
                xa_cmod_emit_cold([7, lload]),
                xa_finish_tail(intail, ctx)
            )
        )

# Emit inline `i32-vec-ref` / `u8-vec-ref` indexed element load, eliding tag and bounds checks when proven by static types and BCE.
def xa_cg_inline_pvecref_over(ty, sub, isi32, slowlbl, args, intail, ctx, mod):
    vexpr = head(args)
    iexpr = nth(1, args)
    vt = xa_expr_type(vexpr, ctx, mod)
    ispv = al_equal(vt, ty)
    ifix = xa_expr_fixnum_p(iexpr, ctx, mod)
    inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod)
    if (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(ispv) and al_truthy(ifix)):
        rv = xa_cg_reg_atom(vexpr, ctx)
        ri = xa_cg_reg_atom(iexpr, ctx)
        if ((not (rv is None)) and (not (ri is None))):
            return xa_cg_inline_pvecref_body_o2(isi32, rv, ri, inb, intail, ctx, mod)
        elif ((not (rv is None)) and al_truthy(xa_atom_in_p(iexpr, ctx))):
            return xa_cg_inline_pvecref_body_o2(isi32, rv, 0, inb, intail, ctx, xa_emit_atom_into(iexpr, 0, ctx, mod))
        elif ((not (rv is None)) and al_truthy(xa_cg_callee_saved_p(rv))):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(iexpr, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return xa_cg_inline_pvecref_body_o2(isi32, rv, 0, inb, intail, ctx1, tail(r1))
        else:
            pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
            return xa_cg_inline_pvecref_body_o2(isi32, 7, 6, inb, intail, head(pr), tail(pr))
    else:
        pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
        ctx1 = head(pr)
        if (al_truthy(ispv) and al_truthy(ifix) and al_truthy(inb)):
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), mov_rr(1, 6)),
                    sar_ri(1, 3),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                    shl_ri(0, 3),
                    xa_finish_tail(intail, ctx1)
                )
            )
        else:
            lp1 = xa_cmod_label(".Ls", tail(pr))
            lslow = head(lp1)
            lp2 = xa_cmod_label(".Ld", tail(lp1))
            ldone = head(lp2)
            m7 = xa_cg_pvec_tag5_chk(ispv, sub, 7, lslow, tail(lp2))
            m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7)
            m9 = xa_emit(m8, mov_rr(1, 6))
            m10 = xa_emit(m9, sar_ri(1, 3))
            return cons(
                ctx1,
                xa_emit(
                    (m10 if al_truthy(inb) else xa_emit(m10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", lslow))),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                    shl_ri(0, 3),
                    label(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([9, slowlbl]),
                    xa_cmod_emit_cold([7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Emit `-O2` typed `i64-vec` load with zero-call cold negative-index wraparound and either BigInt boxing or direct `rt_err_not_num` trap (`fxonly`).
def xa_cg_inline_i64vecref_body_o2(vreg, ireg, inb, fxonly, intail, ctx, mod):
    if al_truthy(inb):
        m0 = xa_emit(mod, lea_rm(2, vreg, 11), add_rr(2, ireg), mov_rm(0, 2, 0))
        if al_truthy(fxonly):
            return cons(ctx, xa_emit(m0, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"), xa_finish_tail(intail, ctx)))
        else:
            lp = xa_cmod_label(".Ld", m0)
            ldone = head(lp)
            return cons(ctx, xa_emit(tail(lp), xa_cg_raw_i64_box_rax(ldone), xa_finish_tail(intail, ctx)))
    else:
        m0 = (mod if al_equal(ireg, 6) else xa_emit(mod, mov_rr(6, ireg)))
        lp1 = xa_cmod_label(".Ln", m0)
        lneg = head(lp1)
        lp2 = xa_cmod_label(".Ll", tail(lp1))
        lload = head(lp2)
        m1 = xa_emit(
            tail(lp2),
            mov_rm(1, vreg, 3),
            shl_ri(1, 3),
            cmp_rr(6, 1),
            jcc("ae", lneg),
            label(lload),
            lea_rm(2, vreg, 11),
            add_rr(2, 6),
            mov_rm(0, 2, 0)
        )
        m2 = (
            xa_emit(m1, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"))
            if al_truthy(fxonly)
            else (
                lambda lp3:
                    (lambda ldone: xa_cg_raw_i64_box_rax(ldone, tail(lp3)))(head(lp3))
            )(xa_cmod_label(".Ld", m1))
        )
        return cons(
            ctx,
            xa_emit(
                m2,
                xa_cmod_emit_cold([0, lneg]),
                xa_cmod_emit_cold([10, 6, 0]),
                xa_cmod_emit_cold([5, "ge", "rt_prim_oob"]),
                xa_cmod_emit_cold([23, 6, 1]),
                xa_cmod_emit_cold([10, 6, 0]),
                xa_cmod_emit_cold([5, "l", "rt_prim_oob"]),
                xa_cmod_emit_cold([7, lload]),
                xa_finish_tail(intail, ctx)
            )
        )

# Emit an `-O2` typed `i64-vec` element load that traps directly to `rt_err_not_num` on 61-bit fixnum overflow for fixnum-only consumers.
def xa_cg_inline_i64vecref_fx_over(args, intail, ctx, mod):
    vexpr = head(args)
    iexpr = nth(1, args)
    inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod)
    rv = xa_cg_reg_atom(vexpr, ctx)
    ri = xa_cg_reg_atom(iexpr, ctx)
    if ((not (rv is None)) and (not (ri is None))):
        return xa_cg_inline_i64vecref_body_o2(rv, ri, inb, True, intail, ctx, mod)
    elif ((not (rv is None)) and al_truthy(xa_atom_in_p(iexpr, ctx))):
        return xa_cg_inline_i64vecref_body_o2(rv, 6, inb, True, intail, ctx, xa_emit_atom_into(iexpr, 6, ctx, mod))
    elif ((not (rv is None)) and al_truthy(xa_cg_callee_saved_p(rv))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(iexpr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_inline_i64vecref_body_o2(rv, 0, inb, True, intail, ctx1, tail(r1))
    else:
        pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
        return xa_cg_inline_i64vecref_body_o2(7, 6, inb, True, intail, head(pr), tail(pr))

# Emits a checked packed i64 load, boxing it on fixnum overflow and eliding bounds checks when proven.
def xa_cg_inline_i64vecref_over(args, intail, ctx, mod):
    vexpr = head(args)
    iexpr = nth(1, args)
    vt = xa_expr_type(vexpr, ctx, mod)
    isi64v = al_equal(vt, "i64-vec")
    ifix = xa_expr_fixnum_p(iexpr, ctx, mod)
    inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod)
    if (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(isi64v) and al_truthy(ifix)):
        rv = xa_cg_reg_atom(vexpr, ctx)
        ri = xa_cg_reg_atom(iexpr, ctx)
        if ((not (rv is None)) and (not (ri is None))):
            return xa_cg_inline_i64vecref_body_o2(rv, ri, inb, None, intail, ctx, mod)
        elif ((not (rv is None)) and al_truthy(xa_atom_in_p(iexpr, ctx))):
            return xa_cg_inline_i64vecref_body_o2(rv, 6, inb, None, intail, ctx, xa_emit_atom_into(iexpr, 6, ctx, mod))
        elif ((not (rv is None)) and al_truthy(xa_cg_callee_saved_p(rv))):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(iexpr, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return xa_cg_inline_i64vecref_body_o2(rv, 0, inb, None, intail, ctx1, tail(r1))
        else:
            pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
            return xa_cg_inline_i64vecref_body_o2(7, 6, inb, None, intail, head(pr), tail(pr))
    else:
        pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
        ctx1 = head(pr)
        lp = xa_cmod_label(".Ld", tail(pr))
        ldone = head(lp)
        if (al_truthy(isi64v) and al_truthy(ifix) and al_truthy(inb)):
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(lp), lea_rm(2, 7, 11)),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )
        else:
            lp1 = xa_cmod_label(".Ls", tail(lp))
            lslow = head(lp1)
            m7 = xa_cg_i64vec_tag5_chk(isi64v, 7, lslow, tail(lp1))
            m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7)
            return cons(
                ctx1,
                xa_emit(
                    (
                        m8
                        if al_truthy(inb)
                        else xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    ),
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([9, "rt_b_i64_vec_ref"]),
                    xa_cmod_emit_cold([7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Worklist verifier proving an integer subexpression compiles call-free without clobbering live XMM scratch registers.
def xa_f64_safe_fixexpr_loop(wl, ctx, mod):
    if (wl is None):
        return True
    else:
        expr = head(wl)
        rem = tail(wl)
        if numberp(expr):
            if al_truthy(xa_fixnum_fits(expr)):
                return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
            else:
                return None
        elif symbolp(expr):
            vname = str(expr)
            if ((al_bool((xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx)) is None)) is None) and
                al_equal(xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx)), 1)):
                return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
            else:
                return None
        elif (pairp(expr) is None):
            return None
        else:
            hd = head(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hname = str(hd)
                if (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                    return None
                else:
                    args = tail(expr)
                    argc = xa_list_len(args)
                    if (al_equal(argc, 1) and al_equal(hname, "fx-")):
                        return xa_f64_safe_fixexpr_loop(cons(head(args), rem), ctx, mod)
                    elif (al_equal(argc, 2) and
                        (al_equal(hname, "fx+") or
                            al_equal(hname, "fx-") or
                            al_equal(hname, "fx*") or
                            al_equal(hname, "fxand") or
                            al_equal(hname, "fxor") or
                            al_equal(hname, "fxxor") or
                            al_equal(hname, "fxshl") or
                            al_equal(hname, "fxshr"))):
                        return xa_f64_safe_fixexpr_loop(cons(head(args), cons(nth(1, args), rem)), ctx, mod)
                    elif (al_equal(argc, 1) and al_equal(hname, "string-length")):
                        s = head(args)
                        if (symbolp(s) and
                            (al_bool((xa_lex_lookup(str(s), xa_fnctx_xfcenv(ctx)) is None)) is None) and
                            al_equal(xa_expr_type(s, ctx, mod), "str")):
                            return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
                        else:
                            return None
                    elif (al_equal(argc, 1) and al_equal(hname, "vec-len")):
                        v = head(args)
                        if (symbolp(v) and
                            (al_bool((xa_lex_lookup(str(v), xa_fnctx_xfcenv(ctx)) is None)) is None) and
                            al_truthy(xa_boxed_vec_type_p(xa_expr_type(v, ctx, mod), mod))):
                            return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
                        else:
                            return None
                    elif (al_equal(argc, 1) and
                        (al_equal(hname, "i64-vec-len") or
                            al_equal(hname, "f32-vec-len") or
                            al_equal(hname, "i32-vec-len") or
                            al_equal(hname, "u8-vec-len"))):
                        v = head(args)
                        want = ("i64-vec" if al_equal(hname, "i64-vec-len") else ("f32-vec" if al_equal(hname, "f32-vec-len") else ("i32-vec" if al_equal(hname, "i32-vec-len") else "u8-vec")))
                        if (symbolp(v) and
                            (al_bool((xa_lex_lookup(str(v), xa_fnctx_xfcenv(ctx)) is None)) is None) and
                            al_equal(xa_expr_type(v, ctx, mod), want)):
                            return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
                        else:
                            return None
                    elif (al_equal(argc, 1) and al_equal(hname, "len")):
                        x = head(args)
                        if (symbolp(x) and
                            (al_bool((xa_lex_lookup(str(x), xa_fnctx_xfcenv(ctx)) is None)) is None) and
                            al_truthy((
                                lambda xt:
                                    (
                                        True
                                        if al_equal(xt, "str")
                                        else (
                                            True
                                            if al_equal(xt, "i64-vec")
                                            else (
                                                True
                                                if al_equal(xt, "f32-vec")
                                                else (
                                                    True
                                                    if al_equal(xt, "i32-vec")
                                                    else (True if al_equal(xt, "u8-vec") else xa_boxed_vec_type_p(xt, mod))
                                                )
                                            )
                                        )
                                    )
                            )(xa_expr_type(x, ctx, mod)))):
                            return xa_f64_safe_fixexpr_loop(rem, ctx, mod)
                        else:
                            return None
                    else:
                        return None

# Check whether an integer expression (for `(f64 n)` or `f64-vec-ref` index) can run safely inside an unboxed XMM expression tree.
def xa_f64_safe_fixexpr_p(expr, ctx, mod):
    return xa_f64_safe_fixexpr_loop([expr], ctx, mod)

# Check whether `(vec-ref v ci)` reads a valid field from a statically typed local raw all-`f64` struct.
def xa_f64_struct_vecref_p(v, ci, ctx, mod):
    if (symbolp(v) and
        (al_bool((xa_lex_lookup(str(v), xa_fnctx_xfcenv(ctx)) is None)) is None) and
        numberp(ci) and
        (ci >= 1)):
        vt = xa_expr_type(v, ctx, mod)
        if (stringp(vt) and al_truthy(xa_raw_f64_struct_p(vt, mod))):
            nf = xa_typ_struct_nf(vt, mod)
            return (numberp(nf) and al_bool((ci <= nf)))
        else:
            return None
    else:
        return None

# Recognize 1-argument user struct field getter functions so unboxed `f64` codegen can load their field directly into XMM.
def xa_f64_struct_acc_idx(hname, args, ctx, mod):
    if ((not al_equal(xa_list_len(args), 1)) or
        (al_bool((xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)) is None) or
        al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(mod), hname))):
        return None
    else:
        frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))
        if (frec is None):
            return None
        else:
            ps = nth(2, frec)
            bd = nth(3, frec)
            if (pairp(ps) and (tail(ps) is None) and pairp(bd) and (tail(bd) is None)):
                b0 = head(bd)
                if (pairp(b0) and symbolp(head(b0)) and al_equal(xa_list_len(tail(b0)), 2)):
                    bh = str(head(b0))
                    ba0 = nth(1, b0)
                    ba1 = nth(2, b0)
                    if ((al_equal(bh, "__xa_raw_f64_ref") or
                            ((al_equal(bh, "vec-ref") or al_equal(bh, "at")) and
                                (not al_equal(bh, str(head(ps)))) and
                                (xa_sb_has_p(bh, xa_cmod_xcmfuns(mod)) is None))) and
                        symbolp(ba0) and
                        al_equal(str(ba0), str(head(ps))) and
                        al_truthy(xa_f64_struct_vecref_p(head(args), ba1, ctx, mod))):
                        if (al_equal(bh, "__xa_raw_f64_ref") or
                            al_truthy(xa_raw_f64_struct_p(xa_expr_type(head(args), ctx, mod), mod))):
                            return cons(sym("raw"), ba1)
                        else:
                            return cons(sym("boxed"), ba1)
                    else:
                        return None
                else:
                    return None
            else:
                return None

# Determine whether a builtin/arithmetic operation can execute directly in XMM registers within the 8-register scratch depth limit.
def xa_f64_unboxable_op_p(hname, args, argc, ctx, mod, depth):
    if (depth > 7):
        return None
    elif (al_equal(argc, 1) and al_equal(hname, "f64sqrt")):
        return xa_f64_unboxable_p(head(args), ctx, mod, depth)
    elif (al_equal(argc, 1) and al_equal(hname, "quote") and f64p(head(args))):
        return True
    elif (al_equal(argc, 1) and al_equal(hname, "f64")):
        return xa_f64_safe_fixexpr_p(head(args), ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hname, "__xa_raw_f64_ref")):
        s = head(args)
        ci = nth(1, args)
        if (symbolp(s) and
            (al_bool((xa_lex_lookup(str(s), xa_fnctx_xfcenv(ctx)) is None)) is None) and
            numberp(ci) and
            (ci >= 1) and
            (ci <= 6)):
            st = xa_expr_type(s, ctx, mod)
            if al_truthy(xa_raw_f64_struct_p(st, mod)):
                nf = xa_typ_struct_nf(st, mod)
                return (numberp(nf) and al_bool((ci <= nf)))
            else:
                return None
        else:
            return None
    elif ((al_equal(argc, 2) and al_equal(hname, "f64-vec-ref")) or
        (al_equal(argc, 2) and
            al_equal(hname, "at") and
            al_equal(xa_expr_type(head(args), ctx, mod), "f64-vec"))):
        v = head(args)
        return (
            (
                (
                    xa_f64_safe_fixexpr_p(nth(1, args), ctx, mod)
                    if al_equal(xa_expr_type(v, ctx, mod), "f64-vec")
                    else None
                )
                if (al_bool((xa_lex_lookup(str(v), xa_fnctx_xfcenv(ctx)) is None)) is None)
                else None
            )
            if symbolp(v)
            else None
        )
    elif (al_equal(argc, 2) and (al_equal(hname, "vec-ref") or al_equal(hname, "at"))):
        return xa_f64_struct_vecref_p(head(args), nth(1, args), ctx, mod)
    elif ((argc >= 3) and
        (al_equal(hname, "+") or al_equal(hname, "*")) and
        al_truthy(xa_all_f64_p(args, ctx, mod))):
        folded = xa_f64_left_fold((sym("f64+") if al_equal(hname, "+") else sym("f64*")), head(args), tail(args))
        return xa_f64_unboxable_p(folded, ctx, mod, depth)
    elif (al_equal(argc, 2) and
        (al_equal(hname, "f64+") or
            al_equal(hname, "f64-") or
            al_equal(hname, "f64*") or
            al_equal(hname, "f64/") or
            ((al_equal(hname, "+") or al_equal(hname, "-") or al_equal(hname, "*") or al_equal(hname, "/")) and
                al_truthy(xa_all_f64_p(args, ctx, mod))))):
        if (depth >= 7):
            return None
        else:
            return (
                xa_f64_unboxable_p(nth(1, args), ctx, mod, (depth + 1))
                if al_truthy(xa_f64_unboxable_p(head(args), ctx, mod, depth))
                else None
            )
    else:
        return None

# Determine whether an expression (local, struct getter, `$f64` ABI call, or `f64` op tree) can be evaluated unboxed into an XMM register.
def xa_f64_unboxable_p(expr, ctx, mod, depth):
    if (depth > 7):
        return None
    elif symbolp(expr):
        vname = str(expr)
        return (
            al_bool((al_bool((xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx)) is None)) is None)) and
            al_equal(xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx)), "f64")
        )
    elif (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) is None):
            return None
        else:
            hname = str(hd)
            args = tail(expr)
            if (xa_unshadowed_builtin_p(hname, ctx, mod) is None):
                if pairp(xa_f64_struct_acc_idx(hname, args, ctx, mod)):
                    return True
                else:
                    return (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(hname, mod), args, ctx, mod, (depth + 1))
                                                    if al_truthy(xa_o2_fn_f64abi_p(hname, mod))
                                                    else None
                                                )
                                                if (not al_equal(hname, xa_fnctx_xfcfn(ctx)))
                                                else None
                                            )
                                            if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx)) is None)
                                            else None
                                        )
                                        if (xa_trace_active_p(mod) is None)
                                        else None
                                    )
                                    if (xa_cmod_sandbox_p(mod) is None)
                                    else None
                                )
                                if (xa_cmod_xcmprof(mod) is None)
                                else None
                            )
                            if (xa_fnctx_xfcleaf(ctx) is None)
                            else None
                        )
                        if al_truthy(xa_cmod_o2_p(mod))
                        else None
                    )
            else:
                return xa_f64_unboxable_op_p(hname, args, xa_list_len(args), ctx, mod, depth)

# Return the 0-based parameter index of a variable name in the current function's parameter list.
def xa_pnames_find_idx(pname, pnames, idx):
    if (pnames is None):
        return None
    elif al_equal(head(pnames), pname):
        return idx
    else:
        return xa_pnames_find_idx(pname, tail(pnames), (idx + 1))

# Count how many times a variable name is bound in the lexical environment (to detect shadowing).
def xa_env_count_name(vname, env, cnt):
    if (env is None):
        return cnt
    elif al_equal(head(head(env)), vname):
        return xa_env_count_name(vname, tail(env), (cnt + 1))
    else:
        return xa_env_count_name(vname, tail(env), cnt)

# Prove a local symbol refers directly to an unshadowed, immutable parameter whose entry guard already verified its raw struct tag/size.
def xa_verified_raw_struct_param_p(s, sub, ci, ctx, mod):
    if ((symbolp(s) is None) or (numberp(ci) is None) or (ci < 1)):
        return None
    else:
        fn = xa_fnctx_xfcfn(ctx)
        if al_equal(al_len(fn), 0):
            return None
        else:
            sname = str(s)
            if ((not (xa_avl_get(sname, xa_fnctx_xfcmut(ctx)) is None)) or
                (not (xa_avl_get(sname, xa_fnctx_xfcboxed(ctx)) is None))):
                return None
            elif (not al_equal(xa_env_count_name(sname, xa_fnctx_xfcenv(ctx), 0), 1)):
                return None
            else:
                pidx = xa_pnames_find_idx(sname, xa_fnctx_xfcparams(ctx), 0)
                if (pidx is None):
                    return None
                else:
                    parloc = nth(pidx, xa_fnctx_xfcparlocs(ctx))
                    curloc = xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx))
                    if ((curloc is None) or (not al_truthy(xa_loc_eq_p(curloc, parloc)))):
                        return None
                    else:
                        pt = nth(pidx, xa_typ_fn_params(fn, mod))
                        isok = (xa_raw_f64_struct_p(pt, mod) if al_equal(sub, 120) else xa_raw_i64_struct_p(pt, mod))
                        if ((isok is None) or (not al_equal(xa_lex_lookup(sname, xa_fnctx_xfcfix(ctx)), pt))):
                            return None
                        else:
                            nf = xa_typ_struct_nf(pt, mod)
                            if (numberp(nf) and (ci <= nf)):
                                return curloc
                            else:
                                return None

# Emit a direct field load (and boxing) from an entry-verified raw `f64` or `i64` struct parameter without re-checking header tags.
def xa_cg_raw_verified_ref(vloc, sub, ci, intail, ctx, mod):
    isreg = (al_equal(head(vloc), 0) and al_equal(nth(2, vloc), 0))
    fastreg = (nth(1, vloc) if al_truthy(isreg) else 0)
    m0 = (mod if al_truthy(isreg) else xa_emit_read_var(vloc, 0, mod))
    off = (11 + ((ci - 1) * 8))
    if al_equal(sub, 120):
        return cons(ctx, xa_emit(m0, movsd_xm(0, fastreg, off), xa_cg_f64_box_xmm0, xa_finish_tail(intail, ctx)))
    else:
        lp = xa_cmod_label(".Ld", m0)
        ldone = head(lp)
        __th_1 = xa_emit(tail(lp), mov_rm(0, fastreg, off))
        __th_2 = xa_cg_raw_i64_box_rax(ldone, __th_1)
        __th_3 = xa_finish_tail(intail, ctx, __th_2)
        return cons(ctx, __th_3)

# Load an unboxed `f64` struct field directly into `dstxmm`, skipping header checks on verified params and emitting cold fallback otherwise.
def xa_cg_f64_load_raw_field(s, ci, dstxmm, ctx, mod):
    vloc = xa_verified_raw_struct_param_p(s, 120, ci, ctx, mod)
    if (al_bool((vloc is None)) is None):
        isreg = (al_equal(head(vloc), 0) and al_equal(nth(2, vloc), 0))
        fastreg = (nth(1, vloc) if al_truthy(isreg) else 0)
        m0 = (mod if al_truthy(isreg) else xa_emit_read_var(vloc, 0, mod))
        off = (11 + ((ci - 1) * 8))
        return cons(ctx, xa_emit(m0, movsd_xm(dstxmm, fastreg, off)))
    else:
        loc = xa_lex_lookup(str(s), xa_fnctx_xfcenv(ctx))
        isreg = (al_equal(head(loc), 0) and al_equal(nth(2, loc), 0))
        fastreg = (nth(1, loc) if al_truthy(isreg) else 0)
        m0 = (mod if al_truthy(isreg) else xa_emit_read_var(loc, 0, mod))
        lp1 = xa_cmod_label(".Lrf", m0)
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Lrd", tail(lp1))
        ldone = head(lp2)
        return cons(
            ctx,
            xa_emit(
                xa_emit(tail(lp2), lea_rm(1, fastreg, -5)),
                test_ri(1, 7),
                jcc("ne", lslow),
                mov_rm(1, fastreg, -5),
                mov_rr(2, 1),
                and_ri(1, 248),
                cmp_ri(1, 120),
                jcc("ne", lslow),
                shr_ri(2, 8),
                cmp_ri(2, (16 + (ci * 8))),
                jcc("b", lslow),
                movsd_xm(dstxmm, fastreg, (11 + ((ci - 1) * 8))),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([1, 7, fastreg]),
                xa_cmod_emit_cold([4, 6, (ci * 8)]),
                xa_cmod_emit_cold([9, "rt_b_vec_ref"]),
                xa_cmod_emit_cold([14, 1, 0, -5]),
                xa_cmod_emit_cold([13, 1, 7]),
                xa_cmod_emit_cold([5, "ne", "rt_err_type"]),
                xa_cmod_emit_cold([2, 1, 0, -5]),
                xa_cmod_emit_cold([31, 1, 248]),
                xa_cmod_emit_cold([10, 1, 216]),
                xa_cmod_emit_cold([5, "ne", "rt_err_type"]),
                xa_cmod_emit_cold([2, 0, 0, 3]),
                xa_cmod_emit_cold([79, dstxmm, 0]),
                xa_cmod_emit_cold([7, ldone])
            )
        )

# Emit SSE2/XMM instructions for unboxed `f64` operations (`+`/`-`/`*`/`/`/`sqrt`, struct/vec loads, `f64` casts, and `$f64` ABI calls).
def xa_cg_f64_unboxed_op(hname, args, dstxmm, ctx, mod):
    acc_ci = (
        xa_f64_struct_acc_idx(hname, args, ctx, mod)
        if (xa_unshadowed_builtin_p(hname, ctx, mod) is None)
        else None
    )
    if pairp(acc_ci):
        if al_eq(head(acc_ci), sym("raw")):
            return xa_cg_f64_load_raw_field(head(args), tail(acc_ci), dstxmm, ctx, mod)
        else:
            return cons(
                ctx,
                xa_emit(
                    mod,
                    xa_emit_atom_into(head(args), 0, ctx),
                    mov_rm(0, 0, (11 + (tail(acc_ci) * 8))),
                    mov_rm(0, 0, 3),
                    movq_xr(dstxmm, 0)
                )
            )
    elif ((xa_unshadowed_builtin_p(hname, ctx, mod) is None) and
        al_truthy(xa_o2_fn_f64abi_p(hname, mod))):
        frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))
        flbl = xa_fn_lbl_of(head(frec), hname, mod)
        return xa_cg_f64abi_call_emit(flbl, xa_typ_fn_params(hname, mod), args, dstxmm, dstxmm, None, None, ctx, mod)
    elif al_equal(hname, "__xa_raw_f64_ref"):
        return xa_cg_f64_load_raw_field(head(args), nth(1, args), dstxmm, ctx, mod)
    elif (al_equal(hname, "quote") and f64p(head(args))):
        __th_1 = mod
        __th_2 = xa_cg_quote_into(head(args), 0, __th_1)
        __th_3 = xa_cmod_emit([2, 0, 0, 3], __th_2)
        __th_4 = xa_cmod_emit([79, dstxmm, 0], __th_3)
        return cons(ctx, __th_4)
    elif al_equal(hname, "f64"):
        a0 = head(args)
        if (numberp(a0) and al_truthy(xa_fixnum_fits(a0))):
            m1 = xa_emit(mod, mov_ri(0, a0))
            return cons(ctx, xa_emit(m1, cvtsi2sd_xr(dstxmm, 0)))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(a0, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), sar_ri(0, 3))
            return cons(ctx1, xa_emit(m1, cvtsi2sd_xr(dstxmm, 0)))
    elif (al_equal(hname, "f64-vec-ref") or
        (al_equal(hname, "at") and al_equal(xa_expr_type(head(args), ctx, mod), "f64-vec"))):
        return xa_cg_f64_vecref_unboxed(head(args), nth(1, args), dstxmm, ctx, mod)
    elif (al_equal(hname, "vec-ref") or al_equal(hname, "at")):
        ci = nth(1, args)
        if al_truthy(xa_raw_f64_struct_p(xa_expr_type(head(args), ctx, mod), mod)):
            return xa_cg_f64_load_raw_field(head(args), ci, dstxmm, ctx, mod)
        else:
            return cons(
                ctx,
                xa_emit(
                    mod,
                    xa_emit_atom_into(head(args), 0, ctx),
                    mov_rm(0, 0, (11 + (ci * 8))),
                    mov_rm(0, 0, 3),
                    movq_xr(dstxmm, 0)
                )
            )
    elif ((xa_list_len(args) >= 3) and (al_equal(hname, "+") or al_equal(hname, "*"))):
        folded = xa_f64_left_fold((sym("f64+") if al_equal(hname, "+") else sym("f64*")), head(args), tail(args))
        return xa_cg_f64_unboxed(folded, dstxmm, ctx, mod)
    elif al_equal(hname, "f64sqrt"):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(head(args), dstxmm, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(ctx1, xa_emit(tail(r1), sqrtsd_xx(dstxmm, dstxmm)))
    else:
        sseop = (86 if (al_equal(hname, "f64+") or al_equal(hname, "+")) else (87 if (al_equal(hname, "f64-") or al_equal(hname, "-")) else (88 if (al_equal(hname, "f64*") or al_equal(hname, "*")) else 89)))
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(head(args), dstxmm, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        r2 = xa_cg_f64_unboxed(nth(1, args), (dstxmm + 1), ctx1, tail(r1))
        ctx2 = xa_ctx_restore_car(saved, r2)
        return cons(ctx2, xa_cmod_emit([sseop, dstxmm, (dstxmm + 1)], tail(r2)))

# Evaluate an unboxable `f64` expression into `dstxmm`, reading unboxed XMM locals, unboxing boxed locals, or dispatching ops.
def xa_cg_f64_unboxed(expr, dstxmm, ctx, mod):
    if symbolp(expr):
        loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
        if al_equal(head(loc), 3):
            return cons(ctx, xa_emit(mod, movsd_xx(dstxmm, nth(1, loc))))
        elif (al_equal(head(loc), 0) and al_equal(nth(2, loc), 0)):
            m1 = xa_emit(mod, mov_rm(0, nth(1, loc), 3))
            return cons(ctx, xa_emit(m1, movq_xr(dstxmm, 0)))
        else:
            return cons(ctx, xa_emit(mod, xa_emit_read_var(loc, 0), mov_rm(0, 0, 3), movq_xr(dstxmm, 0)))
    else:
        return xa_cg_f64_unboxed_op(str(head(expr)), tail(expr), dstxmm, ctx, mod)

# Emit an unboxed `f64-vec-ref` directly into `dstxmm` with BCE bounds-check elision and negative-index support.
def xa_cg_f64_vecref_unboxed(v, i, dstxmm, ctx, mod):
    inb = xa_bce_inbounds_p(v, i, ctx, mod)
    if (numberp(i) and (i >= 0) and (i <= 268435455)):
        m0 = xa_emit_atom_into(v, 0, ctx, mod)
        return cons(
            ctx,
            xa_emit(
                (m0 if al_truthy(inb) else xa_emit(m0, mov_rm(1, 0, 3), cmp_ri(1, i), jcc("be", "rt_prim_oob"))),
                mov_rm(0, 0, (11 + (i * 8))),
                movq_xr(dstxmm, 0)
            )
        )
    else:
        pr = xa_cg_pair_args(v, i, ctx, mod)
        m3 = (
            tail(pr)
            if al_truthy(inb)
            else (
                lambda m1:
                    (
                        lambda lp:
                            (
                                lambda lpos:
                                    xa_emit(
                                        xa_emit(tail(lp), cmp_ri(6, 0)),
                                        jcc("ge", lpos),
                                        add_rr(6, 1),
                                        label(lpos),
                                        cmp_rr(6, 1),
                                        jcc("ae", "rt_prim_oob")
                                    )
                            )(head(lp))
                    )(xa_cmod_label(".Lfvp", m1))
            )(xa_emit(tail(pr), mov_rm(1, 7, 3), shl_ri(1, 3)))
        )
        m4 = xa_emit(m3, lea_rm(2, 7, 11))
        m5 = xa_emit(m4, add_rr(2, 6))
        m6 = xa_emit(m5, mov_rm(0, 2, 0))
        return cons(head(pr), xa_emit(m6, movq_xr(dstxmm, 0)))

# Allocate a 16-byte tagged `f64` box (header 4312, tag 5) in the nursery from `xmm0` with a cold `rt_f64_box_slow` fallback.
def xa_cg_f64_box_xmm0(mod):
    lp1 = xa_cmod_label(".Lfbs", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lfbd", tail(lp1))
    ldone = head(lp2)
    return xa_emit(
        xa_emit(tail(lp2), mov_rr(0, 12)),
        add_ri(0, 16),
        cmp_rr(0, 13),
        jcc("a", lslow),
        mov_ri(1, 4312),
        mov_mr(12, 0, 1),
        movq_rx(1, 0),
        mov_mr(12, 8, 1),
        lea_rm(0, 12, 5),
        add_ri(12, 16),
        label(ldone),
        xa_cmod_emit_cold([0, lslow]),
        xa_cmod_emit_cold([9, "rt_f64_box_slow"]),
        xa_cmod_emit_cold([7, ldone])
    )

# Recognize explicit `f64*` arithmetic, conversion, vector-ref, and comparison builtin names.
def xa_f64_builtin_name_p(hname):
    return (
        al_equal(hname, "f64+") or
        (
            al_equal(hname, "f64-") or
            (
                al_equal(hname, "f64*") or
                (
                    al_equal(hname, "f64/") or
                    (
                        al_equal(hname, "f64sqrt") or
                        (
                            al_equal(hname, "f64") or
                            (
                                al_equal(hname, "f64-vec-ref") or
                                (
                                    al_equal(hname, "f64->int") or
                                    (al_equal(hname, "f64<") or (al_equal(hname, "f64>") or al_equal(hname, "f64=")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Emit unboxed `ucomisd` comparisons materializing `t`/`nil` in rax while preserving IEEE-754 NaN-false semantics.
def xa_cg_f64_cmp_val(hname, e1, e2, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_f64_unboxed(e1, 0, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    r2 = xa_cg_f64_unboxed(e2, 1, ctx1, tail(r1))
    ctx2 = xa_ctx_restore_car(saved, r2)
    m0 = tail(r2)
    if al_equal(hname, "f64<"):
        m1 = xa_emit(m0, ucomisd_xx(1, 0))
        return cons(ctx2, xa_finish_tail(intail, ctx2, xa_emit_bool_cmov("a", m1)))
    elif al_equal(hname, "f64>"):
        m1 = xa_emit(m0, ucomisd_xx(0, 1))
        return cons(ctx2, xa_finish_tail(intail, ctx2, xa_emit_bool_cmov("a", m1)))
    else:
        lp = xa_cmod_label(".Lfev", m0)
        ldone = head(lp)
        return cons(
            ctx2,
            xa_emit(
                xa_emit(tail(lp), ucomisd_xx(0, 1)),
                mov_ri(0, 7),
                jcc("b", ldone),
                mov_rrip(1, "rt_val_t"),
                cmovcc("e", 0, 1),
                label(ldone),
                xa_finish_tail(intail, ctx2)
            )
        )

# Compile `f64` builtins using unboxed XMM evaluation + boxing whenever operands unbox, else falling back to runtime helpers.
def xa_cg_f64_builtin(hname, binfo, args, argc, intail, ctx, mod):
    barity = head(binfo)
    if (numberp(barity) and (barity >= 0) and (not al_equal(argc, barity))):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, call("rt_err_arity"))))
    elif (al_equal(argc, 1) and al_equal(hname, "f64->int")):
        if al_truthy(xa_f64_unboxable_p(head(args), ctx, mod, 0)):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64_unboxed(head(args), 0, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), call("rt_f64_xmm0_to_int"))
            return cons(ctx1, xa_finish_tail(intail, ctx1, m1))
        else:
            return xa_cg_fixed1(nth(1, binfo), args, intail, ctx, mod)
    elif (al_equal(argc, 2) and
        (al_equal(hname, "f64<") or al_equal(hname, "f64>") or al_equal(hname, "f64="))):
        if (al_truthy(xa_f64_unboxable_p(head(args), ctx, mod, 0)) and
            al_truthy(xa_f64_unboxable_p(nth(1, args), ctx, mod, 1))):
            return xa_cg_f64_cmp_val(hname, head(args), nth(1, args), intail, ctx, mod)
        else:
            return xa_cg_fixed2(nth(1, binfo), args, intail, ctx, mod)
    elif al_truthy(xa_f64_unboxable_op_p(hname, args, argc, ctx, mod, 0)):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(cons(string_to_symbol(hname), args), 0, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_cg_f64_box_xmm0(tail(r1))
        return cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    elif al_equal(argc, 1):
        return xa_cg_fixed1(nth(1, binfo), args, intail, ctx, mod)
    else:
        return xa_cg_fixed2(nth(1, binfo), args, intail, ctx, mod)

# Flatten prefix arguments and trailing `(list ...)` elements from an `apply` call into a direct argument list.
def xa_cg_apply_spread_args(args, acc):
    if (tail(args) is None):
        return xa_append_fast(reverse(acc), tail(head(args)))
    else:
        return xa_cg_apply_spread_args(tail(args), cons(head(args), acc))

# True when `(apply fn p... (list ...))` targets an unshadowed known user function with matching spread arity.
def xa_cg_apply_direct_fn_p(args, ctx, mod):
    if (pairp(args) and
        pairp(tail(args)) and
        al_truthy(xa_proper_list_p(args)) and
        symbolp(head(args)) and
        (not (head(args) is None)) and
        (not al_eq(head(args), True))):
        fnm = str(head(args))
        l = head(reverse(args))
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda frec:
                                            (
                                                al_bool((not (frec is None))) and
                                                al_equal(xa_list_len(xa_cg_apply_spread_args(tail(args), None)), nth(1, frec))
                                            )
                                    )(xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod)))
                                    if al_truthy(xa_unshadowed_builtin_p("list", ctx, mod))
                                    else None
                                )
                                if al_equal(str(head(l)), "list")
                                else None
                            )
                            if symbolp(head(l))
                            else None
                        )
                        if al_truthy(xa_proper_list_p(l))
                        else None
                    )
                    if pairp(l)
                    else None
                )
                if (xa_lex_lookup(fnm, xa_fnctx_xfcenv(ctx)) is None)
                else None
            )
            if (not al_truthy(xa_bi_alias_p(fnm)))
            else None
        )
    else:
        return None

# Compile `(apply fn arg ... list)`, lowering known-fn `(list ...)` tail calls directly and using `xa-cg-apply-tail` for O(1) tail calls.
def xa_cg_apply_builtin_over(args, intail, ctx, mod):
    if (al_equal(intail, True) and al_truthy(xa_cg_apply_direct_fn_p(args, ctx, mod))):
        fnm = str(head(args))
        frec = xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod))
        sargs = xa_cg_apply_spread_args(tail(args), None)
        return xa_cg_defun_call(fnm, frec, sargs, intail, ctx, mod)
    else:
        argc = xa_list_len(args)
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(argc, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        topsl = ((base + argc) - 1)
        ev = xa_cg_eval_args_rev_slots(args, topsl, ctx1, mod)
        ctx2 = xa_ctx_restore_car(saved, ev)
        m0 = xa_clear_mv_if2(intail, tail(ev))
        m1 = xa_emit(m0, mov_ri(7, argc))
        m2 = xa_emit(m1, lea_rm(6, 5, xa_slot_off(topsl)))
        tg = xa_cg_tail_guard_code(xa_cmod_retguard(m2), xa_cg_scalar_return_p(ctx2, m2))
        if (al_equal(intail, True) and
            (argc >= 2) and
            (not al_eq(tg, sym("unsupported"))) and
            (xa_cmod_xcmprof(m2) is None) and
            (xa_fnctx_xfcleaf(ctx2) is None)):
            return xa_cg_apply_tail(argc, topsl, tg, ctx2, m2)
        else:
            m3 = xa_emit(m2, call("rt_b_apply"))
            if al_equal(intail, 2):
                return cons(ctx2, m3)
            else:
                return cons(ctx2, xa_finish_tail(intail, ctx2, m3))

# Tail-position apply: rt_apply_tp stages a fixed-arity closure call into the argument registers (r10 = closure);
# the frame is then torn down and entered with a jump (or via rt_tail_guard when a return-type guard or
# single-value truncation applies), keeping tail apply O(1) stack. Anything declined falls back to rt_b_apply.
def xa_cg_apply_tail(argc, topsl, tg, ctx, mod):
    lp = xa_cmod_label(".Lap_fb_", mod)
    lfb = head(lp)
    lp2 = xa_cmod_label(".Lap_mv_", tail(lp))
    lmv = head(lp2)
    m1 = xa_emit(
        xa_emit(tail(lp2), call("rt_apply_tp")),
        cmp_ri(0, 0),
        jcc("e", lfb),
        mov_rm(11, 10, 4),
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5)
    )
    m2 = (xa_emit(m1, jmp_r(11)) if (tg is None) else xa_emit(m1, mov_ri(0, tg), jmp("rt_tail_guard")))
    m3 = xa_emit(m2, label(lfb), mov_ri(7, argc), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_apply"))
    m4 = (
        xa_emit(
            m3,
            mov_rgs(9, 224),
            cmp_rr(9, 4),
            jcc("ne", lmv),
            lea_rm(9, 5, 16),
            mov_gsr(224, 9),
            label(lmv)
        )
        if (tg is None)
        else m3
    )
    return cons(ctx, xa_finish_tail(True, ctx, m4))

# Emit a 0-argument runtime helper call and finalize tail position.
def xa_cg_fixed0(flbl, intail, ctx, mod):
    m1 = xa_emit(mod, call(flbl))
    return cons(ctx, xa_finish_tail(intail, ctx, m1))

# Emit a 1-argument runtime helper call (staging arg in `rdi`), using the atomic fast path when applicable.
def xa_cg_fixed1(flbl, args, intail, ctx, mod):
    arg0 = head(args)
    if al_truthy(xa_atom_p(arg0)):
        return xa_cg_fixed1_atom(flbl, arg0, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg0, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rr(7, 0)), call(flbl), xa_finish_tail(intail, ctx1)))

# Fast path loading an atomic single argument directly into `rdi` before calling a runtime helper.
def xa_cg_fixed1_atom(flbl, arg0, intail, ctx, mod):
    return cons(ctx, xa_emit(mod, xa_emit_atom_into(arg0, 7, ctx), call(flbl), xa_finish_tail(intail, ctx)))

# Emit a 2-argument runtime helper call with operands evaluated into `rdi` and `rsi`.
def xa_cg_fixed2(flbl, args, intail, ctx, mod):
    pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod)
    m1 = xa_emit(tail(pr), call(flbl))
    return cons(head(pr), xa_finish_tail(intail, head(pr), m1))

# Check whether an atomic expression is pure, non-mutable, and guaranteed not to trap as an unbound global.
def xa_cg_atom_pure_local_p(expr, ctx):
    if ((expr is None) or numberp(expr) or stringp(expr)):
        return True
    elif symbolp(expr):
        sname = str(expr)
        return (
            al_bool((al_bool((xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx)) is None)) is None)) and
            (
                al_bool((xa_avl_get(sname, xa_fnctx_xfcmut(ctx)) is None)) and
                al_bool((xa_avl_get(sname, xa_fnctx_xfcboxed(ctx)) is None))
            )
        )
    elif (pairp(expr) and symbolp(head(expr)) and al_equal(str(head(expr)), "quote")):
        return True
    else:
        return None

# Evaluate 3 arguments into `rdi` (7), `rsi` (6), `rdx` (2), avoiding stack spills when `a3` or both `(a1, a2)` are pure atoms.
def xa_cg_load3_args(a1, a2, a3, ctx, mod):
    if al_truthy(xa_atom_in_p(a3, ctx)):
        pr = xa_cg_pair_args(a1, a2, ctx, mod)
        m1 = xa_emit_atom_into(a3, 2, head(pr), tail(pr))
        return cons(head(pr), m1)
    elif (al_truthy(xa_atom_in_p(a1, ctx)) and
        al_truthy(xa_cg_atom_pure_local_p(a1, ctx)) and
        al_truthy(xa_atom_in_p(a2, ctx)) and
        al_truthy(xa_cg_atom_pure_local_p(a2, ctx))):
        saved = xa_fnctx_xfcslot(ctx)
        r3 = xa_cg_expr(a3, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r3)
        __th_1 = xa_emit(tail(r3), mov_rr(2, 0))
        __th_2 = xa_emit_atom_into(a1, 7, ctx1, __th_1)
        __th_3 = xa_emit_atom_into(a2, 6, ctx1, __th_2)
        return cons(ctx1, __th_3)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(2, ctx)
        s0 = head(sp)
        s1 = (s0 + 1)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(a1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr(a2, None, ctx2, m1)
        ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2)
        m2 = xa_emit(tail(r2), mov_mr(5, xa_slot_off(s1), 0))
        r3 = xa_cg_expr(a3, None, ctx3, m2)
        ctx4 = xa_ctx_restore_car(saved, r3)
        return cons(
            ctx4,
            xa_emit(
                xa_emit(tail(r3), mov_rr(2, 0)),
                mov_rm(7, 5, xa_slot_off(s0)),
                mov_rm(6, 5, xa_slot_off(s1))
            )
        )

# Emit an `-O2` inline nursery fast path for FBIP `i64-vec-set` / `put`, falling back to cold `rt_fbip_i64_vec_set` when tenured/OOB/negative.
def xa_cg_inline_fbip_i64vecset(a1, a2, a3, intail, ctx, mod):
    isi64v = al_equal(xa_expr_type(a1, ctx, mod), "i64-vec")
    ifix = xa_expr_fixnum_p(a2, ctx, mod)
    vfix = xa_expr_fixnum_p(a3, ctx, mod)
    inb = xa_bce_inbounds_p(a1, a2, ctx, mod)
    pr = xa_cg_load3_args(a1, a2, a3, ctx, mod)
    ctx1 = head(pr)
    lp1 = xa_cmod_label(".Ls", tail(pr))
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    m1 = xa_cg_i64vec_tag5_chk(isi64v, 7, lslow, tail(lp2))
    m2 = (m1 if al_truthy(ifix) else xa_emit(m1, test_ri(6, 7), jcc("ne", lslow)))
    m3 = (m2 if al_truthy(vfix) else xa_emit(m2, test_ri(2, 7), jcc("ne", lslow)))
    m4 = xa_emit(
        m3,
        mov_rgs(10, 320),
        cmp_ri(10, 2),
        jcc("e", lslow),
        mov_rgs(10, 16),
        mov_rgs(11, 65488),
        cmp_rr(10, 11),
        cmovcc("b", 10, 11),
        lea_rm(11, 7, -5),
        cmp_rr(11, 10),
        jcc("b", lslow),
        mov_rgs(10, 24),
        cmp_rr(11, 10),
        jcc("ae", lslow)
    )
    m5 = (
        m4
        if al_truthy(inb)
        else xa_emit(m4, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
    )
    return cons(
        ctx1,
        xa_emit(
            m5,
            lea_rm(1, 7, 11),
            add_rr(1, 6),
            mov_rr(0, 2),
            sar_ri(0, 3),
            mov_mr(1, 0, 0),
            mov_rr(0, 7),
            label(ldone),
            xa_cmod_emit_cold([0, lslow]),
            xa_cmod_emit_cold([9, "rt_fbip_i64_vec_set"]),
            xa_cmod_emit_cold([7, ldone]),
            xa_finish_tail(intail, ctx1)
        )
    )

# Emit a 3-argument runtime helper call (`rdi`, `rsi`, `rdx`), specializing `-O2` FBIP `i64-vec-set` inline and avoiding unnecessary spills.
def xa_cg_fixed3(flbl, args, intail, ctx, mod):
    a1 = head(args)
    a2 = nth(1, args)
    a3 = nth(2, args)
    if (al_truthy(xa_cmod_o2_p(mod)) and
        al_equal(flbl, "rt_fbip_i64_vec_set") and
        (xa_fnctx_xfcleaf(ctx) is None)):
        return xa_cg_inline_fbip_i64vecset(a1, a2, a3, intail, ctx, mod)
    else:
        pr = xa_cg_load3_args(a1, a2, a3, ctx, mod)
        m1 = xa_emit(tail(pr), call(flbl))
        return cons(head(pr), xa_finish_tail(intail, head(pr), m1))

# Emit a 4-argument runtime helper call (`rdi`, `rsi`, `rdx`, `rcx`), spilling earlier args when args 3-4 are non-atomic.
def xa_cg_fixed4(flbl, args, intail, ctx, mod):
    a1 = head(args)
    a2 = nth(1, args)
    a3 = nth(2, args)
    a4 = nth(3, args)
    if (al_truthy(xa_atom_in_p(a3, ctx)) and al_truthy(xa_atom_in_p(a4, ctx))):
        return xa_cg_fixed4_atoms(flbl, a1, a2, a3, a4, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(3, ctx)
        s0 = head(sp)
        s1 = (s0 + 1)
        s2 = (s0 + 2)
        ctx1 = tail(sp)
        r1 = xa_cg_expr(a1, None, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0))
        r2 = xa_cg_expr(a2, None, ctx2, m1)
        ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2)
        m2 = xa_emit(tail(r2), mov_mr(5, xa_slot_off(s1), 0))
        r3 = xa_cg_expr(a3, None, ctx3, m2)
        ctx4 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r3)
        m3 = xa_emit(tail(r3), mov_mr(5, xa_slot_off(s2), 0))
        r4 = xa_cg_expr(a4, None, ctx4, m3)
        ctx5 = xa_ctx_restore_car(saved, r4)
        return cons(
            ctx5,
            xa_emit(
                xa_emit(tail(r4), mov_rr(1, 0)),
                mov_rm(7, 5, xa_slot_off(s0)),
                mov_rm(6, 5, xa_slot_off(s1)),
                mov_rm(2, 5, xa_slot_off(s2)),
                call(flbl),
                xa_finish_tail(intail, ctx5)
            )
        )

# Fast path for 4-argument runtime calls when arguments 3 and 4 are atomic.
def xa_cg_fixed4_atoms(flbl, a1, a2, a3, a4, intail, ctx, mod):
    pr = xa_cg_pair_args(a1, a2, ctx, mod)
    ctx1 = head(pr)
    __th_1 = pr
    __th_2 = tail(__th_1)
    __th_3 = xa_emit_atom_into(a3, 2, ctx1, __th_2)
    __th_4 = xa_emit_atom_into(a4, 1, ctx1, __th_3)
    __th_5 = xa_cmod_emit([9, flbl], __th_4)
    __th_6 = xa_finish_tail(intail, ctx1, __th_5)
    return cons(ctx1, __th_6)

# Emit a variadic runtime builtin call passing argc in `rdi` and a pointer to reverse-order spilled args in `rsi`.
def xa_cg_variadic_builtin(flbl, args, intail, ctx, mod):
    argc = xa_list_len(args)
    if al_equal(argc, 0):
        return xa_cg_variadic0(flbl, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(argc, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        topsl = ((base + argc) - 1)
        ev = xa_cg_eval_args_rev_slots(args, topsl, ctx1, mod)
        ctx2 = xa_ctx_restore_car(saved, ev)
        return cons(
            ctx2,
            xa_emit(
                xa_emit(tail(ev), mov_ri(7, argc)),
                lea_rm(6, 5, xa_slot_off(topsl)),
                call(flbl),
                xa_finish_tail(intail, ctx2)
            )
        )

# Fast path for 0-argument calls to variadic runtime builtins (`rdi = 0`, `rsi = 0`).
def xa_cg_variadic0(flbl, intail, ctx, mod):
    return cons(ctx, xa_emit(mod, mov_ri(7, 0), mov_ri(6, 0), call(flbl), xa_finish_tail(intail, ctx)))

# Emit one inline `car`/`cdr` dereference step (passing `nil` through, checking tag 1, and cold-calling on type error).
def xa_cg_carcdr_step(off, slowlbl, mod):
    lp1 = xa_cmod_label(".Ld", mod)
    ldone = head(lp1)
    lp2 = xa_cmod_label(".Ls", tail(lp1))
    lslow = head(lp2)
    return xa_emit(
        xa_emit(tail(lp2), cmp_ri(0, 7)),
        jcc("e", ldone),
        lea_rm(1, 0, -1),
        test_ri(1, 7),
        jcc("ne", lslow),
        mov_rm(0, 0, off),
        label(ldone),
        xa_cmod_emit_cold([0, lslow]),
        xa_cmod_emit_cold([1, 7, 0]),
        xa_cmod_emit_cold([9, slowlbl]),
        xa_cmod_emit_cold([7, ldone])
    )

# Emit one inline `car`/`cdr` dereference step for a value already proven non-nil (omitting the `cmp rax, 7` guard).
def xa_cg_carcdr_step_nonnil(off, slowlbl, mod):
    lp1 = xa_cmod_label(".Ld", mod)
    ldone = head(lp1)
    lp2 = xa_cmod_label(".Ls", tail(lp1))
    lslow = head(lp2)
    return xa_emit(
        tail(lp2),
        lea_rm(1, 0, -1),
        test_ri(1, 7),
        jcc("ne", lslow),
        mov_rm(0, 0, off),
        label(ldone),
        xa_cmod_emit_cold([0, lslow]),
        xa_cmod_emit_cold([1, 7, 0]),
        xa_cmod_emit_cold([9, slowlbl]),
        xa_cmod_emit_cold([7, ldone])
    )

# Emit inline `car` or `cdr`, eliding tag checks on proven `pair` and nil checks on proven non-nil locals.
def xa_cg_inline_carcdr(off, slowlbl, arg, intail, ctx, mod):
    ispair = al_equal(xa_expr_type(arg, ctx, mod), "pair")
    isnonnil = (None if al_truthy(ispair) else xa_bce_nonnil_p(arg, ctx))
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m1 = (xa_emit(tail(r1), mov_rm(0, 0, off)) if al_truthy(ispair) else (xa_cg_carcdr_step_nonnil(off, slowlbl, tail(r1)) if al_truthy(isnonnil) else xa_cg_carcdr_step(off, slowlbl, tail(r1))))
    return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Emit fused two-step inline `caar`/`cadr`/`cdar`/`cddr` dereferences without intermediate function calls.
def xa_cg_inline_carcdr2(off1, slow1, off2, slow2, arg, intail, ctx, mod):
    ispair = al_equal(xa_expr_type(arg, ctx, mod), "pair")
    isnonnil = (None if al_truthy(ispair) else xa_bce_nonnil_p(arg, ctx))
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    __th_1 = (xa_emit(tail(r1), mov_rm(0, 0, off1)) if al_truthy(ispair) else (xa_cg_carcdr_step_nonnil(off1, slow1, tail(r1)) if al_truthy(isnonnil) else xa_cg_carcdr_step(off1, slow1, tail(r1))))
    __th_2 = xa_cg_carcdr_step(off2, slow2, __th_1)
    __th_3 = xa_finish_tail(intail, ctx1, __th_2)
    return cons(ctx1, __th_3)

# Unroll `(nth k lst)` inline for constant indices `0 <= k <= 7`, falling back to `rt_b_nth` otherwise.
def xa_cg_try_inline_nth_over(args, intail, ctx, mod):
    k = head(args)
    lst = nth(1, args)
    if (numberp(k) and (k >= 0) and (k <= 7)):
        return xa_cg_inline_nth(k, lst, intail, ctx, mod)
    else:
        return xa_cg_fixed2("rt_b_nth", args, intail, ctx, mod)

# Emit `k` unrolled pair-tag checks and `cdr` loads for inline `(nth k lst)`.
def xa_cg_nth_cdr_steps(k, lnil, mod):
    if (k <= 0):
        return mod
    else:
        return xa_emit(
            mod,
            lea_rm(1, 0, -1),
            test_ri(1, 7),
            jcc("ne", lnil),
            mov_rm(0, 0, 15),
            xa_cg_nth_cdr_steps((k - 1), lnil)
        )

# Compile `(nth k lst)` for small constant `k` into unrolled `cdr` steps followed by `car`, returning `nil` if the list ends early.
def xa_cg_inline_nth(k, lst, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(lst, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    lp1 = xa_cmod_label(".Ln", tail(r1))
    lnil = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    __th_1 = lp2
    __th_2 = tail(__th_1)
    __th_3 = xa_cg_nth_cdr_steps(k, lnil, __th_2)
    __th_4 = xa_cmod_emit([14, 1, 0, -1], __th_3)
    __th_5 = xa_cmod_emit([13, 1, 7], __th_4)
    __th_6 = xa_cmod_emit([5, "ne", lnil], __th_5)
    __th_7 = xa_cmod_emit([2, 0, 0, 7], __th_6)
    __th_8 = xa_cmod_emit([7, ldone], __th_7)
    __th_9 = xa_cmod_emit([0, lnil], __th_8)
    __th_10 = xa_cmod_emit([4, 0, 7], __th_9)
    __th_11 = xa_cmod_emit([0, ldone], __th_10)
    __th_12 = xa_finish_tail(intail, ctx1, __th_11)
    return cons(ctx1, __th_12)

# Materialize a Lisp boolean (`rt_val_t` vs `nil` = 7) into rax from CPU flags using branchless `cmovcc`.
def xa_emit_bool_cmov(cc, mod):
    return xa_emit(mod, mov_ri(0, 7), mov_rrip(1, "rt_val_t"), cmovcc(cc, 0, 1))

# Emit the branchless `cmovcc` boolean materialization sequence into the cold code buffer.
def xa_emit_bool_cmov_cold(cc, mod):
    __th_1 = mod
    __th_2 = xa_cmod_emit_cold([4, 0, 7], __th_1)
    __th_3 = xa_cmod_emit_cold([16, 1, "rt_val_t"], __th_2)
    return xa_cmod_emit_cold([76, cc, 0, 1], __th_3)

# Emit inline `(null x)` / `(not x)` comparing rax against `nil` (7) and selecting boolean via `cmov`.
def xa_cg_inline_null_on(arg, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    __th_1 = xa_emit(tail(r1), cmp_ri(0, 7))
    __th_2 = xa_emit_bool_cmov("e", __th_1)
    __th_3 = xa_finish_tail(intail, ctx1, __th_2)
    return cons(ctx1, __th_3)

# Canonicalize inferred expression types into coarse runtime tag kinds for static predicate folding.
def xa_static_type_kind(ty, mod):
    if al_equal(ty, 1):
        return "num"
    elif (stringp(ty) is None):
        return None
    elif (al_equal(ty, "bool") or al_equal(ty, "list")):
        return None
    elif (al_equal(ty, "str") or al_equal(ty, "sym") or al_equal(ty, "pair") or al_equal(ty, "fn")):
        return ty
    elif (al_equal(ty, "f64-vec") or al_equal(ty, "vec") or al_equal(ty, "map") or al_equal(ty, "slice")):
        return ty
    elif (al_equal(ty, "f64") or al_equal(ty, "pid") or al_equal(ty, "i64-vec")):
        return ty
    elif (al_equal(ty, "f32-vec") or al_equal(ty, "i32-vec") or al_equal(ty, "u8-vec")):
        return ty
    elif al_truthy(xa_raw_f64_struct_p(ty, mod)):
        return "raw-f64-struct"
    elif al_truthy(xa_raw_i64_struct_p(ty, mod)):
        return "raw-i64-struct"
    elif (al_truthy(xa_adt_type_p(ty, mod)) or numberp(xa_typ_struct_nf(ty, mod))):
        return "vec"
    else:
        return None

# Statically fold low-tag predicates (`pairp`, `stringp`, `symbolp`, `functionp`) on atomic operands to `1`/`0` when type is known.
def xa_static_tagp_fold(tag, arg, ctx, mod):
    if (xa_atom_p(arg) is None):
        return None
    else:
        k = xa_static_type_kind(xa_expr_type(arg, ctx, mod), mod)
        if (k is None):
            return None
        elif al_equal(tag, 1):
            if al_equal(k, "pair"):
                return 1
            else:
                return 0
        elif al_equal(tag, 2):
            if al_equal(k, "str"):
                return 1
            else:
                return 0
        elif al_equal(tag, 3):
            if al_equal(k, "sym"):
                return 1
            else:
                return 0
        elif al_equal(tag, 4):
            if al_equal(k, "fn"):
                return 1
            else:
                return 0
        else:
            return None

# Statically fold `numberp` on atomic operands to `1` or `0` when the operand's runtime kind is known.
def xa_static_nump_fold(arg, ctx, mod):
    if (xa_atom_p(arg) is None):
        return None
    else:
        k = xa_static_type_kind(xa_expr_type(arg, ctx, mod), mod)
        if (k is None):
            return None
        elif al_equal(k, "num"):
            return 1
        else:
            return 0

# Statically fold tag-5 heap subtag predicates (`vecp`, `mapp`, `f64p`, typed-vec predicates, etc.) on atomic operands.
def xa_static_tag5p_fold(sub, arg, ctx, mod):
    if (xa_atom_p(arg) is None):
        return None
    else:
        k = xa_static_type_kind(xa_expr_type(arg, ctx, mod), mod)
        if (k is None):
            return None
        elif al_equal(sub, 104):
            if (al_equal(k, "vec") or al_equal(k, "raw-f64-struct") or al_equal(k, "raw-i64-struct")):
                return 1
            else:
                return 0
        elif al_equal(sub, 168):
            if al_equal(k, "map"):
                return 1
            else:
                return 0
        elif al_equal(sub, 200):
            if al_equal(k, "slice"):
                return 1
            else:
                return 0
        elif al_equal(sub, 216):
            if al_equal(k, "f64"):
                return 1
            else:
                return 0
        elif al_equal(sub, 72):
            if al_equal(k, "pid"):
                return 1
            else:
                return 0
        elif al_equal(sub, 136):
            if al_equal(k, "i64-vec"):
                return 1
            else:
                return 0
        elif al_equal(sub, 88):
            if al_equal(k, "f32-vec"):
                return 1
            else:
                return 0
        elif al_equal(sub, 184):
            if al_equal(k, "i32-vec"):
                return 1
            else:
                return 0
        elif al_equal(sub, 248):
            if al_equal(k, "u8-vec"):
                return 1
            else:
                return 0
        elif al_equal(sub, 56):
            if al_equal(k, "f64-vec"):
                return 1
            else:
                return 0
        else:
            return None

# Materialize a statically folded boolean constant (`rt_val_t` or `nil`) into rax and apply tail handling.
def xa_cg_emit_static_bool(isone, intail, ctx, mod):
    m1 = (xa_emit(mod, mov_rrip(0, "rt_val_t")) if al_equal(isone, 1) else xa_emit(mod, mov_ri(0, 7)))
    return cons(ctx, xa_finish_tail(intail, ctx, m1))

# Emit inline 3-bit low-tag predicate check (`pairp`/`stringp`/`symbolp`/`functionp`) with static folding.
def xa_cg_inline_tagp(tag, arg, intail, ctx, mod):
    fold = xa_static_tagp_fold(tag, arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_emit_static_bool(fold, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(r1), lea_rm(1, 0, (0 - tag))),
                test_ri(1, 7),
                xa_emit_bool_cmov("e"),
                xa_finish_tail(intail, ctx1)
            )
        )

# Emit branchless inline `numberp` testing both fixnum (tag 0) and bignum (tag 6) via two `cmov` instructions.
def xa_cg_inline_nump_on(arg, intail, ctx, mod):
    fold = xa_static_nump_fold(arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_emit_static_bool(fold, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(r1), mov_rr(2, 0)),
                mov_ri(0, 7),
                mov_rrip(1, "rt_val_t"),
                test_ri(2, 7),
                cmovcc("e", 0, 1),
                lea_rm(2, 2, -6),
                test_ri(2, 7),
                cmovcc("e", 0, 1),
                xa_finish_tail(intail, ctx1)
            )
        )

# Emit a string low-tag (2) guard on rax jumping to `rt_bytes_notstr` unless statically known to be a string.
def xa_cg_str_tag_chk_rax(isstr, mod):
    if al_truthy(isstr):
        return mod
    else:
        return xa_emit(mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))

# Emit a string low-tag (2) guard on rdi jumping to `rt_bytes_notstr` unless statically known to be a string.
def xa_cg_str_tag_chk_rdi(isstr, mod):
    if al_truthy(isstr):
        return mod
    else:
        return xa_emit(mod, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))

# Compile 1-argument `(cat x)` / `(string-append x)` as a type-checked identity (zero-cost when already statically `str`).
def xa_cg_cat1(arg, intail, ctx, mod):
    if al_equal(xa_expr_type(arg, ctx, mod), "str"):
        return xa_cg_expr(arg, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_cg_str_tag_chk_rax(None, tail(r1))
        return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Emit inline `string-length` loading the byte length at `[rax+6]` and tagging it, with cold fallback unless statically `str`.
def xa_cg_inline_strlen_on(arg, intail, ctx, mod):
    isstr = al_equal(xa_expr_type(arg, ctx, mod), "str")
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    if al_truthy(isstr):
        return cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 6)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    else:
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), lea_rm(1, 0, -2)),
                test_ri(1, 7),
                jcc("ne", lslow),
                mov_rm(0, 0, 6),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([1, 7, 0]),
                xa_cmod_emit_cold([9, "rt_b_string_length"]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Emit a string low-tag guard on rax jumping to a local slow label unless statically proven `str`.
def xa_cg_rax_str_chk(isstr, lslow, mod):
    if al_truthy(isstr):
        return mod
    else:
        return xa_emit(mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", lslow))

# Emit inline `char-code` (fusing `(char-code (string-ref s i))` into `char-code-at` to avoid allocating a 1-char string).
def xa_cg_inline_charcode_on(arg, intail, ctx, mod):
    if (pairp(arg) and
        symbolp(head(arg)) and
        al_equal(str(head(arg)), "string-ref") and
        al_equal(xa_list_len(tail(arg)), 2) and
        al_truthy(xa_unshadowed_builtin_p("string-ref", ctx, mod))):
        return xa_cg_inline_cca_over([nth(1, arg), nth(2, arg)], intail, ctx, mod)
    else:
        isstr = al_equal(xa_expr_type(arg, ctx, mod), "str")
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        __th_1 = lp2
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_rax_str_chk(isstr, lslow, __th_2)
        __th_4 = xa_cmod_emit([2, 1, 0, 6], __th_3)
        __th_5 = xa_cmod_emit([10, 1, 0], __th_4)
        __th_6 = xa_cmod_emit([5, "le", lslow], __th_5)
        __th_7 = xa_cmod_emit([38, 0, 0, 14], __th_6)
        __th_8 = xa_cmod_emit([34, 0, 3], __th_7)
        __th_9 = xa_cmod_emit([0, ldone], __th_8)
        __th_10 = xa_cmod_emit_cold([0, lslow], __th_9)
        __th_11 = xa_cmod_emit_cold([1, 7, 0], __th_10)
        __th_12 = xa_cmod_emit_cold([9, "rt_b_char_code"], __th_11)
        __th_13 = xa_cmod_emit_cold([7, ldone], __th_12)
        __th_14 = xa_finish_tail(intail, ctx1, __th_13)
        return cons(ctx1, __th_14)

# Emit inline `string-ref` indexing directly into the preallocated 256-entry single-byte string table in `xa_bss_base`.
def xa_cg_inline_sref_over(args, intail, ctx, mod):
    sexpr = head(args)
    iexpr = nth(1, args)
    isstr = al_equal(xa_expr_type(sexpr, ctx, mod), "str")
    isidx = xa_expr_fixnum_p(iexpr, ctx, mod)
    pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod)
    ctx1 = head(pr)
    lp1 = xa_cmod_label(".Ls", tail(pr))
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    __th_1 = lp2
    __th_2 = tail(__th_1)
    __th_3 = xa_cg_cca_str_chk(isstr, lslow, __th_2)
    __th_4 = xa_cg_cca_idx_chk(isidx, lslow, __th_3)
    __th_5 = xa_cmod_emit([1, 1, 6], __th_4)
    __th_6 = xa_cmod_emit([36, 1, 3], __th_5)
    __th_7 = xa_cmod_emit([2, 2, 7, 6], __th_6)
    __th_8 = xa_cmod_emit([22, 1, 2], __th_7)
    __th_9 = xa_cmod_emit([5, "ae", lslow], __th_8)
    __th_10 = xa_cmod_emit([14, 2, 7, 14], __th_9)
    __th_11 = xa_cmod_emit([40, 1, 2, 1], __th_10)
    __th_12 = xa_cmod_emit([15, 2, "xa_bss_base"], __th_11)
    __th_13 = xa_cmod_emit([11, 2, 33280], __th_12)
    __th_14 = xa_cmod_emit([44, 0, 2, 1], __th_13)
    __th_15 = xa_cmod_emit([0, ldone], __th_14)
    __th_16 = xa_cmod_emit_cold([0, lslow], __th_15)
    __th_17 = xa_cmod_emit_cold([9, "rt_b_string_ref"], __th_16)
    __th_18 = xa_cmod_emit_cold([7, ldone], __th_17)
    __th_19 = xa_finish_tail(intail, ctx1, __th_18)
    return cons(ctx1, __th_19)

# Match an unshadowed `(cons a b)` with atomic operands eligible for `-O2` batched 2-cons nursery allocation.
def xa_o2_cons_call_p(expr, ctx, mod):
    if (pairp(expr) and
        symbolp(head(expr)) and
        al_equal(str(head(expr)), "cons") and
        al_equal(xa_list_len(tail(expr)), 2) and
        al_truthy(xa_unshadowed_builtin_p("cons", ctx, mod))):
        return (xa_atom_in_p(nth(2, expr), ctx) if al_truthy(xa_atom_in_p(nth(1, expr), ctx)) else None)
    else:
        return None

# Emit a single 48-byte nursery bump allocation for nested `(cons (cons a b) c)` or `(cons a (cons b c))` at `-O2`.
def xa_cg_cons2_batch(outerfirst, a, b, c, intail, ctx, mod):
    lp1 = xa_cmod_label(".Ls", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lg", tail(lp1))
    lgo = head(lp2)
    m1 = xa_emit(tail(lp2), mov_rr(10, 12))
    m2 = xa_emit(m1, lea_rm(0, 12, 48))
    m3 = xa_emit(m2, cmp_rr(0, 13))
    m4 = xa_emit(m3, jcc("a", lslow))
    m5 = xa_emit(m4, mov_rr(12, 0))
    m6 = xa_emit(m5, label(lgo))
    m7 = xa_cmod_emit_cold([0, lslow], m6)
    m8 = xa_cmod_emit_cold([4, 7, 48], m7)
    m9 = xa_cmod_emit_cold([9, "rt_alloc"], m8)
    m10 = xa_cmod_emit_cold([1, 10, 0], m9)
    m11 = xa_cmod_emit_cold([7, lgo], m10)
    m12 = xa_emit(m11, mov_ri(1, 6152))
    m13 = xa_emit(m12, mov_mr(10, 0, 1))
    if al_truthy(outerfirst):
        return cons(
            ctx,
            xa_emit(
                m13,
                xa_emit_atom_into(a, 0, ctx),
                mov_mr(10, 8, 0),
                lea_rm(0, 10, 25),
                mov_mr(10, 16, 0),
                mov_mr(10, 24, 1),
                xa_emit_atom_into(b, 0, ctx),
                mov_mr(10, 32, 0),
                xa_emit_atom_into(c, 0, ctx),
                mov_mr(10, 40, 0),
                lea_rm(0, 10, 1),
                xa_finish_tail(intail, ctx)
            )
        )
    else:
        return cons(
            ctx,
            xa_emit(
                m13,
                xa_emit_atom_into(a, 0, ctx),
                mov_mr(10, 8, 0),
                xa_emit_atom_into(b, 0, ctx),
                mov_mr(10, 16, 0),
                mov_mr(10, 24, 1),
                lea_rm(0, 10, 1),
                mov_mr(10, 32, 0),
                xa_emit_atom_into(c, 0, ctx),
                mov_mr(10, 40, 0),
                lea_rm(0, 10, 25),
                xa_finish_tail(intail, ctx)
            )
        )

# Emit inline 24-byte nursery bump allocation for `(cons a b)` (or 48-byte `-O2` pair batching) with cold `rt_cons_slow` fallback.
def xa_cg_inline_cons_over(args, intail, ctx, mod):
    e0 = head(args)
    e1 = nth(1, args)
    if (al_truthy(xa_cmod_o2_p(mod)) and
        al_truthy(xa_o2_cons_call_p(e0, ctx, mod)) and
        al_truthy(xa_atom_in_p(e1, ctx))):
        return xa_cg_cons2_batch(None, nth(1, e0), nth(2, e0), e1, intail, ctx, mod)
    elif (al_truthy(xa_cmod_o2_p(mod)) and
        al_truthy(xa_atom_in_p(e0, ctx)) and
        al_truthy(xa_o2_cons_call_p(e1, ctx, mod))):
        return xa_cg_cons2_batch(True, e0, nth(1, e1), nth(2, e1), intail, ctx, mod)
    else:
        pr = xa_cg_pair_args(e0, e1, ctx, mod)
        ctx3 = head(pr)
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        return cons(
            ctx3,
            xa_emit(
                xa_emit(tail(lp2), mov_rr(0, 12)),
                add_ri(0, 24),
                cmp_rr(0, 13),
                jcc("a", lslow),
                mov_ri(1, 6152),
                mov_mr(12, 0, 1),
                mov_mr(12, 8, 7),
                mov_mr(12, 16, 6),
                lea_rm(0, 12, 1),
                add_ri(12, 24),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([9, "rt_cons_slow"]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx3)
            )
        )

# Check that every expression in a list is syntactically atomic (`xa-atom-p`).
def xa_all_atoms_p(xs):
    if (xs is None):
        return True
    elif (xa_atom_p(head(xs)) is None):
        return None
    else:
        return xa_all_atoms_p(tail(xs))

# Fill pre-allocated contiguous 24-byte cons cells for an atomic `(list ...)` batch, linking each cell's `cdr` to the next.
def xa_cg_batch_list_fill(args, off, ctx, mod):
    if (args is None):
        return mod
    else:
        a0 = head(args)
        rem = tail(args)
        m1 = xa_emit(mod, mov_mr(10, off, 1))
        m2 = xa_emit_atom_into(a0, 0, ctx, m1)
        m3 = xa_emit(m2, mov_mr(10, (off + 8), 0))
        if (rem is None):
            return xa_cg_batch_list_last_at(off, m3)
        else:
            nextoff = (off + 25)
            return xa_emit(
                m3,
                lea_rm(0, 10, nextoff),
                mov_mr(10, (off + 16), 0),
                xa_cg_batch_list_fill(rem, (off + 24), ctx)
            )

# Terminate the final cons cell of a batched `(list ...)` allocation by storing `nil` (7) in its `cdr` slot.
def xa_cg_batch_list_last_at(off, mod):
    m1 = xa_emit(mod, mov_ri(0, 7))
    return xa_emit(m1, mov_mr(10, (off + 16), 0))

# Allocate and initialize an atomic `(list ...)` of up to 6 elements with a single nursery bump check.
def xa_cg_inline_list_batch(args, argc, intail, ctx, mod):
    totb = (argc * 24)
    lp1 = xa_cmod_label(".Ls", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lg", tail(lp1))
    lgo = head(lp2)
    return cons(
        ctx,
        xa_emit(
            xa_emit(tail(lp2), mov_rr(10, 12)),
            lea_rm(0, 12, totb),
            cmp_rr(0, 13),
            jcc("a", lslow),
            mov_rr(12, 0),
            label(lgo),
            xa_cmod_emit_cold([0, lslow]),
            xa_cmod_emit_cold([4, 7, totb]),
            xa_cmod_emit_cold([9, "rt_alloc"]),
            xa_cmod_emit_cold([1, 10, 0]),
            xa_cmod_emit_cold([7, lgo]),
            mov_ri(1, 6152),
            xa_cg_batch_list_fill(args, 0, ctx),
            lea_rm(0, 10, 1),
            xa_finish_tail(intail, ctx)
        )
    )

# Compile `(list ...)` via `nil`, single `cons`, batched 2-6 atomic conses, or spilled reverse `rt_b_cons` loop.
def xa_cg_inline_list(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 7))))
    else:
        argc = xa_list_len(args)
        if al_equal(argc, 1):
            return xa_cg_inline_cons_over([head(args), None], intail, ctx, mod)
        elif ((argc <= 6) and al_truthy(xa_all_atoms_in_p(args, ctx))):
            return xa_cg_inline_list_batch(args, argc, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            sp = xa_ctx_alloc_slots(argc, ctx)
            base = head(sp)
            ctx1 = tail(sp)
            ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod)
            ctx2 = xa_ctx_restore_car(saved, ev)
            __th_1 = xa_emit(tail(ev), mov_ri(0, 7))
            __th_2 = xa_cg_list_cons_loop_from(base, (argc - 1), __th_1)
            __th_3 = xa_finish_tail(intail, ctx2, __th_2)
            return cons(ctx2, __th_3)

# Build a list right-to-left from spilled element slots via repeated `rt_b_cons` calls.
def xa_cg_list_cons_loop_from(base, idx, mod):
    if (idx < 0):
        return mod
    else:
        sl = (base + idx)
        return xa_emit(
            mod,
            mov_rr(6, 0),
            mov_rm(7, 5, xa_slot_off(sl)),
            call("rt_b_cons"),
            xa_cg_list_cons_loop_from(base, (idx - 1))
        )

# Emit an inline nursery bump allocation and header/length initialization for a boxed vector (tag-5 subtag 104).
def xa_cg_vec_alloc_bump(totb, argc, mod):
    hdr = ((totb * 256) + 104)
    lp1 = xa_cmod_label(".Ls", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lg", tail(lp1))
    lgo = head(lp2)
    return xa_emit(
        xa_emit(tail(lp2), mov_rr(10, 12)),
        lea_rm(0, 12, totb),
        cmp_rr(0, 13),
        jcc("a", lslow),
        mov_rr(12, 0),
        label(lgo),
        xa_cmod_emit_cold([0, lslow]),
        xa_cmod_emit_cold([4, 7, totb]),
        xa_cmod_emit_cold([9, "rt_alloc"]),
        xa_cmod_emit_cold([1, 10, 0]),
        xa_cmod_emit_cold([7, lgo]),
        mov_ri(1, hdr),
        mov_mr(10, 0, 1),
        mov_ri(1, argc),
        mov_mr(10, 8, 1)
    )

# Populate a freshly bump-allocated vector directly from atomic element expressions.
def xa_cg_vec_fill_atoms(args, off, ctx, mod):
    if (args is None):
        return mod
    else:
        return xa_emit(
            mod,
            xa_emit_atom_into(head(args), 0, ctx),
            mov_mr(10, off, 0),
            xa_cg_vec_fill_atoms(tail(args), (off + 8), ctx)
        )

# Populate a freshly bump-allocated vector from previously spilled element stack slots.
def xa_cg_vec_fill_slots(base, idx, argc, off, mod):
    if (idx >= argc):
        return mod
    else:
        return xa_emit(
            mod,
            mov_rm(0, 5, xa_slot_off((base + idx))),
            mov_mr(10, off, 0),
            xa_cg_vec_fill_slots(base, (idx + 1), argc, (off + 8))
        )

# Compile `(vec ...)` inline with a single nursery bump allocation for up to 12 elements.
def xa_cg_inline_vec(args, argc, intail, ctx, mod):
    totb = (16 + (argc * 8))
    if (al_equal(argc, 0) or al_truthy(xa_all_atoms_in_p(args, ctx))):
        return cons(
            ctx,
            xa_emit(
                mod,
                xa_cg_vec_alloc_bump(totb, argc),
                xa_cg_vec_fill_atoms(args, 16, ctx),
                lea_rm(0, 10, 5),
                xa_finish_tail(intail, ctx)
            )
        )
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(argc, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod)
        ctx2 = head(ev)
        m1 = xa_cg_vec_alloc_bump(totb, argc, tail(ev))
        m2 = xa_cg_vec_fill_slots(base, 0, argc, 16, m1)
        ctx3 = xa_ctx_restore_slot(saved, ctx2)
        m3 = xa_emit(m2, lea_rm(0, 10, 5))
        return cons(ctx3, xa_finish_tail(intail, ctx3, m3))

# Check whether all field expressions of a raw `f64` struct constructor can be evaluated unboxed into `xmm0..k-1`.
def xa_raw_f64_all_unboxable_p(es, idx, ctx, mod):
    if (es is None):
        return True
    elif al_truthy(xa_f64_unboxable_p(head(es), ctx, mod, idx)):
        return xa_raw_f64_all_unboxable_p(tail(es), (idx + 1), ctx, mod)
    else:
        return None

# Evaluate raw `f64` struct field expressions sequentially into `xmm0..k-1` before allocating the struct.
def xa_cg_raw_f64_eval_xmm(es, idx, ctx, mod):
    if (es is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64_unboxed(head(es), idx, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_raw_f64_eval_xmm(tail(es), (idx + 1), ctx1, tail(r1))

# Emit an inline nursery bump allocation for a raw unboxed struct (`sub` 120 for f64, 152 for i64) and store its tag symbol.
def xa_cg_raw_struct_alloc(sub, totb, tag_q, mod):
    hdr = ((totb * 256) + sub)
    lp1 = xa_cmod_label(".Ls", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lg", tail(lp1))
    lgo = head(lp2)
    m1 = xa_emit(tail(lp2), mov_rr(10, 12))
    m2 = xa_emit(m1, lea_rm(0, 12, totb))
    m3 = xa_emit(m2, cmp_rr(0, 13))
    m4 = xa_emit(m3, jcc("a", lslow))
    m5 = xa_emit(m4, mov_rr(12, 0))
    m6 = xa_emit(m5, label(lgo))
    m7 = xa_cmod_emit_cold([0, lslow], m6)
    m8 = xa_cmod_emit_cold([4, 7, totb], m7)
    m9 = xa_cmod_emit_cold([9, "rt_alloc"], m8)
    m10 = xa_cmod_emit_cold([1, 10, 0], m9)
    m11 = xa_cmod_emit_cold([7, lgo], m10)
    m12 = xa_emit(m11, mov_ri(0, hdr))
    m13 = xa_emit(m12, mov_mr(10, 0, 0))
    qv = (
        nth(1, tag_q)
        if (pairp(tag_q) and symbolp(head(tag_q)) and al_equal(str(head(tag_q)), "quote"))
        else tag_q
    )
    m14 = xa_cg_quote_into(qv, 0, m13)
    return xa_emit(m14, mov_mr(10, 8, 0))

# Convenience wrapper allocating a raw all-`f64` struct header (subtag 120) with its struct tag symbol.
def xa_cg_raw_f64_struct_alloc(totb, tag_q, mod):
    return xa_cg_raw_struct_alloc(120, totb, tag_q, mod)

# Store unboxed `xmm0..k-1` values directly into raw `f64` struct payload offsets `[r10+16+8*i]`.
def xa_cg_raw_f64_store_xmm(idx, k, mod):
    if (idx >= k):
        return mod
    else:
        m1 = xa_emit(mod, movsd_mx(10, (16 + (idx * 8)), idx))
        return xa_cg_raw_f64_store_xmm((idx + 1), k, m1)

# Type-check and unbox spilled `f64` arguments into raw `f64` struct payload slots when expressions could not stay in XMM.
def xa_cg_raw_f64_store_slots(base, idx, k, mod):
    if (idx >= k):
        return mod
    else:
        return xa_emit(
            mod,
            mov_rm(0, 5, xa_slot_off((base + idx))),
            lea_rm(1, 0, -5),
            test_ri(1, 7),
            jcc("ne", "rt_err_type"),
            mov_rm(1, 0, -5),
            and_ri(1, 248),
            cmp_ri(1, 216),
            jcc("ne", "rt_err_type"),
            mov_rm(0, 0, 3),
            mov_mr(10, (16 + (idx * 8)), 0),
            xa_cg_raw_f64_store_slots(base, (idx + 1), k)
        )

# Compile internal `__xa_raw_f64_struct` constructor using direct XMM field evaluation when possible, else spill+unbox.
def xa_cg_raw_f64_struct(args, intail, ctx, mod):
    tag_q = head(args)
    fexprs = tail(args)
    k = xa_list_len(fexprs)
    totb = (16 + (k * 8))
    if ((k >= 1) and (k <= 6) and al_truthy(xa_raw_f64_all_unboxable_p(fexprs, 0, ctx, mod))):
        ev = xa_cg_raw_f64_eval_xmm(fexprs, 0, ctx, mod)
        ctx1 = head(ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_raw_f64_struct_alloc(totb, tag_q, __th_2)
        __th_4 = xa_cg_raw_f64_store_xmm(0, k, __th_3)
        __th_5 = xa_cmod_emit([14, 0, 10, 5], __th_4)
        __th_6 = xa_finish_tail(intail, ctx1, __th_5)
        return cons(ctx1, __th_6)
    elif al_equal(k, 0):
        return cons(
            ctx,
            xa_emit(mod, xa_cg_raw_f64_struct_alloc(16, tag_q), lea_rm(0, 10, 5), xa_finish_tail(intail, ctx))
        )
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(k, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        ev = xa_cg_eval_args_to_slots(fexprs, base, ctx1, mod)
        ctx2 = xa_ctx_restore_car(saved, ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_raw_f64_struct_alloc(totb, tag_q, __th_2)
        __th_4 = xa_cg_raw_f64_store_slots(base, 0, k, __th_3)
        __th_5 = xa_cmod_emit([14, 0, 10, 5], __th_4)
        __th_6 = xa_finish_tail(intail, ctx2, __th_5)
        return cons(ctx2, __th_6)

# Emit a tag-5 + raw-struct subtag and minimum byte-size guard on rax, branching to `lslow` on mismatch.
def xa_cg_emit_raw_vec_chk(sub, reqb, lslow, mod):
    return xa_emit(
        mod,
        lea_rm(1, 0, -5),
        test_ri(1, 7),
        jcc("ne", lslow),
        mov_rm(1, 0, -5),
        mov_rr(2, 1),
        and_ri(1, 248),
        cmp_ri(1, sub),
        jcc("ne", lslow),
        shr_ri(2, 8),
        cmp_ri(2, reqb),
        jcc("b", lslow)
    )

# Emit the cold-path `rt_b_vec_ref` fallback for a raw struct field access when the runtime tag/size check fails.
def xa_cg_emit_raw_vecref_cold(idx, lslow, ldone, mod):
    __th_1 = mod
    __th_2 = xa_cmod_emit_cold([0, lslow], __th_1)
    __th_3 = xa_cmod_emit_cold([1, 7, 0], __th_2)
    __th_4 = xa_cmod_emit_cold([4, 6, (idx * 8)], __th_3)
    __th_5 = xa_cmod_emit_cold([9, "rt_b_vec_ref"], __th_4)
    return xa_cmod_emit_cold([7, ldone], __th_5)

# Emit a guarded raw struct field read (tag symbol at idx 0, or unboxed f64/i64 payload boxed on return) with cold fallback.
def xa_cg_raw_checked_ref(sub, idx, intail, ctx1, mod):
    lp1 = xa_cmod_label(".Ls", mod)
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    reqb = (16 if al_equal(idx, 0) else (16 + (idx * 8)))
    mc = xa_cg_emit_raw_vec_chk(sub, reqb, lslow, tail(lp2))
    if al_equal(idx, 0):
        return cons(
            ctx1,
            xa_emit(
                mc,
                mov_rm(0, 0, 3),
                label(ldone),
                xa_cg_emit_raw_vecref_cold(0, lslow, ldone),
                xa_finish_tail(intail, ctx1)
            )
        )
    else:
        off = (11 + ((idx - 1) * 8))
        if al_equal(sub, 120):
            return cons(
                ctx1,
                xa_emit(
                    mc,
                    movsd_xm(0, 0, off),
                    xa_cg_f64_box_xmm0,
                    label(ldone),
                    xa_cg_emit_raw_vecref_cold(idx, lslow, ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )
        else:
            return cons(
                ctx1,
                xa_emit(
                    mc,
                    mov_rm(0, 0, off),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_cg_emit_raw_vecref_cold(idx, lslow, ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Compile internal `__xa_raw_f64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
def xa_cg_raw_f64_ref(args, intail, ctx, mod):
    s = head(args)
    ci = nth(1, args)
    if ((numberp(ci) is None) or (ci < 1) or (ci > 6)):
        return xa_cg_fixed2("rt_b_vec_ref", args, intail, ctx, mod)
    else:
        vloc = xa_verified_raw_struct_param_p(s, 120, ci, ctx, mod)
        if (al_bool((vloc is None)) is None):
            return xa_cg_raw_verified_ref(vloc, 120, ci, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(s, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return xa_cg_raw_checked_ref(120, ci, intail, ctx1, tail(r1))

# Unbox rax into a raw 64-bit integer field via inline fixnum shift or checked bignum conversion.
def xa_cg_raw_i64_unbox_rax(isfix, off, mod):
    if al_truthy(isfix):
        m1 = xa_emit(mod, sar_ri(0, 3))
        return xa_emit(m1, mov_mr(10, off, 0))
    else:
        lp1 = xa_cmod_label(".Li64u", mod)
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Li64s", tail(lp1))
        lstore = head(lp2)
        return xa_emit(
            xa_emit(tail(lp2), test_ri(0, 7)),
            jcc("ne", lslow),
            sar_ri(0, 3),
            label(lstore),
            mov_mr(10, off, 0),
            xa_cmod_emit_cold([0, lslow]),
            xa_cmod_emit_cold([1, 7, 0]),
            xa_cmod_emit_cold([18, 10]),
            xa_cmod_emit_cold([18, 10]),
            xa_cmod_emit_cold([9, "rt_val_to_raw_i64"]),
            xa_cmod_emit_cold([19, 10]),
            xa_cmod_emit_cold([19, 10]),
            xa_cmod_emit_cold([7, lstore])
        )

# Unbox and store atomic field expressions directly into a freshly allocated raw `i64` struct.
def xa_cg_raw_i64_store_atoms(fexprs, idx, ctx, mod):
    if (fexprs is None):
        return mod
    else:
        fk = head(fexprs)
        off = (16 + (idx * 8))
        m1 = (
            (lambda ma: xa_emit(ma, mov_mr(10, off, 0)))(xa_emit(mod, mov_ri(0, fk)))
            if (numberp(fk) and al_truthy(xa_fixnum_fits(fk)))
            else (lambda ma: xa_cg_raw_i64_unbox_rax(None, off, ma))(xa_emit_atom_into(fk, 0, ctx, mod))
        )
        return xa_cg_raw_i64_store_atoms(tail(fexprs), (idx + 1), ctx, m1)

# Unbox and store spilled field slots into a freshly allocated raw `i64` struct.
def xa_cg_raw_i64_store_slots(fexprs, base, idx, ctx, mod):
    if (fexprs is None):
        return mod
    else:
        return xa_emit(
            mod,
            mov_rm(0, 5, xa_slot_off((base + idx))),
            xa_cg_raw_i64_unbox_rax(None, (16 + (idx * 8))),
            xa_cg_raw_i64_store_slots(tail(fexprs), base, (idx + 1), ctx)
        )

# Compile internal `__xa_raw_i64_struct` constructor (subtag 152) with fast paths for empty and all-atomic field lists.
def xa_cg_raw_i64_struct(args, intail, ctx, mod):
    tag_q = head(args)
    fexprs = tail(args)
    k = xa_list_len(fexprs)
    totb = (16 + (k * 8))
    if al_equal(k, 0):
        return cons(
            ctx,
            xa_emit(mod, xa_cg_raw_struct_alloc(152, 16, tag_q), lea_rm(0, 10, 5), xa_finish_tail(intail, ctx))
        )
    elif al_truthy(xa_all_atoms_in_p(fexprs, ctx)):
        return cons(
            ctx,
            xa_emit(
                mod,
                xa_cg_raw_struct_alloc(152, totb, tag_q),
                xa_cg_raw_i64_store_atoms(fexprs, 0, ctx),
                lea_rm(0, 10, 5),
                xa_finish_tail(intail, ctx)
            )
        )
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(k, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        ev = xa_cg_eval_args_to_slots(fexprs, base, ctx1, mod)
        ctx2 = xa_ctx_restore_car(saved, ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_raw_struct_alloc(152, totb, tag_q, __th_2)
        __th_4 = xa_cg_raw_i64_store_slots(fexprs, base, 0, ctx2, __th_3)
        __th_5 = xa_cmod_emit([14, 0, 10, 5], __th_4)
        __th_6 = xa_finish_tail(intail, ctx2, __th_5)
        return cons(ctx2, __th_6)

# Tag a raw 64-bit signed integer in rax as a fixnum (`imul rax, 8`) with cold `rt_i64_to_val` fallback on overflow.
def xa_cg_raw_i64_box_rax(ldone, mod):
    lp1 = xa_cmod_label(".Li64b", mod)
    lcold = head(lp1)
    return xa_emit(
        xa_emit(tail(lp1), mov_rr(7, 0)),
        imul_rri(0, 0, 8),
        jcc("o", lcold),
        label(ldone),
        xa_cmod_emit_cold([0, lcold]),
        xa_cmod_emit_cold([9, "rt_i64_to_val"]),
        xa_cmod_emit_cold([7, ldone])
    )

# Compile internal `__xa_raw_i64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
def xa_cg_raw_i64_ref(args, intail, ctx, mod):
    s = head(args)
    ci = nth(1, args)
    if ((numberp(ci) is None) or (ci < 1) or (ci > 6)):
        return xa_cg_fixed2("rt_b_vec_ref", args, intail, ctx, mod)
    else:
        vloc = xa_verified_raw_struct_param_p(s, 152, ci, ctx, mod)
        if (al_bool((vloc is None)) is None):
            return xa_cg_raw_verified_ref(vloc, 152, ci, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(s, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return xa_cg_raw_checked_ref(152, ci, intail, ctx1, tail(r1))

# Compile internal `__xa_plain_vec_p`, matching tag-5 boxed vector subtag 104 only (excluding raw structs 120/152).
def xa_cg_plain_vec_p(args, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(head(args), None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    lp = xa_cmod_label(".Lpv", tail(r1))
    ldone = head(lp)
    return cons(
        ctx1,
        xa_emit(
            tail(lp),
            mov_rr(2, 0),
            mov_ri(0, 7),
            lea_rm(1, 2, -5),
            test_ri(1, 7),
            jcc("ne", ldone),
            mov_rm(1, 2, -5),
            and_ri(1, 248),
            cmp_ri(1, 104),
            mov_rrip(1, "rt_val_t"),
            cmovcc("e", 0, 1),
            label(ldone),
            xa_finish_tail(intail, ctx1)
        )
    )

# Compile internal `__xa_raw_{f64,i64}_struct_p`, matching tag-5 subtag (`120`/`152`), byte size (`16 + nf*8`),
# and slot-0 interned struct tag symbol using only `rax`/`rcx`/`rdx`.
def xa_cg_raw_struct_p(sub, args, intail, ctx, mod):
    nf = nth(1, args)
    totb = (16 + (nf * 8))
    tag_q = nth(2, args)
    qv = (
        nth(1, tag_q)
        if (pairp(tag_q) and symbolp(head(tag_q)) and al_equal(str(head(tag_q)), "quote"))
        else tag_q
    )
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(head(args), None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    lp = xa_cmod_label(".Lrp", tail(r1))
    ldone = head(lp)
    m1 = xa_emit(
        tail(lp),
        mov_rr(2, 0),
        mov_ri(0, 7),
        lea_rm(1, 2, -5),
        test_ri(1, 7),
        jcc("ne", ldone),
        mov_rm(1, 2, -5),
        and_ri(1, 248),
        cmp_ri(1, sub),
        jcc("ne", ldone),
        mov_rm(1, 2, -5),
        shr_ri(1, 8),
        cmp_ri(1, totb),
        jcc("ne", ldone),
        mov_rm(1, 2, 3)
    )
    m2 = xa_cg_sym_lit_into(str(qv), 2, m1)
    return cons(
        ctx1,
        xa_emit(
            m2,
            cmp_rr(1, 2),
            mov_rrip(1, "rt_val_t"),
            cmovcc("e", 0, 1),
            label(ldone),
            xa_finish_tail(intail, ctx1)
        )
    )

# Compile `(eq a b)` inline via immediate, register-direct, or single-load compare + `cmovcc` boolean materialization.
def xa_cg_inline_eq_over(args, intail, ctx, mod):
    e1 = head(args)
    e2 = nth(1, args)
    imm2 = xa_small_eq_imm(e2, ctx)
    if (al_bool((imm2 is None)) is None):
        return xa_cg_inline_eq_imm(e1, tail(imm2), intail, ctx, mod)
    else:
        imm1 = xa_small_eq_imm(e1, ctx)
        if (al_bool((imm1 is None)) is None):
            return xa_cg_inline_eq_imm(e2, tail(imm1), intail, ctx, mod)
        else:
            r1 = xa_cg_reg_atom(e1, ctx)
            r2 = xa_cg_reg_atom(e2, ctx)
            if ((not (r1 is None)) and (not (r2 is None))):
                return cons(ctx, xa_finish_tail(intail, ctx, xa_emit_bool_cmov("e", xa_emit(mod, cmp_rr(r1, r2)))))
            elif (not (r2 is None)):
                saved = xa_fnctx_xfcslot(ctx)
                res1 = xa_cg_expr(e1, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res1)
                return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(tail(res1), cmp_rr(0, r2)))))
            elif ((not (r1 is None)) and al_truthy(xa_cg_callee_saved_p(r1))):
                saved = xa_fnctx_xfcslot(ctx)
                res2 = xa_cg_expr(e2, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res2)
                return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(tail(res2), cmp_rr(0, r1)))))
            elif al_truthy(xa_atom_in_p(e2, ctx)):
                saved = xa_fnctx_xfcslot(ctx)
                res1 = xa_cg_expr(e1, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, res1)
                m1 = xa_emit_atom_into(e2, 1, ctx1, tail(res1))
                return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(m1, cmp_rr(0, 1)))))
            else:
                pr = xa_cg_pair_args(e1, e2, ctx, mod)
                m3 = xa_emit(tail(pr), cmp_rr(7, 6))
                m4 = xa_emit_bool_cmov("e", m3)
                return cons(head(pr), xa_finish_tail(intail, head(pr), m4))

# Fast path for `(eq expr imm)` comparing rax against a 32-bit immediate and materializing `t`/`nil`.
def xa_cg_inline_eq_imm(expr, imm, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(expr, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    __th_1 = xa_emit(tail(r1), cmp_ri(0, imm))
    __th_2 = xa_emit_bool_cmov("e", __th_1)
    __th_3 = xa_finish_tail(intail, ctx1, __th_2)
    return cons(ctx1, __th_3)

# Reduce `equal` against immediate or symbol literals to `eq`, using structural equality otherwise.
def xa_cg_inline_equal_over(args, intail, ctx, mod):
    e1 = head(args)
    e2 = nth(1, args)
    if (al_truthy(xa_eq_only_lit_p(e2, ctx)) or al_truthy(xa_eq_only_lit_p(e1, ctx))):
        return xa_cg_inline_eq_over(args, intail, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        ctx1 = head(pr)
        m1 = xa_emit(tail(pr), call("rt_equal_bool"), cmp_ri(0, 0))
        return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("ne", m1)))

# Compile generic numeric comparison (`<`, `>`, `<=`, `>=`, `=`) with inline fixnum fast path and cold `rt_cmp`/`rt_cmp_i` fallback.
def xa_cg_inline_cmp(cc, args, intail, ctx, mod):
    e1 = head(args)
    e2 = nth(1, args)
    if al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_inline_cmp_imm(cc, e1, e2, intail, ctx, mod)
    elif (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_inline_cmp_fast(cc, e1, e2, intail, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        lp3 = xa_cmod_label(".Ln", tail(lp2))
        lnan = head(lp3)
        m4 = xa_emit(tail(lp3), mov_rr(0, 7))
        m5 = xa_emit(m4, or_rr(0, 6))
        m6 = xa_emit(m5, test_ri(0, 7))
        m7 = xa_emit(m6, jcc("ne", lslow))
        m8 = xa_emit(m7, cmp_rr(7, 6))
        m9 = xa_emit_bool_cmov(cc, m8)
        m10 = xa_emit(m9, label(ldone))
        m11 = xa_cmod_emit_cold([0, lslow], m10)
        m12 = xa_cmod_emit_cold([9, xa_cmp_callee(cc)], m11)
        m12a = xa_cmod_emit_cold([10, 0, 2], m12)
        m12b = xa_cmod_emit_cold([5, "e", lnan], m12a)
        m13 = xa_cmod_emit_cold([10, 0, 0], m12b)
        m14 = xa_emit_bool_cmov_cold(cc, m13)
        m15 = xa_cmod_emit_cold([7, ldone], m14)
        m16 = xa_cmod_emit_cold([0, lnan], m15)
        m17 = xa_cmod_emit_cold([4, 0, 7], m16)
        m18 = xa_cmod_emit_cold([7, ldone], m17)
        return cons(head(pr), xa_finish_tail(intail, head(pr), m18))

# Fast path for value-producing numeric comparisons when both operands are statically proven fixnums.
def xa_cg_inline_cmp_fast(cc, e1, e2, intail, ctx, mod):
    pr = xa_cg_pair_args(e1, e2, ctx, mod)
    m1 = xa_emit(tail(pr), cmp_rr(7, 6))
    m2 = xa_emit_bool_cmov(cc, m1)
    return cons(head(pr), xa_finish_tail(intail, head(pr), m2))

# Compile value-producing numeric comparison against a small fixnum immediate with cold `rt_cmp` fallback for non-fixnums.
def xa_cg_inline_cmp_imm(cc, e1, k, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_inline_cmp_imm_fast(cc, e1, k, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        k8 = (k * 8)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), test_ri(0, 7)),
                jcc("ne", lslow),
                cmp_ri(0, k8),
                xa_emit_bool_cmov(cc),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([1, 7, 0]),
                xa_cmod_emit_cold([4, 6, k8]),
                xa_cmod_emit_cold([9, "rt_cmp"]),
                xa_cmod_emit_cold([10, 0, 0]),
                xa_emit_bool_cmov_cold(cc),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Fast path for value-producing immediate comparison when the operand is statically proven to be a fixnum.
def xa_cg_inline_cmp_imm_fast(cc, e1, k, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    k8 = (k * 8)
    __th_1 = xa_emit(tail(r1), cmp_ri(0, k8))
    __th_2 = xa_emit_bool_cmov(cc, __th_1)
    __th_3 = xa_finish_tail(intail, ctx1, __th_2)
    return cons(ctx1, __th_3)

# Check whether an integer literal's shifted tagged value (`n * 8`) fits in a signed 32-bit x86-64 immediate.
def xa_small_fix_imm_p(expr):
    if (numberp(expr) is None):
        return None
    else:
        return (al_bool((expr >= -268435456)) and al_bool((expr <= 268435455)))

# Compute the bit length of a non-negative integer for magic-multiplier constant-division codegen.
def xa_bit_len_loop(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_bit_len_loop(al_div(n, 2), (acc + 1))

# Compute `2^k` by repeated doubling for magic-multiplier constant-division codegen.
def xa_pow2_n_loop(k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_pow2_n_loop((k - 1), (acc * 2))

# Compile `/` or `mod` via constant folding, power-of-two shift/mask, Granlund-Montgomery magic multiply, or `rt_div2`/`rt_mod2`.
def xa_cg_arith_divmod(ismod, e1, e2, intail, ctx, mod):
    if (numberp(e1) and numberp(e2) and (not al_equal(e2, 0))):
        return xa_cg_fold_divmod(ismod, e1, e2, intail, ctx, mod)
    else:
        p2 = xa_pow2_exp(e2)
        if (al_bool((p2 is None)) is None):
            return xa_cg_divmod_pow2(ismod, e1, e2, p2, intail, ctx, mod)
        elif (numberp(e2) and (e2 >= 1) and (e2 <= 2147483647)):
            return xa_cg_divmod_posconst(ismod, e1, e2, intail, ctx, mod)
        elif al_truthy(ismod):
            return xa_cg_fixed2("rt_mod2", [e1, e2], intail, ctx, mod)
        else:
            return xa_cg_fixed2("rt_div2", [e1, e2], intail, ctx, mod)

# Constant-fold integer division or modulo when both operands are numeric literals (divisor non-zero).
def xa_cg_fold_divmod(ismod, n1, n2, intail, ctx, cmod):
    if al_truthy(ismod):
        return xa_cg_fold_const((n1 % n2), intail, ctx, cmod)
    else:
        return xa_cg_fold_const(al_div(n1, n2), intail, ctx, cmod)

# Compile division or modulo by a constant power of two with a fixnum fast path and cold `rt_div2`/`rt_mod2` fallback.
def xa_cg_divmod_pow2(ismod, e1, d, k, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_divmod_pow2_fast(ismod, e1, d, k, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m1 = xa_emit(tail(lp2), test_ri(0, 7))
        m2 = xa_emit(m1, jcc("ne", lslow))
        m3 = xa_cg_divmod_pow2_body(ismod, d, k, m2)
        m4 = xa_emit(m3, label(ldone))
        m5 = xa_cmod_emit_cold([0, lslow], m4)
        m6 = xa_cmod_emit_cold([1, 7, 0], m5)
        d8 = (d * 8)
        m7 = xa_cmod_emit_cold([4, 6, d8], m6)
        if al_truthy(ismod):
            return xa_cg_divmod_finish_cold("rt_mod2", ldone, intail, ctx1, m7)
        else:
            return xa_cg_divmod_finish_cold("rt_div2", ldone, intail, ctx1, m7)

# Fast path for power-of-two division or modulo when the dividend is statically proven to be a fixnum.
def xa_cg_divmod_pow2_fast(ismod, e1, d, k, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m1 = xa_cg_divmod_pow2_body(ismod, d, k, tail(r1))
    return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Emit shift/mask instructions for tagged fixnum floor-division or modulo by `2^k`.
def xa_cg_divmod_pow2_body(ismod, d, k, mod):
    if (ismod is None):
        return xa_cg_div_pow2_body(k, mod)
    elif (k <= 28):
        return xa_cg_mod_pow2_mask(d, mod)
    else:
        sh = (61 - k)
        m1 = xa_emit(mod, shl_ri(0, sh))
        return xa_emit(m1, shr_ri(0, sh))

# Emit tagged fixnum arithmetic right-shift by `k` followed by tag-bit clear (`and rax, -8`) for floor division by `2^k`.
def xa_cg_div_pow2_body(k, mod):
    m1 = xa_emit(mod, sar_ri(0, k))
    return xa_emit(m1, and_ri(0, -8))

# Emit single-instruction bitmask (`and rax, (d-1)*8`) for tagged fixnum modulo by a small power of two.
def xa_cg_mod_pow2_mask(d, mod):
    dm1 = (d - 1)
    mask = (dm1 * 8)
    return xa_emit(mod, and_ri(0, mask))

# Compile division or modulo by a positive 32-bit constant via magic multiplication with cold fallback for non-fixnums.
def xa_cg_divmod_posconst(ismod, e1, d, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_divmod_posconst_fast(ismod, e1, d, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m1 = xa_emit(tail(lp2), test_ri(0, 7))
        m2 = xa_emit(m1, jcc("ne", lslow))
        m3 = xa_cg_divmod_posconst_body(ismod, d, m2)
        m4 = xa_emit(m3, label(ldone))
        m5 = xa_cmod_emit_cold([0, lslow], m4)
        m6 = xa_cmod_emit_cold([1, 7, 0], m5)
        d8 = (d * 8)
        m7 = xa_cmod_emit_cold([4, 6, d8], m6)
        if al_truthy(ismod):
            return xa_cg_divmod_finish_cold("rt_mod2", ldone, intail, ctx1, m7)
        else:
            return xa_cg_divmod_finish_cold("rt_div2", ldone, intail, ctx1, m7)

# Fast path for positive-constant division/modulo when the dividend is statically proven to be a fixnum.
def xa_cg_divmod_posconst_fast(ismod, e1, d, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m1 = xa_cg_divmod_posconst_body(ismod, d, tail(r1))
    return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Emit optional post-multiply arithmetic right shift on `rdx` when the magic-division shift count is positive.
def xa_cg_opt_sar_rdx(sh, mod):
    if (sh <= 0):
        return mod
    else:
        return xa_emit(mod, sar_ri(2, sh))

# Compute the 64-bit magic multiplier and emit `imul` + floor-division/modulo adjustment for a positive constant divisor.
def xa_cg_divmod_posconst_body(ismod, d, mod):
    if (al_equal(d, 1) and al_truthy(ismod)):
        return xa_emit(mod, mov_ri(0, 0))
    elif al_equal(d, 1):
        return mod
    else:
        dm1 = (d - 1)
        bl = xa_bit_len_loop(dm1, 0)
        sh = (bl - 2)
        k64 = (64 + sh)
        p2 = xa_pow2_n_loop(k64, 1)
        qm = al_div(p2, d)
        magic = (qm + 1)
        m1 = xa_emit(mod, sar_ri(0, 3))
        m2 = xa_emit(m1, mov_rr(8, 0))
        m3 = xa_emit(m2, mov_ri(1, magic))
        m4 = xa_emit(m3, imul_r(1))
        m5 = xa_cg_opt_sar_rdx(sh, m4)
        if al_truthy(ismod):
            return xa_cg_magic_mod_tail_by(d, m5)
        else:
            return xa_cg_magic_div_tail_by(d, m5)

# Finish magic-multiplier modulo by subtracting `q * d` and adjusting in a cold path if the remainder overshoots `d`.
def xa_cg_magic_mod_tail_by(d, mod):
    lp1 = xa_cmod_label(".Lm", mod)
    ladj = head(lp1)
    lp2 = xa_cmod_label(".Lk", tail(lp1))
    lok = head(lp2)
    return xa_emit(
        xa_emit(tail(lp2), imul_rri(0, 2, d)),
        sub_rr(8, 0),
        cmp_ri(8, d),
        jcc("ge", ladj),
        label(lok),
        mov_rr(0, 8),
        shl_ri(0, 3),
        xa_cmod_emit_cold([0, ladj]),
        xa_cmod_emit_cold([12, 8, d]),
        xa_cmod_emit_cold([7, lok])
    )

# Finish magic-multiplier floor division with a cold-path fixup when the negative dividend remainder reaches `d`.
def xa_cg_magic_div_tail_by(d, mod):
    lp1 = xa_cmod_label(".Lm", mod)
    lneg = head(lp1)
    lp2 = xa_cmod_label(".Lk", tail(lp1))
    lok = head(lp2)
    return xa_emit(
        xa_emit(tail(lp2), cmp_ri(8, 0)),
        jcc("l", lneg),
        label(lok),
        mov_rr(0, 2),
        shl_ri(0, 3),
        xa_cmod_emit_cold([0, lneg]),
        xa_cmod_emit_cold([77, 0, 2, d]),
        xa_cmod_emit_cold([24, 8, 0]),
        xa_cmod_emit_cold([10, 8, d]),
        xa_cmod_emit_cold([5, "l", lok]),
        xa_cmod_emit_cold([11, 2, 1]),
        xa_cmod_emit_cold([7, lok])
    )

# Append the cold slow-path call (`rt_div2` or `rt_mod2`) and jump back to `ldone`.
def xa_cg_divmod_finish_cold(slbl, ldone, intail, ctx, mod):
    __th_1 = mod
    __th_2 = xa_cmod_emit_cold([9, slbl], __th_1)
    __th_3 = xa_cmod_emit_cold([7, ldone], __th_2)
    __th_4 = xa_finish_tail(intail, ctx, __th_3)
    return cons(ctx, __th_4)

# Compile unary `(+ x)` / `(* x)` with a runtime fixnum/bignum tag check unless statically proven a fixnum.
def xa_cg_num1_checked(arg, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(arg, ctx, mod)):
        return xa_cg_expr(arg, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp = xa_cmod_label(".Ln", tail(r1))
        lok = head(lp)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp), test_ri(0, 7)),
                jcc("e", lok),
                lea_rm(1, 0, -6),
                test_ri(1, 7),
                jcc("ne", "rt_err_not_num"),
                label(lok),
                xa_finish_tail(intail, ctx1)
            )
        )

# Compile n-ary `+` (0-arg -> `0`, 1-arg checked identity, 2-arg inline add, >2 left-folded).
def xa_cg_arith_add(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 0))))
    elif (tail(args) is None):
        return xa_cg_num1_checked(head(args), intail, ctx, mod)
    elif (tail(tail(args)) is None):
        return xa_cg_add2(head(args), nth(1, args), intail, ctx, mod)
    else:
        fold = [sym("+"), head(args), nth(1, args)]
        return xa_cg_arith_add(cons(fold, tail(tail(args))), intail, ctx, mod)

# Compile binary `+` via constant folding, small-immediate add, or binary fixnum add with cold `rt_add2` fallback.
def xa_cg_add2(e1, e2, intail, ctx, mod):
    if (numberp(e1) and numberp(e2)):
        return xa_cg_fold_const((e1 + e2), intail, ctx, mod)
    elif al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_addsub_imm(11, "rt_add2", e1, e2, intail, ctx, mod)
    elif al_truthy(xa_small_fix_imm_p(e1)):
        return xa_cg_addsub_imm(11, "rt_add2", e2, e1, intail, ctx, mod)
    else:
        return xa_cg_binfix(23, "rt_add2", e1, e2, intail, ctx, mod)

# Emit a constant-folded integer result into rax and apply tail handling.
def xa_cg_fold_const(val, intail, ctx, mod):
    m1 = xa_cg_int(val, mod)
    return cons(ctx, xa_finish_tail(intail, ctx, m1))

# Compile n-ary `-` (0-arg arity error, 1-arg `rt_neg`, 2-arg inline sub, >2 left-folded).
def xa_cg_arith_sub(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, call("rt_err_arity"))))
    elif (tail(args) is None):
        return xa_cg_fixed1("rt_neg", args, intail, ctx, mod)
    elif (tail(tail(args)) is None):
        return xa_cg_sub2(head(args), nth(1, args), intail, ctx, mod)
    else:
        fold = [sym("-"), head(args), nth(1, args)]
        return xa_cg_arith_sub(cons(fold, tail(tail(args))), intail, ctx, mod)

# Compile binary `-` via constant folding, small-immediate subtract, or binary fixnum sub with cold `rt_sub2` fallback.
def xa_cg_sub2(e1, e2, intail, ctx, mod):
    if (numberp(e1) and numberp(e2)):
        return xa_cg_fold_const((e1 - e2), intail, ctx, mod)
    elif al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_addsub_imm(12, "rt_sub2", e1, e2, intail, ctx, mod)
    else:
        return xa_cg_binfix(24, "rt_sub2", e1, e2, intail, ctx, mod)

# Compile n-ary `*` (0-arg -> `1`, 1-arg checked identity, 2-arg inline mul, >2 left-folded).
def xa_cg_arith_mul(args, intail, ctx, mod):
    if (args is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 8))))
    elif (tail(args) is None):
        return xa_cg_num1_checked(head(args), intail, ctx, mod)
    elif (tail(tail(args)) is None):
        return xa_cg_mul2(head(args), nth(1, args), intail, ctx, mod)
    else:
        fold = [sym("*"), head(args), nth(1, args)]
        return xa_cg_arith_mul(cons(fold, tail(tail(args))), intail, ctx, mod)

# Check whether an integer literal is within the range usable for inline constant-multiplier codegen.
def xa_mul_const_ok_p(expr):
    if (numberp(expr) is None):
        return None
    else:
        return (al_bool((expr >= -2147483648)) and al_bool((expr <= 4294967295)))

# Compile binary `*` via constant folding, constant multiply, or inline tagged `imul` with overflow/tag fallback to `rt_mul2`.
def xa_cg_mul2(e1, e2, intail, ctx, mod):
    if (numberp(e1) and numberp(e2)):
        return xa_cg_fold_const((e1 * e2), intail, ctx, mod)
    elif al_truthy(xa_mul_const_ok_p(e2)):
        return xa_cg_mul_const_on(e1, e2, intail, ctx, mod)
    elif al_truthy(xa_mul_const_ok_p(e1)):
        return xa_cg_mul_const_on(e2, e1, intail, ctx, mod)
    elif (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_mul2_fast_on(e1, e2, intail, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m4 = xa_emit(tail(lp2), mov_rr(0, 7))
        m5 = xa_emit(m4, or_rr(0, 6))
        m6 = xa_emit(m5, test_ri(0, 7))
        m7 = xa_emit(m6, jcc("ne", lslow))
        m8 = xa_emit(m7, mov_rr(0, 7))
        m9 = xa_emit(m8, sar_ri(0, 3))
        m10 = xa_emit(m9, imul_rr(0, 6))
        m11 = xa_emit(m10, jcc("o", lslow))
        m12 = xa_emit(m11, label(ldone))
        m13 = xa_cmod_emit_cold([0, lslow], m12)
        m14 = xa_cmod_emit_cold([9, "rt_mul2"], m13)
        m15 = xa_cmod_emit_cold([7, ldone], m14)
        return cons(head(pr), xa_finish_tail(intail, head(pr), m15))

# Fast path for binary `*` on two proven fixnums: skip tag checks and trap only signed overflow to `rt_mul2`.
def xa_cg_mul2_fast_on(e1, e2, intail, ctx, mod):
    pr = xa_cg_pair_args(e1, e2, ctx, mod)
    lp1 = xa_cmod_label(".Ls", tail(pr))
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    m8 = xa_emit(tail(lp2), mov_rr(0, 7))
    m9 = xa_emit(m8, sar_ri(0, 3))
    m10 = xa_emit(m9, imul_rr(0, 6))
    m11 = xa_emit(m10, jcc("o", lslow))
    m12 = xa_emit(m11, label(ldone))
    m13 = xa_cmod_emit_cold([0, lslow], m12)
    m14 = xa_cmod_emit_cold([9, "rt_mul2"], m13)
    m15 = xa_cmod_emit_cold([7, ldone], m14)
    return cons(head(pr), xa_finish_tail(intail, head(pr), m15))

# Compile `*` with one constant factor via inline `imul` and cold `rt_mul2` fallback on non-fixnum or overflow.
def xa_cg_mul_const_on(e1, k, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_mul_const_fast_on(e1, k, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m1 = xa_emit(tail(lp2), mov_rr(7, 0))
        m2 = xa_emit(m1, test_ri(0, 7))
        m3 = xa_emit(m2, jcc("ne", lslow))
        m4 = xa_cg_mul_const_body(k, lslow, m3)
        m5 = xa_emit(m4, label(ldone))
        m6 = xa_cmod_emit_cold([0, lslow], m5)
        k8 = (k * 8)
        __th_1 = m6
        __th_2 = xa_cmod_emit_cold([4, 6, k8], __th_1)
        __th_3 = xa_cmod_emit_cold([9, "rt_mul2"], __th_2)
        __th_4 = xa_cmod_emit_cold([7, ldone], __th_3)
        __th_5 = xa_finish_tail(intail, ctx1, __th_4)
        return cons(ctx1, __th_5)

# Fast path for multiplying a proven fixnum by a constant (handling `0`, `1`, and overflow-checked `imul`).
def xa_cg_mul_const_fast_on(e1, k, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = tail(r1)
    if al_equal(k, 1):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    elif al_equal(k, 0):
        return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, mov_ri(0, 0))))
    else:
        lp1 = xa_cmod_label(".Ls", m0)
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m1 = xa_emit(tail(lp2), mov_rr(7, 0))
        m4 = xa_cg_mul_const_body(k, lslow, m1)
        m5 = xa_emit(m4, label(ldone))
        m6 = xa_cmod_emit_cold([0, lslow], m5)
        k8 = (k * 8)
        __th_1 = m6
        __th_2 = xa_cmod_emit_cold([4, 6, k8], __th_1)
        __th_3 = xa_cmod_emit_cold([9, "rt_mul2"], __th_2)
        __th_4 = xa_cmod_emit_cold([7, ldone], __th_3)
        __th_5 = xa_finish_tail(intail, ctx1, __th_4)
        return cons(ctx1, __th_5)

# Emit the core constant multiply instruction (`mov 0`, no-op for `1`, `imul-rri`, or 64-bit `imul-rr`) with overflow jump.
def xa_cg_mul_const_body(k, lslow, mod):
    if al_equal(k, 0):
        return xa_emit(mod, mov_ri(0, 0))
    elif al_equal(k, 1):
        return mod
    elif al_truthy(xa_i32_fits(k)):
        m1 = xa_emit(mod, imul_rri(0, 0, k))
        return xa_emit(m1, jcc("o", lslow))
    else:
        return xa_emit(mod, mov_ri(1, k), imul_rr(0, 1), jcc("o", lslow))

# Compile binary `+`/`-` with a small immediate, checking fixnum tag and signed overflow with cold slow-path fallback.
def xa_cg_addsub_imm(op, slowlbl, e1, k, intail, ctx, mod):
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
        return xa_cg_addsub_imm_fast(op, slowlbl, e1, k, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        k8 = (k * 8)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), mov_rr(7, 0)),
                test_ri(0, 7),
                jcc("ne", lslow),
                xa_cmod_emit([op, 0, k8]),
                jcc("o", lslow),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([4, 6, k8]),
                xa_cmod_emit_cold([9, slowlbl]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Fast path for adding/subtracting a small immediate on a proven fixnum (eliding `+ 0` and tag check, keeping overflow check).
def xa_cg_addsub_imm_fast(op, slowlbl, e1, k, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(e1, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = tail(r1)
    if al_equal(k, 0):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    else:
        lp1 = xa_cmod_label(".Ls", m0)
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        k8 = (k * 8)
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), mov_rr(7, 0)),
                xa_cmod_emit([op, 0, k8]),
                jcc("o", lslow),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([4, 6, k8]),
                xa_cmod_emit_cold([9, slowlbl]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Compile binary fixnum add/sub checking both tags and signed overflow with cold fallback to `rt_add2`/`rt_sub2`.
def xa_cg_binfix(op, slowlbl, e1, e2, intail, ctx, mod):
    if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod)) and al_truthy(xa_expr_fixnum_p(e2, ctx, mod))):
        return xa_cg_binfix_fast(op, slowlbl, e1, e2, intail, ctx, mod)
    else:
        pr = xa_cg_pair_args(e1, e2, ctx, mod)
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m4 = xa_emit(tail(lp2), mov_rr(0, 7))
        m5 = xa_emit(m4, or_rr(0, 6))
        m6 = xa_emit(m5, test_ri(0, 7))
        m7 = xa_emit(m6, jcc("ne", lslow))
        m8 = xa_emit(m7, mov_rr(0, 7))
        m9 = xa_cmod_emit([op, 0, 6], m8)
        m10 = xa_emit(m9, jcc("o", lslow))
        m11 = xa_emit(m10, label(ldone))
        m12 = xa_cmod_emit_cold([0, lslow], m11)
        m13 = xa_cmod_emit_cold([9, slowlbl], m12)
        m14 = xa_cmod_emit_cold([7, ldone], m13)
        return cons(head(pr), xa_finish_tail(intail, head(pr), m14))

# Fast path for binary add/sub on two proven fixnums, checking only signed overflow.
def xa_cg_binfix_fast(op, slowlbl, e1, e2, intail, ctx, mod):
    pr = xa_cg_pair_args(e1, e2, ctx, mod)
    lp1 = xa_cmod_label(".Ls", tail(pr))
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Ld", tail(lp1))
    ldone = head(lp2)
    m8 = xa_emit(tail(lp2), mov_rr(0, 7))
    m9 = xa_cmod_emit([op, 0, 6], m8)
    m10 = xa_emit(m9, jcc("o", lslow))
    m11 = xa_emit(m10, label(ldone))
    m12 = xa_cmod_emit_cold([0, lslow], m11)
    m13 = xa_cmod_emit_cold([9, slowlbl], m12)
    m14 = xa_cmod_emit_cold([7, ldone], m13)
    return cons(head(pr), xa_finish_tail(intail, head(pr), m14))

# Map extra multi-value return indices 4..7 to their thread-local GC-rooted spill offsets in `gs:[232..256]`.
def xa_mv_root_off(idx):
    if al_equal(idx, 4):
        return 232
    elif al_equal(idx, 5):
        return 240
    elif al_equal(idx, 6):
        return 248
    elif al_equal(idx, 7):
        return 256
    else:
        raise RuntimeError("values: more than 8 return values not supported")

# Finalize `(values ...)` according to caller position (scalar drop, tail return, mv-let direct, or normal single-value).
def xa_cg_values_finish(nv, intail, ctx, mod):
    if (al_equal(intail, True) and al_truthy(xa_cg_scalar_return_p(ctx, mod))):
        return cons(ctx, xa_finish_tail(True, ctx, mod))
    elif al_equal(intail, True):
        return xa_cg_values_finish_tail(nv, ctx, mod)
    elif al_equal(intail, 2):
        return xa_cg_values_finish_mv(nv, ctx, mod)
    else:
        return cons(ctx, mod)

# Publish the multi-value frame marker (`gs:[224] = rsp`) and count (`gs:[216] = nv`) for an enclosing `mv-let`.
def xa_cg_values_finish_mv(nv, ctx, mod):
    return cons(ctx, xa_emit(mod, mov_gsr(224, 4), mov_ri(9, nv), mov_gsr(216, 9)))

# Tear down a non-leaf frame and stamp `gs:[224]` with the caller's post-`ret` `rsp` so `mv-let` recognizes the multi-value return.
def xa_cg_values_finish_tail(nv, ctx, mod):
    rg = xa_cmod_retguard(mod)
    mg = (mod if (rg is None) else xa_cg_emit_type_guard(rg, 0, 11, 10, None, mod))
    if al_truthy(xa_fnctx_xfcleaf(ctx)):
        return xa_cg_values_finish_leaf(nv, ctx, mg)
    else:
        return cons(
            ctx,
            xa_emit(
                mg,
                xa_emit_prof_exit_in(ctx),
                mov_rm(15, 5, -32),
                mov_rm(14, 5, -24),
                mov_rm(3, 5, -16),
                mov_rr(4, 5),
                pop(5),
                lea_rm(9, 4, 8),
                mov_gsr(224, 9),
                mov_ri(9, nv),
                mov_gsr(216, 9),
                ret()
            )
        )

# Publish multi-value metadata for a leaf function returning directly via `ret`.
def xa_cg_values_finish_leaf(nv, ctx, mod):
    return cons(ctx, xa_emit(mod, lea_rm(9, 4, 8), mov_gsr(224, 9), mov_ri(9, nv), mov_gsr(216, 9), ret()))

# Load spilled `(values ...)` results into return registers (`rax`, `rdx`, `rcx`, `r8`) and extra TLS slots (indices 4..7).
def xa_cg_values_load_regs_from(base, nv, idx, mod):
    if (idx >= nv):
        return mod
    else:
        sl = (base + idx)
        off = xa_slot_off(sl)
        if al_equal(idx, 0):
            return xa_cg_values_load_regs_from(base, nv, 1, xa_emit(mod, mov_rm(0, 5, off)))
        elif al_equal(idx, 1):
            return xa_cg_values_load_regs_from(base, nv, 2, xa_emit(mod, mov_rm(2, 5, off)))
        elif al_equal(idx, 2):
            return xa_cg_values_load_regs_from(base, nv, 3, xa_emit(mod, mov_rm(1, 5, off)))
        elif al_equal(idx, 3):
            return xa_cg_values_load_regs_from(base, nv, 4, xa_emit(mod, mov_rm(8, 5, off)))
        elif (idx <= 7):
            return xa_cg_values_load_extra_from(base, off, nv, idx, mod)
        else:
            raise RuntimeError("values: more than 8 return values not supported")

# Store a 5th-8th multi-value result from its stack spill slot into its TLS GC-rooted slot.
def xa_cg_values_load_extra_from(base, off, nv, idx, mod):
    return xa_emit(
        mod,
        mov_rm(11, 5, off),
        mov_gsr(xa_mv_root_off(idx), 11),
        xa_cg_values_load_regs_from(base, nv, (idx + 1))
    )

# Compile `(values e0 ...)` supporting 0-8 return values with fast paths for 0, 1, and 2-with-atomic-second arguments.
def xa_cg_values(args, intail, ctx, mod):
    nv = xa_list_len(args)
    if (nv > 8):
        raise RuntimeError("values: more than 8 return values not supported")
    elif al_equal(nv, 0):
        return xa_cg_values_finish(0, intail, ctx, xa_emit(mod, mov_ri(0, 7)))
    elif al_equal(nv, 1):
        return xa_cg_values1(head(args), intail, ctx, mod)
    elif (al_equal(nv, 2) and al_truthy(xa_atom_in_p(nth(1, args), ctx))):
        return xa_cg_values2_atom(head(args), nth(1, args), intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(nv, ctx)
        base = head(sp)
        ctx1 = tail(sp)
        ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod)
        ctx2 = xa_ctx_restore_car(saved, ev)
        m1 = xa_cg_values_load_regs_from(base, nv, 0, tail(ev))
        return xa_cg_values_finish(nv, intail, ctx2, m1)

# Fast path for 2-value `(values e0 a1)` when `a1` is atomic, loading `a1` directly into `rdx` without spilling.
def xa_cg_values2_atom(e0, a1, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_cg_expr(e0, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rr)
    m1 = xa_emit_atom_into(a1, 2, ctx1, tail(rr))
    return xa_cg_values_finish(2, intail, ctx1, m1)

# Fast path for 1-value `(values e0)` avoiding stack spill slots.
def xa_cg_values1(arg, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rr)
    return xa_cg_values_finish(1, intail, ctx1, tail(rr))

# Map secondary multi-value indices 1..3 to their ABI return registers (`rdx`, `rcx`, `r8`).
def xa_cg_mvlet_val_reg(idx):
    if al_equal(idx, 1):
        return 2
    elif al_equal(idx, 2):
        return 1
    else:
        return 8

# Load the `idx`-th multi-value result into `dst`, defaulting missing values (when `r10 < idx + 1`) to `nil` (7).
def xa_cg_mvlet_load_into(idx, dst, mod):
    if al_equal(idx, 0):
        return xa_emit(mod, mov_rr(dst, 0))
    elif (idx <= 3):
        src = xa_cg_mvlet_val_reg(idx)
        need = (idx + 1)
        return xa_emit(mod, mov_ri(dst, 7), cmp_ri(10, need), cmovcc("ge", dst, src))
    elif (idx <= 7):
        lp = xa_cmod_label(".Lmvs", mod)
        lskip = head(lp)
        m0 = xa_emit(tail(lp), mov_ri(dst, 7))
        need = (idx + 1)
        return xa_emit(m0, cmp_ri(10, need), jcc("l", lskip), mov_rgs(dst, xa_mv_root_off(idx)), label(lskip))
    else:
        return xa_emit(mod, mov_ri(dst, 7))

# Store one dynamic multi-value result into its target local stack slot, defaulting missing values to `nil`.
def xa_cg_mvlet_store_one(idx, sl, mod):
    off = xa_slot_off(sl)
    if al_equal(idx, 0):
        return xa_emit(mod, mov_mr(5, off, 0))
    else:
        m1 = xa_cg_mvlet_load_into(idx, 11, mod)
        return xa_emit(m1, mov_mr(5, off, 11))

# Return the ABI register (`rax`/`rdx`/`rcx`/`r8`) holding result `idx` for exact-arity `-O2` `mv-let`.
def xa_cg_mvlet_exact_src(idx):
    if al_equal(idx, 0):
        return 0
    else:
        return xa_cg_mvlet_val_reg(idx)

# Store an `mv-let` result into a stack slot either directly (exact-arity fast path) or with runtime count checking.
def xa_cg_mvlet_emit_slot(exactp, idx, sl, mod):
    if al_truthy(exactp):
        return xa_emit(mod, mov_mr(5, xa_slot_off(sl), xa_cg_mvlet_exact_src(idx)))
    else:
        return xa_cg_mvlet_store_one(idx, sl, mod)

# Move an `mv-let` result into a callee-saved register either directly (exact-arity fast path) or with runtime count checking.
def xa_cg_mvlet_emit_reg(exactp, idx, reg, mod):
    if al_truthy(exactp):
        src = xa_cg_mvlet_exact_src(idx)
        if al_equal(reg, src):
            return mod
        else:
            return xa_emit(mod, mov_rr(reg, src))
    else:
        return xa_cg_mvlet_load_into(idx, reg, mod)

# Assign `mv-let` bound variables to free callee-saved registers or stack slots and emit moves from the MV return locations.
def xa_cg_mvlet_store_loop(exactp, vars, idx, ctx, mod, acc):
    if (vars is None):
        return [reverse(acc), ctx, mod]
    else:
        vname = str(head(vars))
        fregs = xa_fnctx_xfcfreeregs(ctx)
        isbox = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcboxed(ctx)) is None)) is None))
        ismut = al_bool((al_bool((xa_avl_get(vname, xa_fnctx_xfcmut(ctx)) is None)) is None))
        if ((al_bool((fregs is None)) is None) and (isbox is None) and (ismut is None)):
            return xa_cg_mvlet_store_reg(exactp, vname, idx, head(fregs), tail(fregs), tail(vars), ctx, mod, acc)
        else:
            sp = xa_ctx_alloc_slot(ctx)
            sl = head(sp)
            ctx1 = tail(sp)
            m1 = xa_cg_mvlet_emit_slot(exactp, idx, sl, mod)
            loc = [1, sl, 0]
            ent = [vname, loc, 0]
            return xa_cg_mvlet_store_loop(exactp, tail(vars), (idx + 1), ctx1, m1, cons(ent, acc))

# Store one `mv-let` variable into a free callee-saved register and continue processing remaining bindings.
def xa_cg_mvlet_store_reg(exactp, vname, idx, reg, remregs, remvars, ctx, mod, acc):
    m1 = xa_cg_mvlet_emit_reg(exactp, idx, reg, mod)
    ctx1 = xa_fnctx_upd(ctx, _freeregs, remregs)
    loc = [0, reg, 0]
    ent = [vname, loc, 0]
    return xa_cg_mvlet_store_loop(exactp, remvars, (idx + 1), ctx1, m1, cons(ent, acc))

# Bind stored `mv-let` variables (invalidating shadowed FBIP uniqueness), compile the body, and restore outer scope.
def xa_cg_mvlet_finish(exactp, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1, m1):
    st = xa_cg_mvlet_store_loop(exactp, vars, 0, ctx1, m1, None)
    pairs = head(st)
    ctx2 = nth(1, st)
    m2 = nth(2, st)
    ctx2u = xa_ctx_with_fix(ctx2, xa_uq_shadow_fix_vars(vars, xa_fnctx_xfcfix(ctx2)))
    bd = xa_cg_let_bind(pairs, ctx2u, m2)
    ctx3 = head(bd)
    m3 = tail(bd)
    rb = xa_cg_seq(body, intail, ctx3, m3)
    ctx4 = (
        lambda __rec:
            xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    )(head(rb))
    return cons(ctx4, tail(rb))

# Fast `-O2` `mv-let` path when the producer is statically proven to return the exact arity (1..4), skipping TLS MV protocol.
def xa_cg_mvlet_exact(vars, prod, body, intail, ctx, mod):
    savedenv = xa_fnctx_xfcenv(ctx)
    savedslot = xa_fnctx_xfcslot(ctx)
    savedregs = xa_fnctx_xfcfreeregs(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    rp = xa_cg_expr(prod, 3, ctx, mod)
    ctx1 = xa_ctx_restore_car(savedslot, rp)
    return xa_cg_mvlet_finish(True, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1, tail(rp))

# General `mv-let` path using thread-local `gs:[224]`/`gs:[216]` frame-matched count validation and clearing `gs:[224]` after capture.
def xa_cg_mvlet_tls(vars, prod, body, intail, ctx, mod):
    savedenv = xa_fnctx_xfcenv(ctx)
    savedslot = xa_fnctx_xfcslot(ctx)
    savedregs = xa_fnctx_xfcfreeregs(ctx)
    savedfix = xa_fnctx_xfcfix(ctx)
    m0 = xa_clear_mv_if2(2, mod)
    rp = xa_cg_expr(prod, 2, ctx, m0)
    ctx1 = xa_ctx_restore_car(savedslot, rp)
    m1 = tail(rp)
    lp = xa_cmod_label(".Lmvc", m1)
    lsng = head(lp)
    return xa_emit(
        xa_emit(tail(lp), mov_ri(10, 1)),
        mov_rgs(9, 224),
        cmp_rr(9, 4),
        jcc("ne", lsng),
        mov_rgs(10, 216),
        label(lsng),
        mov_ri(9, 0),
        mov_gsr(224, 9),
        xa_cg_mvlet_finish(None, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1)
    )

# Compile `(mv-let (vars...) producer body...)`, selecting the register-only exact path at `-O2` or the general TLS protocol.
def xa_cg_mvlet(args, intail, ctx, mod):
    vars = head(args)
    prod = nth(1, args)
    body = tail(tail(args))
    nv = xa_list_len(vars)
    if (al_truthy(xa_cmod_o2_p(mod)) and
        (xa_cmod_trace_fn(mod) is None) and
        (nv >= 1) and
        (nv <= 4) and
        al_truthy(xa_o2_exact_mv_p(prod, nv, mod, xa_fnctx_xfcenv(ctx)))):
        return xa_cg_mvlet_exact(vars, prod, body, intail, ctx, mod)
    else:
        return xa_cg_mvlet_tls(vars, prod, body, intail, ctx, mod)

# Normalize a `case` clause head (single datum or list of datums) into a flat list of match keys.
def xa_case_norm_datums(hd):
    if (hd is None):
        return None
    elif pairp(hd):
        return hd
    else:
        return [hd]

# Track distinct fixnum keys, min/max bounds, and arm mapping while checking whether a `case` qualifies for a dense jump table.
def xa_case_dense_add_keys(ks, arm, state):
    if (ks is None):
        return state
    elif (head(state) is None):
        return state
    else:
        k = head(ks)
        if (numberp(k) is None):
            return [None, 0, 0, 0, None]
        elif (xa_fixnum_fits(k) is None):
            return [None, 0, 0, 0, None]
        else:
            cnt = nth(1, state)
            mink = nth(2, state)
            maxk = nth(3, state)
            kmap = nth(4, state)
            kstr = str(k)
            if al_truthy(xa_sb_has_p(kstr, kmap)):
                return xa_case_dense_add_keys(tail(ks), arm, state)
            else:
                nkmap = xa_sb_put(kstr, arm, kmap)
                if al_equal(cnt, 0):
                    return xa_case_dense_add_keys(tail(ks), arm, [True, 1, k, k, nkmap])
                else:
                    nmin = mink
                    if (k < mink):
                        return xa_case_dense_add_keys(tail(ks), arm, [True, (cnt + 1), k, maxk, nkmap])
                    elif (k > maxk):
                        return xa_case_dense_add_keys(tail(ks), arm, [True, (cnt + 1), mink, k, nkmap])
                    else:
                        return xa_case_dense_add_keys(tail(ks), arm, [True, (cnt + 1), nmin, maxk, nkmap])

# Scan `case` clauses to collect integer jump-table metadata, arm bodies, and any trailing default clause.
def xa_case_scan_dense(cls, arm, state, arms, defbody):
    if (cls is None):
        return [state, reverse(arms), defbody]
    else:
        cl = head(cls)
        hd = head(cl)
        body = tail(cl)
        if al_truthy(xa_case_is_def_head_p(hd)):
            return [state, reverse(arms), cons(True, body)]
        else:
            ks = xa_case_norm_datums(hd)
            nstate = xa_case_dense_add_keys(ks, arm, state)
            return xa_case_scan_dense(tail(cls), (arm + 1), nstate, cons(cons(arm, body), arms), defbody)

# Emit the `.data` pointer table for a dense integer `case` jump table, filling gaps with the default label.
def xa_case_emit_jtbl_data(tid, cur, lim, kmap, dlbl, mod):
    if (cur >= lim):
        return mod
    else:
        arm = xa_sb_get_val(str(cur), kmap)
        if (arm is None):
            return xa_case_emit_jtbl_data(tid, (cur + 1), lim, kmap, dlbl, xa_cmod_emit_data([47, dlbl], mod))
        else:
            albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod), "_", str(arm))
            return xa_case_emit_jtbl_data(tid, (cur + 1), lim, kmap, dlbl, xa_cmod_emit_data([47, albl], mod))

# Emit labeled arm bodies for a jump-table `case` (used by both dense integer and perfect-hash symbol jump tables).
def xa_case_emit_arms(arms, tid, ldone, intail, ctx, mod):
    if (arms is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        ent = head(arms)
        arm = head(ent)
        body = tail(ent)
        albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod), "_", str(arm))
        m1 = xa_emit(mod, label(albl))
        rb = xa_cg_seq(body, intail, ctx, m1)
        ctx1 = xa_ctx_restore_car(saved, rb)
        m2 = xa_cg_cond_jmpdone(intail, ldone, tail(rb))
        return xa_case_emit_arms(tail(arms), tid, ldone, intail, ctx1, m2)

# Subtract the minimum key from the untagged discriminant in rax to zero-base the dense jump-table index.
def xa_cg_case_sub_min(mink, mod):
    if al_equal(mink, 0):
        return mod
    elif al_truthy(xa_i32_fits(mink)):
        return xa_emit(mod, sub_ri(0, mink))
    else:
        m1 = xa_emit(mod, mov_ri(1, mink))
        return xa_emit(m1, sub_rr(0, 1))

# Compile a dense integer `case` (`cnt >= 4`, `span <= 256`) into an O(1) bounds-checked indirect jump table.
def xa_cg_case_jtbl(keye, mink, span, kmap, arms, defbody, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    idp = xa_cmod_next_id(mod)
    tid = head(idp)
    m0 = tail(idp)
    tlbl = xa_obj_sym(".Lctbl_", tid, m0)
    dlbl = xa_obj_sym(".Lctd_", tid, m0)
    ldp = xa_cmod_label(".Lce", m0)
    ldone = head(ldp)
    m1 = tail(ldp)
    rk = xa_cg_expr(keye, None, ctx, m1)
    ctx1 = xa_ctx_restore_car(saved, rk)
    m2 = xa_emit(tail(rk), test_ri(0, 7))
    m3 = xa_emit(m2, jcc("ne", dlbl))
    m4 = xa_emit(m3, sar_ri(0, 3))
    m5 = xa_cg_case_sub_min(mink, m4)
    m6 = xa_emit(m5, cmp_ri(0, span))
    m7 = xa_emit(m6, jcc("ae", dlbl))
    m8 = xa_emit(m7, lea_rip(1, tlbl))
    m9 = xa_emit(m8, mov_rx64(2, 1, 0))
    m10 = xa_emit(m9, jmp_r(2))
    m11 = xa_cmod_emit_data([50], m10)
    m12 = xa_cmod_emit_data([0, tlbl], m11)
    lim = (mink + span)
    m13 = xa_case_emit_jtbl_data(tid, mink, lim, kmap, dlbl, m12)
    ra = xa_case_emit_arms(arms, tid, ldone, intail, ctx1, m13)
    ctx2 = xa_ctx_restore_car(saved, ra)
    m14 = xa_emit(tail(ra), label(dlbl))
    rd = xa_cg_case_def_body(defbody, intail, ctx2, m14)
    ctx3 = xa_ctx_restore_car(saved, rd)
    if al_equal(intail, True):
        return cons(ctx3, tail(rd))
    else:
        m15 = xa_emit(tail(rd), label(ldone))
        return cons(ctx3, m15)

# Emit the default arm of a jump-table `case`, returning `nil` (7) when no default clause is present.
def xa_cg_case_def_body(defbody, intail, ctx, mod):
    if (defbody is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 7))))
    else:
        return xa_cg_seq(tail(defbody), intail, ctx, mod)

# Emit a match test for one datum in a sequential `case` chain (immediate, fixnum, symbol pointer eq, or `rt_equal_bool`).
def xa_cg_case_cmp_one(datum, koff, lhit, ctx, mod):
    if (datum is None):
        return xa_cg_case_cmp_imm(7, koff, lhit, mod)
    elif (numberp(datum) and al_truthy(xa_small_fix_imm_p(datum))):
        return xa_cg_case_cmp_imm((datum * 8), koff, lhit, mod)
    elif (numberp(datum) and al_truthy(xa_fixnum_fits(datum))):
        return xa_cg_case_cmp_eqreg(xa_cg_int_into(datum, 6, mod), koff, lhit)
    elif symbolp(datum):
        return xa_cg_case_cmp_eqreg(xa_cg_sym_lit_into(str(datum), 6, mod), koff, lhit)
    else:
        return xa_emit(
            mod,
            xa_cg_quote_into(datum, 6),
            mov_rm(7, 5, koff),
            cmp_rr(7, 6),
            jcc("e", lhit),
            call("rt_equal_bool"),
            cmp_ri(0, 0),
            jcc("ne", lhit)
        )

# Emit a stack-slot load and immediate comparison jumping to `lhit` on match.
def xa_cg_case_cmp_imm(imm, koff, lhit, mod):
    return xa_emit(mod, mov_rm(0, 5, koff), cmp_ri(0, imm), jcc("e", lhit))

# Emit a stack-slot load and register `eq` comparison against `rsi` jumping to `lhit` on match.
def xa_cg_case_cmp_eqreg(mod, koff, lhit):
    return xa_emit(mod, mov_rm(7, 5, koff), cmp_rr(7, 6), jcc("e", lhit))

# Emit sequential match tests for all datums belonging to one `case` clause.
def xa_cg_case_cmp_list(ks, koff, lhit, ctx, mod):
    if (ks is None):
        return mod
    else:
        m1 = xa_cg_case_cmp_one(head(ks), koff, lhit, ctx, mod)
        return xa_cg_case_cmp_list(tail(ks), koff, lhit, ctx, m1)

# Compile fallback `case` clauses as a sequential test-and-branch chain against the spilled discriminant slot.
def xa_cg_case_chain_loop(cls, koff, ldone, intail, ctx, mod):
    if (cls is None):
        return cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod, mov_ri(0, 7))))
    else:
        cl = head(cls)
        hd = head(cl)
        body = tail(cl)
        if al_truthy(xa_case_is_def_head_p(hd)):
            return xa_cg_seq(body, intail, ctx, mod)
        else:
            ks = xa_case_norm_datums(hd)
            lp1 = xa_cmod_label(".Lch", mod)
            lhit = head(lp1)
            lp2 = xa_cmod_label(".Lcn", tail(lp1))
            lnxt = head(lp2)
            m1 = xa_cg_case_cmp_list(ks, koff, lhit, ctx, tail(lp2))
            m2 = xa_emit(m1, jmp(lnxt))
            m3 = xa_emit(m2, label(lhit))
            saved = xa_fnctx_xfcslot(ctx)
            rb = xa_cg_seq(body, intail, ctx, m3)
            ctx1 = xa_ctx_restore_car(saved, rb)
            return xa_emit(
                tail(rb),
                xa_cg_cond_jmpdone(intail, ldone),
                label(lnxt),
                xa_cg_case_chain_loop(tail(cls), koff, ldone, intail, ctx1)
            )

# Validate distinct non-empty symbol keys (< 256 bytes) and track min/max name lengths for perfect-hash symbol `case` dispatch.
def xa_symcase_add_keys(ks, arm, state):
    if (ks is None):
        return state
    elif (head(state) is None):
        return state
    else:
        k = head(ks)
        if (symbolp(k) is None):
            return [None, 0, 0, 0, None, None]
        else:
            low = string_downcase(str(k))
            slen = al_len(low)
            if ((slen < 1) or (slen >= 256)):
                return [None, 0, 0, 0, None, None]
            else:
                cnt = nth(1, state)
                minlen = nth(2, state)
                maxlen = nth(3, state)
                kmap = nth(4, state)
                syms = nth(5, state)
                if al_truthy(xa_sb_has_p(low, kmap)):
                    return [None, 0, 0, 0, None, None]
                else:
                    nkmap = xa_sb_put(low, arm, kmap)
                    nsyms = cons(cons(low, arm), syms)
                    if al_equal(cnt, 0):
                        return xa_symcase_add_keys(tail(ks), arm, [True, 1, slen, slen, nkmap, nsyms])
                    else:
                        nmin = (slen if (slen < minlen) else minlen)
                        nmax = (slen if (slen > maxlen) else maxlen)
                        return xa_symcase_add_keys(tail(ks), arm, [True, (cnt + 1), nmin, nmax, nkmap, nsyms])

# Scan `case` clauses to verify all non-default arms are distinct symbols eligible for O(1) perfect-hash dispatch.
def xa_case_scan_sym(cls, arm, state, arms, defbody):
    if (cls is None):
        return [state, reverse(arms), defbody]
    elif (head(state) is None):
        return [state, reverse(arms), defbody]
    else:
        cl = head(cls)
        hd = head(cl)
        body = tail(cl)
        if al_truthy(xa_case_is_def_head_p(hd)):
            return [state, reverse(arms), cons(True, body)]
        elif (hd is None):
            return [[None, 0, 0, 0, None, None], reverse(arms), defbody]
        else:
            ks = xa_case_norm_datums(hd)
            nstate = xa_symcase_add_keys(ks, arm, state)
            return xa_case_scan_sym(tail(cls), (arm + 1), nstate, cons(cons(arm, body), arms), defbody)

# Sample a discriminating byte from a symbol name at index `sel` (`>=0` fixed offset, `-1` last byte, `-2` middle byte,
# `-3` second-to-last byte or `0` for 1-byte names, `<= -100` clamped offset `k = -100 - sel`: byte `min(k, len-1)`).
def xa_symcase_byte_at(s, sel):
    if (sel >= 0):
        return al_at(s, sel)
    elif al_equal(sel, -1):
        return al_at(s, al_wrap((al_len(s) - 1)))
    elif al_equal(sel, -3):
        if (al_len(s) < 2):
            return 0
        else:
            return al_at(s, al_wrap((al_len(s) - 2)))
    elif (sel <= -100):
        k = al_wrap((-100 - sel))
        lst = al_wrap((al_len(s) - 1))
        return al_at(s, (k if (k < lst) else lst))
    else:
        return al_at(s, (al_len(s) >> 1))

# Pack symbol length and up to two discriminating bytes into a compact integer hash pre-key.
def xa_symcase_key(s, sel1, sel2):
    n = al_len(s)
    b1 = (0 if (sel1 is None) else xa_symcase_byte_at(s, sel1))
    b2 = (0 if (sel2 is None) else xa_symcase_byte_at(s, sel2))
    return al_wrap((al_wrap((n << 16)) + al_wrap((al_wrap((b1 << 8)) + b2))))

# Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint) for symbol discrimination.
def xa_symcase_cands_loop(cur, lim, acc):
    if (cur >= lim):
        return reverse(cons(-2, cons(-1, acc)))
    else:
        return xa_symcase_cands_loop((cur + 1), lim, cons(cur, acc))

# Append clamped selectors (`-100 - k`) for offsets `k` in `cur..lim-1`, which only some (longer) names reach, so
# sets mixing short and long names (e.g. `+` with `map-get`/`map-put`) can still be told apart.
def xa_symcase_clamp_cands_loop(cur, lim, acc):
    if (cur >= lim):
        return reverse(acc)
    else:
        return xa_symcase_clamp_cands_loop((cur + 1), lim, cons((-100 - cur), acc))

# Search selector triples `a < b < c` drawn in order from `cs` for a collision-free 3-byte pre-key; nil if none.
def xa_symcase_find_sels3(syms, c1, c2, c3):
    if (c1 is None):
        return None
    elif ((c2 is None) or (tail(c2) is None)):
        if (tail(c1) is None):
            return None
        else:
            return xa_symcase_find_sels3(syms, tail(c1), tail(tail(c1)), (tail(tail(tail(c1))) if pairp(tail(tail(c1))) else None))
    elif (c3 is None):
        return xa_symcase_find_sels3(syms, c1, tail(c2), tail(tail(c2)))
    else:
        r = xa_symcase_pair_keys3(syms, head(c1), head(c2), head(c3), None, None)
        if (al_bool((r is None)) is None):
            return [head(c1), head(c2), head(c3), r]
        else:
            return xa_symcase_find_sels3(syms, c1, c2, tail(c3))

# Take at most `n` leading items of `xs` (bounds the selector-triple search).
def xa_symcase_take(xs, n, acc):
    if ((xs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return xa_symcase_take(tail(xs), (n - 1), cons(head(xs), acc))

# Test whether a 1- or 2-byte selector pair assigns a unique pre-key to every symbol in the `case`.
def xa_symcase_pair_keys(syms, sel1, sel2, seen, acc):
    if (syms is None):
        return reverse(acc)
    else:
        it = head(syms)
        k = xa_symcase_key(head(it), sel1, sel2)
        kstr = str(k)
        if al_truthy(xa_sb_has_p(kstr, seen)):
            return None
        else:
            return xa_symcase_pair_keys(tail(syms), sel1, sel2, xa_sb_put(kstr, True, seen), cons(cons(k, it), acc))

# Search pairs of byte-offset selectors for a collision-free symbol pre-key.
def xa_symcase_find_sels2(syms, c1, rem2, allc):
    if (c1 is None):
        return None
    elif (rem2 is None):
        nx = tail(c1)
        if ((nx is None) or (tail(nx) is None)):
            return None
        else:
            return xa_symcase_find_sels2(syms, nx, tail(nx), allc)
    else:
        res = xa_symcase_pair_keys(syms, head(c1), head(rem2), None, None)
        if (al_bool((res is None)) is None):
            return [head(c1), head(rem2), res]
        else:
            return xa_symcase_find_sels2(syms, c1, tail(rem2), allc)

# Try single byte-offset selectors first before falling back to 2-byte selector pairs.
def xa_symcase_find_sels1(syms, cands, allc):
    if (cands is None):
        return xa_symcase_find_sels2(syms, allc, (tail(allc) if pairp(allc) else None), allc)
    else:
        res = xa_symcase_pair_keys(syms, head(cands), None, None, None)
        if (al_bool((res is None)) is None):
            return [head(cands), None, res]
        else:
            return xa_symcase_find_sels1(syms, tail(cands), allc)

# Combine symbol length and three sampled bytes (`0`, mid, last) via shifts/XOR when 2 bytes cannot disambiguate all symbols.
def xa_symcase_key3(s, sel1, sel2, sel3):
    n = al_len(s)
    b1 = xa_symcase_byte_at(s, sel1)
    b2 = xa_symcase_byte_at(s, sel2)
    b3 = xa_symcase_byte_at(s, sel3)
    return (((al_wrap((n << 18)) ^ al_wrap((b1 << 11))) ^ al_wrap((b2 << 5))) ^ b3)

# Verify that the 3-byte hash pre-key produces unique keys across all case symbols.
def xa_symcase_pair_keys3(syms, sel1, sel2, sel3, seen, acc):
    if (syms is None):
        return reverse(acc)
    else:
        it = head(syms)
        k = xa_symcase_key3(head(it), sel1, sel2, sel3)
        kstr = str(k)
        if al_truthy(xa_sb_has_p(kstr, seen)):
            return None
        else:
            return xa_symcase_pair_keys3(tail(syms), sel1, sel2, sel3, xa_sb_put(kstr, True, seen), cons(cons(k, it), acc))

# Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols: in-range
# offsets first, then clamped offsets (`xa-symcase-byte-at`) up to `min(maxlen, 16)`, then a bounded triple search.
def xa_symcase_find_sels(syms, minlen, maxlen):
    res0 = xa_symcase_pair_keys(syms, None, None, None, None)
    if (al_bool((res0 is None)) is None):
        return [None, None, None, res0]
    else:
        lim = (minlen if (minlen < 16) else 16)
        clim = (maxlen if (maxlen < 16) else 16)
        cands = append(xa_symcase_cands_loop(0, lim, None), xa_symcase_clamp_cands_loop(lim, clim, None))
        r12 = xa_symcase_find_sels1(syms, cands, cands)
        if (al_bool((r12 is None)) is None):
            return [head(r12), nth(1, r12), None, nth(2, r12)]
        else:
            r3a = (
                xa_symcase_pair_keys3(syms, 0, -3, -1, None, None)
                if ((minlen >= 1) and (maxlen <= 255))
                else None
            )
            if (al_bool((r3a is None)) is None):
                return [0, -3, -1, r3a]
            else:
                r3 = xa_symcase_pair_keys3(syms, 0, -2, -1, None, None)
                if (al_bool((r3 is None)) is None):
                    return [0, -2, -1, r3]
                else:
                    tc = xa_symcase_take(cands, 12, None)
                    return xa_symcase_find_sels3(syms, tc, tail(tc), (tail(tail(tc)) if pairp(tail(tc)) else None))

# Round a count up to the next power of two (minimum 4) for perfect-hash table sizing.
def xa_symcase_next_pow2(n, p):
    if (p >= n):
        return p
    else:
        return xa_symcase_next_pow2(n, (p * 2))

# Test whether `(key * mult >> sh) & mask` maps every symbol pre-key to a distinct hash-table slot.
def xa_symcase_try_slots(klist, mask, mult, sh, smap):
    if (klist is None):
        return smap
    else:
        it = head(klist)
        key = head(it)
        slot = ((al_wrap((key * mult)) >> (sh & 63)) & mask)
        sstr = str(slot)
        if al_truthy(xa_sb_has_p(sstr, smap)):
            return None
        else:
            return xa_symcase_try_slots(tail(klist), mask, mult, sh, xa_sb_put(sstr, tail(it), smap))

# Search shift amounts for a collision-free multiplicative perfect hash with a given multiplier and table mask.
def xa_symcase_try_shifts(klist, mask, mult, shifts):
    if (shifts is None):
        return None
    else:
        sh = head(shifts)
        hit = xa_symcase_try_slots(klist, mask, mult, sh, None)
        if (al_bool((hit is None)) is None):
            return cons(sh, hit)
        else:
            return xa_symcase_try_shifts(klist, mask, mult, tail(shifts))

# Search candidate hash multipliers for a collision-free slot mapping.
def xa_symcase_try_mults(klist, mask, mults, shifts):
    if (mults is None):
        return None
    else:
        mult = head(mults)
        hit = xa_symcase_try_shifts(klist, mask, mult, shifts)
        if (al_bool((hit is None)) is None):
            return cons(mult, hit)
        else:
            return xa_symcase_try_mults(klist, mask, tail(mults), shifts)

# Search candidate power-of-two table sizes (up to 256) to find a minimal collision-free perfect hash.
def xa_symcase_try_ms(klist, ms, mults, shifts):
    if (ms is None):
        return None
    else:
        m = head(ms)
        hit = xa_symcase_try_mults(klist, (m - 1), mults, shifts)
        if (al_bool((hit is None)) is None):
            return [m, head(hit), head(tail(hit)), tail(tail(hit))]
        else:
            return xa_symcase_try_ms(klist, tail(ms), mults, shifts)

# Solve an O(1) multiplicative perfect hash `(sel1, sel2, sel3, size, mult, shift, slotmap)` for a symbol `case`.
def xa_symcase_solve(syms, cnt, minlen, maxlen):
    sels = xa_symcase_find_sels(syms, minlen, maxlen)
    if (sels is None):
        return None
    else:
        sel1 = head(sels)
        sel2 = nth(1, sels)
        sel3 = nth(2, sels)
        klist = nth(3, sels)
        m0 = xa_symcase_next_pow2(cnt, 4)
        m1 = ((m0 * 2) if ((m0 * 2) < 256) else 256)
        m2 = ((m0 * 4) if ((m0 * 4) < 256) else 256)
        ms = ([256] if al_equal(m0, 256) else ([m0, m1] if al_equal(m1, m2) else [m0, m1, m2]))
        s1 = [16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36]
        h1 = xa_symcase_try_ms(klist, ms, [1], [0, 8, 16, 1, 2, 4, 12, 20])
        sol = (
            h1
            if (al_bool((h1 is None)) is None)
            else xa_symcase_try_ms(klist, ms, [
                1103515245,
                1664525,
                2147483629,
                1597334677,
                2050157723,
                1839767929,
                134775813,
                2000000033,
                1013904223,
                48271
            ], s1)
        )
        if (sol is None):
            return None
        else:
            return [sel1, sel2, head(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3]

# Intern all symbol literals referenced by a symbol-`case` dispatch table and return their `xsym_*` label map.
def xa_symcase_intern_all(syms, map, mod):
    if (syms is None):
        return cons(map, mod)
    else:
        low = head(head(syms))
        pair = xa_cmod_intern_sym(low, mod)
        slbl = xa_obj_sym("xsym_", head(pair), tail(pair))
        return xa_symcase_intern_all(tail(syms), xa_sb_put(low, slbl, map), tail(pair))

# Emit machine code loading one discriminating byte from a symbol's name string (rsi, length rcx) into `rdx`.
def xa_symcase_emit_load_byte(sel, mod):
    if (sel >= 0):
        return xa_emit(mod, movzx_rm8(2, 6, (14 + sel)))
    elif (sel <= -100):
        k = (-100 - sel)
        lp = xa_cmod_label(".Lcsk", mod)
        lok = head(lp)
        return xa_emit(
            tail(lp),
            lea_rm(2, 1, -1),
            cmp_ri(2, k),
            jcc("be", lok),
            mov_ri(2, k),
            label(lok),
            add_ri(2, 14),
            movzx_rx8(2, 6, 2)
        )
    elif al_equal(sel, -1):
        m1 = xa_emit(mod, lea_rm(2, 1, 13))
        return xa_emit(m1, movzx_rx8(2, 6, 2))
    elif al_equal(sel, -3):
        m1 = xa_emit(mod, lea_rm(2, 1, 12))
        return xa_emit(m1, movzx_rx8(2, 6, 2))
    else:
        return xa_emit(mod, mov_rr(2, 1), shr_ri(2, 1), add_ri(2, 14), movzx_rx8(2, 6, 2))

# Emit instructions computing the packed length+bytes hash pre-key into `r10` matching `xa-symcase-key`/`xa-symcase-key3`.
def xa_symcase_emit_key_build(sel1, sel2, sel3, mod):
    if (al_bool((sel3 is None)) is None):
        return xa_emit(
            mod,
            mov_rr(10, 1),
            shl_ri(10, 18),
            xa_symcase_emit_load_byte(sel1),
            shl_ri(2, 11),
            xor_rr(10, 2),
            xa_symcase_emit_load_byte(sel2),
            shl_ri(2, 5),
            xor_rr(10, 2),
            xa_symcase_emit_load_byte(sel3),
            xor_rr(10, 2)
        )
    else:
        m1 = xa_emit(mod, mov_rr(10, 1))
        m2 = xa_emit(m1, shl_ri(10, 16))
        m3 = (
            m2
            if (sel1 is None)
            else xa_emit(m2, xa_symcase_emit_load_byte(sel1), shl_ri(2, 8), or_rr(10, 2))
        )
        if (sel2 is None):
            return m3
        else:
            mc = xa_symcase_emit_load_byte(sel2, m3)
            return xa_emit(mc, or_rr(10, 2))

# Emit the `.data` verification table of expected `xsym_*` addresses (or 0 for empty slots) for perfect-hash symbol `case`.
def xa_symcase_emit_symtbl(cur, lim, smap, symmap, mod):
    if (cur >= lim):
        return mod
    else:
        hit = xa_sb_get_val(str(cur), smap)
        if (hit is None):
            return xa_symcase_emit_symtbl((cur + 1), lim, smap, symmap, xa_cmod_emit_data([46, 0], mod))
        else:
            slbl = xa_sb_get_val(head(hit), symmap)
            return xa_symcase_emit_symtbl((cur + 1), lim, smap, symmap, xa_cmod_emit_data([47, slbl], mod))

# Emit the `.data` jump-target table for a perfect-hash symbol `case`, pointing empty slots to the default label.
def xa_symcase_emit_jtbl(tid, cur, lim, smap, dlbl, mod):
    if (cur >= lim):
        return mod
    else:
        hit = xa_sb_get_val(str(cur), smap)
        if (hit is None):
            return xa_symcase_emit_jtbl(tid, (cur + 1), lim, smap, dlbl, xa_cmod_emit_data([47, dlbl], mod))
        else:
            arm = tail(hit)
            albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod), "_", str(arm))
            return xa_symcase_emit_jtbl(tid, (cur + 1), lim, smap, dlbl, xa_cmod_emit_data([47, albl], mod))

# Compile a symbol `case` (`4..128` symbols) into O(1) perfect-hash dispatch with exact interned-symbol pointer verification.
def xa_cg_case_symjtbl(keye, minlen, maxlen, syms, arms, defbody, sol, intail, ctx, mod):
    sel1 = nth(0, sol)
    sel2 = nth(1, sol)
    msz = nth(2, sol)
    mult = nth(3, sol)
    sh = nth(4, sol)
    smap = nth(5, sol)
    issym = al_equal(xa_expr_type(keye, ctx, mod), "sym")
    saved = xa_fnctx_xfcslot(ctx)
    sip = xa_symcase_intern_all(syms, None, mod)
    symmap = head(sip)
    idp = xa_cmod_next_id(tail(sip))
    tid = head(idp)
    m0 = tail(idp)
    symlbl = xa_obj_sym(".Lcsy_", tid, m0)
    tlbl = xa_obj_sym(".Lctbl_", tid, m0)
    dlbl = xa_obj_sym(".Lctd_", tid, m0)
    ldp = xa_cmod_label(".Lce", m0)
    ldone = head(ldp)
    rk = xa_cg_expr(keye, None, ctx, tail(ldp))
    ctx1 = xa_ctx_restore_car(saved, rk)
    m4 = (
        tail(rk)
        if al_truthy(issym)
        else xa_emit(tail(rk), mov_rr(10, 0), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", dlbl))
    )
    m5 = xa_emit(m4, mov_rm(6, 0, 5))
    m6 = xa_emit(m5, mov_rm(1, 6, 6))
    m7 = (
        xa_emit(m6, cmp_ri(1, minlen), jcc("ne", dlbl))
        if al_equal(minlen, maxlen)
        else xa_emit(m6, cmp_ri(1, minlen), jcc("b", dlbl), cmp_ri(1, maxlen), jcc("a", dlbl))
    )
    m8 = xa_symcase_emit_key_build(sel1, sel2, nth(6, sol), m7)
    m9 = (m8 if al_equal(mult, 1) else xa_emit(m8, imul_rri(10, 10, mult)))
    m10 = (m9 if al_equal(sh, 0) else xa_emit(m9, shr_ri(10, sh)))
    m11 = xa_emit(m10, and_ri(10, (msz - 1)))
    m12 = xa_emit(m11, lea_rip(6, symlbl))
    m13 = xa_emit(m12, mov_rx64(2, 6, 10))
    m14 = xa_emit(m13, test_rr(2, 2))
    m15 = xa_emit(m14, jcc("e", dlbl))
    m16 = xa_emit(m15, mov_rm(2, 2, 0))
    m17 = xa_emit(m16, cmp_rr(0, 2))
    m18 = xa_emit(m17, jcc("ne", dlbl))
    m19 = xa_emit(m18, lea_rip(6, tlbl))
    m20 = xa_emit(m19, mov_rx64(2, 6, 10))
    m21 = xa_emit(m20, jmp_r(2))
    md1 = xa_cmod_emit_data([50], m21)
    md2 = xa_cmod_emit_data([0, symlbl], md1)
    md3 = xa_symcase_emit_symtbl(0, msz, smap, symmap, md2)
    md4 = xa_cmod_emit_data([50], md3)
    md5 = xa_cmod_emit_data([0, tlbl], md4)
    md6 = xa_symcase_emit_jtbl(tid, 0, msz, smap, dlbl, md5)
    ra = xa_case_emit_arms(arms, tid, ldone, intail, ctx1, md6)
    ctx2 = xa_ctx_restore_car(saved, ra)
    me1 = xa_emit(tail(ra), label(dlbl))
    rd = xa_cg_case_def_body(defbody, intail, ctx2, me1)
    ctx3 = xa_ctx_restore_car(saved, rd)
    if al_equal(intail, True):
        return cons(ctx3, tail(rd))
    else:
        return cons(ctx3, xa_emit(tail(rd), label(ldone)))

# Attempt to compile a `case` expression as an O(1) perfect-hash symbol jump table, returning `nil` if ineligible.
def xa_cg_case_try_sym(keye, cls, intail, ctx, mod):
    sc = xa_case_scan_sym(cls, 0, [True, 0, 0, 0, None, None], None, None)
    st = head(sc)
    ok = head(st)
    cnt = nth(1, st)
    if (al_truthy(ok) and (cnt >= 4) and (cnt <= 128)):
        syms = reverse(nth(5, st))
        sol = xa_symcase_solve(syms, cnt, nth(2, st), nth(3, st))
        if (sol is None):
            return None
        else:
            return xa_cg_case_symjtbl(keye, nth(2, st), nth(3, st), syms, nth(1, sc), nth(2, sc), sol, intail, ctx, mod)
    else:
        return None

# Compile `(case key clause ...)` via dense integer jump table, perfect-hash symbol jump table, or sequential chain.
def xa_cg_case(args, intail, ctx, mod):
    keye = head(args)
    cls = tail(args)
    if (cls is None):
        return xa_cg_case_empty(keye, intail, ctx, mod)
    else:
        initst = [True, 0, 0, 0, None]
        sc = xa_case_scan_dense(cls, 0, initst, None, None)
        st = head(sc)
        ok = head(st)
        cnt = nth(1, st)
        mink = nth(2, st)
        maxk = nth(3, st)
        kmap = nth(4, st)
        span = ((maxk - mink) + 1)
        if (al_truthy(ok) and (cnt >= 4) and (span <= 256)):
            return xa_cg_case_jtbl(keye, mink, span, kmap, nth(1, sc), nth(2, sc), intail, ctx, mod)
        else:
            sres = xa_cg_case_try_sym(keye, cls, intail, ctx, mod)
            if (al_bool((sres is None)) is None):
                return sres
            else:
                saved = xa_fnctx_xfcslot(ctx)
                sp = xa_ctx_alloc_slot(ctx)
                ks = head(sp)
                ctx1 = tail(sp)
                koff = xa_slot_off(ks)
                rk = xa_cg_expr(keye, None, ctx1, mod)
                ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rk)
                m1 = xa_emit(tail(rk), mov_mr(5, koff, 0))
                lp = xa_cmod_label(".Lce", m1)
                ldone = head(lp)
                rc = xa_cg_case_chain_loop(cls, koff, ldone, intail, ctx2, tail(lp))
                ctx3 = xa_ctx_restore_car(saved, rc)
                if al_equal(intail, True):
                    return cons(ctx3, tail(rc))
                else:
                    m2 = xa_emit(tail(rc), label(ldone))
                    return cons(ctx3, m2)

# Compile a clausal-less `(case key)` by evaluating `key` for side effects and returning `nil`.
def xa_cg_case_empty(keye, intail, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rk = xa_cg_expr(keye, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, rk)
    m1 = xa_emit(tail(rk), mov_ri(0, 7))
    return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Emit a fused tag-5 + header-subtag conditional branch (matching raw structs 120/152 alongside boxed vec 104 for `vecp`).
def xa_cg_branch_tag5p(sub, arg, wanttrue, lbl, ctx, mod):
    fold = xa_static_tag5p_fold(sub, arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_branch_const(al_equal(fold, 1), wanttrue, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m0 = tail(r1)
        if (wanttrue is None):
            return xa_cg_branch_tag5p_false(sub, lbl, ctx1, m0)
        else:
            lp = xa_cmod_label(".Lf", m0)
            lfail = head(lp)
            m1 = xa_emit(tail(lp), lea_rm(1, 0, -5))
            m2 = xa_emit(m1, test_ri(1, 7))
            m3 = xa_emit(m2, jcc("ne", lfail))
            m4 = xa_emit(m3, mov_rm(1, 0, -5))
            if al_equal(sub, 104):
                return cons(
                    ctx1,
                    xa_emit(
                        m4,
                        mov_rr(2, 1),
                        and_ri(1, 232),
                        cmp_ri(1, 104),
                        jcc("e", lbl),
                        and_ri(2, 248),
                        cmp_ri(2, 152),
                        jcc("e", lbl),
                        label(lfail)
                    )
                )
            else:
                return cons(ctx1, xa_emit(m4, and_ri(1, 248), cmp_ri(1, sub), jcc("e", lbl), label(lfail)))

# Emit the jump-on-false path of a tag-5 + header-subtag branch check.
def xa_cg_branch_tag5p_false(sub, lbl, ctx, mod):
    m1 = xa_emit(mod, lea_rm(1, 0, -5))
    m2 = xa_emit(m1, test_ri(1, 7))
    m3 = xa_emit(m2, jcc("ne", lbl))
    m4 = xa_emit(m3, mov_rm(1, 0, -5))
    if al_equal(sub, 104):
        lp = xa_cmod_label(".Lok", m4)
        lok = head(lp)
        return cons(
            ctx,
            xa_emit(
                xa_emit(tail(lp), mov_rr(2, 1)),
                and_ri(1, 232),
                cmp_ri(1, 104),
                jcc("e", lok),
                and_ri(2, 248),
                cmp_ri(2, 152),
                jcc("ne", lbl),
                label(lok)
            )
        )
    else:
        return cons(ctx, xa_emit(m4, and_ri(1, 248), cmp_ri(1, sub), jcc("ne", lbl)))

# Compile a value-producing tag-5 heap-subtag predicate (`vecp`, `mapp`, `f64p`, etc.) with static folding and branchless `cmov`.
def xa_cg_inline_tag5p(sub, arg, intail, ctx, mod):
    fold = xa_static_tag5p_fold(sub, arg, ctx, mod)
    if (al_bool((fold is None)) is None):
        return xa_cg_emit_static_bool(fold, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(arg, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        lp = xa_cmod_label(".Ld", tail(r1))
        ldone = head(lp)
        m0 = xa_emit(tail(lp), mov_rr(2, 0))
        m1 = xa_emit(m0, mov_ri(0, 7))
        m2 = xa_emit(m1, lea_rm(1, 2, -5))
        m3 = xa_emit(m2, test_ri(1, 7))
        m4 = xa_emit(m3, jcc("ne", ldone))
        m5 = xa_emit(m4, mov_rm(1, 2, -5))
        if al_equal(sub, 104):
            lp2 = xa_cmod_label(".Lh", m5)
            lhit = head(lp2)
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(lp2), and_ri(1, 232)),
                    cmp_ri(1, 104),
                    jcc("e", lhit),
                    mov_rm(1, 2, -5),
                    and_ri(1, 248),
                    cmp_ri(1, 152),
                    jcc("ne", ldone),
                    label(lhit),
                    mov_rrip(0, "rt_val_t"),
                    label(ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )
        else:
            return cons(
                ctx1,
                xa_emit(
                    m5,
                    and_ri(1, 248),
                    cmp_ri(1, sub),
                    mov_rrip(1, "rt_val_t"),
                    cmovcc("e", 0, 1),
                    label(ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Emit an inline tag-5 length load from object payload offset +3 with cold slow-path fallback.
def xa_cg_inline_tag5len(sub, slowlbl, arg, intail, ctx, mod):
    return xa_cg_inline_tag5len_off(sub, 3, slowlbl, arg, intail, ctx, mod)

# Emit an inline tag-5 length load from a caller-specified payload offset (e.g., `+19` for `slice-len`) with cold fallback.
def xa_cg_inline_tag5len_off(sub, off, slowlbl, arg, intail, ctx, mod):
    at = xa_expr_type(arg, ctx, mod)
    isslice = (al_equal(sub, 200) and al_equal(at, "slice"))
    istag5 = (al_equal(sub, 104) and al_equal(at, "vec"))
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr(arg, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    if al_truthy(isslice):
        return cons(
            ctx1,
            xa_emit(xa_emit(tail(r1), mov_rm(0, 0, off)), shl_ri(0, 3), xa_finish_tail(intail, ctx1))
        )
    else:
        lp1 = xa_cmod_label(".Ls", tail(r1))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m0 = (
            tail(lp2)
            if al_truthy(istag5)
            else xa_emit(tail(lp2), lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", lslow))
        )
        return cons(
            ctx1,
            xa_emit(
                m0,
                mov_rm(1, 0, -5),
                and_ri(1, 248),
                cmp_ri(1, sub),
                jcc("ne", lslow),
                mov_rm(0, 0, off),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([1, 7, 0]),
                xa_cmod_emit_cold([9, slowlbl]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Emit a fixnum tag check on index register `rsi` unless statically proven a fixnum.
def xa_cg_vecref_idx_tag(isfix, lslow, mod):
    if al_truthy(isfix):
        return mod
    else:
        m1 = xa_emit(mod, test_ri(6, 7))
        return xa_emit(m1, jcc("ne", lslow))

# Emit a tag-5 + boxed-vector subtag (104) check on `reg`, skipping tag-5 when `istag5` (`"vec"`) or all checks when `isvec`.
def xa_cg_vecref_tag5_chk_ex(isvec, istag5, reg, lslow, mod):
    if al_truthy(isvec):
        return mod
    elif al_truthy(istag5):
        return xa_emit(mod, mov_rm(1, reg, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", lslow))
    else:
        return xa_emit(
            mod,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, 104),
            jcc("ne", lslow)
        )

# Emit a tag-5 + boxed-vector subtag (104) check on `reg` unless statically proven a boxed vector.
def xa_cg_vecref_tag5_chk(isvec, reg, lslow, mod):
    return xa_cg_vecref_tag5_chk_ex(isvec, None, reg, lslow, mod)

# Compile `vec-ref` inline, specializing constant indices and eliding tag/bounds checks when proven by static types and BCE.
def xa_cg_inline_vecref_over(args, intail, ctx, mod):
    vexpr = head(args)
    iexpr = nth(1, args)
    if (numberp(iexpr) and (iexpr >= 0) and (iexpr <= 1000000)):
        return xa_cg_inline_vecref_const(vexpr, iexpr, intail, ctx, mod)
    else:
        vt = xa_expr_type(vexpr, ctx, mod)
        isvec = al_or(xa_boxed_vec_type_p(vt, mod), lambda: xa_bce_bvec_p(vexpr, ctx, mod))
        istag5 = al_equal(vt, "vec")
        ifix = xa_expr_fixnum_p(iexpr, ctx, mod)
        inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod)
        pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod)
        ctx1 = head(pr)
        if (al_truthy(isvec) and al_truthy(ifix) and al_truthy(inb)):
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), lea_rm(2, 7, 11)),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_finish_tail(intail, ctx1)
                )
            )
        else:
            lp1 = xa_cmod_label(".Ls", tail(pr))
            lslow = head(lp1)
            lp2 = xa_cmod_label(".Ld", tail(lp1))
            ldone = head(lp2)
            m7 = xa_cg_vecref_tag5_chk_ex(isvec, istag5, 7, lslow, tail(lp2))
            m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7)
            return cons(
                ctx1,
                xa_emit(
                    (
                        m8
                        if al_truthy(inb)
                        else xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    ),
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    label(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([9, "rt_b_vec_ref"]),
                    xa_cmod_emit_cold([7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Compile `vec-ref` with a non-negative constant index for ADT tags, raw/boxed structs, and BCE-verified vectors.
def xa_cg_inline_vecref_const(vexpr, idx, intail, ctx, mod):
    vt = xa_expr_type(vexpr, ctx, mod)
    nf = (xa_typ_struct_nf(vt, mod) if stringp(vt) else None)
    israw = (xa_raw_f64_struct_p(vt, mod) if numberp(nf) else None)
    isi64raw = (xa_raw_i64_struct_p(vt, mod) if numberp(nf) else None)
    if (al_equal(idx, 0) and al_truthy(xa_adt_type_p(vt, mod))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(vexpr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rm(0, 0, 11))
        return cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    elif (numberp(nf) and (idx >= 0) and (idx <= nf)):
        if al_truthy(israw):
            vloc = (xa_verified_raw_struct_param_p(vexpr, 120, idx, ctx, mod) if (idx >= 1) else None)
            if (al_bool((vloc is None)) is None):
                return xa_cg_raw_verified_ref(vloc, 120, idx, intail, ctx, mod)
            else:
                saved = xa_fnctx_xfcslot(ctx)
                r1 = xa_cg_expr(vexpr, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, r1)
                return xa_cg_raw_checked_ref(120, idx, intail, ctx1, tail(r1))
        elif al_truthy(isi64raw):
            vloc = (xa_verified_raw_struct_param_p(vexpr, 152, idx, ctx, mod) if (idx >= 1) else None)
            if (al_bool((vloc is None)) is None):
                return xa_cg_raw_verified_ref(vloc, 152, idx, intail, ctx, mod)
            else:
                saved = xa_fnctx_xfcslot(ctx)
                r1 = xa_cg_expr(vexpr, None, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, r1)
                return xa_cg_raw_checked_ref(152, idx, intail, ctx1, tail(r1))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(vexpr, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), mov_rm(0, 0, (11 + (idx * 8))))
            return cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    else:
        isvec = al_or(
            xa_bce_bvec_p(vexpr, ctx, mod),
            lambda: (
                (al_or(xa_adt_type_p(vt, mod), lambda: numberp(nf)) if (isi64raw is None) else None)
                if (israw is None)
                else None
            )
        )
        istag5 = al_equal(vt, "vec")
        inb = xa_bce_inbounds_p(vexpr, idx, ctx, mod)
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(vexpr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        i8 = (idx * 8)
        if (al_truthy(isvec) and al_truthy(inb)):
            m11 = xa_emit(tail(r1), mov_rm(0, 0, (11 + i8)))
            return cons(ctx1, xa_finish_tail(intail, ctx1, m11))
        else:
            lp1 = xa_cmod_label(".Ls", tail(r1))
            lslow = head(lp1)
            lp2 = xa_cmod_label(".Ld", tail(lp1))
            ldone = head(lp2)
            m7 = xa_cg_vecref_tag5_chk_ex(isvec, istag5, 0, lslow, tail(lp2))
            return cons(
                ctx1,
                xa_emit(
                    (m7 if al_truthy(inb) else xa_emit(m7, mov_rm(1, 0, 3), cmp_ri(1, idx), jcc("be", lslow))),
                    mov_rm(0, 0, (11 + i8)),
                    label(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([1, 7, 0]),
                    xa_cmod_emit_cold([4, 6, i8]),
                    xa_cmod_emit_cold([9, "rt_b_vec_ref"]),
                    xa_cmod_emit_cold([7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )

# Emit a string low-tag (2) check on `rdi` jumping to `lslow` unless statically known to be `str`.
def xa_cg_cca_str_chk(isstr, lslow, mod):
    if al_truthy(isstr):
        return mod
    else:
        return xa_emit(mod, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", lslow))

# Emit a fixnum tag check on `rsi` jumping to `lslow` unless statically known to be a fixnum.
def xa_cg_cca_idx_chk(isidx, lslow, mod):
    if al_truthy(isidx):
        return mod
    else:
        m1 = xa_emit(mod, test_ri(6, 7))
        return xa_emit(m1, jcc("ne", lslow))

# Compile `char-code-at` / `byte` inline with optional static type and BCE bounds-check elision.
def xa_cg_inline_cca_over(args, intail, ctx, mod):
    isstr = al_equal(xa_expr_type(head(args), ctx, mod), "str")
    isidx = xa_expr_fixnum_p(nth(1, args), ctx, mod)
    inb = xa_bce_inbounds_p(head(args), nth(1, args), ctx, mod)
    pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod)
    ctx1 = head(pr)
    if (al_truthy(isstr) and al_truthy(isidx) and al_truthy(inb)):
        return cons(
            ctx1,
            xa_emit(
                xa_emit(tail(pr), mov_rr(1, 6)),
                sar_ri(1, 3),
                lea_rm(2, 7, 14),
                movzx_rx8(0, 2, 1),
                shl_ri(0, 3),
                xa_finish_tail(intail, ctx1)
            )
        )
    else:
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m3 = xa_cg_cca_idx_chk(isidx, lslow, xa_cg_cca_str_chk(isstr, lslow, tail(lp2)))
        m4 = xa_emit(m3, mov_rr(1, 6))
        m5 = xa_emit(m4, sar_ri(1, 3))
        return cons(
            ctx1,
            xa_emit(
                (m5 if al_truthy(inb) else xa_emit(m5, mov_rm(2, 7, 6), cmp_rr(1, 2), jcc("ae", lslow))),
                lea_rm(2, 7, 14),
                movzx_rx8(0, 2, 1),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold([0, lslow]),
                xa_cmod_emit_cold([9, "rt_b_char_code_at"]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )

# Emit an `-O2` inline fast path for `bytes-skip-ws` handling 0 or 1 leading ASCII space without a runtime call.
def xa_cg_inline_bytes_skip_ws_over(args, intail, ctx, mod):
    sexpr = head(args)
    iexpr = nth(1, args)
    isstr = al_equal(xa_expr_type(sexpr, ctx, mod), "str")
    isfix = xa_expr_fixnum_p(iexpr, ctx, mod)
    pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod)
    ctx1 = head(pr)
    lp1 = xa_cmod_label(".Ls", tail(pr))
    lslow = head(lp1)
    lp2 = xa_cmod_label(".Lr", tail(lp1))
    lret0 = head(lp2)
    lp3 = xa_cmod_label(".Ld", tail(lp2))
    ldone = head(lp3)
    __th_1 = lp3
    __th_2 = tail(__th_1)
    __th_3 = xa_cg_cca_str_chk(isstr, lslow, __th_2)
    __th_4 = xa_cg_cca_idx_chk(isfix, lslow, __th_3)
    __th_5 = xa_cmod_emit([1, 1, 6], __th_4)
    __th_6 = xa_cmod_emit([36, 1, 3], __th_5)
    __th_7 = xa_cmod_emit([2, 2, 7, 6], __th_6)
    __th_8 = xa_cmod_emit([22, 1, 2], __th_7)
    __th_9 = xa_cmod_emit([5, "e", lret0], __th_8)
    __th_10 = xa_cmod_emit([5, "a", lslow], __th_9)
    __th_11 = xa_cmod_emit([14, 11, 7, 14], __th_10)
    __th_12 = xa_cmod_emit([40, 0, 11, 1], __th_11)
    __th_13 = xa_cmod_emit([10, 0, 32], __th_12)
    __th_14 = xa_cmod_emit([5, "a", lret0], __th_13)
    __th_15 = xa_cmod_emit([5, "ne", lslow], __th_14)
    __th_16 = xa_cmod_emit([11, 1, 1], __th_15)
    __th_17 = xa_cmod_emit([22, 1, 2], __th_16)
    __th_18 = xa_cmod_emit([5, "a", lslow], __th_17)
    __th_19 = xa_cmod_emit([5, "e", lslow], __th_18)
    __th_20 = xa_cmod_emit([40, 0, 11, 1], __th_19)
    __th_21 = xa_cmod_emit([10, 0, 32], __th_20)
    __th_22 = xa_cmod_emit([5, "be", lslow], __th_21)
    __th_23 = xa_cmod_emit([14, 0, 6, 8], __th_22)
    __th_24 = xa_cmod_emit([7, ldone], __th_23)
    __th_25 = xa_cmod_emit([0, lret0], __th_24)
    __th_26 = xa_cmod_emit([1, 0, 6], __th_25)
    __th_27 = xa_cmod_emit([0, ldone], __th_26)
    __th_28 = xa_cmod_emit_cold([0, lslow], __th_27)
    __th_29 = xa_cmod_emit_cold([9, "rt_b_bytes_skip_ws"], __th_28)
    __th_30 = xa_cmod_emit_cold([7, ldone], __th_29)
    __th_31 = xa_finish_tail(intail, ctx1, __th_30)
    return cons(ctx1, __th_31)

# Emit direct-trap tag checks and bounds-checked inline load for `-O2` `bytes-u32-at` (0), `bytes-u64-at` (1), and `bytes-i64-at` (2).
def xa_cg_inline_bytes_at_body(width, kind, sreg, ireg, isstr, isidx, intail, ctx, mod):
    m1 = (
        mod
        if al_truthy(isstr)
        else xa_emit(mod, lea_rm(1, sreg, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    )
    m2 = (m1 if al_truthy(isidx) else xa_emit(m1, test_ri(ireg, 7), jcc("ne", "rt_prim_oob")))
    m3 = xa_emit(
        m2,
        mov_rr(1, ireg),
        sar_ri(1, 3),
        mov_rm(2, sreg, 6),
        sub_ri(2, width),
        jcc("b", "rt_prim_oob"),
        cmp_rr(1, 2),
        jcc("a", "rt_prim_oob"),
        lea_rm(2, sreg, 14),
        add_rr(2, 1)
    )
    if al_equal(kind, 0):
        return cons(ctx, xa_emit(m3, mov_rm32(0, 2, 0), shl_ri(0, 3), xa_finish_tail(intail, ctx)))
    elif al_equal(kind, 1):
        lp1 = xa_cmod_label(".Lu64b", m3)
        lcold = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        return cons(
            ctx,
            xa_emit(
                tail(lp2),
                mov_rm(0, 2, 0),
                mov_rr(1, 0),
                shr_ri(1, 60),
                jcc("ne", lcold),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold([0, lcold]),
                xa_cmod_emit_cold([9, "rt_b_bytes_u64_at"]),
                xa_cmod_emit_cold([7, ldone]),
                xa_finish_tail(intail, ctx)
            )
        )
    else:
        lp = xa_cmod_label(".Ld", m3)
        ldone = head(lp)
        return cons(
            ctx,
            xa_emit(tail(lp), mov_rm(0, 2, 0), xa_cg_raw_i64_box_rax(ldone), xa_finish_tail(intail, ctx))
        )

# Compile `-O2` `bytes-u32-at`, `bytes-u64-at`, and `bytes-i64-at` inline with zero-call bounds checks and cold BigInt boxing.
def xa_cg_inline_bytes_at_over(width, kind, args, intail, ctx, mod):
    sexpr = head(args)
    iexpr = nth(1, args)
    isstr = al_equal(xa_expr_type(sexpr, ctx, mod), "str")
    isidx = xa_expr_fixnum_p(iexpr, ctx, mod)
    rs = (xa_cg_reg_atom(sexpr, ctx) if al_equal(kind, 0) else None)
    ri = (xa_cg_reg_atom(iexpr, ctx) if al_equal(kind, 0) else None)
    if (al_equal(kind, 0) and
        (not (rs is None)) and
        numberp(iexpr) and
        (iexpr >= 0) and
        al_truthy(xa_i32_fits((iexpr + 14)))):
        m1 = (
            mod
            if al_truthy(isstr)
            else xa_emit(mod, lea_rm(1, rs, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
        )
        return cons(
            ctx,
            xa_emit(
                m1,
                mov_rm(2, rs, 6),
                cmp_ri(2, (iexpr + 4)),
                jcc("b", "rt_prim_oob"),
                mov_rm32(0, rs, (iexpr + 14)),
                shl_ri(0, 3),
                xa_finish_tail(intail, ctx)
            )
        )
    elif ((al_bool((rs is None)) is None) and (al_bool((ri is None)) is None)):
        return xa_cg_inline_bytes_at_body(width, kind, rs, ri, isstr, isidx, intail, ctx, mod)
    elif (al_equal(kind, 0) and (not (rs is None)) and al_truthy(xa_atom_in_p(iexpr, ctx))):
        return xa_cg_inline_bytes_at_body(width, kind, rs, 0, isstr, isidx, intail, ctx, xa_emit_atom_into(iexpr, 0, ctx, mod))
    elif (al_equal(kind, 0) and (not (rs is None)) and al_truthy(xa_cg_callee_saved_p(rs))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_expr(iexpr, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_inline_bytes_at_body(width, kind, rs, 0, isstr, isidx, intail, ctx1, tail(r1))
    else:
        pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod)
        ctx1 = head(pr)
        return xa_cg_inline_bytes_at_body(width, kind, 7, 6, isstr, isidx, intail, ctx1, tail(pr))

# Emit a slice tag-5 + subtag-200 guard on `rdi` jumping to `rt_err_not_slice` unless statically typed `slice`.
def xa_cg_sliceref_tag_chk(isslice, mod):
    if al_truthy(isslice):
        return mod
    else:
        return xa_emit(
            mod,
            mov_rr(0, 7),
            and_ri(0, 7),
            cmp_ri(0, 5),
            jcc("ne", "rt_err_not_slice"),
            mov_rm(0, 7, -5),
            and_ri(0, 248),
            cmp_ri(0, 200),
            jcc("ne", "rt_err_not_slice")
        )

# Emit a fixnum tag guard on `rsi` for `slice-ref` unless statically proven a fixnum.
def xa_cg_sliceref_idx_chk(isfix, mod):
    if al_truthy(isfix):
        return mod
    else:
        m1 = xa_emit(mod, test_ri(6, 7))
        return xa_emit(m1, jcc("ne", "rt_prim_oob"))

# Emit Python-style negative-index wraparound and underflow guard for `slice-ref` unless the index is a non-negative literal.
def xa_cg_sliceref_neg_adj(nonneglit, mod):
    if al_truthy(nonneglit):
        return mod
    else:
        lp = xa_cmod_label(".Lp", mod)
        lpos = head(lp)
        return xa_emit(
            xa_emit(tail(lp), cmp_ri(6, 0)),
            jcc("ge", lpos),
            add_rr(6, 1),
            label(lpos),
            cmp_ri(6, 0),
            jcc("l", "rt_prim_oob")
        )

# Compile `slice-ref` inline by reading the backing string, start offset, and slice length with full bounds checking.
def xa_cg_inline_sliceref_over(args, intail, ctx, mod):
    slexpr = head(args)
    iexpr = nth(1, args)
    isslice = al_equal(xa_expr_type(slexpr, ctx, mod), "slice")
    isfix = xa_expr_fixnum_p(iexpr, ctx, mod)
    nonneglit = ((xa_fixnum_fits(iexpr) if (iexpr >= 0) else None) if numberp(iexpr) else None)
    pr = xa_cg_pair_args(slexpr, iexpr, ctx, mod)
    ctx1 = head(pr)
    __th_1 = pr
    __th_2 = tail(__th_1)
    __th_3 = xa_cg_sliceref_tag_chk(isslice, __th_2)
    __th_4 = xa_cg_sliceref_idx_chk(isfix, __th_3)
    __th_5 = xa_cmod_emit([36, 6, 3], __th_4)
    __th_6 = xa_cmod_emit([2, 1, 7, 19], __th_5)
    __th_7 = xa_cg_sliceref_neg_adj(nonneglit, __th_6)
    __th_8 = xa_cmod_emit([22, 6, 1], __th_7)
    __th_9 = xa_cmod_emit([5, "ge", "rt_prim_oob"], __th_8)
    __th_10 = xa_cmod_emit([2, 2, 7, 3], __th_9)
    __th_11 = xa_cmod_emit([2, 1, 7, 11], __th_10)
    __th_12 = xa_cmod_emit([14, 2, 2, 14], __th_11)
    __th_13 = xa_cmod_emit([23, 2, 1], __th_12)
    __th_14 = xa_cmod_emit([40, 0, 2, 6], __th_13)
    __th_15 = xa_cmod_emit([34, 0, 3], __th_14)
    __th_16 = xa_finish_tail(intail, ctx1, __th_15)
    return cons(ctx1, __th_16)

# Emit a fixnum low-tag check on one register jumping to `rt_err_not_num` unless statically proven a fixnum.
def xa_cg_chk_fix_reg(reg, isfix, mod):
    if al_truthy(isfix):
        return mod
    else:
        m1 = xa_emit(mod, test_ri(reg, 7))
        return xa_emit(m1, jcc("ne", "rt_err_not_num"))

# Emit a combined fixnum tag check on `rdi` and `rsi` (`or` + `test`) skipping operands already proven fixnums.
def xa_cg_chk_fix2(isf1, isf2, mod):
    if (al_truthy(isf1) and al_truthy(isf2)):
        return mod
    elif al_truthy(isf1):
        return xa_cg_chk_fix_reg(6, None, mod)
    elif al_truthy(isf2):
        return xa_cg_chk_fix_reg(7, None, mod)
    else:
        return xa_emit(mod, mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_err_not_num"))

# Emit fixnum tag checks for binary ALU operands residing in `rax` (0) and `rsi` (6).
def xa_cg_chk_fix_alu(isf1, isf2, mod):
    if (al_truthy(isf1) and al_truthy(isf2)):
        return mod
    elif al_truthy(isf1):
        return xa_cg_chk_fix_reg(6, None, mod)
    elif al_truthy(isf2):
        return xa_cg_chk_fix_reg(0, None, mod)
    else:
        return xa_emit(mod, xa_cg_chk_fix_reg(0, None), xa_cg_chk_fix_reg(6, None))

# Emit a fused branch for `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline fixnum tag guards (erroring on non-fixnums).
def xa_cg_branch_fx_cmp(cc, e1, e2, wanttrue, lbl, ctx, mod):
    jccuse = xa_pick_cc(cc, wanttrue)
    if al_truthy(xa_small_fix_imm_p(e2)):
        if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
            return xa_cg_branch_cmp_imm_fast(jccuse, e1, e2, lbl, ctx, mod)
        elif al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod)):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr_fx(e1, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            k8 = (e2 * 8)
            return cons(ctx1, xa_emit(tail(r1), cmp_ri(0, k8), jcc(jccuse, lbl)))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(e1, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m0 = xa_cg_chk_fix_reg(0, None, tail(r1))
            k8 = (e2 * 8)
            return cons(ctx1, xa_emit(m0, cmp_ri(0, k8), jcc(jccuse, lbl)))
    else:
        usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, mod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
        usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod)
        isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
        isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod), lambda: usefx2)
        if (al_truthy(isf1) and al_truthy(isf2) and (usefx1 is None) and (usefx2 is None)):
            return xa_cg_branch_cmp_fast(jccuse, e1, e2, lbl, ctx, mod)
        else:
            pr = xa_cg_pair_args_fx(e1, e2, ctx, mod)
            return cons(head(pr), xa_emit(tail(pr), xa_cg_chk_fix2(isf1, isf2), cmp_rr(7, 6), jcc(jccuse, lbl)))

# Compile value-producing `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline tag checks and branchless `cmov`.
def xa_cg_inline_fxcmp(cc, args, intail, ctx, mod):
    e1 = head(args)
    e2 = nth(1, args)
    if al_truthy(xa_small_fix_imm_p(e2)):
        if al_truthy(xa_expr_fixnum_p(e1, ctx, mod)):
            return xa_cg_inline_cmp_imm_fast(cc, e1, e2, intail, ctx, mod)
        elif al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod)):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr_fx(e1, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            k8 = (e2 * 8)
            return cons(ctx1, xa_emit(tail(r1), cmp_ri(0, k8), xa_emit_bool_cmov(cc), xa_finish_tail(intail, ctx1)))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(e1, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m0 = xa_cg_chk_fix_reg(0, None, tail(r1))
            k8 = (e2 * 8)
            return cons(ctx1, xa_emit(m0, cmp_ri(0, k8), xa_emit_bool_cmov(cc), xa_finish_tail(intail, ctx1)))
    else:
        usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, mod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
        usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod)
        isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
        isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod), lambda: usefx2)
        if (al_truthy(isf1) and al_truthy(isf2) and (usefx1 is None) and (usefx2 is None)):
            return xa_cg_inline_cmp_fast(cc, e1, e2, intail, ctx, mod)
        else:
            pr = xa_cg_pair_args_fx(e1, e2, ctx, mod)
            m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
            m1 = xa_emit(m0, cmp_rr(7, 6))
            m2 = xa_emit_bool_cmov(cc, m1)
            return cons(head(pr), xa_finish_tail(intail, head(pr), m2))

# Compile unary `(fx- x)` inline with a fixnum tag check and wrapping `neg rax`.
def xa_cg_inline_fxneg_on(e1, intail, ctx, mod):
    usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr_fx(e1, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    __th_1 = r1
    __th_2 = tail(__th_1)
    __th_3 = xa_cg_chk_fix_reg(0, isf1, __th_2)
    __th_4 = xa_cmod_emit([61, 0], __th_3)
    __th_5 = xa_finish_tail(intail, ctx1, __th_4)
    return cons(ctx1, __th_5)

# Emit a binary fixnum ALU op (`add`/`sub`/`or`/`and`/`xor`) using direct reg-reg or reserved scratch-reg (`r10`/`r9`/`r11`) targeting when safe.
def xa_cg_inline_fxbin_alu(rrop, comm, e1, e2, intail, ctx, mod):
    usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, mod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
    usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod), lambda: usefx2)
    r1 = (xa_cg_reg_atom(e1, ctx) if al_truthy(comm) else None)
    r2 = xa_cg_reg_atom(e2, ctx)
    if ((al_bool((r2 is None)) is None) and
        (al_truthy(xa_atom_in_p(e1, ctx)) or
            al_truthy(xa_cg_callee_saved_p(r2)) or
            (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(xa_cg_fx_tree_p(e1, ctx, mod))))):
        saved = xa_fnctx_xfcslot(ctx)
        ev = (
            cons(ctx, xa_emit_atom_into(e1, 0, ctx, mod))
            if al_truthy(xa_atom_in_p(e1, ctx))
            else (lambda rr: cons(xa_ctx_restore_car(saved, rr), tail(rr)))(xa_cg_expr_fx(e1, ctx, mod))
        )
        ctx1 = head(ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_chk_fix_reg(0, isf1, __th_2)
        __th_4 = xa_cg_chk_fix_reg(r2, isf2, __th_3)
        __th_5 = xa_cmod_emit([rrop, 0, r2], __th_4)
        __th_6 = xa_finish_tail(intail, ctx1, __th_5)
        return cons(ctx1, __th_6)
    elif (al_truthy(comm) and
        (al_bool((r1 is None)) is None) and
        (al_truthy(xa_atom_in_p(e2, ctx)) or
            al_truthy(xa_cg_callee_saved_p(r1)) or
            (al_truthy(xa_cmod_o2_p(mod)) and al_truthy(xa_cg_fx_tree_p(e2, ctx, mod))))):
        saved = xa_fnctx_xfcslot(ctx)
        ev = (
            cons(ctx, xa_emit_atom_into(e2, 0, ctx, mod))
            if al_truthy(xa_atom_in_p(e2, ctx))
            else (lambda rr: cons(xa_ctx_restore_car(saved, rr), tail(rr)))(xa_cg_expr_fx(e2, ctx, mod))
        )
        ctx1 = head(ev)
        __th_1 = ev
        __th_2 = tail(__th_1)
        __th_3 = xa_cg_chk_fix_reg(0, isf2, __th_2)
        __th_4 = xa_cg_chk_fix_reg(r1, isf1, __th_3)
        __th_5 = xa_cmod_emit([rrop, 0, r1], __th_4)
        __th_6 = xa_finish_tail(intail, ctx1, __th_5)
        return cons(ctx1, __th_6)
    elif (al_truthy(xa_cmod_o2_p(mod)) and
        (xa_fnctx_xfcleaf(ctx) is None) and
        (xa_atom_in_p(e1, ctx) is None) and
        (xa_atom_in_p(e2, ctx) is None) and
        (not (xa_cg_pick_alu_treg(xa_fnctx_xfcenv(ctx)) is None)) and
        al_truthy(xa_cg_fx_tree_p(e2, ctx, mod))):
        treg = xa_cg_pick_alu_treg(xa_fnctx_xfcenv(ctx))
        saved = xa_fnctx_xfcslot(ctx)
        r1ev = xa_cg_expr(e1, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1ev)
        oldenv = xa_fnctx_xfcenv(ctx1)
        resctx = xa_ctx_reserve_reg(ctx1, treg)
        m1 = xa_emit(tail(r1ev), mov_rr(treg, 0))
        r2ev = xa_cg_expr_fx(e2, resctx, m1)
        ctx2 = xa_ctx_with_env(xa_ctx_restore_car(saved, r2ev), oldenv)
        m2 = xa_cg_chk_fix_reg(0, isf2, xa_cg_chk_fix_reg(treg, xa_expr_fixnum_p(e1, ctx, mod), tail(r2ev)))
        m3 = (
            xa_cmod_emit([rrop, 0, treg], m2)
            if al_truthy(comm)
            else xa_cmod_emit([rrop, 0, 6], xa_emit(xa_emit(m2, mov_rr(6, 0)), mov_rr(0, treg)))
        )
        return cons(ctx2, xa_finish_tail(intail, ctx2, m3))
    else:
        pr = xa_cg_pair_args_alu_fx(e1, e2, ctx, mod)
        m0 = xa_cg_chk_fix_alu(isf1, isf2, tail(pr))
        m1 = xa_cmod_emit([rrop, 0, 6], m0)
        return cons(head(pr), xa_finish_tail(intail, head(pr), m1))

# Compile wrapping fixnum `fx+`/`fx-` inline, folding small immediate operands and eliding proven tag checks.
def xa_cg_inline_fxaddsub(rrop, riop, e1, e2, intail, ctx, mod):
    if al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_inline_fx_riop(riop, e1, e2, intail, ctx, mod)
    elif (al_equal(rrop, 23) and al_truthy(xa_small_fix_imm_p(e1))):
        return xa_cg_inline_fx_riop(riop, e2, e1, intail, ctx, mod)
    else:
        return xa_cg_inline_fxbin_alu(rrop, al_equal(rrop, 23), e1, e2, intail, ctx, mod)

# Emit an immediate fixnum arithmetic or bitwise instruction (`add`/`sub`/`and`/`or`/`xor` with `k * 8`), eliding no-op 0.
def xa_cg_inline_fx_riop(riop, e1, k, intail, ctx, mod):
    usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr_fx(e1, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1))
    if (al_equal(k, 0) and (not al_equal(riop, 31))):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    else:
        k8 = (k * 8)
        m1 = xa_cmod_emit([riop, 0, k8], m0)
        return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Compile `fxand`/`fxor`/`fxxor` inline on tagged fixnums (low 3 tag bits remain 0) with small-immediate specialization.
def xa_cg_inline_fxbit(rrop, riop, e1, e2, intail, ctx, mod):
    if al_truthy(xa_small_fix_imm_p(e2)):
        return xa_cg_inline_fx_riop(riop, e1, e2, intail, ctx, mod)
    elif al_truthy(xa_small_fix_imm_p(e1)):
        return xa_cg_inline_fx_riop(riop, e2, e1, intail, ctx, mod)
    else:
        return xa_cg_inline_fxbin_alu(rrop, True, e1, e2, intail, ctx, mod)

# Compile wrapping fixnum `fx*` inline, specializing constant factors or untagging one operand before `imul`.
def xa_cg_inline_fxmul_on(e1, e2, intail, ctx, mod):
    if al_truthy(xa_mul_const_ok_p(e2)):
        return xa_cg_inline_fxmul_const_on(e1, e2, intail, ctx, mod)
    elif al_truthy(xa_mul_const_ok_p(e1)):
        return xa_cg_inline_fxmul_const_on(e2, e1, intail, ctx, mod)
    else:
        usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, mod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
        usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod)
        isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
        isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod), lambda: usefx2)
        pr = xa_cg_pair_args_alu_fx(e1, e2, ctx, mod)
        m0 = xa_cg_chk_fix_alu(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, sar_ri(0, 3))
        m2 = xa_emit(m1, imul_rr(0, 6))
        return cons(head(pr), xa_finish_tail(intail, head(pr), m2))

# Compile wrapping `fx*` by a constant using `0`/`1`/`-1`, power-of-two `shl`, `imul-rri`, or 64-bit `imul-rr`.
def xa_cg_inline_fxmul_const_on(e1, k, intail, ctx, mod):
    usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr_fx(e1, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1))
    if al_equal(k, 1):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    elif al_equal(k, 0):
        return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, mov_ri(0, 0))))
    elif al_equal(k, -1):
        return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, neg_r(0))))
    else:
        p2 = (xa_pow2_exp(k) if (k > 0) else None)
        if (al_bool((p2 is None)) is None):
            return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, shl_ri(0, p2))))
        elif al_truthy(xa_i32_fits(k)):
            return cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, imul_rri(0, 0, k))))
        else:
            return cons(ctx1, xa_emit(m0, mov_ri(1, k), imul_rr(0, 1), xa_finish_tail(intail, ctx1)))

# Compile `fx/` and `fxmod` inline via power-of-two shift/mask or magic-multiplier division, else calling `rt_b_fx_div`/`mod`.
def xa_cg_inline_fxdivmod(ismod, e1, e2, intail, ctx, mod):
    isf1 = xa_expr_fixnum_p(e1, ctx, mod)
    p2 = xa_pow2_exp(e2)
    if (al_bool((p2 is None)) is None):
        if al_truthy(isf1):
            return xa_cg_divmod_pow2_fast(ismod, e1, e2, p2, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(e1, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            __th_1 = r1
            __th_2 = tail(__th_1)
            __th_3 = xa_cg_chk_fix_reg(0, None, __th_2)
            __th_4 = xa_cg_divmod_pow2_body(ismod, e2, p2, __th_3)
            __th_5 = xa_finish_tail(intail, ctx1, __th_4)
            return cons(ctx1, __th_5)
    elif (numberp(e2) and (e2 >= 1) and (e2 <= 2147483647)):
        if al_truthy(isf1):
            return xa_cg_divmod_posconst_fast(ismod, e1, e2, intail, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_expr(e1, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            __th_1 = r1
            __th_2 = tail(__th_1)
            __th_3 = xa_cg_chk_fix_reg(0, None, __th_2)
            __th_4 = xa_cg_divmod_posconst_body(ismod, e2, __th_3)
            __th_5 = xa_finish_tail(intail, ctx1, __th_4)
            return cons(ctx1, __th_5)
    elif al_truthy(ismod):
        return xa_cg_fixed2("rt_b_fx_mod", [e1, e2], intail, ctx, mod)
    else:
        return xa_cg_fixed2("rt_b_fx_div", [e1, e2], intail, ctx, mod)

# Compile `fxshl` inline via constant `shl` (mod 64) or variable `shl-rcl` (preserving 0 tag bits).
def xa_cg_inline_fxshl_on(e1, e2, intail, ctx, cmod):
    if numberp(e2):
        return xa_cg_inline_fxshl_const_on(e1, (e2 % 64), intail, ctx, cmod)
    else:
        usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, cmod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
        usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, cmod)
        isf1 = al_or(xa_expr_fixnum_p(e1, ctx, cmod), lambda: usefx1)
        isf2 = al_or(xa_expr_fixnum_p(e2, ctx, cmod), lambda: usefx2)
        pr = xa_cg_pair_args_fx(e1, e2, ctx, cmod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(1, 6))
        m2 = xa_emit(m1, sar_ri(1, 3))
        m3 = xa_emit(m2, mov_rr(0, 7))
        m4 = xa_emit(m3, shl_rcl(0))
        return cons(head(pr), xa_finish_tail(intail, head(pr), m4))

# Emit a constant-shift `fxshl` on a tag-checked fixnum (no-op when shift is 0).
def xa_cg_inline_fxshl_const_on(e1, sh, intail, ctx, mod):
    usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr_fx(e1, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1))
    if al_equal(sh, 0):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    else:
        m1 = xa_emit(m0, shl_ri(0, sh))
        return cons(ctx1, xa_finish_tail(intail, ctx1, m1))

# Compile arithmetic `fxshr` inline via constant shift or variable untag-shift-retag sequence.
def xa_cg_inline_fxshr_on(e1, e2, intail, ctx, cmod):
    if numberp(e2):
        return xa_cg_inline_fxshr_const_on(e1, (e2 % 64), intail, ctx, cmod)
    else:
        usefx1 = (xa_o2_typed_i64vecref_p(e1, ctx, cmod) if al_truthy(xa_atom_in_p(e2, ctx)) else None)
        usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, cmod)
        isf1 = al_or(xa_expr_fixnum_p(e1, ctx, cmod), lambda: usefx1)
        isf2 = al_or(xa_expr_fixnum_p(e2, ctx, cmod), lambda: usefx2)
        pr = xa_cg_pair_args_fx(e1, e2, ctx, cmod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(1, 6))
        m2 = xa_emit(m1, sar_ri(1, 3))
        m3 = xa_emit(m2, mov_rr(0, 7))
        m4 = xa_emit(m3, sar_ri(0, 3))
        m5 = xa_emit(m4, sar_rcl(0))
        m6 = xa_emit(m5, shl_ri(0, 3))
        return cons(head(pr), xa_finish_tail(intail, head(pr), m6))

# Emit a constant arithmetic right shift on a fixnum using fast shift+mask when `sh <= 60`.
def xa_cg_inline_fxshr_const_on(e1, sh, intail, ctx, mod):
    usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod)
    isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod), lambda: usefx1)
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_expr_fx(e1, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1))
    if al_equal(sh, 0):
        return cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    elif (sh <= 60):
        return xa_cg_inline_fxshr_fast(sh, ctx1, m0, intail)
    else:
        return cons(ctx1, xa_emit(m0, sar_ri(0, 3), sar_ri(0, sh), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))

# Fast path for `(fxshr x sh)` (`1 <= sh <= 60`): shift tagged fixnum directly and clear the low 3 tag bits.
def xa_cg_inline_fxshr_fast(sh, ctx, mod, intail):
    return cons(ctx, xa_emit(mod, sar_ri(0, sh), and_ri(0, -8), xa_finish_tail(intail, ctx)))

# Check whether a parameter name is still marked true (loop-invariant) in the LICM AVL set.
def xa_licm_in_set_p(nm, set_2):
    hit = xa_avl_get(nm, set_2)
    return (tail(hit) if (al_bool((hit is None)) is None) else None)

# Initialize the LICM candidate set with all non-mutable, non-boxed function parameters.
def xa_licm_inv_init(pnames, mset, boxed, acc):
    if (pnames is None):
        return acc
    else:
        pn = head(pnames)
        if ((xa_avl_get(pn, mset) is None) and (xa_avl_get(pn, boxed) is None)):
            return xa_licm_inv_init(tail(pnames), mset, boxed, xa_avl_put(pn, True, acc))
        else:
            return xa_licm_inv_init(tail(pnames), mset, boxed, acc)

# Remove any parameter from the LICM invariant set whose corresponding argument changes in a self-recursive call.
def xa_licm_drop_self_args(args, pnames, shad, cands):
    if (pnames is None):
        return cands
    else:
        pn = head(pnames)
        a = head(args)
        if (symbolp(a) and al_equal(str(a), pn) and (xa_avl_get(pn, shad) is None)):
            return xa_licm_drop_self_args(tail(args), tail(pnames), shad, cands)
        else:
            return xa_licm_drop_self_args(tail(args), tail(pnames), shad, xa_avl_put(pn, None, cands))

# Walk a function body to detect self-recursion and determine which parameters are passed unchanged on every self-call.
def xa_licm_inv_loop(stk, fname, arity, pnames, has_tco, cands):
    if (stk is None):
        if al_truthy(has_tco):
            return cands
        else:
            return None
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        shad = tail(top)
        if (pairp(expr) is None):
            return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_licm_inv_loop(xa_push_exprs_with(shad, rem, expr), fname, arity, pnames, has_tco, cands)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "let"):
                    if (pairp(args) and pairp(tail(args))):
                        bnds = head(args)
                        s1 = xa_push_let_rhss(bnds, shad, rem)
                        nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad)
                        return xa_licm_inv_loop(xa_push_exprs_with(nshad, s1, tail(args)), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "let*"):
                    if (pairp(args) and pairp(tail(args))):
                        res = xa_o2_ord_push_letstar(head(args), shad, rem)
                        return xa_licm_inv_loop(xa_push_exprs_with(head(res), tail(res), tail(args)), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "mv-let"):
                    if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                        s1 = cons(cons(nth(1, args), shad), rem)
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_licm_inv_loop(xa_push_exprs_with(nshad, s1, tail(tail(args))), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "lambda"):
                    if pairp(args):
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_licm_inv_loop(xa_push_exprs_with(nshad, rem, tail(args)), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "case"):
                    if pairp(args):
                        return xa_licm_inv_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "cond"):
                    return xa_licm_inv_loop(xa_push_cond_clauses(args, shad, rem), fname, arity, pnames, has_tco, cands)
                elif al_equal(hn, "__xa_setq"):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_licm_inv_loop(cons(cons(nth(1, args), shad), rem), fname, arity, pnames, has_tco, cands)
                    else:
                        return xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                elif (al_equal(hn, fname) and (xa_avl_get(hn, shad) is None) and al_equal(xa_list_len(args), arity)):
                    nc = xa_licm_drop_self_args(args, pnames, shad, cands)
                    return xa_licm_inv_loop(xa_push_exprs_with(shad, rem, args), fname, arity, pnames, True, nc)
                else:
                    return xa_licm_inv_loop(xa_push_exprs_with(shad, rem, args), fname, arity, pnames, has_tco, cands)

# Identify the set of loop-invariant parameters for a self-TCO function eligible for `-O2` LICM hoisting.
def xa_licm_inv_params(fname, pnames, mset, boxed, body):
    init = xa_licm_inv_init(pnames, mset, boxed, None)
    if (init is None):
        return None
    else:
        return xa_licm_inv_loop(xa_push_exprs_with(None, None, body), fname, xa_list_len(pnames), pnames, None, init)

# Verify an integer subexpression inside an `f64` LICM candidate uses only invariant fixnums and trap-free `fx*` ops.
def xa_licm_safe_fix_loop(wl, invset, shad, ctx, mod):
    if (wl is None):
        return True
    else:
        expr = head(wl)
        rem = tail(wl)
        if numberp(expr):
            if al_truthy(xa_fixnum_fits(expr)):
                return xa_licm_safe_fix_loop(rem, invset, shad, ctx, mod)
            else:
                return None
        elif symbolp(expr):
            nm = str(expr)
            if ((xa_avl_get(nm, shad) is None) and
                al_truthy(xa_licm_in_set_p(nm, invset)) and
                al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), 1)):
                return xa_licm_safe_fix_loop(rem, invset, shad, ctx, mod)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            if ((not (xa_avl_get(hn, shad) is None)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
                return None
            else:
                args = tail(expr)
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and al_equal(hn, "fx-")):
                    return xa_licm_safe_fix_loop(cons(head(args), rem), invset, shad, ctx, mod)
                elif (al_equal(argc, 2) and
                    (al_equal(hn, "fx+") or
                        al_equal(hn, "fx-") or
                        al_equal(hn, "fx*") or
                        al_equal(hn, "fxand") or
                        al_equal(hn, "fxor") or
                        al_equal(hn, "fxxor") or
                        al_equal(hn, "fxshl") or
                        al_equal(hn, "fxshr"))):
                    return xa_licm_safe_fix_loop(cons(head(args), cons(nth(1, args), rem)), invset, shad, ctx, mod)
                else:
                    return None

# Check whether an expression is a trap-free field read from a loop-invariant, entry-verified raw `f64` struct parameter.
def xa_licm_verified_f64_acc_p(hname, args, invset, shad, ctx, mod):
    argc = xa_list_len(args)
    if (al_equal(argc, 1) and (xa_avl_get(hname, shad) is None)):
        acc_ci = (
            xa_f64_struct_acc_idx(hname, args, ctx, mod)
            if (xa_unshadowed_builtin_p(hname, ctx, mod) is None)
            else None
        )
        if (pairp(acc_ci) and al_eq(head(acc_ci), sym("raw"))):
            s = head(args)
            return (
                (
                    (
                        al_bool((al_bool((xa_verified_raw_struct_param_p(s, 120, tail(acc_ci), ctx, mod) is None)) is None))
                        if al_truthy(xa_licm_in_set_p(str(s), invset))
                        else None
                    )
                    if (xa_avl_get(str(s), shad) is None)
                    else None
                )
                if symbolp(s)
                else None
            )
        else:
            return None
    elif (al_equal(argc, 2) and
        (al_equal(hname, "__xa_raw_f64_ref") or
            ((al_equal(hname, "vec-ref") or al_equal(hname, "at")) and
                (xa_avl_get(hname, shad) is None) and
                al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod))))):
        s = head(args)
        return (
            (
                (
                    al_bool((al_bool((xa_verified_raw_struct_param_p(s, 120, nth(1, args), ctx, mod) is None)) is None))
                    if al_truthy(xa_licm_in_set_p(str(s), invset))
                    else None
                )
                if (xa_avl_get(str(s), shad) is None)
                else None
            )
            if symbolp(s)
            else None
        )
    else:
        return None

# Verify an `f64` LICM candidate expression is completely trap-free and depends solely on loop-invariant parameters.
def xa_licm_trapfree_loop(wl, invset, shad, ctx, mod):
    if (wl is None):
        return True
    else:
        it = head(wl)
        rem = tail(wl)
        expr = head(it)
        depth = tail(it)
        if (depth > 7):
            return None
        elif symbolp(expr):
            nm = str(expr)
            if ((xa_avl_get(nm, shad) is None) and
                al_truthy(xa_licm_in_set_p(nm, invset)) and
                al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), "f64")):
                return xa_licm_trapfree_loop(rem, invset, shad, ctx, mod)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            if al_truthy(xa_licm_verified_f64_acc_p(hn, args, invset, shad, ctx, mod)):
                return xa_licm_trapfree_loop(rem, invset, shad, ctx, mod)
            elif ((not (xa_avl_get(hn, shad) is None)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
                return None
            else:
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and al_equal(hn, "f64")):
                    if al_truthy(xa_licm_safe_fix_loop([head(args)], invset, shad, ctx, mod)):
                        return xa_licm_trapfree_loop(rem, invset, shad, ctx, mod)
                    else:
                        return None
                elif (al_equal(argc, 2) and (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*"))):
                    if (depth >= 7):
                        return None
                    else:
                        return xa_licm_trapfree_loop(cons(cons(head(args), depth), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod)
                elif ((al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*")) and
                    al_truthy(xa_all_f64_p(args, ctx, mod))):
                    if al_equal(argc, 2):
                        if (depth >= 7):
                            return None
                        else:
                            return xa_licm_trapfree_loop(cons(cons(head(args), depth), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod)
                    elif ((argc >= 3) and (al_equal(hn, "+") or al_equal(hn, "*"))):
                        fop = ("f64+" if al_equal(hn, "+") else "f64*")
                        if ((not (xa_avl_get(fop, shad) is None)) or (xa_unshadowed_builtin_p(fop, ctx, mod) is None)):
                            return None
                        else:
                            folded = xa_f64_left_fold(string_to_symbol(fop), head(args), tail(args))
                            return xa_licm_trapfree_loop(cons(cons(folded, depth), rem), invset, shad, ctx, mod)
                    else:
                        return None
                else:
                    return None

# Gate checking whether an `f64` subexpression is trap-free, invariant, and unboxable into `xmm12..xmm15` for LICM.
def xa_licm_hoistable_p(expr, invset, shad, ctx, mod):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    elif (not al_equal(xa_expr_type(expr, ctx, mod), "f64")):
        return None
    else:
        return (
            xa_f64_unboxable_p(expr, ctx, mod, 0)
            if al_truthy(xa_licm_trapfree_loop([cons(expr, 0)], invset, shad, ctx, mod))
            else None
        )

# Check whether an expression is already present in the collected LICM candidate list.
def xa_licm_cand_has_p(expr, cands):
    if (cands is None):
        return None
    elif al_equal(expr, head(head(cands))):
        return True
    else:
        return xa_licm_cand_has_p(expr, tail(cands))

# Check whether an AST node is an unshadowed reference to a loop-invariant parameter of the current function.
def xa_licm_inv_param_p(e, invset, shad, ctx):
    if (symbolp(e) is None):
        return None
    else:
        nm = str(e)
        return (
            (
                (
                    al_bool((al_bool((xa_pnames_find_idx(nm, xa_fnctx_xfcparams(ctx), 0) is None)) is None)) and
                    al_equal(xa_env_count_name(nm, xa_fnctx_xfcenv(ctx), 0), 1)
                )
                if al_truthy(xa_licm_in_set_p(nm, invset))
                else None
            )
            if (xa_avl_get(nm, shad) is None)
            else None
        )

# Verify a GPR fixnum LICM candidate uses only constants, invariant fixnum params, and trap-free wrapping `fx*` ops.
def xa_licm_gpr_fix_loop(wl, invset, shad, ctx, mod):
    if (wl is None):
        return True
    else:
        it = head(wl)
        rem = tail(wl)
        expr = head(it)
        depth = tail(it)
        if (depth > 7):
            return None
        elif numberp(expr):
            if al_truthy(xa_fixnum_fits(expr)):
                return xa_licm_gpr_fix_loop(rem, invset, shad, ctx, mod)
            else:
                return None
        elif symbolp(expr):
            if (al_truthy(xa_licm_inv_param_p(expr, invset, shad, ctx)) and
                al_equal(xa_lex_lookup(str(expr), xa_fnctx_xfcfix(ctx)), 1)):
                return xa_licm_gpr_fix_loop(rem, invset, shad, ctx, mod)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            if ((not (xa_avl_get(hn, shad) is None)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
                return None
            else:
                args = tail(expr)
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and al_equal(hn, "fx-")):
                    if (depth >= 7):
                        return None
                    else:
                        return xa_licm_gpr_fix_loop(cons(cons(head(args), (depth + 1)), rem), invset, shad, ctx, mod)
                elif (al_equal(argc, 2) and
                    (al_equal(hn, "fx+") or
                        al_equal(hn, "fx-") or
                        al_equal(hn, "fx*") or
                        al_equal(hn, "fxand") or
                        al_equal(hn, "fxor") or
                        al_equal(hn, "fxxor") or
                        al_equal(hn, "fxshl") or
                        al_equal(hn, "fxshr"))):
                    if (depth >= 7):
                        return None
                    else:
                        return xa_licm_gpr_fix_loop(cons(cons(head(args), (depth + 1)), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod)
                else:
                    return None

# Check whether a length call on a typed, loop-invariant container parameter is trap-free and hoistable into a GPR.
def xa_licm_gpr_len_ok_p(hn, args, invset, shad, ctx, mod, has_cfext):
    if (not al_equal(xa_list_len(args), 1)):
        return None
    elif ((not (xa_avl_get(hn, shad) is None)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
        return None
    else:
        p = head(args)
        if (xa_licm_inv_param_p(p, invset, shad, ctx) is None):
            return None
        else:
            pt = xa_expr_type(p, ctx, mod)
            if (not al_equal(xa_lex_lookup(str(p), xa_fnctx_xfcfix(ctx)), pt)):
                return None
            elif al_equal(hn, "string-length"):
                return al_equal(pt, "str")
            elif al_equal(hn, "vec-len"):
                return al_or(
                    xa_boxed_vec_type_p(pt, mod),
                    lambda: (al_equal(pt, "vec") and al_bool((has_cfext is None)))
                )
            elif al_equal(hn, "i64-vec-len"):
                return al_equal(pt, "i64-vec")
            elif al_equal(hn, "f32-vec-len"):
                return al_equal(pt, "f32-vec")
            elif al_equal(hn, "i32-vec-len"):
                return al_equal(pt, "i32-vec")
            elif al_equal(hn, "u8-vec-len"):
                return al_equal(pt, "u8-vec")
            elif al_equal(hn, "f64-vec-len"):
                return (al_equal(pt, "f64-vec") and al_bool((has_cfext is None)))
            elif al_equal(hn, "map-len"):
                return al_equal(pt, "map")
            elif al_equal(hn, "slice-len"):
                return al_equal(pt, "slice")
            elif al_equal(hn, "len"):
                return (
                    True
                    if al_equal(pt, "str")
                    else al_or(
                        xa_boxed_vec_type_p(pt, mod),
                        lambda: (
                            al_equal(pt, "i64-vec") or
                            (
                                al_equal(pt, "f32-vec") or
                                (
                                    al_equal(pt, "i32-vec") or
                                    (
                                        al_equal(pt, "u8-vec") or
                                        (
                                            al_equal(pt, "map") or
                                            (
                                                al_equal(pt, "slice") or
                                                (al_bool((has_cfext is None)) and (al_equal(pt, "vec") or al_equal(pt, "f64-vec")))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            else:
                return None

# Match a 1-arg inlineable struct getter whose body is a trap-free `vec-ref`/`at` on a boxed struct for GPR LICM.
def xa_licm_gpr_acc_idx(hn, pt, nf, mod):
    frec = xa_sb_get_val(hn, xa_cmod_xcmfuns(mod))
    ihit = xa_sb_get(hn, xa_cmod_xcminline(mod))
    if ((frec is None) or (ihit is None)):
        return None
    elif ((nth(3, frec) is None) or
        (not al_equal(nth(1, frec), 1)) or
        al_truthy(xa_fn_needs_ret_guard_p(hn, mod)) or
        al_truthy(xa_fn_returns_raw_i64_p(hn, mod))):
        return None
    else:
        fptypes = xa_typ_fn_params(hn, mod)
        if ((fptypes is None) or (not al_equal(head(fptypes), pt))):
            return None
        else:
            fparams = nth(2, frec)
            fbody = nth(3, frec)
            if ((not al_equal(xa_list_len(fparams), 1)) or
                (pairp(fbody) is None) or
                (not (tail(fbody) is None))):
                return None
            else:
                fpname = str(head(fparams))
                e = head(fbody)
                if ((pairp(e) is None) or (symbolp(head(e)) is None) or (not al_equal(xa_list_len(tail(e)), 2))):
                    return None
                else:
                    bhn = str(head(e))
                    bargs = tail(e)
                    if ((al_equal(bhn, "vec-ref") or al_equal(bhn, "at")) and
                        (not al_equal(bhn, fpname)) and
                        (xa_sb_has_p(bhn, xa_cmod_xcmfuns(mod)) is None) and
                        symbolp(head(bargs)) and
                        al_equal(str(head(bargs)), fpname)):
                        idx = nth(1, bargs)
                        if (numberp(idx) and (idx >= 0) and (idx <= nf)):
                            return idx
                        else:
                            return None
                    else:
                        return None

# Check whether a constant field read or getter call on a typed, loop-invariant boxed struct is hoistable into a GPR.
def xa_licm_gpr_struct_ref_ok_p(hn, args, invset, shad, ctx, mod):
    argc = xa_list_len(args)
    if (al_equal(argc, 2) and (al_equal(hn, "vec-ref") or al_equal(hn, "at"))):
        if ((not (xa_avl_get(hn, shad) is None)) or (xa_unshadowed_builtin_p(hn, ctx, mod) is None)):
            return None
        else:
            p = head(args)
            idx = nth(1, args)
            if ((xa_licm_inv_param_p(p, invset, shad, ctx) is None) or (numberp(idx) is None)):
                return None
            else:
                pt = xa_expr_type(p, ctx, mod)
                if ((stringp(pt) is None) or (not al_equal(xa_lex_lookup(str(p), xa_fnctx_xfcfix(ctx)), pt))):
                    return None
                else:
                    nf = xa_typ_struct_nf(pt, mod)
                    return (
                        numberp(nf) and
                        (
                            al_bool((xa_raw_struct_p(pt, mod) is None)) and
                            (al_bool((xa_adt_type_p(pt, mod) is None)) and (al_bool((idx >= 0)) and al_bool((idx <= nf))))
                        )
                    )
    elif (al_equal(argc, 1) and
        (xa_avl_get(hn, shad) is None) and
        (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx)) is None) and
        (xa_builtin_info(hn) is None)):
        p = head(args)
        if (xa_licm_inv_param_p(p, invset, shad, ctx) is None):
            return None
        else:
            pt = xa_expr_type(p, ctx, mod)
            if ((stringp(pt) is None) or (not al_equal(xa_lex_lookup(str(p), xa_fnctx_xfcfix(ctx)), pt))):
                return None
            else:
                nf = xa_typ_struct_nf(pt, mod)
                if ((numberp(nf) is None) or
                    al_truthy(xa_raw_struct_p(pt, mod)) or
                    al_truthy(xa_adt_type_p(pt, mod))):
                    return None
                else:
                    return al_bool((not (xa_licm_gpr_acc_idx(hn, pt, nf, mod) is None)))
    else:
        return None

# Check whether an argument to a pure hoistable call is a loop-invariant parameter or a compile-time literal.
def xa_licm_arg_inv_or_lit_p(a, invset, shad, ctx):
    if al_truthy(xa_licm_inv_param_p(a, invset, shad, ctx)):
        return True
    elif (numberp(a) and al_truthy(xa_fixnum_fits(a))):
        return True
    elif ((a is None) or stringp(a)):
        return True
    elif symbolp(a):
        nm = str(a)
        return (
            (al_equal(nm, "nil") or al_equal(nm, "t")) and
            (
                al_bool((xa_avl_get(nm, shad) is None)) and
                al_bool((xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None))
            )
        )
    else:
        return (
            pairp(a) and
            (
                symbolp(head(a)) and
                (al_equal(str(head(a)), "quote") and (pairp(tail(a)) and al_bool((tail(tail(a)) is None))))
            )
        )

# Check that every argument in a list is a loop-invariant parameter or literal for LICM pure-call hoisting.
def xa_licm_args_inv_or_lit_p(args, invset, shad, ctx):
    if (args is None):
        return True
    elif al_truthy(xa_licm_arg_inv_or_lit_p(head(args), invset, shad, ctx)):
        return xa_licm_args_inv_or_lit_p(tail(args), invset, shad, ctx)
    else:
        return None

# Check whether an expression is an unquoted or quoted integer literal that fits in a tagged fixnum.
def xa_licm_fixnum_lit_p(a):
    if numberp(a):
        return xa_fixnum_fits(a)
    else:
        return (
            (
                (
                    (
                        (
                            (xa_fixnum_fits(nth(1, a)) if numberp(nth(1, a)) else None)
                            if (tail(tail(a)) is None)
                            else None
                        )
                        if pairp(tail(a))
                        else None
                    )
                    if al_equal(str(head(a)), "quote")
                    else None
                )
                if symbolp(head(a))
                else None
            )
            if pairp(a)
            else None
        )

# Verify an argument to a hoistable pure call is either a fixnum literal or an unshadowed fixnum-typed local.
def xa_licm_verified_fixnum_arg_p(a, shad, ctx):
    if al_truthy(xa_licm_fixnum_lit_p(a)):
        return True
    elif symbolp(a):
        nm = str(a)
        return (
            al_bool((xa_avl_get(nm, shad) is None)) and
            (
                al_bool((not (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None))) and
                al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), 1)
            )
        )
    else:
        return None

# Match a quoted datum against a callee parameter's declared type (`list`, `str`, `sym`, `pair`) for LICM safety.
def xa_licm_qval_matches_ptype_p(qv, pt):
    if (qv is None):
        return al_equal(pt, "list")
    elif stringp(qv):
        return al_equal(pt, "str")
    elif symbolp(qv):
        return al_equal(pt, "sym")
    elif pairp(qv):
        return (al_equal(pt, "pair") or al_equal(pt, "list"))
    else:
        return None

# Check whether a local variable's static type satisfies a callee parameter's declared type (handling `vec`/`list` subtypes).
def xa_licm_local_type_matches_p(lt, pt, mod):
    if al_equal(lt, pt):
        return True
    elif al_equal(pt, "vec"):
        return al_or(xa_boxed_vec_type_p(lt, mod), lambda: xa_raw_struct_p(lt, mod))
    elif al_equal(pt, "list"):
        return al_equal(lt, "pair")
    else:
        return None

# Verify a call argument statically satisfies a callee parameter type so a hoisted total call cannot fail entry guards.
def xa_licm_arg_matches_ptype_p(arg, pt, shad, ctx, mod):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return True
    elif al_equal(pt, 1):
        return xa_licm_verified_fixnum_arg_p(arg, shad, ctx)
    elif (stringp(pt) is None):
        return None
    elif (arg is None):
        return al_equal(pt, "list")
    elif stringp(arg):
        return al_equal(pt, "str")
    elif symbolp(arg):
        nm = str(arg)
        if (al_equal(nm, "nil") and
            (xa_avl_get(nm, shad) is None) and
            (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None)):
            return al_equal(pt, "list")
        else:
            return (
                (
                    xa_licm_local_type_matches_p(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), pt, mod)
                    if (not (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx)) is None))
                    else None
                )
                if (xa_avl_get(nm, shad) is None)
                else None
            )
    elif (pairp(arg) and symbolp(head(arg))):
        hn = str(head(arg))
        if al_equal(hn, "__xa_vec_lit"):
            return al_equal(pt, "vec")
        elif (al_equal(hn, "quote") and pairp(tail(arg)) and (tail(tail(arg)) is None)):
            return xa_licm_qval_matches_ptype_p(nth(1, arg), pt)
        else:
            return None
    else:
        return None

# Verify every argument of a candidate pure call satisfies the callee's declared parameter types.
def xa_licm_call_args_match_ptypes_p(args, ptypes, shad, ctx, mod):
    if (args is None):
        return True
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_truthy(xa_licm_arg_matches_ptype_p(head(args), pt, shad, ctx, mod)):
            return xa_licm_call_args_match_ptypes_p(tail(args), rpt, shad, ctx, mod)
        else:
            return None

# Return the type of a scalar, total, non-allocating call whose arguments are safe to hoist.
def xa_licm_pure_call_type(hn, args, invset, shad, ctx, mod, has_cfext, has_xmm):
    if (al_truthy(has_cfext) or
        al_truthy(has_xmm) or
        al_truthy(xa_cmod_sandbox_p(mod)) or
        (not (xa_cmod_xcmprof(mod) is None)) or
        al_truthy(xa_trace_active_p(mod))):
        return None
    elif (al_equal(hn, xa_fnctx_xfcfn(ctx)) or
        (not (xa_avl_get(hn, shad) is None)) or
        (not (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx)) is None))):
        return None
    else:
        frec = xa_sb_get_val(hn, xa_cmod_xcmfuns(mod))
        if (frec is None):
            return None
        elif ((not al_equal(xa_list_len(args), nth(1, frec))) or
            (xa_o2_fn_pure_p(hn, mod) is None) or
            (xa_o2_fn_noalloc_p(hn, mod) is None)):
            return None
        else:
            uhit = xa_sb_get(hn, xa_cmod_utbl(mod))
            if ((not (uhit is None)) and (not (tail(uhit) is None))):
                return None
            elif (xa_licm_args_inv_or_lit_p(args, invset, shad, ctx) is None):
                return None
            elif ((xa_o2_fn_total_p(hn, mod) is None) or
                (xa_licm_call_args_match_ptypes_p(args, xa_typ_fn_params(hn, mod), shad, ctx, mod) is None) or
                (xa_o2_callee_single_ret_p(hn, mod) is None)):
                return None
            elif al_truthy(xa_fn_returns_raw_i64_p(hn, mod)):
                return None
            else:
                rt = xa_typ_fn_ret(hn, mod)
                if al_equal(rt, "f64"):
                    return None
                elif (rt is None):
                    return 0
                else:
                    return rt

# Classify an expression as a hoistable GPR LICM candidate (length, invariant fixnum expr, struct field read, or pure call).
def xa_licm_gpr_cand_type(expr, invset, shad, ctx, mod, has_cfext, has_xmm):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        args = tail(expr)
        if al_truthy(xa_licm_gpr_len_ok_p(hn, args, invset, shad, ctx, mod, has_cfext)):
            return 1
        elif al_truthy(xa_licm_gpr_fix_loop([cons(expr, 0)], invset, shad, ctx, mod)):
            return 1
        elif al_truthy(xa_licm_gpr_struct_ref_ok_p(hn, args, invset, shad, ctx, mod)):
            return xa_expr_type(expr, ctx, mod)
        else:
            return xa_licm_pure_call_type(hn, args, invset, shad, ctx, mod, has_cfext, has_xmm)

# Push a reversed list of expressions onto the LICM collection worklist preserving left-to-right execution order.
def xa_licm_push_seq_rev(rxs, shad, stk):
    if (rxs is None):
        return stk
    else:
        return xa_licm_push_seq_rev(tail(rxs), shad, cons(cons(head(rxs), shad), stk))

# Push a sequence of expressions onto the LICM worklist with shared lexical shadowing.
def xa_licm_push_seq(xs, shad, stk):
    return xa_licm_push_seq_rev(reverse(xs), shad, stk)

# Collect parallel `let` RHS expressions in reverse order for pushing onto the LICM worklist.
def xa_licm_let_rhss_rev(bnds, acc):
    if (bnds is None):
        return acc
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            return xa_licm_let_rhss_rev(tail(bnds), cons(nth(1, b), acc))
        else:
            return xa_licm_let_rhss_rev(tail(bnds), acc)

# Collect `let*` RHS expressions paired with their incrementally shadowed sets in reverse order for LICM traversal.
def xa_licm_letstar_rev(bnds, shad, acc):
    if (bnds is None):
        return cons(shad, acc)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            nacc = cons(cons(nth(1, b), shad), acc)
            nshad = (xa_avl_put(str(head(b)), True, shad) if symbolp(head(b)) else shad)
            return xa_licm_letstar_rev(tail(bnds), nshad, nacc)
        else:
            return xa_licm_letstar_rev(tail(bnds), shad, acc)

# Push `(expr . shad)` pairs onto the LICM worklist in evaluation order.
def xa_licm_push_pairs(ps, stk):
    if (ps is None):
        return stk
    else:
        p = head(ps)
        return xa_licm_push_pairs(tail(ps), cons(p, stk))

# Push `case` clause bodies onto the LICM worklist.
def xa_licm_push_case_rev(rcls, shad, stk):
    if (rcls is None):
        return stk
    else:
        cl = head(rcls)
        ns = (xa_licm_push_seq(tail(cl), shad, stk) if pairp(cl) else stk)
        return xa_licm_push_case_rev(tail(rcls), shad, ns)

# Push `cond` clause expressions onto the LICM worklist.
def xa_licm_push_cond_rev(rcls, shad, stk):
    if (rcls is None):
        return stk
    else:
        cl = head(rcls)
        ns = (xa_licm_push_seq(cl, shad, stk) if pairp(cl) else stk)
        return xa_licm_push_cond_rev(tail(rcls), shad, ns)

# Descend through expression positions while preserving lexical scopes and excluding syntax data.
def xa_licm_push_form(hn, args, shad, rem):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return rem
    elif al_equal(hn, "let"):
        bnds = head(args)
        nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad)
        s1 = xa_licm_push_seq(tail(args), nshad, rem)
        return xa_licm_push_seq_rev(xa_licm_let_rhss_rev(bnds, None), shad, s1)
    elif al_equal(hn, "let*"):
        res = xa_licm_letstar_rev(head(args), shad, None)
        return xa_licm_push_pairs(tail(res), xa_licm_push_seq(tail(args), head(res), rem))
    elif al_equal(hn, "mv-let"):
        nshad = xa_sym_set_add_list(head(args), shad)
        s1 = xa_licm_push_seq(tail(tail(args)), nshad, rem)
        return cons(cons(nth(1, args), shad), s1)
    elif al_equal(hn, "lambda"):
        nshad = xa_sym_set_add_list(xa_param_names_list(head(args), None), shad)
        return xa_licm_push_seq(tail(args), nshad, rem)
    elif al_equal(hn, "case"):
        return cons(cons(head(args), shad), xa_licm_push_case_rev(reverse(tail(args)), shad, rem))
    elif al_equal(hn, "cond"):
        return xa_licm_push_cond_rev(reverse(args), shad, rem)
    elif (al_equal(hn, "__xa_uniq") or al_equal(hn, "__xa_setq")):
        if pairp(tail(args)):
            return cons(cons(nth(1, args), shad), rem)
        else:
            return rem
    else:
        return xa_licm_push_seq(args, shad, rem)

# Collect trap-free, single-value expressions for the self-TCO preheader.
def xa_licm_collect_loop(stk, invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands):
    if ((stk is None) or (((has_xmm is None) or (nf64 >= 4)) and (ngpr >= 6))):
        return reverse(cands)
    else:
        expr = head(head(stk))
        shad = tail(head(stk))
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_licm_collect_loop(rem, invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands)
        elif (symbolp(head(expr)) is None):
            return xa_licm_collect_loop(xa_licm_push_seq(expr, shad, rem), invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands)
        elif (al_truthy(has_xmm) and
            (nf64 < 4) and
            al_truthy(xa_licm_hoistable_p(expr, invset, shad, ctx, mod))):
            if al_truthy(xa_licm_cand_has_p(expr, cands)):
                return xa_licm_collect_loop(rem, invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands)
            else:
                return xa_licm_collect_loop(rem, invset, ctx, mod, has_xmm, has_cfext, (nf64 + 1), ngpr, cons([expr, 3, 0, "f64"], cands))
        else:
            gty = (
                xa_licm_gpr_cand_type(expr, invset, shad, ctx, mod, has_cfext, has_xmm)
                if (ngpr < 6)
                else None
            )
            if (gty is None):
                return xa_licm_collect_loop(xa_licm_push_form(str(head(expr)), tail(expr), shad, rem), invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands)
            elif al_truthy(xa_licm_cand_has_p(expr, cands)):
                return xa_licm_collect_loop(rem, invset, ctx, mod, has_xmm, has_cfext, nf64, ngpr, cands)
            else:
                return xa_licm_collect_loop(rem, invset, ctx, mod, has_xmm, has_cfext, nf64, (ngpr + 1), cons([expr, 1, 0, gty], cands))

# Entry point collecting hoistable `f64` (XMM) and GPR loop-invariant expressions for a self-TCO function.
def xa_licm_collect_cands(body, invset, ctx, mod):
    parlocs = xa_fnctx_xfcparlocs(ctx)
    has_xmm = xa_parlocs_has_kind3_p(parlocs)
    has_cfext = xa_parlocs_has_ext_nonleaf_p(parlocs, None, None)
    return xa_licm_collect_loop(xa_licm_push_seq(body, None, None), invset, ctx, mod, has_xmm, has_cfext, 0, 0, None)

# Verify no symbol occurring inside a candidate expression is shadowed at a substitution site.
def xa_licm_all_syms_unshad_loop(wl, shad):
    if (wl is None):
        return True
    else:
        e = head(wl)
        rem = tail(wl)
        if symbolp(e):
            if (xa_avl_get(str(e), shad) is None):
                return xa_licm_all_syms_unshad_loop(rem, shad)
            else:
                return None
        elif pairp(e):
            if (symbolp(head(e)) and al_equal(str(head(e)), "quote")):
                return xa_licm_all_syms_unshad_loop(rem, shad)
            else:
                return xa_licm_all_syms_unshad_loop(xa_rev_prepend(e, rem), shad)
        else:
            return xa_licm_all_syms_unshad_loop(rem, shad)

# Check whether a symbol name starts with the reserved `__xa_licm_` synthetic binding prefix.
def xa_str_is_licm_p(s):
    if (al_len(s) < 10):
        return None
    else:
        return al_equal(al_sub(string_downcase(s), 0, 10), "__xa_licm_")

# Check whether any name in a string list collides with the reserved `__xa_licm_` prefix.
def xa_str_list_mentions_licm_p(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_str_is_licm_p(head(xs))):
        return True
    else:
        return xa_str_list_mentions_licm_p(tail(xs))

# Iteratively scan an S-expression for any occurrence of a `__xa_licm_*` symbol.
def xa_expr_mentions_licm_loop(wl):
    if (wl is None):
        return None
    else:
        e = head(wl)
        rem = tail(wl)
        if symbolp(e):
            if al_truthy(xa_str_is_licm_p(str(e))):
                return True
            else:
                return xa_expr_mentions_licm_loop(rem)
        elif pairp(e):
            return xa_expr_mentions_licm_loop(cons(head(e), cons(tail(e), rem)))
        else:
            return xa_expr_mentions_licm_loop(rem)

# Guard checking whether user source already mentions any `__xa_licm_*` identifier before LICM runs.
def xa_expr_mentions_licm_p(expr):
    return xa_expr_mentions_licm_loop([expr])

# Match an AST subexpression against hoisted LICM candidates (respecting shadowing) and return its synthetic `__xa_licm_N` symbol.
def xa_licm_find_cand(expr, cands, idx, shad):
    if (cands is None):
        return None
    elif (al_equal(expr, head(cands)) and al_truthy(xa_licm_all_syms_unshad_loop([expr], shad))):
        nm = ("__xa_licm_" + str(idx))
        if (xa_avl_get(nm, shad) is None):
            return string_to_symbol(nm)
        else:
            return None
    else:
        return xa_licm_find_cand(expr, tail(cands), (idx + 1), shad)

# CPS-style tail-recursive helper substituting LICM candidates across a list of expressions.
def xa_licm_subst_list(xs, shad, kstk, cands):
    if (xs is None):
        return xa_licm_subst_cont(None, kstk, cands)
    else:
        return xa_licm_subst_eval(head(xs), shad, cons([0, None, tail(xs), shad], kstk), cands)

# CPS-style helper substituting LICM candidates across `case` clause bodies while leaving datum heads untouched.
def xa_licm_subst_clauses(cls, shad, kstk, cands):
    if (cls is None):
        return xa_licm_subst_cont(None, kstk, cands)
    else:
        cl0 = head(cls)
        return xa_licm_subst_list(tail(cl0), shad, cons([4, None, tail(cls), head(cl0), shad], kstk), cands)

# CPS-style helper substituting LICM candidates in `let`/`let*` bindings and bodies while tracking lexical shadowing.
def xa_licm_subst_let(hd, args, shad, kstk, cands):
    bnds = head(args)
    body = tail(args)
    if (bnds is None):
        return xa_licm_subst_list(body, shad, cons([1, [hd, None]], kstk), cands)
    else:
        b0 = head(bnds)
        isstar = al_equal(str(hd), "let*")
        return xa_licm_subst_eval(nth(1, b0), shad, cons([2, hd, None, tail(bnds), body, head(b0), shad, isstar], kstk), cands)

# CPS-style helper substituting LICM candidates across `cond` clauses.
def xa_licm_subst_cond(hd, args, shad, kstk, cands):
    if (args is None):
        return xa_licm_subst_cont([hd], kstk, cands)
    else:
        return xa_licm_subst_list(head(args), shad, cons([3, None, tail(args), shad], kstk), cands)

# CPS-style AST rewriter replacing every unshadowed occurrence of a hoisted LICM expression with its `__xa_licm_N` temp symbol.
def xa_licm_subst_eval(expr, shad, kstk, cands):
    if (pairp(expr) is None):
        return xa_licm_subst_cont(expr, kstk, cands)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_licm_subst_list(expr, shad, kstk, cands)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_licm_subst_cont(expr, kstk, cands)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if (pairp(args) and pairp(tail(args))):
                    return xa_licm_subst_let(hd, args, shad, kstk, cands)
                else:
                    return xa_licm_subst_cont(expr, kstk, cands)
            elif al_equal(hn, "cond"):
                return xa_licm_subst_cond(hd, args, shad, kstk, cands)
            elif al_equal(hn, "mv-let"):
                if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                    return xa_licm_subst_eval(nth(1, args), shad, cons([6, hd, head(args), tail(tail(args)), xa_sym_set_add_list(head(args), shad)], kstk), cands)
                else:
                    return xa_licm_subst_cont(expr, kstk, cands)
            elif al_equal(hn, "lambda"):
                if pairp(args):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    return xa_licm_subst_list(tail(args), nshad, cons([1, [hd, head(args)]], kstk), cands)
                else:
                    return xa_licm_subst_cont(expr, kstk, cands)
            elif al_equal(hn, "__xa_setq"):
                if (pairp(args) and pairp(tail(args))):
                    return xa_licm_subst_list(tail(args), shad, cons([1, [hd, head(args)]], kstk), cands)
                else:
                    return xa_licm_subst_cont(expr, kstk, cands)
            elif al_equal(hn, "case"):
                if (pairp(args) and pairp(tail(args))):
                    return xa_licm_subst_eval(head(args), shad, cons([5, hd, tail(args), shad], kstk), cands)
                else:
                    return xa_licm_subst_cont(expr, kstk, cands)
            else:
                hit = xa_licm_find_cand(expr, cands, 0, shad)
                if (al_bool((hit is None)) is None):
                    return xa_licm_subst_cont(hit, kstk, cands)
                else:
                    return xa_licm_subst_list(args, shad, cons([8, hd], kstk), cands)

# Continuation dispatcher for the tail-recursive CPS LICM AST substitution pass.
def xa_licm_subst_cont(val, kstk, cands):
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
                return xa_licm_subst_cont(reverse(ndone), rem, cands)
            else:
                return xa_licm_subst_eval(head(todo), nth(3, fr), cons([0, ndone, tail(todo), nth(3, fr)], rem), cands)
        elif al_equal(kind, 1):
            return xa_licm_subst_cont(xa_append_fast(nth(1, fr), val), rem, cands)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            bvar = nth(5, fr)
            ndone = cons([bvar, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            cshad = nth(6, fr)
            isstar = nth(7, fr)
            nshad = (xa_avl_put(str(bvar), True, cshad) if al_truthy(isstar) else cshad)
            if (btodo is None):
                rbnds = reverse(ndone)
                fshad = (nshad if al_truthy(isstar) else xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad))
                return xa_licm_subst_list(body, fshad, cons([1, [hd, rbnds]], rem), cands)
            else:
                bn = head(btodo)
                return xa_licm_subst_eval(nth(1, bn), nshad, cons([2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), cands)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_licm_subst_cont(cons(sym("cond"), reverse(ndone)), rem, cands)
            else:
                return xa_licm_subst_list(head(todo), nth(3, fr), cons([3, ndone, tail(todo), nth(3, fr)], rem), cands)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_licm_subst_cont(reverse(ndone), rem, cands)
            else:
                nxt = head(todo)
                return xa_licm_subst_list(tail(nxt), nth(4, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), cands)
        elif al_equal(kind, 5):
            return xa_licm_subst_clauses(nth(2, fr), nth(3, fr), cons([1, [nth(1, fr), val]], rem), cands)
        elif al_equal(kind, 6):
            return xa_licm_subst_list(nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), nth(2, fr), val]], rem), cands)
        else:
            return xa_licm_subst_cont(cons(nth(1, fr), val), rem, cands)

# Rewrite a function body sequence by replacing all hoisted LICM candidate expressions with their synthetic temp variables.
def xa_licm_subst_seq(xs, cands):
    return xa_licm_subst_list(xs, None, None, cands)

# Assign hoisted LICM candidates to unboxed `xmm12..xmm15` registers (`kind 3`) or dedicated frame spill slots (`kind 1`).
def xa_licm_assign_locs(cands, fidx, ctx, acc):
    if (cands is None):
        return cons(reverse(acc), ctx)
    else:
        it = head(cands)
        expr = nth(0, it)
        kind = nth(1, it)
        ty = nth(3, it)
        if al_equal(kind, 3):
            loc = [3, (12 + fidx), 0]
            return xa_licm_assign_locs(tail(cands), (fidx + 1), ctx, cons([expr, 3, loc, ty], acc))
        else:
            sp = xa_ctx_alloc_slot(ctx)
            loc = [1, head(sp), 0]
            return xa_licm_assign_locs(tail(cands), fidx, tail(sp), cons([expr, 1, loc, ty], acc))

# Project the original candidate expressions from the location-assigned LICM descriptor list.
def xa_licm_extract_exprs(acands, acc):
    if (acands is None):
        return reverse(acc)
    else:
        return xa_licm_extract_exprs(tail(acands), cons(head(head(acands)), acc))

# Emit loop-preheader code evaluating each hoisted LICM candidate once into its assigned `xmm12..15` register or frame slot.
def xa_licm_emit_preheader(cands, saved, ctx, mod):
    if (cands is None):
        return cons(ctx, mod)
    else:
        it = head(cands)
        expr = nth(0, it)
        kind = nth(1, it)
        loc = nth(2, it)
        if al_equal(kind, 3):
            r1 = xa_cg_f64_unboxed(expr, 0, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), movsd_xx(nth(1, loc), 0))
            return xa_licm_emit_preheader(tail(cands), saved, ctx1, m1)
        else:
            r1 = xa_cg_expr(expr, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(nth(1, loc)), 0))
            return xa_licm_emit_preheader(tail(cands), saved, ctx1, m1)

# Register hoisted `__xa_licm_N` synthetic variables, their static types, and derived BCE facts into the loop body context.
def xa_licm_bind_ctx(acands, idx, ctx, mod):
    if (acands is None):
        return ctx
    else:
        it = head(acands)
        expr = nth(0, it)
        loc = nth(2, it)
        ty = nth(3, it)
        nm = ("__xa_licm_" + str(idx))
        nenv = cons(cons(nm, loc), xa_fnctx_xfcenv(ctx))
        nfix0 = cons(cons(nm, ty), xa_fnctx_xfcfix(ctx))
        nfix = xa_bce_add_bnd(nm, loc, expr, ctx, nenv, nfix0, mod)
        ctx1 = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix)
        return xa_licm_bind_ctx(tail(acands), (idx + 1), ctx1, mod)

# Match a counted-loop induction update `(+ i 1)`/`(fx+ i 1)` (`+1`) or `(- i 1)`/`(fx- i 1)` (`-1`).
def xa_o2_unroll_step_dir(expr, iname, ctx, mod):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        op = str(head(expr))
        args = tail(expr)
        if ((not al_equal(xa_list_len(args), 2)) or (xa_unshadowed_builtin_p(op, ctx, mod) is None)):
            return None
        elif (al_equal(op, "fx+") or al_equal(op, "+")):
            if ((al_truthy(xa_o2_is_var_p(head(args), iname)) and al_equal(nth(1, args), 1)) or
                (al_equal(head(args), 1) and al_truthy(xa_o2_is_var_p(nth(1, args), iname)))):
                return 1
            else:
                return None
        elif ((al_equal(op, "fx-") or al_equal(op, "-")) and
            al_truthy(xa_o2_is_var_p(head(args), iname)) and
            al_equal(nth(1, args), 1)):
            return -1
        else:
            return None

# Derive the iteration direction (`+1` upward, `-1` downward) implied by a loop-exit fixnum comparison.
def xa_o2_unroll_cmp_dir(op, wanttrue, e1, e2, ctx, mod):
    isfx = (al_equal(op, "fx<") or (al_equal(op, "fx>") or (al_equal(op, "fx<=") or al_equal(op, "fx>="))))
    isgen = (al_equal(op, "<") or (al_equal(op, ">") or (al_equal(op, "<=") or al_equal(op, ">="))))
    if ((isfx is None) and
        ((isgen is None) or
            (xa_expr_fixnum_p(e1, ctx, mod) is None) or
            (xa_expr_fixnum_p(e2, ctx, mod) is None))):
        return None
    elif (al_equal(op, "fx>=") or al_equal(op, ">=")):
        if (wanttrue is None):
            return 1
        else:
            return None
    elif (al_equal(op, "fx<") or al_equal(op, "<")):
        if al_truthy(wanttrue):
            return 1
        else:
            return None
    elif (al_equal(op, "fx<=") or al_equal(op, "<=")):
        if (wanttrue is None):
            return -1
        else:
            return None
    elif ((al_equal(op, "fx>") or al_equal(op, ">")) and al_truthy(wanttrue)):
        return -1
    else:
        return None

# Flip a comparison operator name when swapping operands to normalize `(cmp lim i)` into `(cmp i lim)`.
def xa_o2_unroll_flip_op(op):
    if al_equal(op, "fx>="):
        return "fx<="
    elif al_equal(op, "fx<="):
        return "fx>="
    elif al_equal(op, "fx<"):
        return "fx>"
    elif al_equal(op, "fx>"):
        return "fx<"
    elif al_equal(op, ">="):
        return "<="
    elif al_equal(op, "<="):
        return ">="
    elif al_equal(op, "<"):
        return ">"
    elif al_equal(op, ">"):
        return "<"
    else:
        return None

# Verify a loop index or bound variable is an unshadowed, fixnum-typed function parameter and return its location.
def xa_o2_unroll_param_loc(nm, ctx):
    pidx = xa_pnames_find_idx(nm, xa_fnctx_xfcparams(ctx), 0)
    if (pidx is None):
        return None
    elif (not al_equal(xa_env_count_name(nm, xa_fnctx_xfcenv(ctx), 0), 1)):
        return None
    elif (not al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), 1)):
        return None
    else:
        parloc = nth(pidx, xa_fnctx_xfcparlocs(ctx))
        curloc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))
        if ((curloc is None) or (not al_truthy(xa_loc_eq_p(curloc, parloc)))):
            return None
        else:
            return curloc

# Validate that a loop bound is either an invariant fixnum parameter or a small immediate safe to offset by `+/- 4`.
def xa_o2_unroll_lim_ok(limexpr, iname, selfargs, ctx):
    if symbolp(limexpr):
        lname = str(limexpr)
        if al_equal(lname, iname):
            return None
        else:
            lloc = xa_o2_unroll_param_loc(lname, ctx)
            if (lloc is None):
                return None
            elif ((not al_equal(head(lloc), 0)) and (not al_equal(head(lloc), 1))):
                return None
            else:
                lidx = xa_pnames_find_idx(lname, xa_fnctx_xfcparams(ctx), 0)
                if al_truthy(xa_o2_is_var_p(nth(lidx, selfargs), lname)):
                    return cons(sym("param"), [lname, lloc])
                else:
                    return None
    elif (numberp(limexpr) and
        al_truthy(xa_small_fix_imm_p(limexpr)) and
        al_truthy(xa_small_fix_imm_p((limexpr - 4))) and
        al_truthy(xa_small_fix_imm_p((limexpr + 4)))):
        return cons(sym("imm"), limexpr)
    else:
        return None

# Match a direct self-tail-call of exact arity and return its argument list for tight-loop unrolling analysis.
def xa_o2_unroll_match_self(expr, fname, arity, ctx):
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        if (al_equal(hn, fname) and
            (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx)) is None) and
            al_equal(xa_list_len(tail(expr)), arity)):
            return tail(expr)
        else:
            return None

# Attempt to identify `(iname, iloc, dir, liminfo)` for one operand orientation of a tight-loop test.
def xa_o2_unroll_try_orient(op, wanttrue, iexpr, limexpr, selfargs, ctx, mod):
    if (symbolp(iexpr) is None):
        return None
    else:
        iname = str(iexpr)
        iloc = xa_o2_unroll_param_loc(iname, ctx)
        if ((iloc is None) or (not al_equal(head(iloc), 0)) or al_equal(nth(1, iloc), 0)):
            return None
        else:
            cdir = xa_o2_unroll_cmp_dir(op, wanttrue, iexpr, limexpr, ctx, mod)
            if (cdir is None):
                return None
            else:
                iidx = xa_pnames_find_idx(iname, xa_fnctx_xfcparams(ctx), 0)
                sdir = xa_o2_unroll_step_dir(nth(iidx, selfargs), iname, ctx, mod)
                if ((sdir is None) or (not al_equal(cdir, sdir))):
                    return None
                else:
                    liminfo = xa_o2_unroll_lim_ok(limexpr, iname, selfargs, ctx)
                    if (liminfo is None):
                        return None
                    else:
                        return [iname, iloc, cdir, liminfo]

# Verify every changed parameter in a tight-loop self-call resides in a GPR (`kind 0`) or unboxed XMM (`kind 3`).
def xa_o2_unroll_all_regs_p(chg):
    if (chg is None):
        return True
    else:
        k = head(nth(2, head(chg)))
        if (al_equal(k, 0) or al_equal(k, 3)):
            return xa_o2_unroll_all_regs_p(tail(chg))
        else:
            return None

# Filter out the induction variable from the changed self-TCO list, leaving only loop-carried accumulators.
def xa_o2_unroll_other_chg(chg, iname, acc):
    if (chg is None):
        return reverse(acc)
    else:
        it = head(chg)
        if al_equal(nth(1, it), iname):
            return xa_o2_unroll_other_chg(tail(chg), iname, acc)
        else:
            return xa_o2_unroll_other_chg(tail(chg), iname, cons(it, acc))

# Recognize call-free, trap-free GPR fixnum/equality/boolean builtins safe inside a 4x-unrolled tight loop body.
def xa_o2_unroll_gpr_op_ok_p(hn, args, argc, ctx, mod):
    if (al_equal(argc, 1) and al_equal(hn, "fx-")):
        return xa_expr_fixnum_p(head(args), ctx, mod)
    elif (al_equal(argc, 1) and (al_equal(hn, "null") or al_equal(hn, "not"))):
        return True
    elif (al_equal(argc, 2) and al_equal(hn, "eq")):
        return True
    elif (al_equal(argc, 2) and al_equal(hn, "equal")):
        return al_or(xa_eq_only_lit_p(head(args), ctx), lambda: xa_eq_only_lit_p(nth(1, args), ctx))
    elif (al_equal(argc, 2) and
        (al_equal(hn, "fx+") or
            al_equal(hn, "fx-") or
            al_equal(hn, "fx*") or
            al_equal(hn, "fxand") or
            al_equal(hn, "fxor") or
            al_equal(hn, "fxxor") or
            al_equal(hn, "fxshl") or
            al_equal(hn, "fxshr"))):
        return (
            xa_expr_fixnum_p(nth(1, args), ctx, mod)
            if al_truthy(xa_expr_fixnum_p(head(args), ctx, mod))
            else None
        )
    elif (al_equal(argc, 2) and
        (al_equal(hn, "fx<") or
            al_equal(hn, "fx>") or
            al_equal(hn, "fx<=") or
            al_equal(hn, "fx>=") or
            al_equal(hn, "fx="))):
        return (
            xa_expr_fixnum_p(nth(1, args), ctx, mod)
            if al_truthy(xa_expr_fixnum_p(head(args), ctx, mod))
            else None
        )
    else:
        return None

# Worklist verifier proving a GPR accumulator update compiles call-free and trap-free for tight-loop unrolling.
def xa_o2_unroll_safe_gpr_loop(stk, mod):
    if (stk is None):
        return True
    else:
        item = head(stk)
        rem = tail(stk)
        expr = head(item)
        ctx = tail(item)
        if (expr is None):
            return xa_o2_unroll_safe_gpr_loop(rem, mod)
        elif numberp(expr):
            if al_truthy(xa_fixnum_fits(expr)):
                return xa_o2_unroll_safe_gpr_loop(rem, mod)
            else:
                return None
        elif stringp(expr):
            return xa_o2_unroll_safe_gpr_loop(rem, mod)
        elif symbolp(expr):
            sn = str(expr)
            if al_equal(sn, "t"):
                return xa_o2_unroll_safe_gpr_loop(rem, mod)
            else:
                loc = xa_lex_lookup(sn, xa_fnctx_xfcenv(ctx))
                if ((al_bool((loc is None)) is None) and (not al_equal(head(loc), 3))):
                    return xa_o2_unroll_safe_gpr_loop(rem, mod)
                else:
                    return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hname = str(head(expr))
            args = tail(expr)
            if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
                return xa_o2_unroll_safe_gpr_loop(rem, mod)
            elif (al_equal(hname, "and") or al_equal(hname, "or") or al_equal(hname, "progn")):
                return xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(args, ctx, rem), mod)
            elif al_equal(hname, "if"):
                argc = xa_list_len(args)
                if ((argc < 2) or (argc > 3)):
                    return None
                else:
                    ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod)
                    wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem))
                    wl2 = (cons(cons(nth(2, args), ctx), wl1) if al_equal(argc, 3) else wl1)
                    return xa_o2_unroll_safe_gpr_loop(wl2, mod)
            elif al_equal(hname, "let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    pr = xa_o2_cf_push_bnds(head(args), ctx, rem)
                    if (pr is None):
                        return None
                    else:
                        ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod)
                        return xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod)
            elif al_equal(hname, "let*"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    pr = xa_o2_cf_letstar_step(head(args), ctx, mod, rem)
                    if (pr is None):
                        return None
                    else:
                        return xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod)
            elif (al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod)) and
                al_truthy(xa_o2_unroll_gpr_op_ok_p(hname, args, xa_list_len(args), ctx, mod))):
                return xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(args, ctx, rem), mod)
            else:
                return None

# Worklist verifier proving an XMM `f64` accumulator update uses only unboxed XMM ops and safe `f64` casts.
def xa_o2_unroll_safe_f64_loop(wl, ctx, mod):
    if (wl is None):
        return True
    else:
        expr = head(wl)
        rem = tail(wl)
        if symbolp(expr):
            nm = str(expr)
            loc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))
            if ((al_bool((loc is None)) is None) and
                al_equal(head(loc), 3) and
                al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), "f64")):
                return xa_o2_unroll_safe_f64_loop(rem, ctx, mod)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            if (xa_unshadowed_builtin_p(hn, ctx, mod) is None):
                return None
            else:
                argc = xa_list_len(args)
                if (al_equal(argc, 1) and al_equal(hn, "f64")):
                    if (al_truthy(xa_o2_unroll_safe_gpr_loop([cons(head(args), ctx)], mod)) and
                        al_truthy(xa_f64_safe_fixexpr_p(head(args), ctx, mod))):
                        return xa_o2_unroll_safe_f64_loop(rem, ctx, mod)
                    else:
                        return None
                elif (al_equal(argc, 1) and al_equal(hn, "f64sqrt")):
                    return xa_o2_unroll_safe_f64_loop(cons(head(args), rem), ctx, mod)
                elif ((al_equal(argc, 2) and
                        (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*") or al_equal(hn, "f64/"))) or
                    ((al_equal(argc, 2) or ((argc >= 3) and (al_equal(hn, "+") or al_equal(hn, "*")))) and
                        (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/")) and
                        al_truthy(xa_all_f64_p(args, ctx, mod)))):
                    return xa_o2_unroll_safe_f64_loop(xa_append_fast(args, rem), ctx, mod)
                else:
                    return None

# Verify a single loop-carried accumulator update is pure, trap-free, and safe to duplicate 4x.
def xa_o2_unroll_safe_expr_p(expr, loc, ctx, mod):
    if (xa_o2_truly_pure_expr_p(expr, ctx, mod) is None):
        return None
    elif al_equal(head(loc), 3):
        return (
            xa_o2_unroll_safe_f64_loop([expr], ctx, mod)
            if al_truthy(xa_f64_unboxable_p(expr, ctx, mod, 0))
            else None
        )
    else:
        return xa_o2_unroll_safe_gpr_loop([cons(expr, ctx)], mod)

# Check that every non-induction accumulator update in a tight loop is safe for 4x unrolling.
def xa_o2_unroll_all_safe_p(ochg, ctx, mod):
    if (ochg is None):
        return True
    else:
        it = head(ochg)
        if al_truthy(xa_o2_unroll_safe_expr_p(head(it), nth(2, it), ctx, mod)):
            return xa_o2_unroll_all_safe_p(tail(ochg), ctx, mod)
        else:
            return None

# Check whether any accumulator update reads the induction variable (requiring per-step `i` increments instead of `+4` once).
def xa_o2_unroll_other_use_i_p(ochg, iname):
    if (ochg is None):
        return None
    elif al_truthy(xa_expr_uses_var_p(head(head(ochg)), iname)):
        return True
    else:
        return xa_o2_unroll_other_use_i_p(tail(ochg), iname)

# Pick a free scratch register (`r10` or `r11`) to hold the precomputed `limit -/+ 4` bound in the unrolled loop.
def xa_o2_unroll_pick_limreg(env):
    if (xa_env_uses_reg_p(env, 10) is None):
        return 10
    elif (xa_env_uses_reg_p(env, 11) is None):
        return 11
    else:
        return None

# Remove a reserved register from a free-register list.
def xa_o2_unroll_drop_reg(regs, r, acc):
    if (regs is None):
        return reverse(acc)
    elif al_equal(head(regs), r):
        return xa_o2_unroll_drop_reg(tail(regs), r, acc)
    else:
        return xa_o2_unroll_drop_reg(tail(regs), r, cons(head(regs), acc))

# Map a binary `f64` arithmetic builtin name to its SSE2 IR opcode (`86`=addsd, `87`=subsd, `88`=mulsd, `89`=divsd).
def xa_o2_tight_sse_op(hname, args, argc, ctx, mod):
    if (not al_equal(argc, 2)):
        return None
    elif al_equal(hname, "f64+"):
        return 86
    elif al_equal(hname, "f64-"):
        return 87
    elif al_equal(hname, "f64*"):
        return 88
    elif al_equal(hname, "f64/"):
        return 89
    elif (xa_all_f64_p(args, ctx, mod) is None):
        return None
    elif al_equal(hname, "+"):
        return 86
    elif al_equal(hname, "-"):
        return 87
    elif al_equal(hname, "*"):
        return 88
    elif al_equal(hname, "/"):
        return 89
    else:
        return None

# Match an accumulator chain `acc = acc op rhs1 op rhs2 ...` so tight-loop steps update `txmm` in place without temp copies.
def xa_o2_tight_xmm_collect(expr, pname, ctx, mod, acc):
    if al_truthy(xa_o2_is_var_p(expr, pname)):
        if (acc is None):
            return None
        else:
            return cons(True, acc)
    elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        args = tail(expr)
        argc = xa_list_len(args)
        if ((argc >= 3) and
            (al_equal(hn, "+") or al_equal(hn, "*")) and
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod)) and
            al_truthy(xa_all_f64_p(args, ctx, mod))):
            folded = xa_f64_left_fold((sym("f64+") if al_equal(hn, "+") else sym("f64*")), head(args), tail(args))
            return xa_o2_tight_xmm_collect(folded, pname, ctx, mod, acc)
        else:
            sop = (
                xa_o2_tight_sse_op(hn, args, argc, ctx, mod)
                if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod))
                else None
            )
            if (sop is None):
                return None
            else:
                rhs = nth(1, args)
                if (al_truthy(xa_f64_unboxable_p(rhs, ctx, mod, 0)) and (xa_expr_uses_var_p(rhs, pname) is None)):
                    return xa_o2_tight_xmm_collect(head(args), pname, ctx, mod, cons(cons(sop, rhs), acc))
                else:
                    return None

# Emit in-place SSE2 operations directly into an XMM accumulator register along a collected accumulator chain.
def xa_cg_tight_xmm_chain_emit(items, txmm, ctx, mod):
    if (items is None):
        return cons(ctx, mod)
    else:
        it = head(items)
        sop = head(it)
        rhs = tail(it)
        rloc = (xa_lex_lookup(str(rhs), xa_fnctx_xfcenv(ctx)) if symbolp(rhs) else None)
        if ((al_bool((rloc is None)) is None) and
            al_equal(head(rloc), 3) and
            (not al_equal(nth(1, rloc), txmm))):
            return xa_cg_tight_xmm_chain_emit(tail(items), txmm, ctx, xa_cmod_emit([sop, txmm, nth(1, rloc)], mod))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64_unboxed(rhs, 0, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_cmod_emit([sop, txmm, 0], tail(r1))
            return xa_cg_tight_xmm_chain_emit(tail(items), txmm, ctx1, m1)

# Emit single-instruction in-place `add`/`sub` directly on a GPR accumulator (`acc = fx+/- acc delta`) in a tight loop.
def xa_cg_tight_direct_gpr(item, ctx, mod):
    expr = head(item)
    pname = nth(1, item)
    loc = nth(2, item)
    rdst = nth(1, loc)
    if ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        op = str(head(expr))
        args = tail(expr)
        if ((not al_equal(xa_list_len(args), 2)) or (xa_unshadowed_builtin_p(op, ctx, mod) is None)):
            return None
        elif al_equal(op, "fx+"):
            if (al_truthy(xa_o2_is_var_p(head(args), pname)) and al_truthy(xa_small_fix_imm_p(nth(1, args)))):
                return cons(ctx, (mod if al_equal(nth(1, args), 0) else xa_emit(mod, add_ri(rdst, (nth(1, args) * 8)))))
            elif (al_truthy(xa_o2_is_var_p(nth(1, args), pname)) and al_truthy(xa_small_fix_imm_p(head(args)))):
                return cons(ctx, (mod if al_equal(head(args), 0) else xa_emit(mod, add_ri(rdst, (head(args) * 8)))))
            elif (al_truthy(xa_o2_is_var_p(head(args), pname)) and symbolp(nth(1, args))):
                vl = xa_lex_lookup(str(nth(1, args)), xa_fnctx_xfcenv(ctx))
                if ((al_bool((vl is None)) is None) and al_equal(head(vl), 0) and (not al_equal(nth(1, vl), rdst))):
                    return cons(ctx, xa_emit(mod, add_rr(rdst, nth(1, vl))))
                else:
                    return None
            elif (al_truthy(xa_o2_is_var_p(nth(1, args), pname)) and symbolp(head(args))):
                vl = xa_lex_lookup(str(head(args)), xa_fnctx_xfcenv(ctx))
                if ((al_bool((vl is None)) is None) and al_equal(head(vl), 0) and (not al_equal(nth(1, vl), rdst))):
                    return cons(ctx, xa_emit(mod, add_rr(rdst, nth(1, vl))))
                else:
                    return None
            else:
                return None
        elif al_equal(op, "fx-"):
            if (al_truthy(xa_o2_is_var_p(head(args), pname)) and al_truthy(xa_small_fix_imm_p(nth(1, args)))):
                return cons(ctx, (mod if al_equal(nth(1, args), 0) else xa_emit(mod, sub_ri(rdst, (nth(1, args) * 8)))))
            elif (al_truthy(xa_o2_is_var_p(head(args), pname)) and symbolp(nth(1, args))):
                vl = xa_lex_lookup(str(nth(1, args)), xa_fnctx_xfcenv(ctx))
                if ((al_bool((vl is None)) is None) and al_equal(head(vl), 0) and (not al_equal(nth(1, vl), rdst))):
                    return cons(ctx, xa_emit(mod, sub_rr(rdst, nth(1, vl))))
                else:
                    return None
            else:
                return None
        else:
            return None

# Emit one unrolled iteration of a tight loop's accumulator updates, using direct XMM/GPR in-place updates when applicable.
def xa_cg_tight_one_step(k3s, other_gprs, ctx, mod):
    if ((k3s is None) and (other_gprs is None)):
        return cons(ctx, mod)
    elif (al_equal(xa_list_len(k3s), 1) and (other_gprs is None)):
        k0 = head(k3s)
        ch = xa_o2_tight_xmm_collect(head(k0), nth(1, k0), ctx, mod, None)
        if (ch is None):
            ek = xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod)
            return cons(head(ek), xa_cg_self_k3_copy_xmm(k3s, 0, tail(ek)))
        else:
            return xa_cg_tight_xmm_chain_emit(tail(ch), nth(1, nth(2, k0)), ctx, mod)
    elif ((k3s is None) and al_equal(xa_list_len(other_gprs), 1)):
        dr = xa_cg_tight_direct_gpr(head(other_gprs), ctx, mod)
        if (dr is None):
            return xa_cg_self_tco_gpr_body(other_gprs, ctx, mod)
        else:
            return dr
    else:
        ek = (cons(ctx, mod) if (k3s is None) else xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod))
        rg = (ek if (other_gprs is None) else xa_cg_self_tco_gpr_body(other_gprs, head(ek), tail(ek)))
        m1 = (tail(rg) if (k3s is None) else xa_cg_self_k3_copy_xmm(k3s, 0, tail(rg)))
        return cons(head(rg), m1)

# Emit `cnt` unrolled body steps, optionally stepping the induction register by `+/- 8` (tagged 1) after each step.
def xa_cg_tight_repeat_step(cnt, with_i, r_i, iop, k3s, other_gprs, ctx, mod):
    if (cnt <= 0):
        return cons(ctx, mod)
    else:
        r1 = xa_cg_tight_one_step(k3s, other_gprs, ctx, mod)
        m1 = (xa_cmod_emit([iop, r_i, 8], tail(r1)) if al_truthy(with_i) else tail(r1))
        return xa_cg_tight_repeat_step((cnt - 1), with_i, r_i, iop, k3s, other_gprs, head(r1), m1)

# Emit the 4x-unrolled body block, advancing `i` either after every step (when read) or once by `+/- 32` at the end.
def xa_cg_tight_4steps(use_i, r_i, dir, k3s, other_gprs, ctx, mod):
    iop = (11 if al_equal(dir, 1) else 12)
    if al_truthy(use_i):
        return xa_cg_tight_repeat_step(4, True, r_i, iop, k3s, other_gprs, ctx, mod)
    else:
        r1 = xa_cg_tight_repeat_step(4, None, r_i, iop, k3s, other_gprs, ctx, mod)
        return cons(head(r1), xa_cmod_emit([iop, r_i, 32], tail(r1)))

# Emit a comparison and conditional jump between the induction register and an immediate, register, or slot loop bound.
def xa_cg_tight_cmp_jcc(r_i, liminfo, limreg, cc, lbl, mod):
    if al_eq(head(liminfo), sym("imm")):
        m1 = xa_emit(mod, cmp_ri(r_i, (tail(liminfo) * 8)))
        return xa_emit(m1, jcc(cc, lbl))
    else:
        lloc = nth(1, tail(liminfo))
        if al_equal(head(lloc), 0):
            m1 = xa_emit(mod, cmp_rr(r_i, nth(1, lloc)))
            return xa_emit(m1, jcc(cc, lbl))
        else:
            scr = (0 if (limreg is None) else limreg)
            return xa_emit(mod, mov_rm(scr, 5, xa_slot_off(nth(1, lloc))), cmp_rr(r_i, scr), jcc(cc, lbl))

# Emit the loop-inversion entry check jumping straight to the exit expression when the loop runs zero iterations.
def xa_cg_tight_entry_guard(r_i, liminfo, limreg, dir, lexit, mod):
    exit_cc = ("ge" if al_equal(dir, 1) else "le")
    if al_eq(head(liminfo), sym("param")):
        lloc = nth(1, tail(liminfo))
        if al_equal(head(lloc), 1):
            return xa_emit(mod, mov_rm(limreg, 5, xa_slot_off(nth(1, lloc))), cmp_rr(r_i, limreg), jcc(exit_cc, lexit))
        else:
            return xa_cg_tight_cmp_jcc(r_i, liminfo, limreg, exit_cc, lexit, mod)
    else:
        return xa_cg_tight_cmp_jcc(r_i, liminfo, limreg, exit_cc, lexit, mod)

# Emit the 4x-unroll preheader test checking whether at least 4 iterations remain (handling signed overflow on `lim -/+ 4`).
def xa_cg_tight_preheader(r_i, liminfo, limreg, dir, l4body, l1body, mod):
    if al_eq(head(liminfo), sym("imm")):
        k = tail(liminfo)
        k4 = ((k - 4) if al_equal(dir, 1) else (k + 4))
        m1 = xa_emit(mod, cmp_ri(r_i, (k4 * 8)))
        return xa_emit(m1, jcc(("g" if al_equal(dir, 1) else "l"), l1body))
    else:
        lloc = nth(1, tail(liminfo))
        if (limreg is None):
            r_n = nth(1, lloc)
            return xa_emit(
                mod,
                mov_rr(0, (r_n if al_equal(dir, 1) else r_i)),
                sub_rr(0, (r_i if al_equal(dir, 1) else r_n)),
                jcc("o", l4body),
                cmp_ri(0, 32),
                jcc("l", l1body)
            )
        else:
            return xa_emit(
                (xa_emit(mod, mov_rr(limreg, nth(1, lloc))) if al_equal(head(lloc), 0) else mod),
                xa_cmod_emit([(12 if al_equal(dir, 1) else 11), limreg, 32]),
                jcc("o", l1body),
                cmp_rr(r_i, limreg),
                jcc(("g" if al_equal(dir, 1) else "l"), l1body)
            )

# Emit the 4x-unrolled loop backedge comparison and jump back to the 16-byte-aligned 4x body.
def xa_cg_tight_4back(r_i, liminfo, limreg, dir, l4body, mod):
    if al_eq(head(liminfo), sym("imm")):
        k = tail(liminfo)
        k4 = ((k - 4) if al_equal(dir, 1) else (k + 4))
        m1 = xa_emit(mod, cmp_ri(r_i, (k4 * 8)))
        return xa_emit(m1, jcc(("le" if al_equal(dir, 1) else "ge"), l4body))
    elif (limreg is None):
        r_n = nth(1, nth(1, tail(liminfo)))
        return xa_emit(
            mod,
            mov_rr(0, (r_n if al_equal(dir, 1) else r_i)),
            sub_rr(0, (r_i if al_equal(dir, 1) else r_n)),
            jcc("o", l4body),
            cmp_ri(0, 32),
            jcc("ge", l4body)
        )
    else:
        m1 = xa_emit(mod, cmp_rr(r_i, limreg))
        return xa_emit(m1, jcc(("le" if al_equal(dir, 1) else "ge"), l4body))

# Emit the complete inverted 4x-unrolled main loop, 1x epilogue tail loop, and tail-compiled exit expression.
def xa_cg_tight_emit_loop(iname, iloc, dir, liminfo, exit_expr, k3s, other_gprs, other_chg, ctx, mod):
    limreg = (xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(ctx)) if al_eq(head(liminfo), sym("param")) else None)
    if (al_eq(head(liminfo), sym("param")) and
        al_equal(head(nth(1, tail(liminfo))), 1) and
        (limreg is None)):
        return None
    else:
        ctx_loop = (
            ctx
            if (limreg is None)
            else xa_ctx_reserve_reg(xa_ctx_with_freeregs(ctx, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(ctx), limreg, None)), limreg)
        )
        r_i = nth(1, iloc)
        lp1 = xa_cmod_label(".Luex", mod)
        lexit = head(lp1)
        lp2 = xa_cmod_label(".Lu4", tail(lp1))
        l4body = head(lp2)
        lp3 = xa_cmod_label(".Lu1", tail(lp2))
        l1body = head(lp3)
        m1 = xa_cg_tight_entry_guard(r_i, liminfo, limreg, dir, lexit, tail(lp3))
        m2 = xa_cg_tight_preheader(r_i, liminfo, limreg, dir, l4body, l1body, m1)
        m3 = xa_emit(m2, align16())
        m4 = xa_emit(m3, label(l4body))
        use_i = xa_o2_unroll_other_use_i_p(other_chg, iname)
        r4 = xa_cg_tight_4steps(use_i, r_i, dir, k3s, other_gprs, ctx_loop, m4)
        m5 = xa_cg_tight_4back(r_i, liminfo, limreg, dir, l4body, tail(r4))
        m6 = xa_cg_tight_cmp_jcc(r_i, liminfo, None, ("ge" if al_equal(dir, 1) else "le"), lexit, m5)
        m7 = xa_emit(m6, label(l1body))
        r1 = xa_cg_tight_repeat_step(1, True, r_i, (11 if al_equal(dir, 1) else 12), k3s, other_gprs, head(r4), m7)
        m8 = xa_cg_tight_cmp_jcc(r_i, liminfo, None, ("l" if al_equal(dir, 1) else "g"), l1body, tail(r1))
        m9 = xa_emit(m8, label(lexit))
        mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), xa_fnctx_xfcmaxslot(head(r1)))
        ctx_ex = xa_fnctx_upd(ctx, _maxslot, mx)
        return xa_cg_expr(exit_expr, True, ctx_ex, m9)

# Analyze a tail `(if tst thn els)` form to extract counted-loop induction variable, direction, bound, exit, and self-call args.
def xa_o2_unroll_analyze(tst, thn, els, ctx, mod):
    if ((pairp(tst) is None) or (symbolp(head(tst)) is None)):
        return None
    else:
        op = str(head(tst))
        targs = tail(tst)
        if ((not al_equal(xa_list_len(targs), 2)) or (xa_unshadowed_builtin_p(op, ctx, mod) is None)):
            return None
        else:
            fname = xa_fnctx_xfcfn(ctx)
            arity = xa_list_len(xa_fnctx_xfcparams(ctx))
            s_els = xa_o2_unroll_match_self(els, fname, arity, ctx)
            s_thn = (xa_o2_unroll_match_self(thn, fname, arity, ctx) if (s_els is None) else None)
            wanttrue = al_bool((s_els is None))
            selfargs = (s_thn if al_truthy(wanttrue) else s_els)
            exit_expr = (els if al_truthy(wanttrue) else thn)
            if ((selfargs is None) or al_truthy(xa_expr_uses_var_p(exit_expr, fname))):
                return None
            else:
                o1 = xa_o2_unroll_try_orient(op, wanttrue, head(targs), nth(1, targs), selfargs, ctx, mod)
                res = (
                    (
                        lambda fop:
                            (
                                None
                                if (fop is None)
                                else xa_o2_unroll_try_orient(fop, wanttrue, nth(1, targs), head(targs), selfargs, ctx, mod)
                            )
                    )(xa_o2_unroll_flip_op(op))
                    if (o1 is None)
                    else o1
                )
                if (res is None):
                    return None
                else:
                    return [nth(0, res), nth(1, res), nth(2, res), nth(3, res), exit_expr, selfargs]

# Push expressions with current nested-let count onto the tight-loop register-pressure estimator stack.
def xa_o2_tight_push_list(es, cur, stk):
    if (es is None):
        return stk
    else:
        return xa_o2_tight_push_list(tail(es), cur, cons(cons(head(es), cur), stk))

# Push `let` binding RHSs onto the tight-loop let-depth estimator stack while incrementing the binding count.
def xa_o2_tight_push_bnds(bnds, cur, stk):
    if (bnds is None):
        return cons(cur, stk)
    else:
        b = head(bnds)
        s1 = (cons(cons(nth(1, b), cur), stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_o2_tight_push_bnds(tail(bnds), (cur + 1), s1)

# Push `cond` clause expressions onto the tight-loop let-depth estimator stack.
def xa_o2_tight_push_cond(cls, cur, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_tight_push_cond(tail(cls), cur, xa_o2_tight_push_list(cl, cur, stk))
        else:
            return xa_o2_tight_push_cond(tail(cls), cur, stk)

# Push `case` clause bodies onto the tight-loop let-depth estimator stack.
def xa_o2_tight_push_case(cls, cur, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_tight_push_case(tail(cls), cur, xa_o2_tight_push_list(tail(cl), cur, stk))
        else:
            return xa_o2_tight_push_case(tail(cls), cur, stk)

# Compute the maximum simultaneous `let`/`let*`/`mv-let` binding depth across tight-loop expressions.
def xa_o2_tight_max_lets_loop(stk, mx):
    if (stk is None):
        return mx
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        cur = tail(top)
        nmx = xa_max2(mx, cur)
        if (pairp(expr) is None):
            return xa_o2_tight_max_lets_loop(rem, nmx)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(expr, cur, rem), nmx)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "lambda")):
                    return xa_o2_tight_max_lets_loop(rem, nmx)
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    if (pairp(args) and pairp(tail(args))):
                        pr = xa_o2_tight_push_bnds(head(args), cur, rem)
                        ncur = head(pr)
                        return xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(tail(args), ncur, tail(pr)), xa_max2(nmx, ncur))
                    else:
                        return xa_o2_tight_max_lets_loop(rem, nmx)
                elif al_equal(hn, "mv-let"):
                    if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                        ncur = (cur + xa_list_len(head(args)))
                        s1 = cons(cons(nth(1, args), cur), rem)
                        return xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(tail(tail(args)), ncur, s1), xa_max2(nmx, ncur))
                    else:
                        return xa_o2_tight_max_lets_loop(rem, nmx)
                elif al_equal(hn, "cond"):
                    return xa_o2_tight_max_lets_loop(xa_o2_tight_push_cond(args, cur, rem), nmx)
                elif al_equal(hn, "case"):
                    if pairp(args):
                        return xa_o2_tight_max_lets_loop(cons(cons(head(args), cur), xa_o2_tight_push_case(tail(args), cur, rem)), nmx)
                    else:
                        return xa_o2_tight_max_lets_loop(rem, nmx)
                else:
                    return xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(args, cur, rem), nmx)

# Estimate peak local-binding register demand to ensure leaf tight loops never exhaust callee-saved registers.
def xa_o2_tight_max_lets(exprs):
    return xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(exprs, 0, None), 0)

# Verify XMM unboxability, call-freedom, and leaf register headroom before emitting a 4x-unrolled tight loop.
def xa_cg_tight_tco_emit_if_ok(iname, iloc, dir, liminfo, exit_expr, other_chg, ctx, mod):
    sp = xa_self_split_k3(other_chg, None, None)
    k3s = head(sp)
    other_gprs = tail(sp)
    if ((xa_list_len(k3s) > 4) or (xa_self_k3_all_unboxable_p(k3s, 0, ctx, mod) is None)):
        return None
    elif ((not (k3s is None)) and
        (not (other_gprs is None)) and
        (xa_o2_callfree_exprs_p(xa_self_extract_args(other_gprs, None), ctx, mod) is None)):
        return None
    elif (al_truthy(xa_fnctx_xfcleaf(ctx)) and
        al_truthy((
            lambda need_lim:
                (
                    lambda max_lets:
                        al_bool((xa_list_len(xa_fnctx_xfcfreeregs(ctx)) < (need_lim + max_lets)))
                )(xa_o2_tight_max_lets(cons(exit_expr, xa_self_extract_args(other_gprs, None))))
        )((
                1
                if (al_eq(head(liminfo), sym("param")) and
                    (al_bool((xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(ctx)) is None)) is None))
                else 0
            )))):
        return None
    else:
        return xa_cg_tight_emit_loop(iname, iloc, dir, liminfo, exit_expr, k3s, other_gprs, other_chg, ctx, mod)

# Attempt to recognize and compile a counted self-TCO `(if ...)` function body as a 4x-unrolled inverted loop.
def xa_cg_tight_tco_try(e0, ctx, mod):
    args = tail(e0)
    info = xa_o2_unroll_analyze(head(args), nth(1, args), nth(2, args), ctx, mod)
    if (info is None):
        return None
    else:
        iname = nth(0, info)
        iloc = nth(1, info)
        dir = nth(2, info)
        liminfo = nth(3, info)
        exit_expr = nth(4, info)
        selfargs = nth(5, info)
        chg = xa_self_collect_changed(selfargs, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None)
        if ((chg is None) or (xa_o2_unroll_all_regs_p(chg) is None)):
            return None
        else:
            ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(ctx), mod)
            guards = (
                None
                if (ptypes is None)
                else xa_self_collect_guards(selfargs, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ptypes, ctx, mod, None)
            )
            if (al_bool((guards is None)) is None):
                return None
            else:
                other_chg = xa_o2_unroll_other_chg(chg, iname, None)
                if (xa_o2_unroll_all_safe_p(other_chg, ctx, mod) is None):
                    return None
                else:
                    return xa_cg_tight_tco_emit_if_ok(iname, iloc, dir, liminfo, exit_expr, other_chg, ctx, mod)

# Entry gate for `-O2` tight self-TCO loop inversion + 4x unrolling, falling back to normal `xa-cg-seq` if ineligible.
def xa_cg_tight_tco_seq(forms, intail, ctx, mod):
    if (al_equal(intail, True) and
        al_truthy(xa_cmod_o2_p(mod)) and
        (xa_cmod_xcmprof(mod) is None) and
        (xa_cmod_sandbox_p(mod) is None) and
        al_equal(xa_fnctx_xfcinlinedepth(ctx), 0) and
        (al_len(xa_fnctx_xfcfn(ctx)) > 0) and
        (al_len(xa_fnctx_xfcbodylbl(ctx)) > 0) and
        (xa_fnctx_xfcboxed(ctx) is None) and
        (xa_fnctx_xfccapt(ctx) is None) and
        (xa_fnctx_xfcmut(ctx) is None)):
        if (pairp(forms) and (tail(forms) is None)):
            e0 = head(forms)
            if (pairp(e0) and
                symbolp(head(e0)) and
                al_equal(str(head(e0)), "if") and
                al_equal(xa_list_len(tail(e0)), 3)):
                res = xa_cg_tight_tco_try(e0, ctx, mod)
                if (res is None):
                    return xa_cg_seq(forms, intail, ctx, mod)
                else:
                    return res
            else:
                return xa_cg_seq(forms, intail, ctx, mod)
        else:
            return xa_cg_seq(forms, intail, ctx, mod)
    else:
        return xa_cg_seq(forms, intail, ctx, mod)

# Load a GPR value from an `rsp`-relative slot inside a frameless `$f64` ABI function.
def xa_f64abi_emit_load_slot(sl, reg, mod):
    return xa_emit(mod, mov_rm(reg, 4, (sl * 8)))

# Store a GPR value into an `rsp`-relative slot inside a frameless `$f64` ABI function.
def xa_f64abi_emit_store_slot(sl, reg, mod):
    return xa_emit(mod, mov_mr(4, (sl * 8), reg))

# Load an unboxed `f64` from an `rsp`-relative slot into an XMM register in `$f64` ABI codegen.
def xa_f64abi_emit_load_xmm(sl, xreg, mod):
    return xa_emit(mod, movsd_xm(xreg, 4, (sl * 8)))

# Store an unboxed `f64` from an XMM register into an `rsp`-relative slot in `$f64` ABI codegen.
def xa_f64abi_emit_store_xmm(sl, xreg, mod):
    return xa_emit(mod, movsd_mx(4, (sl * 8), xreg))

# Read the shared epilogue return label stored in the `$f64` ABI context's `capt` slot.
def xa_f64abi_ctx_retlbl(ctx):
    return head(xa_fnctx_xfccapt(ctx))

# Read the list of deferred `$f64` tail-call trampolines accumulated in the `$f64` ABI context.
def xa_f64abi_ctx_thunks(ctx):
    return tail(xa_fnctx_xfccapt(ctx))

# Register a deferred `(thunk-label . target-label)` tail-call trampoline for a frameless `$f64` ABI function.
def xa_f64abi_ctx_add_thunk(ctx, tlbl, dest):
    c = xa_fnctx_xfccapt(ctx)
    nc = cons(head(c), cons(cons(tlbl, dest), tail(c)))
    return xa_fnctx_upd(ctx, _capt, nc)

# Merge max-slot watermark and accumulated tail-call thunks back into an outer `$f64` ABI context.
def xa_f64abi_ctx_merge(dstctx, srcctx):
    mx = xa_max2(xa_fnctx_xfcmaxslot(dstctx), xa_fnctx_xfcmaxslot(srcctx))
    return xa_fnctx_upd(dstctx, _maxslot, mx, _capt, xa_fnctx_xfccapt(srcctx))

# Propagate the high-water max-slot count into the updated sequential `$f64` ABI context.
def xa_f64abi_ctx_merge_open(dstctx, srcctx):
    mx = xa_max2(xa_fnctx_xfcmaxslot(dstctx), xa_fnctx_xfcmaxslot(srcctx))
    return xa_fnctx_upd(srcctx, _maxslot, mx)

# Emit a jump to the shared `$f64` ABI epilogue label when finishing a tail-position expression.
def xa_f64abi_finish_ret(intail, ctx, mod):
    if al_equal(intail, True):
        return xa_emit(mod, jmp(xa_f64abi_ctx_retlbl(ctx)))
    else:
        return mod

# Check whether an expression is a non-`f64` atom loadable directly into a GPR inside `$f64` ABI codegen.
def xa_f64abi_atom_ok_p(expr, ctx):
    if symbolp(expr):
        return al_bool((not al_equal(xa_lex_lookup(str(expr), xa_fnctx_xfcfix(ctx)), "f64")))
    else:
        return xa_atom_p(expr)

# Evaluate a binary GPR argument pair into `rdi`/`rsi` using `rsp`-relative spills inside `$f64` ABI functions.
def xa_f64abi_pair_args(e1, e2, ctx, mod):
    if al_truthy(xa_f64abi_atom_ok_p(e2, ctx)):
        if al_truthy(xa_atom_p(e1)):
            m1 = xa_emit_atom_into(e1, 7, ctx, mod)
            return cons(ctx, xa_emit_atom_into(e2, 6, ctx, m1))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64abi_emit_gpr(e1, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), mov_rr(7, 0))
            return cons(ctx1, xa_emit_atom_into(e2, 6, ctx1, m1))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slot(ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_f64abi_emit_gpr(e1, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(4, (s0 * 8), 0))
        r2 = xa_cg_f64abi_emit_gpr(e2, ctx2, m1)
        ctx3 = xa_ctx_restore_car(saved, r2)
        return cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 4, (s0 * 8))))

# Emit a 1-argument GPR runtime call inside a `$f64` ABI function.
def xa_f64abi_fixed1(flbl, a0, ctx, mod):
    if al_truthy(xa_atom_p(a0)):
        m1 = xa_emit_atom_into(a0, 7, ctx, mod)
        return cons(ctx, xa_emit(m1, call(flbl)))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(a0, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        return cons(ctx1, xa_emit(m1, call(flbl)))

# Emit a 2-argument GPR runtime call inside a `$f64` ABI function.
def xa_f64abi_fixed2(flbl, a0, a1, ctx, mod):
    pr = xa_f64abi_pair_args(a0, a1, ctx, mod)
    return cons(head(pr), xa_emit(tail(pr), call(flbl)))

# Emit a 3-argument GPR runtime call (`rdi`/`rsi`/`rdx`) using `rsp`-relative spills inside a `$f64` ABI function.
def xa_f64abi_fixed3(flbl, a0, a1, a2, ctx, mod):
    if al_truthy(xa_f64abi_atom_ok_p(a2, ctx)):
        pr = xa_f64abi_pair_args(a0, a1, ctx, mod)
        m1 = xa_emit_atom_into(a2, 2, head(pr), tail(pr))
        return cons(head(pr), xa_emit(m1, call(flbl)))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        sp = xa_ctx_alloc_slots(2, ctx)
        s0 = head(sp)
        ctx1 = tail(sp)
        r1 = xa_cg_f64abi_emit_gpr(a0, ctx1, mod)
        ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1)
        m1 = xa_emit(tail(r1), mov_mr(4, (s0 * 8), 0))
        r2 = xa_cg_f64abi_emit_gpr(a1, ctx2, m1)
        ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2)
        m2 = xa_emit(tail(r2), mov_mr(4, ((s0 + 1) * 8), 0))
        r3 = xa_cg_f64abi_emit_gpr(a2, ctx3, m2)
        ctx4 = xa_ctx_restore_car(saved, r3)
        return cons(
            ctx4,
            xa_emit(
                xa_emit(tail(r3), mov_rr(2, 0)),
                mov_rm(7, 4, (s0 * 8)),
                mov_rm(6, 4, ((s0 + 1) * 8)),
                call(flbl)
            )
        )

# Check whether every argument expression produces an unboxed `f64` under `$f64` ABI type rules.
def xa_f64abi_all_f64_p(args, ctx, mod):
    if (args is None):
        return True
    elif al_truthy(xa_f64abi_rt_is_f64_p(head(args), ctx, mod)):
        return xa_f64abi_all_f64_p(tail(args), ctx, mod)
    else:
        return None

# Extend a `$f64` ABI context's type map with `let` or `let*` bindings to classify whether the body produces an `f64`.
def xa_f64abi_rt_let_extend(isstar, bnds, origctx, ctx, mod):
    if (bnds is None):
        return ctx
    else:
        b = head(bnds)
        vn = str(head(b))
        rhs = nth(1, b)
        evalctx = (ctx if al_truthy(isstar) else origctx)
        isf = xa_f64abi_rt_is_f64_p(rhs, evalctx, mod)
        vt = ("f64" if al_truthy(isf) else xa_expr_type(rhs, evalctx, mod))
        nctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, cons(cons(vn, [4, 0, 0]), xa_fnctx_xfcenv(ctx))), cons(cons(vn, vt), xa_fnctx_xfcfix(ctx)))
        return xa_f64abi_rt_let_extend(isstar, tail(bnds), origctx, nctx, mod)

# Verify every `cond` clause body produces an unboxed `f64` under `$f64` ABI codegen.
def xa_f64abi_rt_cond_f64_p(cls, ctx, mod):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (pairp(tail(cl)) and al_truthy(xa_f64abi_rt_is_f64_p(xa_type_last_expr(tail(cl)), ctx, mod))):
            return xa_f64abi_rt_cond_f64_p(tail(cls), ctx, mod)
        else:
            return None

# Determine whether an expression evaluates directly to an unboxed `f64` inside a `$f64` ABI function.
def xa_f64abi_rt_is_f64_p(expr, ctx, mod):
    if symbolp(expr):
        return al_equal(xa_lex_lookup(str(expr), xa_fnctx_xfcfix(ctx)), "f64")
    elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        args = tail(expr)
        argc = xa_list_len(args)
        if (not (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx)) is None)):
            return None
        elif al_equal(hn, "progn"):
            return (xa_f64abi_rt_is_f64_p(xa_type_last_expr(args), ctx, mod) if pairp(args) else None)
        elif (al_equal(hn, "let") or al_equal(hn, "let*")):
            return (
                (
                    (
                        lambda ectx:
                            xa_f64abi_rt_is_f64_p(xa_type_last_expr(tail(args)), ectx, mod)
                    )(xa_f64abi_rt_let_extend(al_equal(hn, "let*"), head(args), ctx, ctx, mod))
                    if pairp(tail(args))
                    else None
                )
                if pairp(args)
                else None
            )
        elif al_equal(hn, "cond"):
            return (xa_f64abi_rt_cond_f64_p(args, ctx, mod) if pairp(args) else None)
        elif (al_equal(hn, "if") and al_equal(argc, 3)):
            return xa_f64abi_all_f64_p(tail(args), ctx, mod)
        else:
            if al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod))):
                return al_or(xa_o2_fn_f64abi_p(hn, mod), lambda: pairp(xa_f64_struct_acc_idx(hn, args, ctx, mod)))
            else:
                return (
                    True
                    if (al_equal(argc, 1) and (al_equal(hn, "f64") or al_equal(hn, "f64sqrt")))
                    else (
                        True
                        if (al_equal(argc, 2) and
                            (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*") or al_equal(hn, "f64/")))
                        else (
                            True
                            if (al_equal(argc, 2) and (al_equal(hn, "__xa_raw_f64_ref") or al_equal(hn, "f64-vec-ref")))
                            else (
                                True
                                if (al_equal(argc, 2) and
                                    al_equal(hn, "at") and
                                    al_equal(xa_expr_type(head(args), ctx, mod), "f64-vec"))
                                else (
                                    (
                                        xa_f64abi_all_f64_p(args, ctx, mod)
                                        if (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/"))
                                        else None
                                    )
                                    if (argc >= 2)
                                    else None
                                )
                            )
                        )
                    )
                )

# Check whether evaluating an `f64` RHS subexpression may issue a call that clobbers caller-saved XMM registers.
def xa_f64abi_has_call_loop(stk, ctx, mod):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (symbolp(e) or numberp(e)):
            return xa_f64abi_has_call_loop(rem, ctx, mod)
        elif ((pairp(e) is None) or (symbolp(head(e)) is None)):
            return True
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_f64abi_has_call_loop(rem, ctx, mod)
            elif (al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod)) and
                (al_equal(hn, "f64+") or
                    al_equal(hn, "f64-") or
                    al_equal(hn, "f64*") or
                    al_equal(hn, "f64/") or
                    al_equal(hn, "f64sqrt") or
                    al_equal(hn, "+") or
                    al_equal(hn, "-") or
                    al_equal(hn, "*") or
                    al_equal(hn, "/"))):
                return xa_f64abi_has_call_loop(xa_append_fast(args, rem), ctx, mod)
            else:
                return True

# Allocate `cnt` `rsp`-relative spill slots and return their slot indices paired with the updated context.
def xa_cg_f64abi_alloc_locs(cnt, ctx, acc):
    if (cnt <= 0):
        return cons(reverse(acc), ctx)
    else:
        sp = xa_ctx_alloc_slot(ctx)
        return xa_cg_f64abi_alloc_locs((cnt - 1), tail(sp), cons(head(sp), acc))

# Evaluate mixed `f64` and GPR arguments for a nested `$f64` ABI call into their allocated `rsp`-relative staging slots.
def xa_cg_f64abi_in_eval_args(ptypes, args, flocs, glocs, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        pt = head(ptypes)
        arg = head(args)
        saved = xa_fnctx_xfcslot(ctx)
        if al_equal(pt, "f64"):
            rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_xmm(head(flocs), 0, tail(rr))
            return xa_cg_f64abi_in_eval_args(tail(ptypes), tail(args), tail(flocs), glocs, ctx1, m1)
        else:
            rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_slot(head(glocs), 0, tail(rr))
            return xa_cg_f64abi_in_eval_args(tail(ptypes), tail(args), flocs, tail(glocs), ctx1, m1)

# Load staged unboxed `f64` call arguments from `rsp`-relative slots into `xmm0..k-1`.
def xa_cg_f64abi_load_xmm_list(flocs, idx, mod):
    if (flocs is None):
        return mod
    else:
        return xa_cg_f64abi_load_xmm_list(tail(flocs), (idx + 1), xa_f64abi_emit_load_xmm(head(flocs), idx, mod))

# Load staged GPR call arguments from `rsp`-relative slots into System V argument registers.
def xa_cg_f64abi_load_gpr_list(glocs, idx, mod):
    if (glocs is None):
        return mod
    else:
        return xa_cg_f64abi_load_gpr_list(tail(glocs), (idx + 1), xa_f64abi_emit_load_slot(head(glocs), xa_arg_reg(idx), mod))

# Save live caller XMM registers `xmm0..k-1` into `rsp`-relative spill slots before a nested call.
def xa_cg_f64abi_save_xmms(idx, slocs, mod):
    if (slocs is None):
        return mod
    else:
        return xa_cg_f64abi_save_xmms((idx + 1), tail(slocs), xa_f64abi_emit_store_xmm(head(slocs), idx, mod))

# Restore caller XMM registers `xmm0..k-1` from `rsp`-relative spill slots after a nested call.
def xa_cg_f64abi_rest_xmms(idx, slocs, mod):
    if (slocs is None):
        return mod
    else:
        return xa_cg_f64abi_rest_xmms((idx + 1), tail(slocs), xa_f64abi_emit_load_xmm(head(slocs), idx, mod))

# Emit a call (or deferred epilogue tail-jump thunk) to another function's `$f64` unboxed-ABI entry point.
def xa_cg_f64abi_call_other(hname, args, dstxmm, intail, ctx, mod):
    frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod))
    flbl = xa_fn_lbl_of(head(frec), hname, mod)
    ptypes = xa_typ_fn_params(hname, mod)
    cts = xa_f64abi_count_parts(ptypes, 0, 0)
    ngpr = head(cts)
    nf64 = tail(cts)
    savecnt = (0 if al_equal(intail, True) else dstxmm)
    saved = xa_fnctx_xfcslot(ctx)
    sa = xa_cg_f64abi_alloc_locs(savecnt, ctx, None)
    fa = xa_cg_f64abi_alloc_locs(nf64, tail(sa), None)
    ga = xa_cg_f64abi_alloc_locs(ngpr, tail(fa), None)
    slocs = head(sa)
    flocs = head(fa)
    glocs = head(ga)
    ctx0 = tail(ga)
    m0 = xa_cg_f64abi_save_xmms(0, slocs, mod)
    ev = xa_cg_f64abi_in_eval_args(ptypes, args, flocs, glocs, ctx0, m0)
    ctx1 = xa_ctx_restore_car(saved, ev)
    m1 = xa_cg_f64abi_load_xmm_list(flocs, 0, tail(ev))
    m2 = xa_cg_f64abi_load_gpr_list(glocs, 0, m1)
    dest = (flbl + "$f64")
    if al_equal(intail, True):
        lp = xa_cmod_label(".Ltc", m2)
        tlbl = head(lp)
        m3 = xa_emit(tail(lp), jmp(tlbl))
        return cons(xa_f64abi_ctx_add_thunk(ctx1, tlbl, dest), m3)
    else:
        m3 = xa_emit(m2, call(dest))
        __th_1 = (xa_emit(m3, movsd_xx(dstxmm, 0)) if (dstxmm > 0) else m3)
        __th_2 = xa_cg_f64abi_rest_xmms(0, slocs, __th_1)
        return cons(ctx1, __th_2)

# Evaluate multiple changed self-TCO arguments into temporary `rsp`-relative slots inside a `$f64` ABI function.
def xa_cg_f64abi_self_eval_chg(chg, tmplocs, ctx, mod):
    if (chg is None):
        return cons(ctx, mod)
    else:
        it = head(chg)
        arg = nth(0, it)
        pname = nth(1, it)
        tsl = head(tmplocs)
        saved = xa_fnctx_xfcslot(ctx)
        if al_equal(xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)), "f64"):
            rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_xmm(tsl, 0, tail(rr))
            return xa_cg_f64abi_self_eval_chg(tail(chg), tail(tmplocs), ctx1, m1)
        else:
            rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_slot(tsl, 0, tail(rr))
            return xa_cg_f64abi_self_eval_chg(tail(chg), tail(tmplocs), ctx1, m1)

# Copy evaluated self-TCO temporaries into parameter `rsp`-relative slots inside a `$f64` ABI function.
def xa_cg_f64abi_self_copy_chg(chg, tmplocs, ctx, mod):
    if (chg is None):
        return mod
    else:
        it = head(chg)
        pname = nth(1, it)
        loc = nth(2, it)
        tsl = head(tmplocs)
        psl = nth(1, loc)
        m1 = (
            xa_f64abi_emit_store_xmm(psl, 0, xa_f64abi_emit_load_xmm(tsl, 0, mod))
            if al_equal(xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)), "f64")
            else xa_f64abi_emit_store_slot(psl, 0, xa_f64abi_emit_load_slot(tsl, 0, mod))
        )
        return xa_cg_f64abi_self_copy_chg(tail(chg), tail(tmplocs), ctx, m1)

# Compile a self-recursive tail call inside a `$f64` ABI function by updating changed `rsp` slots and jumping to the body label.
def xa_cg_f64abi_self_tco(args, ctx, mod):
    chg = xa_self_collect_changed(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None)
    if (chg is None):
        return cons(ctx, xa_emit(mod, jmp(xa_fnctx_xfcbodylbl(ctx))))
    elif (tail(chg) is None):
        it = head(chg)
        arg = nth(0, it)
        pname = nth(1, it)
        psl = nth(1, nth(2, it))
        saved = xa_fnctx_xfcslot(ctx)
        if al_equal(xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)), "f64"):
            rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_xmm(psl, 0, tail(rr))
            return cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))
        else:
            rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, rr)
            m1 = xa_f64abi_emit_store_slot(psl, 0, tail(rr))
            return cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))
    else:
        nchg = xa_list_len(chg)
        saved = xa_fnctx_xfcslot(ctx)
        ta = xa_cg_f64abi_alloc_locs(nchg, ctx, None)
        tmplocs = head(ta)
        ev = xa_cg_f64abi_self_eval_chg(chg, tmplocs, tail(ta), mod)
        ctx1 = xa_ctx_restore_car(saved, ev)
        m1 = xa_cg_f64abi_self_copy_chg(chg, tmplocs, ctx1, tail(ev))
        return cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))

# Evaluate parallel `let` RHSs into `rsp`-relative slots (unboxed `f64` or tagged GPR) inside a `$f64` ABI function.
def xa_cg_f64abi_bind_let_eval(bnds, outerctx, ctx, mod, acc):
    if (bnds is None):
        return [reverse(acc), ctx, mod]
    else:
        b = head(bnds)
        vn = str(head(b))
        rhs = nth(1, b)
        sp = xa_ctx_alloc_slot(ctx)
        sl = head(sp)
        ctx1 = tail(sp)
        evctx = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), outerctx), xa_fnctx_xfcenv(outerctx)), xa_fnctx_xfcfix(outerctx))
        evctx2 = xa_fnctx_upd(
            evctx,
            _maxslot,
            xa_fnctx_xfcmaxslot(ctx1),
            _boxed,
            None,
            _capt,
            xa_fnctx_xfccapt(ctx1),
            _mut,
            None,
            _leaf,
            None,
            _freeregs,
            None,
            _inlinedepth,
            0
        )
        if al_truthy(xa_f64abi_rt_is_f64_p(rhs, outerctx, mod)):
            rr = xa_cg_f64abi_emit_f64(rhs, 0, None, evctx2, mod)
            ctx2 = xa_f64abi_ctx_merge(ctx1, head(rr))
            m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(rr))
            return xa_cg_f64abi_bind_let_eval(tail(bnds), outerctx, ctx2, m1, cons([vn, [4, sl, 0], "f64", rhs], acc))
        else:
            rr = xa_cg_f64abi_emit_gpr(rhs, evctx2, mod)
            ctx2 = xa_f64abi_ctx_merge(ctx1, head(rr))
            m1 = xa_f64abi_emit_store_slot(sl, 0, tail(rr))
            ty = xa_expr_type(rhs, outerctx, mod)
            return xa_cg_f64abi_bind_let_eval(tail(bnds), outerctx, ctx2, m1, cons([vn, [4, sl, 0], ty, rhs], acc))

# Install parallel `let` bindings and derived BCE facts into a `$f64` ABI body context.
def xa_cg_f64abi_bind_let_apply_loop(pairs, allpairs, origctx, origfix, ctx, mod):
    if (pairs is None):
        return ctx
    else:
        p = head(pairs)
        vn = nth(0, p)
        loc = nth(1, p)
        ty = nth(2, p)
        rhs = nth(3, p)
        nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx))
        nfix0 = cons(cons(vn, ty), xa_fnctx_xfcfix(ctx))
        nfix = (
            nfix0
            if al_truthy(xa_bce_name_in_pairs_p(vn, tail(pairs)))
            else (
                lambda rhsctx:
                    (
                        lambda urhs:
                            (
                                lambda lv:
                                    (
                                        lambda shadp:
                                            xa_bce_add_bnd_chk(vn, loc, rhs, rhsctx, nenv, nfix0, shadp, mod)
                                    )((None if (lv is None) else xa_bce_name_in_pairs_p(lv, allpairs)))
                            )(xa_bce_len_arg(urhs, rhsctx, mod))
                    )((nth(1, tail(rhs)) if al_truthy(xa_uq_wrap_p(rhs)) else rhs))
            )(xa_ctx_with_fix(origctx, origfix))
        )
        nctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix)
        return xa_cg_f64abi_bind_let_apply_loop(tail(pairs), allpairs, origctx, origfix, nctx, mod)

# Entry point binding evaluated parallel `let` slots into a `$f64` ABI body context.
def xa_cg_f64abi_bind_let_apply(pairs, origctx, origfix, ctx, mod):
    return xa_cg_f64abi_bind_let_apply_loop(pairs, pairs, origctx, origfix, ctx, mod)

# Sequentially evaluate and bind `let*` slots (unboxed `f64` or tagged GPR with BCE facts) inside a `$f64` ABI function.
def xa_cg_f64abi_bind_letstar(bnds, ctx, mod):
    if (bnds is None):
        return cons(ctx, mod)
    else:
        b = head(bnds)
        vn = str(head(b))
        rhs = nth(1, b)
        sp = xa_ctx_alloc_slot(ctx)
        sl = head(sp)
        ctx1 = tail(sp)
        loc = [4, sl, 0]
        if al_truthy(xa_f64abi_rt_is_f64_p(rhs, ctx, mod)):
            rr = xa_cg_f64abi_emit_f64(rhs, 0, None, ctx1, mod)
            ctx2 = xa_f64abi_ctx_merge_open(ctx1, head(rr))
            m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(rr))
            nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx2))
            nfix = cons(cons(vn, "f64"), xa_fnctx_xfcfix(ctx2))
            ctx3 = xa_ctx_with_fix(xa_ctx_with_env(ctx2, nenv), nfix)
            return xa_cg_f64abi_bind_letstar(tail(bnds), ctx3, m1)
        else:
            rr = xa_cg_f64abi_emit_gpr(rhs, ctx1, mod)
            ctx2 = xa_f64abi_ctx_merge_open(ctx1, head(rr))
            m1 = xa_f64abi_emit_store_slot(sl, 0, tail(rr))
            ty = xa_expr_type(rhs, ctx, mod)
            nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx2))
            nfix0 = cons(cons(vn, ty), xa_fnctx_xfcfix(ctx2))
            nfix = xa_bce_add_bnd(vn, loc, rhs, ctx, nenv, nfix0, m1)
            ctx3 = xa_ctx_with_fix(xa_ctx_with_env(ctx2, nenv), nfix)
            return xa_cg_f64abi_bind_letstar(tail(bnds), ctx3, m1)

# Compile an expression sequence whose final expression yields an unboxed `f64` in `dstxmm`.
def xa_cg_f64abi_emit_f64_seq(forms, dstxmm, intail, ctx, mod):
    if (forms is None):
        return cons(ctx, mod)
    elif (tail(forms) is None):
        return xa_cg_f64abi_emit_f64(head(forms), dstxmm, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_f64abi_emit_f64_seq(tail(forms), dstxmm, intail, ctx1, tail(r1))

# Compile a `cond` returning an unboxed `f64` inside a `$f64` ABI function.
def xa_cg_f64abi_emit_f64_cond(cls, dstxmm, intail, ctx, mod):
    if (cls is None):
        return cons(ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Lfc", mod)
        ldone = head(lp)
        rr = xa_cg_f64abi_emit_f64_cond_loop(cls, ldone, dstxmm, intail, ctx, tail(lp))
        ctxf = xa_ctx_with_fix(head(rr), savedfix)
        if al_equal(intail, True):
            return cons(ctxf, tail(rr))
        else:
            return cons(ctxf, xa_emit(tail(rr), label(ldone)))

# Emit sequential branches for an unboxed `f64`-returning `cond` with flow-sensitive true/false narrowing.
def xa_cg_f64abi_emit_f64_cond_loop(cls, ldone, dstxmm, intail, ctx, mod):
    cl = head(cls)
    tst = head(cl)
    body = tail(cl)
    if (al_equal(tst, True) and (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)) is None)):
        return xa_cg_f64abi_emit_f64_seq(body, dstxmm, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        np = xa_cmod_label(".Lfn", mod)
        lnxt = head(np)
        rtst = xa_cg_f64abi_branch(tst, None, lnxt, ctx, tail(np))
        ctx1 = xa_ctx_restore_car(saved, rtst)
        ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst))
        rb = xa_cg_f64abi_emit_f64_seq(body, dstxmm, intail, ctx_thn, tail(rtst))
        ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1))
        m1 = (tail(rb) if al_equal(intail, True) else xa_emit(tail(rb), jmp(ldone)))
        m2 = xa_emit(m1, label(lnxt))
        ctx_els = xa_narrow_ctx_for_false(tst, ctx2, m2)
        return xa_cg_f64abi_emit_f64_cond_loop(tail(cls), ldone, dstxmm, intail, ctx_els, m2)

# Emit an unboxed `f64-vec-ref` directly into `dstxmm` inside a `$f64` ABI function with BCE bounds-check elision.
def xa_cg_f64abi_vecref(v, i, dstxmm, ctx, mod):
    inb = xa_bce_inbounds_p(v, i, ctx, mod)
    if (numberp(i) and (i >= 0) and (i <= 268435455)):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(v, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return cons(
            ctx1,
            xa_emit(
                (
                    tail(r1)
                    if al_truthy(inb)
                    else xa_emit(xa_emit(tail(r1), mov_rm(1, 0, 3)), cmp_ri(1, i), jcc("be", "rt_prim_oob"))
                ),
                mov_rm(0, 0, (11 + (i * 8))),
                movq_xr(dstxmm, 0)
            )
        )
    else:
        pr = xa_f64abi_pair_args(v, i, ctx, mod)
        m3 = (
            tail(pr)
            if al_truthy(inb)
            else (
                lambda m1:
                    (
                        lambda lp:
                            (
                                lambda lpos:
                                    xa_emit(
                                        xa_emit(tail(lp), cmp_ri(6, 0)),
                                        jcc("ge", lpos),
                                        add_rr(6, 1),
                                        label(lpos),
                                        cmp_rr(6, 1),
                                        jcc("ae", "rt_prim_oob")
                                    )
                            )(head(lp))
                    )(xa_cmod_label(".Lfvp", m1))
            )(xa_emit(tail(pr), mov_rm(1, 7, 3), shl_ri(1, 3)))
        )
        m4 = xa_emit(m3, lea_rm(2, 7, 11))
        m5 = xa_emit(m4, add_rr(2, 6))
        m6 = xa_emit(m5, mov_rm(0, 2, 0))
        return cons(head(pr), xa_emit(m6, movq_xr(dstxmm, 0)))

# Emit unboxed `f64` compound forms (`if`/`cond`/`let`/`let*`/struct getters/self-TCO/`$f64` calls/SSE2 arithmetic) into `dstxmm`.
def xa_cg_f64abi_emit_f64_op(expr, dstxmm, intail, ctx, mod):
    hn = str(head(expr))
    args = tail(expr)
    argc = xa_list_len(args)
    if al_equal(hn, "if"):
        saved = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        lepair = xa_cmod_label(".Lfe", mod)
        lels = head(lepair)
        rtst = xa_cg_f64abi_branch(head(args), None, lels, ctx, tail(lepair))
        ctx1 = xa_ctx_restore_car(saved, rtst)
        ctx_thn = xa_narrow_ctx_for_test(head(args), ctx1, tail(rtst))
        rthn = xa_cg_f64abi_emit_f64(nth(1, args), dstxmm, intail, ctx_thn, tail(rtst))
        ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), savedfix)
        ctx_els = xa_narrow_ctx_for_false(head(args), ctx2, tail(rthn))
        if al_equal(intail, True):
            m1 = xa_emit(tail(rthn), label(lels))
            rels = xa_cg_f64abi_emit_f64(nth(2, args), dstxmm, True, ctx_els, m1)
            return cons(xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix), tail(rels))
        else:
            ldpair = xa_cmod_label(".Lfd", tail(rthn))
            ldone = head(ldpair)
            m1 = xa_emit(tail(ldpair), jmp(ldone))
            m2 = xa_emit(m1, label(lels))
            rels = xa_cg_f64abi_emit_f64(nth(2, args), dstxmm, None, ctx_els, m2)
            ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix)
            return cons(ctx3, xa_emit(tail(rels), label(ldone)))
    elif al_equal(hn, "progn"):
        return xa_cg_f64abi_emit_f64_seq(args, dstxmm, intail, ctx, mod)
    elif al_equal(hn, "cond"):
        return xa_cg_f64abi_emit_f64_cond(args, dstxmm, intail, ctx, mod)
    elif al_equal(hn, "let"):
        savedenv = xa_fnctx_xfcenv(ctx)
        savedslot = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        ev = xa_cg_f64abi_bind_let_eval(head(args), ctx, ctx, mod, None)
        ctx1 = xa_cg_f64abi_bind_let_apply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev))
        rb = xa_cg_f64abi_emit_f64_seq(tail(args), dstxmm, intail, ctx1, nth(2, ev))
        ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix)
        return cons(ctxf, tail(rb))
    elif al_equal(hn, "let*"):
        savedenv = xa_fnctx_xfcenv(ctx)
        savedslot = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        bd = xa_cg_f64abi_bind_letstar(head(args), ctx, mod)
        rb = xa_cg_f64abi_emit_f64_seq(tail(args), dstxmm, intail, head(bd), tail(bd))
        ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix)
        return cons(ctxf, tail(rb))
    elif ((xa_unshadowed_builtin_p(hn, ctx, mod) is None) and
        al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod)))):
        acc_ci = xa_f64_struct_acc_idx(hn, args, ctx, mod)
        if pairp(acc_ci):
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), movsd_xm(dstxmm, 0, (11 + ((tail(acc_ci) - 1) * 8))))
            return cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
        elif (al_equal(intail, True) and al_equal(hn, xa_fnctx_xfcfn(ctx))):
            return xa_cg_f64abi_self_tco(args, ctx, mod)
        else:
            cr = xa_cg_f64abi_call_other(hn, args, dstxmm, intail, ctx, mod)
            return cons(head(cr), tail(cr))
    elif al_equal(hn, "__xa_raw_f64_ref"):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), movsd_xm(dstxmm, 0, (11 + ((nth(1, args) - 1) * 8))))
        return cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
    elif (al_equal(hn, "f64-vec-ref") or al_equal(hn, "at")):
        vr = xa_cg_f64abi_vecref(head(args), nth(1, args), dstxmm, ctx, mod)
        return cons(head(vr), xa_f64abi_finish_ret(intail, head(vr), tail(vr)))
    elif al_equal(hn, "f64"):
        a0 = head(args)
        if al_truthy(xa_f64abi_rt_is_f64_p(a0, ctx, mod)):
            return xa_cg_f64abi_emit_f64(a0, dstxmm, intail, ctx, mod)
        elif (numberp(a0) and al_truthy(xa_fixnum_fits(a0))):
            m1 = xa_emit(mod, mov_ri(0, a0), cvtsi2sd_xr(dstxmm, 0))
            return cons(ctx, xa_f64abi_finish_ret(intail, ctx, m1))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64abi_emit_gpr(a0, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            return cons(
                ctx1,
                xa_emit(xa_emit(tail(r1), sar_ri(0, 3)), cvtsi2sd_xr(dstxmm, 0), xa_f64abi_finish_ret(intail, ctx1))
            )
    elif al_equal(hn, "f64sqrt"):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_f64(head(args), dstxmm, None, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), sqrtsd_xx(dstxmm, dstxmm))
        return cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
    elif ((argc >= 3) and (al_equal(hn, "+") or al_equal(hn, "*"))):
        return xa_cg_f64abi_emit_f64(xa_f64_left_fold((sym("f64+") if al_equal(hn, "+") else sym("f64*")), head(args), tail(args)), dstxmm, intail, ctx, mod)
    else:
        sseop = (86 if (al_equal(hn, "f64+") or al_equal(hn, "+")) else (87 if (al_equal(hn, "f64-") or al_equal(hn, "-")) else (88 if (al_equal(hn, "f64*") or al_equal(hn, "*")) else 89)))
        lhs = head(args)
        rhs = nth(1, args)
        saved = xa_fnctx_xfcslot(ctx)
        if ((dstxmm >= 7) or al_truthy(xa_f64abi_has_call_loop([rhs], ctx, mod))):
            sa = xa_cg_f64abi_alloc_locs(dstxmm, ctx, None)
            slocs = head(sa)
            sp = xa_ctx_alloc_slot(tail(sa))
            tmp = head(sp)
            m0 = xa_cg_f64abi_save_xmms(0, slocs, mod)
            r1 = xa_cg_f64abi_emit_f64(lhs, 0, None, tail(sp), m0)
            ctx1 = xa_ctx_restore_car(xa_fnctx_xfcslot(tail(sp)), r1)
            m1 = xa_f64abi_emit_store_xmm(tmp, 0, tail(r1))
            r2 = xa_cg_f64abi_emit_f64(rhs, 0, None, ctx1, m1)
            ctx2 = xa_ctx_restore_car(saved, r2)
            m2 = xa_emit(tail(r2), movsd_xx(1, 0))
            m3 = xa_f64abi_emit_load_xmm(tmp, 0, m2)
            m4 = xa_cmod_emit([sseop, 0, 1], m3)
            __th_1 = (m4 if al_equal(dstxmm, 0) else xa_emit(m4, movsd_xx(dstxmm, 0)))
            __th_2 = xa_cg_f64abi_rest_xmms(0, slocs, __th_1)
            __th_3 = xa_f64abi_finish_ret(intail, ctx2, __th_2)
            return cons(ctx2, __th_3)
        else:
            r1 = xa_cg_f64abi_emit_f64(lhs, dstxmm, None, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            r2 = xa_cg_f64abi_emit_f64(rhs, (dstxmm + 1), None, ctx1, tail(r1))
            ctx2 = xa_ctx_restore_car(saved, r2)
            m1 = xa_cmod_emit([sseop, dstxmm, (dstxmm + 1)], tail(r2))
            return cons(ctx2, xa_f64abi_finish_ret(intail, ctx2, m1))

# Entry point compiling an unboxed `f64` expression into `dstxmm` inside a `$f64` ABI function.
def xa_cg_f64abi_emit_f64(expr, dstxmm, intail, ctx, mod):
    if symbolp(expr):
        loc = xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx))
        m1 = xa_f64abi_emit_load_xmm(nth(1, loc), dstxmm, mod)
        return cons(ctx, xa_f64abi_finish_ret(intail, ctx, m1))
    else:
        return xa_cg_f64abi_emit_f64_op(expr, dstxmm, intail, ctx, mod)

# Short-circuit `(and ...)` in branch context inside a `$f64` ABI function.
def xa_cg_f64abi_branch_and(args, wt, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, (xa_emit(mod, jmp(lbl)) if al_truthy(wt) else mod))
    elif (tail(args) is None):
        return xa_cg_f64abi_branch(head(args), wt, lbl, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        if (wt is None):
            r1 = xa_cg_f64abi_branch_and_false(args, lbl, ctx, mod)
            return cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        else:
            lp = xa_cmod_label(".Lfs", mod)
            lskip = head(lp)
            r1 = xa_cg_f64abi_branch_and_true(args, lbl, lskip, ctx, tail(lp))
            return cons(xa_ctx_with_fix(head(r1), savedfix), xa_emit(tail(r1), label(lskip)))

# Emit jump-on-false short-circuit tests for `(and ...)` inside a `$f64` ABI function.
def xa_cg_f64abi_branch_and_false(args, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_branch(head(args), None, lbl, ctx, mod)
        ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_f64abi_branch_and_false(tail(args), lbl, ctx1, tail(r1))

# Emit jump-on-true short-circuit tests for `(and ...)` inside a `$f64` ABI function.
def xa_cg_f64abi_branch_and_true(args, lbl, lskip, ctx, mod):
    if (tail(args) is None):
        return xa_cg_f64abi_branch(head(args), True, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_branch(head(args), None, lskip, ctx, mod)
        ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_f64abi_branch_and_true(tail(args), lbl, lskip, ctx1, tail(r1))

# Short-circuit `(or ...)` in branch context inside a `$f64` ABI function.
def xa_cg_f64abi_branch_or(args, wt, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, (mod if al_truthy(wt) else xa_emit(mod, jmp(lbl))))
    elif (tail(args) is None):
        return xa_cg_f64abi_branch(head(args), wt, lbl, ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        if al_truthy(wt):
            r1 = xa_cg_f64abi_branch_or_true(args, lbl, ctx, mod)
            return cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        else:
            lp = xa_cmod_label(".Lfs", mod)
            lskip = head(lp)
            r1 = xa_cg_f64abi_branch_or_false(args, lbl, lskip, ctx, tail(lp))
            return cons(xa_ctx_with_fix(head(r1), savedfix), xa_emit(tail(r1), label(lskip)))

# Emit jump-on-true short-circuit tests for `(or ...)` inside a `$f64` ABI function.
def xa_cg_f64abi_branch_or_true(args, lbl, ctx, mod):
    if (args is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_branch(head(args), True, lbl, ctx, mod)
        ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_f64abi_branch_or_true(tail(args), lbl, ctx1, tail(r1))

# Emit jump-on-false short-circuit tests for `(or ...)` inside a `$f64` ABI function.
def xa_cg_f64abi_branch_or_false(args, lbl, lskip, ctx, mod):
    if (tail(args) is None):
        return xa_cg_f64abi_branch(head(args), None, lbl, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_branch(head(args), True, lskip, ctx, mod)
        ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1))
        return xa_cg_f64abi_branch_or_false(tail(args), lbl, lskip, ctx1, tail(r1))

# Emit unboxed `ucomisd` comparison branches (preserving NaN semantics) inside a `$f64` ABI function.
def xa_cg_f64abi_branch_f64cmp(hn, e1, e2, wt, lbl, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    r1 = xa_cg_f64abi_emit_f64(e1, 0, None, ctx, mod)
    ctx1 = xa_ctx_restore_car(saved, r1)
    sp = xa_ctx_alloc_slot(ctx1)
    sl = head(sp)
    m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(r1))
    r2 = xa_cg_f64abi_emit_f64(e2, 0, None, tail(sp), m1)
    ctx2 = xa_ctx_restore_car(saved, r2)
    m2 = xa_emit(tail(r2), movsd_xx(1, 0))
    m3 = xa_f64abi_emit_load_xmm(sl, 0, m2)
    if (al_equal(hn, "f64<") or al_equal(hn, "<")):
        if al_truthy(wt):
            return cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("a", lbl)))
        else:
            return cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("be", lbl)))
    elif (al_equal(hn, "f64<=") or al_equal(hn, "<=")):
        if al_truthy(wt):
            return cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("ae", lbl)))
        else:
            return cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("b", lbl)))
    elif (al_equal(hn, "f64>") or al_equal(hn, ">")):
        if al_truthy(wt):
            return cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("a", lbl)))
        else:
            return cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("be", lbl)))
    elif (al_equal(hn, "f64>=") or al_equal(hn, ">=")):
        if al_truthy(wt):
            return cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("ae", lbl)))
        else:
            return cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("b", lbl)))
    elif al_truthy(wt):
        lp = xa_cmod_label(".Lfbf", m3)
        lfail = head(lp)
        return cons(
            ctx2,
            xa_emit(xa_emit(tail(lp), ucomisd_xx(0, 1)), jcc("b", lfail), jcc("e", lbl), label(lfail))
        )
    else:
        return cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("b", lbl), jcc("ne", lbl)))

# Fused conditional-branch codegen inside a `$f64` ABI function handling `and`/`or`/`not`, `f64` and fixnum comparisons, and GPR tests.
def xa_cg_f64abi_branch(expr, wt, lbl, ctx, mod):
    if (expr is None):
        return cons(ctx, (mod if al_truthy(wt) else xa_emit(mod, jmp(lbl))))
    elif (numberp(expr) or al_eq(expr, True)):
        return cons(ctx, (xa_emit(mod, jmp(lbl)) if al_truthy(wt) else mod))
    elif (symbolp(expr) and (xa_lex_lookup(str(expr), xa_fnctx_xfcenv(ctx)) is None)):
        is_t = al_equal(str(expr), "t")
        return cons(ctx, (xa_emit(mod, jmp(lbl)) if al_equal(is_t, wt) else mod))
    elif (pairp(expr) and symbolp(head(expr))):
        hn = str(head(expr))
        args = tail(expr)
        argc = xa_list_len(args)
        if al_equal(hn, "and"):
            return xa_cg_f64abi_branch_and(args, wt, lbl, ctx, mod)
        elif al_equal(hn, "or"):
            return xa_cg_f64abi_branch_or(args, wt, lbl, ctx, mod)
        elif (al_equal(argc, 1) and (al_equal(hn, "not") or al_equal(hn, "null"))):
            return xa_cg_f64abi_branch(head(args), al_bool((wt is None)), lbl, ctx, mod)
        elif (al_equal(argc, 2) and
            (al_equal(hn, "f64<") or
                al_equal(hn, "f64<=") or
                al_equal(hn, "f64>") or
                al_equal(hn, "f64>=") or
                al_equal(hn, "f64=") or
                ((al_equal(hn, "<") or al_equal(hn, ">") or al_equal(hn, "=")) and
                    al_truthy(xa_f64abi_rt_is_f64_p(head(args), ctx, mod)) and
                    al_truthy(xa_f64abi_rt_is_f64_p(nth(1, args), ctx, mod))))):
            return xa_cg_f64abi_branch_f64cmp(hn, head(args), nth(1, args), wt, lbl, ctx, mod)
        elif (al_equal(argc, 2) and
            (al_equal(hn, "fx<") or
                al_equal(hn, "<") or
                al_equal(hn, "fx<=") or
                al_equal(hn, "<=") or
                al_equal(hn, "fx>") or
                al_equal(hn, ">") or
                al_equal(hn, "fx>=") or
                al_equal(hn, ">=") or
                al_equal(hn, "fx=") or
                al_equal(hn, "="))):
            cc = ("l" if (al_equal(hn, "fx<") or al_equal(hn, "<")) else ("le" if (al_equal(hn, "fx<=") or al_equal(hn, "<=")) else ("g" if (al_equal(hn, "fx>") or al_equal(hn, ">")) else ("ge" if (al_equal(hn, "fx>=") or al_equal(hn, ">=")) else "e"))))
            jcc = xa_pick_cc(cc, wt)
            e1 = head(args)
            e2 = nth(1, args)
            if (al_truthy(xa_small_fix_imm_p(e2)) and al_truthy(xa_expr_fixnum_p(e1, ctx, mod))):
                saved = xa_fnctx_xfcslot(ctx)
                r1 = xa_cg_f64abi_emit_gpr(e1, ctx, mod)
                ctx1 = xa_ctx_restore_car(saved, r1)
                m1 = xa_emit(tail(r1), cmp_ri(0, (e2 * 8)))
                return cons(ctx1, xa_emit(m1, jcc(jcc, lbl)))
            else:
                isf1 = xa_expr_fixnum_p(e1, ctx, mod)
                isf2 = xa_expr_fixnum_p(e2, ctx, mod)
                pr = xa_f64abi_pair_args(e1, e2, ctx, mod)
                m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
                m1 = xa_emit(m0, cmp_rr(7, 6))
                return cons(head(pr), xa_emit(m1, jcc(jcc, lbl)))
        else:
            saved = xa_fnctx_xfcslot(ctx)
            r1 = xa_cg_f64abi_emit_gpr(expr, ctx, mod)
            ctx1 = xa_ctx_restore_car(saved, r1)
            m1 = xa_emit(tail(r1), cmp_ri(0, 7))
            return cons(ctx1, xa_emit(m1, jcc(xa_pick_cc("ne", wt), lbl)))
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(expr, ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), cmp_ri(0, 7))
        return cons(ctx1, xa_emit(m1, jcc(xa_pick_cc("ne", wt), lbl)))

# Compile an expression sequence yielding a tagged GPR value in rax inside a `$f64` ABI function.
def xa_cg_f64abi_emit_gpr_seq(forms, ctx, mod):
    if (forms is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    elif (tail(forms) is None):
        return xa_cg_f64abi_emit_gpr(head(forms), ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_f64abi_emit_gpr_seq(tail(forms), ctx1, tail(r1))

# Compile value-producing short-circuiting `and`/`or` yielding a tagged GPR value inside a `$f64` ABI function.
def xa_cg_f64abi_emit_andor(isand, args, ctx, mod):
    if (args is None):
        return cons(
            ctx,
            (xa_emit(mod, mov_rrip(0, "rt_val_t")) if al_truthy(isand) else xa_emit(mod, mov_ri(0, 7)))
        )
    elif (tail(args) is None):
        return xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Lfao", mod)
        ldone = head(lp)
        rr = xa_cg_f64abi_emit_andor_loop(isand, args, ldone, ctx, tail(lp))
        ctxf = xa_ctx_with_fix(head(rr), savedfix)
        return cons(ctxf, xa_emit(tail(rr), label(ldone)))

# Emit short-circuit steps with true/false flow narrowing for GPR `and`/`or` inside a `$f64` ABI function.
def xa_cg_f64abi_emit_andor_loop(isand, args, ldone, ctx, mod):
    if (tail(args) is None):
        return xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m1 = xa_emit(tail(r1), cmp_ri(0, 7))
        m2 = xa_emit(m1, jcc(("e" if al_truthy(isand) else "ne"), ldone))
        ctx2 = (
            xa_narrow_ctx_for_test(head(args), ctx1, m2)
            if al_truthy(isand)
            else xa_narrow_ctx_for_false(head(args), ctx1, m2)
        )
        return xa_cg_f64abi_emit_andor_loop(isand, tail(args), ldone, ctx2, m2)

# Compile a tagged GPR-returning `cond` inside a `$f64` ABI function.
def xa_cg_f64abi_emit_gpr_cond(cls, ctx, mod):
    if (cls is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    else:
        savedfix = xa_fnctx_xfcfix(ctx)
        lp = xa_cmod_label(".Lfcg", mod)
        ldone = head(lp)
        rr = xa_cg_f64abi_emit_gpr_cond_loop(cls, ldone, ctx, tail(lp))
        return cons(xa_ctx_with_fix(head(rr), savedfix), xa_emit(tail(rr), label(ldone)))

# Emit clauses of a GPR-returning `cond` with branch fusion and flow narrowing inside a `$f64` ABI function.
def xa_cg_f64abi_emit_gpr_cond_loop(cls, ldone, ctx, mod):
    if (cls is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    else:
        cl = head(cls)
        tst = head(cl)
        body = tail(cl)
        if (al_equal(tst, True) and (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)) is None)):
            return xa_cg_f64abi_emit_gpr_seq(body, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            np = xa_cmod_label(".Lfcn", mod)
            lnxt = head(np)
            rtst = xa_cg_f64abi_branch(tst, None, lnxt, ctx, tail(np))
            ctx1 = xa_ctx_restore_car(saved, rtst)
            ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst))
            rb = xa_cg_f64abi_emit_gpr_seq(body, ctx_thn, tail(rtst))
            ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1))
            m1 = xa_emit(tail(rb), jmp(ldone))
            m2 = xa_emit(m1, label(lnxt))
            ctx_els = xa_narrow_ctx_for_false(tst, ctx2, m2)
            return xa_cg_f64abi_emit_gpr_cond_loop(tail(cls), ldone, ctx_els, m2)

# Emit inline `u8-vec-ref`/`i32-vec-ref`/`vec-ref` inside a `$f64` ABI function using `rsp`-relative spills and BCE.
def xa_cg_f64abi_gpr_pvecref(ty, sub, isbytes, isi32, slowlbl, args, ctx, mod):
    vexpr = head(args)
    iexpr = nth(1, args)
    ispv = al_equal(xa_expr_type(vexpr, ctx, mod), ty)
    ifix = xa_expr_fixnum_p(iexpr, ctx, mod)
    inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod)
    pr = xa_f64abi_pair_args(vexpr, iexpr, ctx, mod)
    ctx1 = head(pr)
    if (al_truthy(ispv) and al_truthy(ifix) and al_truthy(inb)):
        if al_truthy(isbytes):
            return cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), mov_rr(1, 6)),
                    sar_ri(1, 3),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                    shl_ri(0, 3)
                )
            )
        else:
            return cons(ctx1, xa_emit(xa_emit(tail(pr), lea_rm(2, 7, 11)), add_rr(2, 6), mov_rm(0, 2, 0)))
    else:
        lp1 = xa_cmod_label(".Ls", tail(pr))
        lslow = head(lp1)
        lp2 = xa_cmod_label(".Ld", tail(lp1))
        ldone = head(lp2)
        m7 = xa_cg_pvec_tag5_chk(ispv, sub, 7, lslow, tail(lp2))
        m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7)
        if al_truthy(isbytes):
            m9 = xa_emit(m8, mov_rr(1, 6))
            m10 = xa_emit(m9, sar_ri(1, 3))
            return cons(
                ctx1,
                xa_emit(
                    (m10 if al_truthy(inb) else xa_emit(m10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", lslow))),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit([(120 if al_truthy(isi32) else 40), 0, 2, 1]),
                    shl_ri(0, 3),
                    label(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([9, slowlbl]),
                    xa_cmod_emit_cold([7, ldone])
                )
            )
        else:
            return cons(
                ctx1,
                xa_emit(
                    (
                        m8
                        if al_truthy(inb)
                        else xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    ),
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    label(ldone),
                    xa_cmod_emit_cold([0, lslow]),
                    xa_cmod_emit_cold([9, slowlbl]),
                    xa_cmod_emit_cold([7, ldone])
                )
            )

# Dispatch compound GPR-valued expressions (`if`/`cond`/`let`/`let*`/`and`/`or`/`$f64` calls/builtins) inside a `$f64` ABI function.
def xa_cg_f64abi_emit_gpr_form(expr, ctx, mod):
    hn = str(head(expr))
    args = tail(expr)
    argc = xa_list_len(args)
    if al_equal(hn, "quote"):
        return cons(ctx, xa_cg_quote_into(head(args), 0, mod))
    elif al_equal(hn, "progn"):
        return xa_cg_f64abi_emit_gpr_seq(args, ctx, mod)
    elif al_equal(hn, "and"):
        return xa_cg_f64abi_emit_andor(True, args, ctx, mod)
    elif al_equal(hn, "or"):
        return xa_cg_f64abi_emit_andor(None, args, ctx, mod)
    elif al_equal(hn, "cond"):
        return xa_cg_f64abi_emit_gpr_cond(args, ctx, mod)
    elif al_equal(hn, "if"):
        saved = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        lepair = xa_cmod_label(".Lfge", mod)
        lels = head(lepair)
        rtst = xa_cg_f64abi_branch(head(args), None, lels, ctx, tail(lepair))
        ctx1 = xa_ctx_restore_car(saved, rtst)
        ctx_thn = xa_narrow_ctx_for_test(head(args), ctx1, tail(rtst))
        rthn = xa_cg_f64abi_emit_gpr(nth(1, args), ctx_thn, tail(rtst))
        ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), savedfix)
        ldpair = xa_cmod_label(".Lfgd", tail(rthn))
        ldone = head(ldpair)
        m1 = xa_emit(tail(ldpair), jmp(ldone))
        m2 = xa_emit(m1, label(lels))
        ctx_els = xa_narrow_ctx_for_false(head(args), ctx2, m2)
        rels = (
            xa_cg_f64abi_emit_gpr(nth(2, args), ctx_els, m2)
            if al_equal(argc, 3)
            else cons(ctx_els, xa_emit(m2, mov_ri(0, 7)))
        )
        ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix)
        return cons(ctx3, xa_emit(tail(rels), label(ldone)))
    elif al_equal(hn, "let"):
        savedenv = xa_fnctx_xfcenv(ctx)
        savedslot = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        ev = xa_cg_f64abi_bind_let_eval(head(args), ctx, ctx, mod, None)
        ctx1 = xa_cg_f64abi_bind_let_apply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev))
        rb = xa_cg_f64abi_emit_gpr_seq(tail(args), ctx1, nth(2, ev))
        ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix)
        return cons(ctxf, tail(rb))
    elif al_equal(hn, "let*"):
        savedenv = xa_fnctx_xfcenv(ctx)
        savedslot = xa_fnctx_xfcslot(ctx)
        savedfix = xa_fnctx_xfcfix(ctx)
        bd = xa_cg_f64abi_bind_letstar(head(args), ctx, mod)
        rb = xa_cg_f64abi_emit_gpr_seq(tail(args), head(bd), tail(bd))
        ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix)
        return cons(ctxf, tail(rb))
    elif ((xa_unshadowed_builtin_p(hn, ctx, mod) is None) and al_truthy(xa_o2_fn_f64abi_p(hn, mod))):
        return xa_cg_f64abi_call_other(hn, args, 0, None, ctx, mod)
    else:
        return xa_cg_f64abi_emit_gpr_bi(hn, args, argc, ctx, mod)

# Entry point compiling a tagged GPR expression into rax inside a `$f64` ABI function.
def xa_cg_f64abi_emit_gpr(expr, ctx, mod):
    if (symbolp(expr) and al_equal(xa_lex_lookup(str(expr), xa_fnctx_xfcfix(ctx)), "f64")):
        return cons(ctx, mod)
    elif ((expr is None) or numberp(expr) or symbolp(expr) or al_eq(expr, True)):
        return cons(ctx, xa_emit_atom_into(expr, 0, ctx, mod))
    elif (pairp(expr) is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    else:
        return xa_cg_f64abi_emit_gpr_form(expr, ctx, mod)

# Whitelist pure 1-3 argument builtins callable via `xa-f64abi-fixed*` inside a `$f64` ABI function.
def xa_f64abi_safe_fixed_bi_p(hn, argc):
    if al_equal(argc, 1):
        return (
            al_equal(hn, "car") or
            (
                al_equal(hn, "cdr") or
                (
                    al_equal(hn, "pairp") or
                    (
                        al_equal(hn, "symbolp") or
                        (
                            al_equal(hn, "stringp") or
                            (
                                al_equal(hn, "numberp") or
                                (
                                    al_equal(hn, "vecp") or
                                    (
                                        al_equal(hn, "mapp") or
                                        (
                                            al_equal(hn, "slicep") or
                                            (
                                                al_equal(hn, "f64p") or
                                                (
                                                    al_equal(hn, "i64-vecp") or
                                                    (
                                                        al_equal(hn, "f64-vecp") or
                                                        (
                                                            al_equal(hn, "f32-vecp") or
                                                            (
                                                                al_equal(hn, "i32-vecp") or
                                                                (
                                                                    al_equal(hn, "u8-vecp") or
                                                                    (
                                                                        al_equal(hn, "string-length") or
                                                                        (
                                                                            al_equal(hn, "vec-len") or
                                                                            (
                                                                                al_equal(hn, "f64-vec-len") or
                                                                                (
                                                                                    al_equal(hn, "i64-vec-len") or
                                                                                    (
                                                                                        al_equal(hn, "f32-vec-len") or
                                                                                        (
                                                                                            al_equal(hn, "i32-vec-len") or
                                                                                            (
                                                                                                al_equal(hn, "u8-vec-len") or
                                                                                                (
                                                                                                    al_equal(hn, "u8-vec-sum") or
                                                                                                    (al_equal(hn, "slice-len") or (al_equal(hn, "len") or al_equal(hn, "length")))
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
                    )
                )
            )
        )
    elif al_equal(argc, 2):
        return (
            al_equal(hn, "fx/") or
            (al_equal(hn, "fxmod") or (al_equal(hn, "char-code-at") or al_equal(hn, "byte")))
        )
    else:
        return (al_equal(argc, 3) and al_equal(hn, "u8-vec-find"))

# Compile inline fixnum ops, boolean/eq ops, packed-vec refs, and whitelisted runtime builtins in `$f64` ABI GPR mode.
def xa_cg_f64abi_emit_gpr_bi(hn, args, argc, ctx, mod):
    if (al_equal(argc, 1) and al_equal(hn, "fx-")):
        isf = xa_expr_fixnum_p(head(args), ctx, mod)
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m0 = xa_cg_chk_fix_reg(0, isf, tail(r1))
        return cons(ctx1, xa_emit(m0, neg_r(0)))
    elif (al_equal(argc, 2) and
        (al_equal(hn, "fx+") or
            al_equal(hn, "fx-") or
            al_equal(hn, "fxand") or
            al_equal(hn, "fxor") or
            al_equal(hn, "fxxor"))):
        op = (23 if al_equal(hn, "fx+") else (24 if al_equal(hn, "fx-") else (26 if al_equal(hn, "fxand") else (25 if al_equal(hn, "fxor") else 27))))
        isf1 = xa_expr_fixnum_p(head(args), ctx, mod)
        isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod)
        pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(0, 7))
        return cons(head(pr), xa_cmod_emit([op, 0, 6], m1))
    elif (al_equal(argc, 2) and al_equal(hn, "fx*")):
        isf1 = xa_expr_fixnum_p(head(args), ctx, mod)
        isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod)
        pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(0, 7))
        m2 = xa_emit(m1, sar_ri(0, 3))
        return cons(head(pr), xa_emit(m2, imul_rr(0, 6)))
    elif (al_equal(argc, 2) and al_equal(hn, "fxshl")):
        isf1 = xa_expr_fixnum_p(head(args), ctx, mod)
        isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod)
        pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(1, 6))
        m2 = xa_emit(m1, sar_ri(1, 3))
        m3 = xa_emit(m2, mov_rr(0, 7))
        return cons(head(pr), xa_emit(m3, shl_rcl(0)))
    elif (al_equal(argc, 2) and al_equal(hn, "fxshr")):
        isf1 = xa_expr_fixnum_p(head(args), ctx, mod)
        isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod)
        pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod)
        m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr))
        m1 = xa_emit(m0, mov_rr(1, 6))
        m2 = xa_emit(m1, sar_ri(1, 3))
        m3 = xa_emit(m2, mov_rr(0, 7))
        m4 = xa_emit(m3, sar_ri(0, 3))
        m5 = xa_emit(m4, sar_rcl(0))
        return cons(head(pr), xa_emit(m5, shl_ri(0, 3)))
    elif (al_equal(argc, 1) and (al_equal(hn, "not") or al_equal(hn, "null"))):
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        m0 = xa_emit(tail(r1), cmp_ri(0, 7))
        return cons(ctx1, xa_emit_bool_cmov("e", m0))
    elif (al_equal(argc, 2) and al_equal(hn, "eq")):
        pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod)
        m1 = xa_emit(tail(pr), cmp_rr(7, 6))
        return cons(head(pr), xa_emit_bool_cmov("e", m1))
    elif (al_equal(argc, 2) and al_equal(hn, "u8-vec-ref")):
        return xa_cg_f64abi_gpr_pvecref("u8-vec", 248, True, None, "rt_b_u8_vec_ref", args, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hn, "i32-vec-ref")):
        return xa_cg_f64abi_gpr_pvecref("i32-vec", 184, True, True, "rt_b_i32_vec_ref", args, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hn, "vec-ref")):
        return xa_cg_f64abi_gpr_pvecref("vec", 104, None, None, "rt_b_vec_ref", args, ctx, mod)
    elif (al_equal(argc, 2) and al_equal(hn, "at")):
        at = xa_expr_type(head(args), ctx, mod)
        if al_equal(at, "u8-vec"):
            return xa_cg_f64abi_gpr_pvecref("u8-vec", 248, True, None, "rt_b_u8_vec_ref", args, ctx, mod)
        elif al_equal(at, "i32-vec"):
            return xa_cg_f64abi_gpr_pvecref("i32-vec", 184, True, True, "rt_b_i32_vec_ref", args, ctx, mod)
        elif al_equal(at, "vec"):
            return xa_cg_f64abi_gpr_pvecref("vec", 104, None, None, "rt_b_vec_ref", args, ctx, mod)
        else:
            return xa_f64abi_fixed2("rt_b_at", head(args), nth(1, args), ctx, mod)
    elif ((al_equal(argc, 2) and
            (al_equal(hn, "f64<") or
                al_equal(hn, "f64<=") or
                al_equal(hn, "f64>") or
                al_equal(hn, "f64>=") or
                al_equal(hn, "f64="))) or
        (al_equal(argc, 2) and
            (al_equal(hn, "fx<") or
                al_equal(hn, "fx<=") or
                al_equal(hn, "fx>") or
                al_equal(hn, "fx>=") or
                al_equal(hn, "fx=") or
                al_equal(hn, "<") or
                al_equal(hn, "<=") or
                al_equal(hn, ">") or
                al_equal(hn, ">=") or
                al_equal(hn, "=")))):
        lp1 = xa_cmod_label(".Lbt", mod)
        ltrue = head(lp1)
        lp2 = xa_cmod_label(".Lbd", tail(lp1))
        ldone = head(lp2)
        rb = xa_cg_f64abi_branch(cons(string_to_symbol(hn), args), True, ltrue, ctx, tail(lp2))
        m1 = xa_emit(tail(rb), mov_ri(0, 7))
        m2 = xa_emit(m1, jmp(ldone))
        m3 = xa_emit(m2, label(ltrue))
        m4 = xa_emit(m3, mov_rrip(0, "rt_val_t"))
        return cons(head(rb), xa_emit(m4, label(ldone)))
    elif (xa_f64abi_safe_fixed_bi_p(hn, argc) is None):
        raise RuntimeError(("f64abi: forbidden runtime call in $f64 body: " + hn))
    else:
        binfo = xa_builtin_info(hn)
        flbl = nth(1, binfo)
        if al_equal(argc, 1):
            return xa_f64abi_fixed1(flbl, head(args), ctx, mod)
        elif al_equal(argc, 2):
            return xa_f64abi_fixed2(flbl, head(args), nth(1, args), ctx, mod)
        else:
            return xa_f64abi_fixed3(flbl, head(args), nth(1, args), nth(2, args), ctx, mod)

# Compile a top-level `$f64` ABI function body sequence, emitting intermediate forms for GPR effects and the final form into `xmm0`.
def xa_cg_f64abi_seq(forms, intail, ctx, mod):
    if (forms is None):
        return cons(ctx, mod)
    elif (tail(forms) is None):
        return xa_cg_f64abi_emit_f64(head(forms), 0, intail, ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod)
        ctx1 = xa_ctx_restore_car(saved, r1)
        return xa_cg_f64abi_seq(tail(forms), intail, ctx1, tail(r1))

# Top-level driver compiling an unboxed `$f64` ABI function body and returning its final context, tail thunks, and updated module.
def xa_cg_f64abi_fn(body, retlbl, ctx0, mod):
    ctxin = xa_fnctx_upd(
        ctx0,
        _boxed,
        None,
        _capt,
        [retlbl],
        _mut,
        None,
        _leaf,
        None,
        _freeregs,
        None,
        _inlinedepth,
        0
    )
    res = xa_cg_f64abi_seq(body, True, ctxin, mod)
    ctxf = head(res)
    return [ctxf, xa_f64abi_ctx_thunks(ctxf), tail(res)]

