// [Alien pure view (rust) | 824 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of integer hardware register indices for expression codegen.
pub type XaCompExprRegList = Vec<i64>;

/// List of strings used for expression codegen labels and identifiers.
pub type XaCompExprStrList = Vec<String>;

/// Generic list of `(a . b)` pairs for expression codegen binding tables.
pub type XaCompExprPairList<A, B> = Vec<(A, B)>;

/// Discovered pure macro (via alien-fmt --discover-macros)
/// Convenience macro that rewinds the slot cursor on the context returned in the car of a codegen result pair.
// macro
pub fn xa_ctx_restore_car(saved: Val, res: Val) -> Val {
    vec![sym("xa-ctx-restore-slot"), saved, vec![sym("car"), res]]
}

/// Append a single encoded IR instruction into the current compilation module's code buffer.
pub fn xa_emit_seq(mod_: Val, ins: Val) -> Val {
    xa_cmod_emit(ins, mod_)
}

/// Emit RDTSC function-exit cycle accounting before a non-leaf return when profiling instrumentation is enabled.
pub fn xa_emit_prof_exit_in(ctx: Val, mod_: Val) -> Val {
    if xa_cmod_xcmprof(mod_).is_none() {
        mod_
    } else {
        let fn_ = xa_fnctx_xfcfn(ctx);
        if (fn_.len() == 0) {
            mod_
        } else {
            let frec = xa_sb_get_val(fn_, xa_cmod_xcmfuns(mod_));
            if frec.is_none() {
                mod_
            } else {
                let fid = head(frec);
                let tlbl = xa_cat3("xpc_", fid.to_string(), "_t");
                xa_emit(
                    mod_,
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
            }
        }
    }
}

/// Zero the thread-local multi-value frame marker (gs:[224]) when a single-value expression sits in mv-let tail mode.
pub fn xa_clear_mv_if2(intail: Val, mod_: Val) -> Val {
    if (!(intail == 2)) {
        mod_
    } else {
        let m1 = xa_emit(mod_, mov_ri(11, 0));
        xa_emit(m1, mov_gsr(224, 11))
    }
}

/// Emit a runtime type guard check against a register, bypassing untyped or boolean annotations.
pub fn xa_cg_emit_type_guard(pt: Val, reg: Val, scr: Val, scr2: Val, allowbig: Val, mod_: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        mod_
    } else {
        let lp = xa_cmod_label(".Ltg", mod_);
        let lok = head(lp);
        let mod1 = tail(lp);
        let nc = xa_emit_type_guard_core(pt, reg, scr, scr2, lok, allowbig, mod1, xa_cmod_xcmcode(mod1));
        cons(nc, tail(mod1))
    }
}

/// Check whether the current function is declared to return exactly one value (scalar return contract).
pub fn xa_cg_scalar_return_p(ctx: Val, mod_: Val) -> Val {
    (xa_cmod_declared_retcnt(xa_fnctx_xfcfn(ctx), mod_) == 1)
}

/// Map legacy return-guard + scalar-return flag to rt_tail_guard descriptor code:
/// nil (plain tail jump), 0..16 (O(1)-stack trampoline), or 'unsupported (struct/ADT guard).
pub fn xa_cg_tail_guard_code(rg: Val, scalar_p: Val) -> Val {
    if rg.is_none() {
        if al_truthy(scalar_p) {
            0
        } else {
            None
        }
    } else if (rg == 1) {
        1
    } else if (rg == "f64") {
        2
    } else if (rg == "str") {
        3
    } else if (rg == "sym") {
        4
    } else if (rg == "pair") {
        5
    } else if (rg == "list") {
        6
    } else if (rg == "vec") {
        7
    } else if (rg == "map") {
        8
    } else if (rg == "fn") {
        9
    } else if (rg == "slice") {
        10
    } else if (rg == "pid") {
        11
    } else if (rg == "i64-vec") {
        12
    } else if (rg == "f64-vec") {
        13
    } else if (rg == "f32-vec") {
        14
    } else if (rg == "i32-vec") {
        15
    } else if (rg == "u8-vec") {
        16
    } else {
        sym("unsupported")
    }
}

/// True when a direct callee already enforces caller's return type guard `rg` itself.
pub fn xa_cg_callee_covers_retguard_p(callee: Val, rg: Val, mod_: Val) -> Val {
    if rg.is_none() {
        true
    } else {
        let crt = xa_typ_fn_ret(callee, mod_);
        if ((crt == rg) && (xa_cmod_declared_retcnt(callee, mod_) == 1)) {
            if (rg == 1) {
                let frec = xa_sb_get_val(callee, xa_cmod_xcmfuns(mod_));
                ((!frec.is_none()) && (xa_body_is_raw_i64_ref_p(nth(3, frec))).is_none())
            } else {
                true
            }
        } else {
            None
        }
    }
}

/// Classify a direct tail call as `'tail-jmp` (covered single-return) or `'scalar-tail` (needs truncation/guard).
pub fn xa_cg_call_tail_mode(callee: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (!(intail == true)) {
        intail
    } else {
        let rg = xa_cmod_retguard(mod_);
        let need_trunc = if al_truthy(xa_cg_scalar_return_p(ctx, mod_)) {
            (!(al_truthy(xa_o2_callee_single_ret_p(callee, mod_))))
        } else {
            None
        };
        let need_rg = ((!rg.is_none()) && (!(al_truthy(xa_cg_callee_covers_retguard_p(callee, rg, mod_)))));
        if (need_trunc.is_none() && need_rg.is_none()) {
            sym("tail-jmp")
        } else {
            sym("scalar-tail")
        }
    }
}

/// Finalize expression codegen in tail or mv-let mode by clearing MV state, checking return guards, and emitting epilogue/ret.
pub fn xa_finish_tail(intail: Val, ctx: Val, mod_: Val) -> Val {
    if (intail == 2) {
        xa_clear_mv_if2(2, mod_)
    } else if (intail == true).is_none() {
        mod_
    } else {
        let rg = xa_cmod_retguard(mod_);
        let m0 = (if al_truthy(xa_cg_scalar_return_p(ctx, mod_)) { xa_clear_mv_if2(2, mod_) } else { mod_ });
        let mg = (if rg.is_none() { m0 } else { xa_cg_emit_type_guard(rg, 0, 11, 10, None, m0) });
        if al_truthy(xa_fnctx_xfcleaf(ctx)) {
            xa_emit(mg, ret())
        } else {
            let mp = xa_emit_prof_exit_in(ctx, mg);
            let nc = xa_rt_epi_onto(xa_cmod_xcmcode(mp));
            xa_cmod_upd(mp, _code, nc)
        }
    }
}

/// Load a lexical binding from its register, stack frame slot, raw-sp slot, or closure environment slot into a target register.
pub fn xa_emit_load_loc(loc: Val, reg: Val, mod_: Val) -> Val {
    let kind = head(loc);
    let idx = nth(1, loc);
    if (kind == 0) {
        xa_emit(mod_, mov_rr(reg, idx))
    } else if (kind == 1) {
        xa_emit(mod_, mov_rm(reg, 5, xa_slot_off(idx)))
    } else if (kind == 4) {
        xa_emit(mod_, mov_rm(reg, 4, (idx * 8)))
    } else {
        let i8 = (idx * 8);
        let off = (36 + i8);
        let mod2 = xa_emit(mod_, mov_rm(reg, 5, -40));
        xa_emit(mod2, mov_rm(reg, reg, off))
    }
}

/// Read a lexical variable into a general-purpose register, boxing unboxed XMM f64 locals on the fly.
pub fn xa_emit_read_var(loc: Val, reg: Val, mod_: Val) -> Val {
    if (head(loc) == 3) {
        let m1 = xa_emit(mod_, movsd_xx(0, nth(1, loc)));
        let m2 = xa_cg_f64_box_xmm0(m1);
        if (reg == 0) {
            m2
        } else {
            xa_emit(m2, mov_rr(reg, 0))
        }
    } else {
        xa_emit_load_loc(loc, reg, mod_)
    }
}

/// Store a register value into a mutable lexical binding's register, frame slot, or sp-relative slot.
pub fn xa_emit_store_loc(loc: Val, reg: Val, mod_: Val) -> Val {
    let kind = head(loc);
    let idx = nth(1, loc);
    if (kind == 0) {
        xa_emit(mod_, mov_rr(idx, reg))
    } else if (kind == 2) {
        panic!("{}", "Compiler error: unboxed closure slot store");
    } else if (kind == 4) {
        xa_emit(mod_, mov_mr(4, (idx * 8), reg))
    } else {
        xa_emit(mod_, mov_mr(5, xa_slot_off(idx), reg))
    }
}

/// Resolve the data label for a top-level global variable slot in standalone or XAO mode.
pub fn xa_glob_lbl_of(gid: Val, gname: Val, mod_: Val) -> Val {
    if (xa_cmod_xcmobjpfx(mod_).len() == 0) {
        concat("xg_", gid.to_string())
    } else {
        concat("xg:", gname)
    }
}

/// Materialize any quoted datum into a register, using immediate encodings for atoms and interned quote slots for aggregates.
pub fn xa_cg_quote_into(qval: Val, reg: Val, mod_: Val) -> Val {
    if qval.is_none() {
        xa_emit(mod_, mov_ri(reg, 7))
    } else if numberp(qval) {
        xa_cg_int_into(qval, reg, mod_)
    } else if stringp(qval) {
        xa_cg_str_into(qval, reg, mod_)
    } else if symbolp(qval) {
        xa_cg_sym_lit_into(qval.to_string(), reg, mod_)
    } else {
        let pair = xa_cmod_add_quote(qval, mod_);
        let qid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xq_", qid, mod2);
        xa_emit(mod2, mov_rrip(reg, lbl))
    }
}

/// Compile a `(quote ...)` expression into rax and apply tail-position finalization.
pub fn xa_cg_quote(qval: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_clear_mv_if2(intail, __th_1);
    let __th_3 = xa_cg_quote_into(qval, 0, __th_2);
    let __th_4 = xa_finish_tail(intail, ctx, __th_3);
    cons(ctx, __th_4)
}

/// Load a variable reference into a target register, resolving locals, `__xa_b_` builtin aliases, `t`/`nil`, functions, and builtins.
pub fn xa_cg_var_into(vname: Val, reg: Val, ctx: Val, mod_: Val) -> Val {
    let loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx));
    if loc.is_none().is_none() {
        xa_emit_read_var(loc, reg, mod_)
    } else if al_truthy(xa_bi_alias_p(vname)) {
        let bn = (&vname[7..vname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let binfo = xa_builtin_info(bn);
        if binfo.is_none().is_none() {
            xa_cg_var_builtin_into(nth(2, binfo), reg, xa_cg_cap_guard(bn, ctx, mod_))
        } else {
            panic!("{}", concat("Unbound variable: ", vname));
        }
    } else if (vname == "t") {
        xa_emit(mod_, mov_rrip(reg, "rt_val_t"))
    } else if (vname == "nil") {
        xa_emit(mod_, mov_ri(reg, 7))
    } else {
        let frec = xa_sb_get_val(vname, xa_cmod_xcmfuns(mod_));
        if (!frec.is_none()) {
            xa_cg_var_fun_into(head(frec), vname, reg, mod_)
        } else {
            let binfo = xa_builtin_info(vname);
            if binfo.is_none().is_none() {
                xa_cg_var_builtin_into(nth(2, binfo), reg, xa_cg_cap_guard(vname, ctx, mod_))
            } else {
                panic!("{}", concat("Unbound variable: ", vname));
            }
        }
    }
}

/// Direct calls must pass exactly the callee's parameters (missing arguments would otherwise be taken from whatever
/// the argument registers still hold). Checked before any inlining / fast-path decision, identically at -O1 and -O2.
pub fn xa_cg_arity_guard_fn(hname: Val, frec: Val, args: Val, mod_: Val) -> Val {
    let ar = nth(1, frec);
    if (ar < 0) {
        mod_
    } else {
        let ok = xa_arity_check(hname, cons(ar, ar), xa_list_len(args));
        mod_
    }
}

/// Enforce compile-time builtin call arity against the builtin's allowed range before any fast-path lowering.
pub fn xa_cg_arity_guard_bi(hname: Val, binfo: Val, args: Val, mod_: Val) -> Val {
    let ok = xa_arity_check(hname, xa_builtin_arity_range(hname, head(binfo)), xa_list_len(args));
    mod_
}

/// Defense in depth: codegen itself refuses to emit a capability-gated builtin that the (pre-/post-optimizer)
/// capability walk did not allow, so an optimizer bug can never turn into a capability bypass.
pub fn xa_cg_cap_guard(hname: Val, ctx: Val, mod_: Val) -> Val {
    let cspec = xa_cmod_caps(mod_);
    if cspec.is_none() {
        mod_
    } else {
        let rc = xa_op_required_cap(hname);
        if ((!rc.is_none()) && (xa_cap_allowed_p(rc, tail(cspec))).is_none()) {
            panic!("{}", concat("Capability error in codegen: ", concat(hname, concat(" requires capability ", rc))));
        } else {
            mod_
        }
    }
}

/// Load a tagged first-class closure pointer (tag 4) for a top-level user function into a register.
pub fn xa_cg_var_fun_into(fid: Val, fname: Val, reg: Val, mod_: Val) -> Val {
    let lbl = xa_clo_lbl_of(fid, fname, mod_);
    let mod2 = xa_emit(mod_, lea_rip(reg, lbl));
    xa_emit(mod2, add_ri(reg, 4))
}

/// Load a tagged first-class closure pointer (tag 4) for a runtime builtin stub into a register.
pub fn xa_cg_var_builtin_into(clbl: Val, reg: Val, mod_: Val) -> Val {
    let mod2 = xa_emit(mod_, lea_rip(reg, clbl));
    xa_emit(mod2, add_ri(reg, 4))
}

/// Compile a variable reference expression into rax and finish tail handling.
pub fn xa_cg_var(vname: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_clear_mv_if2(intail, __th_1);
    let __th_3 = xa_cg_var_into(vname, 0, ctx, __th_2);
    let __th_4 = xa_finish_tail(intail, ctx, __th_3);
    cons(ctx, __th_4)
}

/// Predicate for side-effect-free atomic expressions (literals, symbols, quotes, vector literals) evaluable without clobbering temporaries.
pub fn xa_atom_p(expr: Val) -> Val {
    if expr.is_none() {
        true
    } else if numberp(expr) {
        true
    } else if stringp(expr) {
        true
    } else if symbolp(expr) {
        true
    } else if pairp(expr).is_none() {
        true
    } else {
        let hd = head(expr);
        if (symbolp(hd) && (hd.to_string() == "quote")) {
            true
        } else if (symbolp(hd) && (hd.to_string() == "__xa_vec_lit")) {
            true
        } else {
            None
        }
    }
}

/// Context-aware atomic predicate that excludes unboxed XMM f64 locals because reading them allocates a heap box.
pub fn xa_atom_in_p(expr: Val, ctx: Val) -> Val {
    if symbolp(expr) {
        let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
        if (loc.is_none().is_none() && (head(loc) == 3)) {
            None
        } else {
            true
        }
    } else {
        xa_atom_p(expr)
    }
}

/// Check that every expression in a list is context-atomically evaluable without clobbering calls.
pub fn xa_all_atoms_in_p(xs: Val, ctx: Val) -> Val {
    if xs.is_none() {
        true
    } else if (xa_atom_in_p(head(xs), ctx)).is_none() {
        None
    } else {
        xa_all_atoms_in_p(tail(xs), ctx)
    }
}

/// Emit code to load an atomic expression directly into a chosen register without touching stack spill slots.
pub fn xa_emit_atom_into(expr: Val, reg: Val, ctx: Val, mod_: Val) -> Val {
    if expr.is_none() {
        xa_emit(mod_, mov_ri(reg, 7))
    } else if numberp(expr) {
        xa_cg_int_into(expr, reg, mod_)
    } else if stringp(expr) {
        xa_cg_str_into(expr, reg, mod_)
    } else if symbolp(expr) {
        xa_cg_var_into(expr.to_string(), reg, ctx, mod_)
    } else if pairp(expr).is_none() {
        xa_emit(mod_, mov_ri(reg, 7))
    } else {
        let hd = head(expr);
        if (symbolp(hd) && (hd.to_string() == "__xa_vec_lit")) {
            xa_cg_quote_into(expr, reg, mod_)
        } else {
            xa_cg_quote_into(nth(1, expr), reg, mod_)
        }
    }
}

/// Return the GPR id (non-rax) holding an immutable, unboxed lexical symbol in `ctx`, or `nil`.
pub fn xa_cg_reg_atom(expr: Val, ctx: Val) -> Val {
    if symbolp(expr).is_none() {
        None
    } else {
        let sname = expr.to_string();
        let loc = xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx));
        if (loc.is_none().is_none() &&
            (head(loc) == 0) &&
            (nth(2, loc) == 0) &&
            (!(nth(1, loc) == 0)) &&
            (xa_avl_get(sname, xa_fnctx_xfcboxed(ctx))).is_none() &&
            (xa_avl_get(sname, xa_fnctx_xfcmut(ctx))).is_none()) {
            nth(1, loc)
        } else {
            None
        }
    }
}

/// Check whether a register id is callee-saved (`rbx`=3, `r14`=14, `r15`=15).
pub fn xa_cg_callee_saved_p(r: Val) -> Val {
    ((r == 3) || ((r == 14) || (r == 15)))
}

/// Test whether an atomic expression is pure and immutable across subexpression evaluation.
pub fn xa_cg_atom_pure_p(expr: Val, ctx: Val) -> Val {
    if expr.is_none() {
        true
    } else if numberp(expr) {
        true
    } else if stringp(expr) {
        true
    } else if symbolp(expr) {
        let sname = expr.to_string();
        (
            (xa_avl_get(sname, xa_fnctx_xfcmut(ctx))).is_none() &&
            (xa_avl_get(sname, xa_fnctx_xfcboxed(ctx))).is_none()
        )
    } else if (pairp(expr) && symbolp(head(expr)) && (head(expr).to_string() == "quote")) {
        true
    } else {
        None
    }
}

/// Evaluate a two-argument expression pair into rdi (7) and rsi (6), spilling the first only when both operands are non-atomic.
pub fn xa_cg_pair_args(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_in_p(e2, ctx)) {
        xa_cg_pair_args_atom(e1, e2, ctx, mod_)
    } else if (al_truthy(xa_atom_in_p(e1, ctx)) && al_truthy(xa_cg_atom_pure_p(e1, ctx))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r2 = xa_cg_expr(e2, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r2);
        let __th_1 = xa_emit(tail(r2), mov_rr(6, 0));
        let __th_2 = xa_emit_atom_into(e1, 7, ctx1, __th_1);
        cons(ctx1, __th_2)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slot(ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(e1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr(e2, None, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, r2);
        cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(s0))))
    }
}

/// Check whether any active lexical binding in `env` lives in an unboxed XMM register (`kind 3`).
pub fn xa_env_has_xmm_p(env: Val) -> Val {
    if env.is_none() {
        None
    } else if (head(tail(head(env))) == 3) {
        true
    } else {
        xa_env_has_xmm_p(tail(env))
    }
}

/// Match an `-O2` typed `(i64-vec-ref v i)` or `(at v i)` where `v` is proven `i64-vec` and `i` is a fixnum.
pub fn xa_o2_typed_i64vecref_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_cmod_o2_p(mod_)) {
        if pairp(expr) {
            if symbolp(head(expr)) {
                {
                    let hn = head(expr).to_string();
                    let args = tail(expr);
                    if ((hn == "i64-vec-ref") || (hn == "at")) {
                        if (xa_list_len(args) == 2) {
                            if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) {
                                if (xa_expr_type(head(args), ctx, mod_) == "i64-vec") {
                                    xa_expr_fixnum_p(nth(1, args), ctx, mod_)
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
            None
        }
    } else {
        None
    }
}

/// Match an `-O2` typed `u8-vec-ref`/`i32-vec-ref` or `(at v i)` on `u8-vec`/`i32-vec` with a fixnum index.
pub fn xa_o2_typed_pvecref_p(hn: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_cmod_o2_p(mod_)) {
        if (argc == 2) {
            if al_truthy(if ((hn == "u8-vec-ref") && (xa_expr_type(head(args), ctx, mod_) == "u8-vec")) {
                    true
                } else {
                    if ((hn == "i32-vec-ref") && (xa_expr_type(head(args), ctx, mod_) == "i32-vec")) {
                        true
                    } else {
                        if (hn == "at") {
                            {
                                let vt = xa_expr_type(head(args), ctx, mod_);
                                ((vt == "u8-vec") || (vt == "i32-vec"))
                            }
                        } else {
                            None
                        }
                    }
                }) {
                xa_expr_fixnum_p(nth(1, args), ctx, mod_)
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

/// Tail-recursive worklist verifier proving an expression tree consists solely of atoms and pure inline `fx*` or zero-call typed-load ops.
pub fn xa_cg_fx_tree_loop(wl: Val, steps: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else if (steps <= 0) {
        None
    } else {
        let expr = head(wl);
        let rem = tail(wl);
        if al_truthy(xa_atom_in_p(expr, ctx)) {
            xa_cg_fx_tree_loop(rem, (steps - 1), ctx, mod_)
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            let argc = xa_list_len(args);
            if (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() {
                None
            } else if ((argc == 1) && (hn == "fx-")) {
                let a0 = head(args);
                if al_truthy(xa_o2_typed_i64vecref_p(a0, ctx, mod_)) {
                    xa_cg_fx_tree_loop(cons(head(tail(a0)), cons(nth(1, tail(a0)), rem)), (steps - 1), ctx, mod_)
                } else {
                    xa_cg_fx_tree_loop(cons(a0, rem), (steps - 1), ctx, mod_)
                }
            } else if ((argc == 2) &&
                ((hn == "fx+") ||
                    (hn == "fx-") ||
                    (hn == "fx*") ||
                    (hn == "fxand") ||
                    (hn == "fxor") ||
                    (hn == "fxxor") ||
                    (hn == "fxshl") ||
                    (hn == "fxshr"))) {
                let a1 = head(args);
                let a2 = nth(1, args);
                let w1 = if al_truthy(xa_o2_typed_i64vecref_p(a2, ctx, mod_)) {
                    cons(head(tail(a2)), cons(nth(1, tail(a2)), rem))
                } else {
                    cons(a2, rem)
                };
                let w2 = if (al_truthy(xa_atom_in_p(a2, ctx)) && al_truthy(xa_o2_typed_i64vecref_p(a1, ctx, mod_))) {
                    cons(head(tail(a1)), cons(nth(1, tail(a1)), w1))
                } else {
                    cons(a1, w1)
                };
                xa_cg_fx_tree_loop(w2, (steps - 1), ctx, mod_)
            } else if (al_truthy(xa_cmod_o2_p(mod_)) && (argc == 2) && (hn == "bytes-u32-at")) {
                xa_cg_fx_tree_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod_)
            } else if al_truthy(xa_o2_typed_pvecref_p(hn, args, argc, ctx, mod_)) {
                xa_cg_fx_tree_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod_)
            } else {
                None
            }
        }
    }
}

/// Test whether an expression is a bounded pure `fx*` tree (or direct typed `i64-vec` load) safe while holding a temporary in `r10`/`r9`/`r11`.
pub fn xa_cg_fx_tree_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else if al_truthy(xa_o2_typed_i64vecref_p(expr, ctx, mod_)) {
        xa_cg_fx_tree_loop(vec![head(tail(expr)), nth(1, tail(expr))], 16, ctx, mod_)
    } else {
        xa_cg_fx_tree_loop(vec![expr], 16, ctx, mod_)
    }
}

/// Pick the first unused temporary scratch register from `(r10, r9, r11)` not occupied in `env`.
pub fn xa_cg_pick_alu_treg(env: Val) -> Val {
    if (xa_env_uses_reg_p(env, 10)).is_none() {
        10
    } else if (xa_env_uses_reg_p(env, 9)).is_none() {
        9
    } else if (xa_env_uses_reg_p(env, 11)).is_none() {
        11
    } else {
        None
    }
}

/// Tail-recursive worklist verifier proving an expression compiles via atomic/linear `fx*` or zero-call typed-load ops without touching `r10`.
pub fn xa_cg_r10_free_loop(wl: Val, steps: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else if (steps <= 0) {
        None
    } else {
        let expr = head(wl);
        let rem = tail(wl);
        if al_truthy(xa_atom_in_p(expr, ctx)) {
            xa_cg_r10_free_loop(rem, (steps - 1), ctx, mod_)
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            let argc = xa_list_len(args);
            if (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() {
                None
            } else if ((argc == 1) && (hn == "fx-")) {
                let a0 = head(args);
                if al_truthy(xa_o2_typed_i64vecref_p(a0, ctx, mod_)) {
                    xa_cg_r10_free_loop(cons(head(tail(a0)), cons(nth(1, tail(a0)), rem)), (steps - 1), ctx, mod_)
                } else {
                    xa_cg_r10_free_loop(cons(a0, rem), (steps - 1), ctx, mod_)
                }
            } else if ((argc == 2) &&
                ((hn == "fx+") ||
                    (hn == "fx-") ||
                    (hn == "fx*") ||
                    (hn == "fxand") ||
                    (hn == "fxor") ||
                    (hn == "fxxor") ||
                    (hn == "fxshl") ||
                    (hn == "fxshr"))) {
                let a1 = head(args);
                let a2 = nth(1, args);
                if al_truthy(xa_atom_in_p(a2, ctx)) {
                    if al_truthy(xa_o2_typed_i64vecref_p(a1, ctx, mod_)) {
                        xa_cg_r10_free_loop(cons(head(tail(a1)), cons(nth(1, tail(a1)), rem)), (steps - 1), ctx, mod_)
                    } else {
                        xa_cg_r10_free_loop(cons(a1, rem), (steps - 1), ctx, mod_)
                    }
                } else if (al_truthy(xa_atom_in_p(a1, ctx)) && al_truthy(xa_cg_atom_pure_p(a1, ctx))) {
                    if al_truthy(xa_o2_typed_i64vecref_p(a2, ctx, mod_)) {
                        xa_cg_r10_free_loop(cons(head(tail(a2)), cons(nth(1, tail(a2)), rem)), (steps - 1), ctx, mod_)
                    } else {
                        xa_cg_r10_free_loop(cons(a2, rem), (steps - 1), ctx, mod_)
                    }
                } else {
                    None
                }
            } else if (al_truthy(xa_cmod_o2_p(mod_)) && (argc == 2) && (hn == "bytes-u32-at")) {
                xa_cg_r10_free_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod_)
            } else if al_truthy(xa_o2_typed_pvecref_p(hn, args, argc, ctx, mod_)) {
                xa_cg_r10_free_loop(cons(head(args), cons(nth(1, args), rem)), (steps - 1), ctx, mod_)
            } else {
                None
            }
        }
    }
}

/// Test whether an expression compiles via linear `fx*` or zero-call typed-load ops without clobbering `r10`.
pub fn xa_cg_r10_free_e2_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        xa_cg_r10_free_loop(vec![expr], 8, ctx, mod_)
    }
}

/// Evaluate an expression into rax, using zero-call direct-trap fixnum loading for `-O2` typed `i64-vec` indexing.
pub fn xa_cg_expr_fx(expr: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_o2_typed_i64vecref_p(expr, ctx, mod_)) {
        xa_cg_inline_i64vecref_fx_over(tail(expr), None, ctx, mod_)
    } else {
        xa_cg_expr(expr, None, ctx, mod_)
    }
}

/// Evaluate a two-argument expression pair into rdi (7) and rsi (6) for fixnum-only ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
pub fn xa_cg_pair_args_fx(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_in_p(e2, ctx)) {
        if al_truthy(xa_atom_in_p(e1, ctx)) {
            let __th_1 = mod_;
            let __th_2 = xa_emit_atom_into(e1, 7, ctx, __th_1);
            let __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2);
            cons(ctx, __th_3)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr_fx(e1, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let __th_1 = xa_emit(tail(r1), mov_rr(7, 0));
            let __th_2 = xa_emit_atom_into(e2, 6, ctx1, __th_1);
            cons(ctx1, __th_2)
        }
    } else if (al_truthy(xa_atom_in_p(e1, ctx)) && al_truthy(xa_cg_atom_pure_p(e1, ctx))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r2 = xa_cg_expr_fx(e2, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r2);
        let __th_1 = xa_emit(tail(r2), mov_rr(6, 0));
        let __th_2 = xa_emit_atom_into(e1, 7, ctx1, __th_1);
        cons(ctx1, __th_2)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slot(ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(e1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr_fx(e2, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, r2);
        cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(s0))))
    }
}

/// Evaluate a two-argument pair into rax (0) and rsi (6) for binary fixnum ALU ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
pub fn xa_cg_pair_args_alu_fx(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_in_p(e2, ctx)) {
        if al_truthy(xa_atom_in_p(e1, ctx)) {
            let __th_1 = mod_;
            let __th_2 = xa_emit_atom_into(e1, 0, ctx, __th_1);
            let __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2);
            cons(ctx, __th_3)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr_fx(e1, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit_atom_into(e2, 6, ctx1, tail(r1));
            cons(ctx1, m1)
        }
    } else if (al_truthy(xa_atom_in_p(e1, ctx)) && al_truthy(xa_cg_atom_pure_p(e1, ctx))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r2 = xa_cg_expr_fx(e2, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r2);
        let __th_1 = xa_emit(tail(r2), mov_rr(6, 0));
        let __th_2 = xa_emit_atom_into(e1, 0, ctx1, __th_1);
        cons(ctx1, __th_2)
    } else if (al_truthy(xa_cmod_o2_p(mod_)) &&
        xa_fnctx_xfcleaf(ctx).is_none() &&
        (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), 10)).is_none() &&
        al_truthy(if al_truthy(xa_o2_typed_i64vecref_p(e2, ctx, mod_)) {
            xa_cg_r10_free_loop(vec![head(tail(e2)), nth(1, tail(e2))], 8, ctx, mod_)
        } else {
            xa_cg_r10_free_e2_p(e2, ctx, mod_)
        })) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(10, 0));
        let r2 = xa_cg_expr_fx(e2, ctx1, m1);
        let ctx2 = xa_ctx_restore_car(saved, r2);
        cons(ctx2, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rr(0, 10)))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slot(ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(e1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr_fx(e2, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, r2);
        cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(s0))))
    }
}

/// Evaluate a two-argument pair directly into rax (0) and rsi (6) for binary ALU operations without mov-rr 0 7 trampolines.
pub fn xa_cg_pair_args_alu(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_in_p(e2, ctx)) {
        if al_truthy(xa_atom_in_p(e1, ctx)) {
            let __th_1 = mod_;
            let __th_2 = xa_emit_atom_into(e1, 0, ctx, __th_1);
            let __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2);
            cons(ctx, __th_3)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(e1, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit_atom_into(e2, 6, ctx1, tail(r1));
            cons(ctx1, m1)
        }
    } else if (al_truthy(xa_atom_in_p(e1, ctx)) && al_truthy(xa_cg_atom_pure_p(e1, ctx))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r2 = xa_cg_expr(e2, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r2);
        let __th_1 = xa_emit(tail(r2), mov_rr(6, 0));
        let __th_2 = xa_emit_atom_into(e1, 0, ctx1, __th_1);
        cons(ctx1, __th_2)
    } else if (al_truthy(xa_cmod_o2_p(mod_)) &&
        xa_fnctx_xfcleaf(ctx).is_none() &&
        (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), 10)).is_none() &&
        al_truthy(xa_cg_r10_free_e2_p(e2, ctx, mod_))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(10, 0));
        let r2 = xa_cg_expr(e2, None, ctx1, m1);
        let ctx2 = xa_ctx_restore_car(saved, r2);
        cons(ctx2, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rr(0, 10)))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slot(ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(e1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr(e2, None, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, r2);
        cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(s0))))
    }
}

/// Fast path for evaluating a binary argument pair into rdi/rsi when the second operand is atomic.
pub fn xa_cg_pair_args_atom(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(e1)) {
        xa_cg_pair_args_bothatom(e1, e2, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let __th_1 = xa_emit(tail(r1), mov_rr(7, 0));
        let __th_2 = xa_emit_atom_into(e2, 6, ctx1, __th_1);
        cons(ctx1, __th_2)
    }
}

/// Fast path that loads two atomic operands directly into rdi and rsi without temporaries.
pub fn xa_cg_pair_args_bothatom(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_emit_atom_into(e1, 7, ctx, __th_1);
    let __th_3 = xa_emit_atom_into(e2, 6, ctx, __th_2);
    cons(ctx, __th_3)
}

/// Read the current lexical `with-arena` nesting depth tracked in the fixnum/type environment.
pub fn xa_cg_arena_depth(ctx: Val) -> Val {
    let d = xa_lex_lookup("__xa_arena_depth", xa_fnctx_xfcfix(ctx));
    if numberp(d) {
        d
    } else {
        0
    }
}

/// Record or clear FBIP unique-ownership metadata (tagged with arena depth) for a newly bound variable.
pub fn xa_uq_fix_extend(vn: Val, rhs: Val, adepth: Val, fix: Val) -> Val {
    let k = concat("__u:", vn);
    if al_truthy(xa_uq_wrap_p(rhs)) {
        cons(cons(k, cons(head(tail(rhs)), adepth)), fix)
    } else if (xa_lex_lookup(k, fix)).is_none() {
        fix
    } else {
        cons(cons(k, None), fix)
    }
}

/// Invalidate any outer FBIP unique-ownership entry when a variable name is shadowed.
pub fn xa_uq_shadow_fix1(vn: Val, fix: Val) -> Val {
    let k = concat("__u:", vn);
    if (xa_lex_lookup(k, fix)).is_none() {
        fix
    } else {
        cons(cons(k, None), fix)
    }
}

/// Invalidate outer FBIP unique-ownership entries for a list of newly bound parameter or pattern names.
pub fn xa_uq_shadow_fix_vars(vars: Val, fix: Val) -> Val {
    if vars.is_none() {
        fix
    } else {
        xa_uq_shadow_fix_vars(tail(vars), xa_uq_shadow_fix1(head(vars).to_string(), fix))
    }
}

/// Return the FBIP container kind of a uniquely owned immutable local variable if it belongs to the current arena depth.
pub fn xa_cg_unique_base(expr: Val, ctx: Val) -> Val {
    if symbolp(expr).is_none() {
        None
    } else {
        let vn = expr.to_string();
        if ((!(xa_avl_get(vn, xa_fnctx_xfcmut(ctx))).is_none()) ||
            (!(xa_avl_get(vn, xa_fnctx_xfcboxed(ctx))).is_none())) {
            None
        } else {
            let ent = xa_lex_lookup(concat("__u:", vn), xa_fnctx_xfcfix(ctx));
            if (pairp(ent) && (tail(ent) == xa_cg_arena_depth(ctx))) {
                head(ent)
            } else {
                None
            }
        }
    }
}

/// Identify builtins that always allocate a fresh unique container (vec, map, or typed numeric vec) eligible for FBIP reuse.
pub fn xa_cg_fresh_prod_base(hn: Val, argc: Val) -> Val {
    if (hn == "vec") {
        "vec"
    } else if (((hn == "make-map") || (hn == "map")) && (argc == 0)) {
        "map"
    } else if (((argc == 2) && (hn == "i64-vec-make")) || ((argc == 1) && (hn == "i64-vec-from-list"))) {
        "i64-vec"
    } else if (((argc == 1) && (hn == "f64-vec-from-list")) ||
        ((argc == 2) && ((hn == "f64-vec-add") || (hn == "f64-vec-mul") || (hn == "f64-vec-scale")))) {
        "f64-vec"
    } else if (((argc == 1) && (hn == "f32-vec-from-list")) ||
        ((argc == 2) && ((hn == "f32-vec-make") || (hn == "f32-vec-add") || (hn == "f32-vec-scale")))) {
        "f32-vec"
    } else if (((argc == 1) && (hn == "i32-vec-from-list")) ||
        ((argc == 2) && ((hn == "i32-vec-make") || (hn == "i32-vec-add")))) {
        "i32-vec"
    } else if (((argc == 1) && (hn == "u8-vec-from-list")) || ((argc == 2) && (hn == "u8-vec-make"))) {
        "u8-vec"
    } else {
        None
    }
}

/// Return the target container argument index for functional update builtins that preserve uniqueness along update chains.
pub fn xa_cg_chain_upd_idx(hn: Val, argc: Val) -> Val {
    if ((argc == 3) && (hn == "f64-vec-axpy")) {
        2
    } else if ((argc == 3) &&
        ((hn == "put") ||
            (hn == "vec-set") ||
            (hn == "i64-vec-set") ||
            (hn == "f64-vec-set") ||
            (hn == "f32-vec-set") ||
            (hn == "i32-vec-set") ||
            (hn == "u8-vec-set") ||
            (hn == "map-put"))) {
        0
    } else {
        -1
    }
}

/// Infer whether an expression yields a uniquely owned container (via local ownership, unique-returning callees, or fresh/chained ops).
pub fn xa_cg_unique_expr_base(expr: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(expr) {
        xa_cg_unique_base(expr, ctx)
    } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        if (hn == "__xa_uniq") {
            if pairp(tail(args)) {
                xa_cg_unique_expr_base(nth(1, args), ctx, mod_)
            } else {
                None
            }
        } else if (!(xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx))).is_none()) {
            None
        } else {
            let uhit = xa_uq_utbl_get(hn, xa_cmod_utbl(mod_));
            if (!uhit.is_none()) {
                if (tail(uhit).is_none() || tail(tail(uhit)).is_none()) {
                    None
                } else {
                    tail(tail(uhit))
                }
            } else if al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod_))) {
                None
            } else {
                let argc = xa_list_len(args);
                let fp = xa_cg_fresh_prod_base(hn, argc);
                if (!fp.is_none()) {
                    fp
                } else {
                    let ui = xa_cg_chain_upd_idx(hn, argc);
                    if (ui >= 0) {
                        xa_cg_unique_expr_base(nth(ui, args), ctx, mod_)
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Map a uniquely owned container kind to its in-place FBIP runtime update entry point.
pub fn xa_cg_fbip_put_lbl(ubase: Val) -> Val {
    if (ubase == "map") {
        "rt_fbip_map_put"
    } else if (ubase == "i64-vec") {
        "rt_fbip_i64_vec_set"
    } else if (ubase == "f64-vec") {
        "rt_fbip_f64_vec_set"
    } else if (ubase == "f32-vec") {
        "rt_fbip_f32_vec_set"
    } else if (ubase == "i32-vec") {
        "rt_fbip_i32_vec_set"
    } else if (ubase == "u8-vec") {
        "rt_fbip_u8_vec_set"
    } else if (ubase == "vec") {
        "rt_fbip_vec_set"
    } else {
        None
    }
}

/// Select an in-place FBIP runtime entry point for 3-argument vector/map update builtins when the target is provably unique.
pub fn xa_cg_fbip_3arg_lbl(hname: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if (hname == "f64-vec-axpy") {
        if (!(xa_cg_unique_expr_base(nth(2, args), ctx, mod_)).is_none()) {
            "rt_fbip_f64_vec_axpy"
        } else {
            None
        }
    } else if (((hname == "vec-set") ||
            (hname == "i64-vec-set") ||
            (hname == "f64-vec-set") ||
            (hname == "f32-vec-set") ||
            (hname == "i32-vec-set") ||
            (hname == "u8-vec-set") ||
            (hname == "map-put")) &&
        (!(xa_cg_unique_expr_base(head(args), ctx, mod_)).is_none())) {
        if (hname == "vec-set") {
            "rt_fbip_vec_set"
        } else if (hname == "i64-vec-set") {
            "rt_fbip_i64_vec_set"
        } else if (hname == "f64-vec-set") {
            "rt_fbip_f64_vec_set"
        } else if (hname == "f32-vec-set") {
            "rt_fbip_f32_vec_set"
        } else if (hname == "i32-vec-set") {
            "rt_fbip_i32_vec_set"
        } else if (hname == "u8-vec-set") {
            "rt_fbip_u8_vec_set"
        } else {
            "rt_fbip_map_put"
        }
    } else {
        None
    }
}

/// Return the final expression in a sequence of forms to inspect a `with-arena` body's result shape.
pub fn xa_arena_last_form(forms: Val) -> Val {
    if (forms.is_none() || pairp(forms).is_none()) {
        None
    } else if tail(forms).is_none() {
        head(forms)
    } else {
        xa_arena_last_form(tail(forms))
    }
}

/// Join two multi-value exit classifications (`single`, `mv`, `dyn`) across control-flow branches.
pub fn xa_arena_mv_join(cur: Val, prev: Val) -> Val {
    if prev.is_none() {
        cur
    } else if al_eq(cur, prev) {
        cur
    } else {
        sym("dyn")
    }
}

/// Iteratively classify whether a `with-arena` body exits with a single value, multiple values, or dynamically unknown arity.
pub fn xa_arena_mv_kind_loop(stk: Val, kind: Val) -> Val {
    if al_eq(kind, sym("dyn")) {
        sym("dyn")
    } else if stk.is_none() {
        if kind.is_none() {
            sym("single")
        } else {
            kind
        }
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
        } else if symbolp(head(e)).is_none() {
            sym("dyn")
        } else {
            let hn = head(e).to_string();
            let eargs = tail(e);
            if (hn == "values") {
                let nv = xa_list_len(eargs);
                xa_arena_mv_kind_loop(rem, xa_arena_mv_join((if (nv >= 2) { sym("mv") } else { sym("single") }), kind))
            } else if ((hn == "progn") || (hn == "with-arena")) {
                if eargs.is_none() {
                    xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                } else {
                    xa_arena_mv_kind_loop(cons(xa_arena_last_form(eargs), rem), kind)
                }
            } else if ((hn == "let") || (hn == "let*")) {
                let body = (if pairp(eargs) { tail(eargs) } else { None });
                if body.is_none() {
                    xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                } else {
                    xa_arena_mv_kind_loop(cons(xa_arena_last_form(body), rem), kind)
                }
            } else if (hn == "mv-let") {
                let body = (if (pairp(eargs) && pairp(tail(eargs))) { tail(tail(eargs)) } else { None });
                if body.is_none() {
                    xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
                } else {
                    xa_arena_mv_kind_loop(cons(xa_arena_last_form(body), rem), kind)
                }
            } else if (hn == "__xa_uniq") {
                let inner = (if pairp(tail(eargs)) { nth(1, eargs) } else { None });
                xa_arena_mv_kind_loop(cons(inner, rem), kind)
            } else if (hn == "if") {
                let thn = (if pairp(tail(eargs)) { nth(1, eargs) } else { None });
                let els = (if pairp(tail(tail(eargs))) { nth(2, eargs) } else { None });
                xa_arena_mv_kind_loop(cons(thn, cons(els, rem)), kind)
            } else if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "lambda")) {
                xa_arena_mv_kind_loop(rem, xa_arena_mv_join(sym("single"), kind))
            } else {
                sym("dyn")
            }
        }
    }
}

/// Decide whether a `with-arena` block can use single-value exit, multi-value exit, or a runtime MV check.
pub fn xa_arena_exit_kind(args: Val, intail: Val) -> Val {
    if (intail == 3) {
        sym("mv")
    } else if ((intail == true) || (intail == 2)) {
        if args.is_none() {
            sym("single")
        } else {
            xa_arena_mv_kind_loop(vec![xa_arena_last_form(args)], None)
        }
    } else {
        sym("single")
    }
}

/// Compile `(with-arena ...)`: enter the arena, compile body at incremented depth, scrub dead roots, and evacuate results on exit.
pub fn xa_cg_with_arena(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let subt = xa_catch_sub_tail(intail);
    let ekind = xa_arena_exit_kind(args, intail);
    let m0 = xa_clear_mv_if2(subt, xa_emit(mod_, call("rt_arena_enter")));
    let actx = xa_ctx_with_fix(ctx, cons(cons("__xa_arena_depth", (xa_cg_arena_depth(ctx) + 1)), savedfix));
    let rb = xa_cg_seq(args, subt, actx, m0);
    let ctx1 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), savedfix);
    let m1 = xa_emit(tail(rb), mov_rr(7, 0));
    let m2 = xa_cg_arena_clear_regs(xa_fnctx_xfcfreeregs(ctx1), xa_cg_arena_clear_slots(xa_fnctx_xfcslot(ctx1), xa_fnctx_xfcmaxslot(head(rb)), xa_emit(m1, mov_ri(0, 7))));
    let m3 = (if al_eq(ekind, sym("mv")) { xa_emit(m2, call("rt_arena_exit_mv")) } else { (if al_eq(ekind, sym("single")) { xa_emit(m2, mov_ri(11, 0), mov_gsr(224, 11), call("rt_arena_exit")) } else { {
        let lsvp = xa_cmod_label(".Laesv_", m2);
        let lsv = head(lsvp);
        let ldnp = xa_cmod_label(".Laedn_", tail(lsvp));
        let ldn = head(ldnp);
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
    } }) });
    xa_cg_catch_finish(intail, ctx1, m3)
}

/// Zero dead frame slots with nil (7) before `rt_arena_exit` so stale pointers into the dying arena are not scanned by GC.
pub fn xa_cg_arena_clear_slots(s: Val, mx: Val, mod_: Val) -> Val {
    if (s >= mx) {
        mod_
    } else {
        xa_cg_arena_clear_slots((s + 1), mx, xa_emit(mod_, mov_mr(5, xa_slot_off(s), 0)))
    }
}

/// Scrub free callee-saved registers with nil (7) before `rt_arena_exit` to prevent stale arena references during evacuation.
pub fn xa_cg_arena_clear_regs(regs: Val, mod_: Val) -> Val {
    if regs.is_none() {
        mod_
    } else {
        xa_cg_arena_clear_regs(tail(regs), xa_emit(mod_, mov_ri(head(regs), 7)))
    }
}

/// Main expression codegen dispatcher handling literals, variables, special forms, purity rejections, and function/builtin calls.
pub fn xa_cg_expr(expr: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if expr.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod_), mov_ri(0, 7))))
    } else if numberp(expr) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_cg_int(expr, xa_clear_mv_if2(intail, mod_))))
    } else if stringp(expr) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_cg_str(expr, xa_clear_mv_if2(intail, mod_))))
    } else if symbolp(expr) {
        xa_cg_var(expr.to_string(), intail, ctx, mod_)
    } else if pairp(expr).is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod_), mov_ri(0, 7))))
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_cg_indirect_call(hd, args, intail, ctx, mod_)
        } else {
            let hname = hd.to_string();
            if (hname == "__xa_contract_fail") {
                xa_cg_variadic_builtin("rt_b_error", args, intail, ctx, mod_)
            } else if (hname == "__xa_contract_nonnegative") {
                xa_cg_builtin(">=", xa_builtin_info(">="), args, intail, ctx, mod_)
            } else if (hname == "quote") {
                xa_cg_quote(head(args), intail, ctx, mod_)
            } else if (hname == "__xa_vec_lit") {
                xa_cg_quote(expr, intail, ctx, mod_)
            } else if (hname == "__xa_raw_f64_struct") {
                xa_cg_raw_f64_struct(args, intail, ctx, mod_)
            } else if (hname == "__xa_raw_f64_ref") {
                xa_cg_raw_f64_ref(args, intail, ctx, mod_)
            } else if (hname == "__xa_raw_i64_struct") {
                xa_cg_raw_i64_struct(args, intail, ctx, mod_)
            } else if (hname == "__xa_raw_i64_ref") {
                xa_cg_raw_i64_ref(args, intail, ctx, mod_)
            } else if (hname == "__xa_plain_vec_p") {
                xa_cg_plain_vec_p(args, intail, ctx, mod_)
            } else if (hname == "__xa_raw_f64_struct_p") {
                xa_cg_raw_struct_p(120, args, intail, ctx, mod_)
            } else if (hname == "__xa_raw_i64_struct_p") {
                xa_cg_raw_struct_p(152, args, intail, ctx, mod_)
            } else if (hname == "if") {
                xa_cg_if(args, intail, ctx, mod_)
            } else if (hname == "let") {
                xa_cg_let(args, intail, ctx, mod_)
            } else if (hname == "let*") {
                xa_cg_letstar(args, intail, ctx, mod_)
            } else if (hname == "values") {
                xa_cg_values(args, intail, ctx, mod_)
            } else if (hname == "mv-let") {
                xa_cg_mvlet(args, intail, ctx, mod_)
            } else if (hname == "case") {
                xa_cg_case(args, intail, ctx, mod_)
            } else if (hname == "progn") {
                xa_cg_seq(args, intail, ctx, mod_)
            } else if (hname == "with-arena") {
                xa_cg_with_arena(args, intail, ctx, mod_)
            } else if (hname == "__xa_uniq") {
                xa_cg_expr((if pairp(tail(args)) { nth(1, args) } else { None }), intail, ctx, mod_)
            } else if (hname == "and") {
                xa_cg_and(args, intail, ctx, mod_)
            } else if (hname == "or") {
                xa_cg_or(args, intail, ctx, mod_)
            } else if (hname == "cond") {
                xa_cg_cond(args, intail, ctx, mod_)
            } else if (hname == "__xa_setq") {
                xa_cg_setq(args, intail, ctx, mod_)
            } else if (hname == "__xa_while") {
                xa_cg_while(args, intail, ctx, mod_)
            } else if (hname == "setq") {
                panic!("{}", "Pure error: Alien is strictly pure; setq is not supported");
            } else if (hname == "while") {
                panic!("{}", "Pure error: Alien is strictly pure; while is not supported");
            } else if (hname == "catch-return") {
                xa_cg_catch(args, intail, ctx, mod_)
            } else if (hname == "return-val") {
                xa_cg_returnval(args, ctx, mod_)
            } else if (hname == "lambda") {
                xa_cg_lambda(args, intail, ctx, mod_)
            } else if (hname == "defvar") {
                panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
            } else {
                xa_cg_call(hname, args, intail, ctx, mod_)
            }
        }
    }
}

/// Compile an implicit `progn` sequence, discarding intermediate values and forwarding tail mode only to the last form.
pub fn xa_cg_seq(forms: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if forms.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 7))))
    } else if tail(forms).is_none() {
        xa_cg_expr(head(forms), intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(head(forms), None, ctx, mod_);
        let ctx2 = xa_ctx_restore_car(saved, r1);
        xa_cg_seq(tail(forms), intail, ctx2, tail(r1))
    }
}

/// Entry point for compiling `(if test then [else])`, supplying `nil` when the else branch is omitted.
pub fn xa_cg_if(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let tst = head(args);
    let thn = nth(1, args);
    let haselse = tail(tail(args)).is_none().is_none();
    if al_truthy(haselse) {
        xa_cg_if_full(tst, thn, nth(2, args), intail, ctx, mod_)
    } else {
        xa_cg_if_full(tst, thn, None, intail, ctx, mod_)
    }
}

/// Dispatch `(if ...)` to branchless CMOV selection when both arms are atomic, or to full conditional branching otherwise.
pub fn xa_cg_if_full(tst: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_atom_in_p(thn, ctx)) && al_truthy(xa_atom_in_p(els, ctx))) {
        xa_cg_if_atom_try(tst, thn, els, intail, ctx, mod_)
    } else {
        xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
    }
}

/// Return a copy of the function context with an updated flow-sensitive type/BCE fact table.
pub fn xa_ctx_with_fix(ctx: Val, fix: Val) -> Val {
    xa_fnctx_upd(ctx, _fix, fix)
}

/// Map a single-argument type-predicate builtin name to the narrowed runtime type tag it proves on the true branch.
pub fn xa_narrow_pred_type(hn: Val) -> Val {
    if (hn == "pairp") {
        "pair"
    } else if (hn == "vecp") {
        "vec"
    } else if (hn == "stringp") {
        "str"
    } else if (hn == "mapp") {
        "map"
    } else if (hn == "slicep") {
        "slice"
    } else if (hn == "i64-vecp") {
        "i64-vec"
    } else if (hn == "f32-vecp") {
        "f32-vec"
    } else if (hn == "i32-vecp") {
        "i32-vec"
    } else if (hn == "u8-vecp") {
        "u8-vec"
    } else if (hn == "f64p") {
        "f64"
    } else if (hn == "f64-vecp") {
        "f64-vec"
    } else if (hn == "symbolp") {
        "sym"
    } else {
        None
    }
}

/// Build a shadowing-safe identity stamp `(loc shadow-depth)` for an immutable local variable used in bounds-check elimination.
pub fn xa_bce_var_stamp(vname: Val, ctx: Val) -> Val {
    let loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx));
    if (loc.is_none() ||
        (!(xa_avl_get(vname, xa_fnctx_xfcmut(ctx))).is_none()) ||
        (!(xa_avl_get(vname, xa_fnctx_xfcboxed(ctx))).is_none())) {
        None
    } else {
        vec![loc, xa_env_count_name(vname, xa_fnctx_xfcenv(ctx), 0)]
    }
}

/// Verify that a recorded BCE variable stamp still refers to the exact same unshadowed lexical binding.
pub fn xa_bce_stamp_ok_p(vname: Val, stamp: Val, ctx: Val) -> Val {
    if stamp.is_none() {
        None
    } else {
        let cur = xa_bce_var_stamp(vname, ctx);
        if (!cur.is_none()) {
            if al_truthy(xa_loc_eq_p(head(cur), head(stamp))) {
                (nth(1, cur) == nth(1, stamp))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Recognize length-query builtins (`len`, `vec-len`, `string-length`, typed-vec/slice len) usable in BCE facts.
pub fn xa_bce_len_builtin_p(hn: Val) -> Val {
    (
        (hn == "len") ||
        (
            (hn == "string-length") ||
            (
                (hn == "vec-len") ||
                (
                    (hn == "i64-vec-len") ||
                    (
                        (hn == "f64-vec-len") ||
                        (
                            (hn == "f32-vec-len") ||
                            ((hn == "i32-vec-len") || ((hn == "u8-vec-len") || (hn == "slice-len")))
                        )
                    )
                )
            )
        )
    )
}

/// Extract the target container variable name from an unshadowed unary length call `(len v)` for BCE tracking.
pub fn xa_bce_len_arg(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && tail(tail(expr)).is_none()) {
        let hn = head(expr).to_string();
        if (al_truthy(xa_bce_len_builtin_p(hn)) &&
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) &&
            symbolp(nth(1, expr))) {
            (nth(1, expr)).to_string()
        } else {
            None
        }
    } else {
        None
    }
}

/// Record a flow-sensitive BCE fact proving a local variable is a non-negative integer (`>= 0`).
pub fn xa_bce_add_ge0(vname: Val, fix: Val, ctx: Val) -> Val {
    let st = xa_bce_var_stamp(vname, ctx);
    if st.is_none() {
        fix
    } else {
        cons(cons(cons(sym("bce_ge0"), vname), st), fix)
    }
}

/// Record a BCE fact proving index variable `i < (len v)` for a stamped pair of immutable locals.
pub fn xa_bce_add_ltlen(iname: Val, vname: Val, fix: Val, ctx: Val) -> Val {
    let ist = xa_bce_var_stamp(iname, ctx);
    let vst = xa_bce_var_stamp(vname, ctx);
    if (ist.is_none() || vst.is_none()) {
        fix
    } else {
        cons(cons(cons(sym("bce_ltlen"), cons(iname, vname)), cons(ist, vst)), fix)
    }
}

/// Record a relational BCE fact proving `i < n` between two stamped immutable locals.
pub fn xa_bce_add_ltvar(iname: Val, nname: Val, fix: Val, ctx: Val) -> Val {
    let ist = xa_bce_var_stamp(iname, ctx);
    let nst = xa_bce_var_stamp(nname, ctx);
    if (ist.is_none() || nst.is_none()) {
        fix
    } else {
        cons(cons(cons(sym("bce_ltvar"), cons(iname, nname)), cons(ist, nst)), fix)
    }
}

/// Compare two BCE variable stamps for identical lexical location and shadowing depth.
pub fn xa_bce_stamp_eq_p(s1: Val, s2: Val) -> Val {
    if (!s1.is_none()) {
        if (!s2.is_none()) {
            (if al_truthy(xa_loc_eq_p(head(s1), head(s2))) { (nth(1, s1) == nth(1, s2)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Record a constant lower bound on a container's length (`len v >= k`), keeping the strongest known bound.
pub fn xa_bce_add_minlen(vname: Val, k: Val, fix: Val, ctx: Val) -> Val {
    if (numberp(k).is_none() || (k < 1) || (k > 1000000)) {
        fix
    } else {
        let vst = xa_bce_var_stamp(vname, ctx);
        if vst.is_none() {
            fix
        } else {
            let key = cons(sym("bce_minlen"), vname);
            let old = xa_lex_lookup(key, fix);
            let nk = if ((!old.is_none()) && al_truthy(xa_bce_stamp_ok_p(vname, head(old), ctx)) && (tail(old) > k)) {
                tail(old)
            } else {
                k
            };
            cons(cons(key, cons(vst, nk)), fix)
        }
    }
}

/// Propagate a constant lower bound on variable `n` to all containers known to satisfy `n <= len v`.
pub fn xa_bce_minlen_for_n_loop(nname: Val, k: Val, scan: Val, fix: Val, ctx: Val) -> Val {
    if scan.is_none() {
        fix
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if (pairp(ek) &&
            (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
            (tail(ek) == nname)) {
            let val = tail(ent);
            let vn = nth(1, val);
            let nf = if (al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(vn, nth(2, val), ctx))) {
                xa_bce_add_minlen(vn, k, fix, ctx)
            } else {
                fix
            };
            xa_bce_minlen_for_n_loop(nname, k, tail(scan), nf, ctx)
        } else {
            xa_bce_minlen_for_n_loop(nname, k, tail(scan), fix, ctx)
        }
    }
}

/// Record `n >= k` for a stamped variable and propagate resulting minimum-length facts to linked containers.
pub fn xa_bce_add_geconst(nname: Val, k: Val, fix: Val, ctx: Val) -> Val {
    if (numberp(k).is_none() || (k < 1) || (k > 1000000)) {
        fix
    } else {
        let nst = xa_bce_var_stamp(nname, ctx);
        if nst.is_none() {
            fix
        } else {
            let key = cons(sym("bce_geconst"), nname);
            let old = xa_lex_lookup(key, fix);
            let nk = if ((!old.is_none()) && al_truthy(xa_bce_stamp_ok_p(nname, head(old), ctx)) && (tail(old) > k)) {
                tail(old)
            } else {
                k
            };
            let f1 = cons(cons(key, cons(nst, nk)), fix);
            xa_bce_minlen_for_n_loop(nname, nk, f1, f1, ctx)
        }
    }
}

/// Apply any existing `n >= k` fact to derive a minimum-length bound when linking `n` to a container's length.
pub fn xa_bce_apply_n_geconst(nname: Val, nst: Val, vname: Val, fix: Val, ctx: Val) -> Val {
    let gc = xa_lex_lookup(cons(sym("bce_geconst"), nname), fix);
    if ((!gc.is_none()) && al_truthy(xa_bce_stamp_eq_p(head(gc), nst))) {
        xa_bce_add_minlen(vname, tail(gc), fix, ctx)
    } else {
        fix
    }
}

/// Record a `bce_leneq` or `bce_lelen` link relating a variable to a container's length and propagate constant bounds.
pub fn xa_bce_add_le_pair(tag: Val, nname: Val, vname: Val, nst: Val, fix: Val, ctx: Val) -> Val {
    let vst = xa_bce_var_stamp(vname, ctx);
    if (nst.is_none() || vst.is_none()) {
        fix
    } else {
        let f1 = cons(cons(cons(tag, nname), vec![nst, vname, vst]), fix);
        xa_bce_apply_n_geconst(nname, nst, vname, f1, ctx)
    }
}

/// Record that a local variable equals `(len v)` for BCE bound propagation.
pub fn xa_bce_add_leneq(nname: Val, vname: Val, nst: Val, fix: Val, ctx: Val) -> Val {
    xa_bce_add_le_pair(sym("bce_leneq"), nname, vname, nst, fix, ctx)
}

/// Record that a local variable is bounded above by `(len v)` for BCE bound propagation.
pub fn xa_bce_add_lelen(nname: Val, vname: Val, nst: Val, fix: Val, ctx: Val) -> Val {
    xa_bce_add_le_pair(sym("bce_lelen"), nname, vname, nst, fix, ctx)
}

/// Record a constant upper bound `i < k` for a stamped local variable to prove fixnum range safety.
pub fn xa_bce_add_ltconst(iname: Val, k: Val, fix: Val, ctx: Val) -> Val {
    if (numberp(k).is_none() || (k < 1) || (k > 1000000)) {
        fix
    } else {
        let ist = xa_bce_var_stamp(iname, ctx);
        if ist.is_none() {
            fix
        } else {
            cons(cons(cons(sym("bce_ltconst"), iname), cons(ist, k)), fix)
        }
    }
}

/// Transitively copy `src <= len v` facts to `dst` when a branch proves `dst <= src`.
pub fn xa_bce_copy_lelen_loop(dst: Val, dstst: Val, src: Val, scan: Val, fix: Val, ctx: Val) -> Val {
    if scan.is_none() {
        fix
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if (pairp(ek) &&
            (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
            (tail(ek) == src)) {
            let val = tail(ent);
            let vn = nth(1, val);
            let nf = if (al_truthy(xa_bce_stamp_ok_p(src, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(vn, nth(2, val), ctx))) {
                xa_bce_add_lelen(dst, vn, dstst, fix, ctx)
            } else {
                fix
            };
            xa_bce_copy_lelen_loop(dst, dstst, src, tail(scan), nf, ctx)
        } else {
            xa_bce_copy_lelen_loop(dst, dstst, src, tail(scan), fix, ctx)
        }
    }
}

/// Match an index-plus-small-offset expression `(+ i k)` or `(fx+ i k)` (`1 <= k <= 16`) for offset-BCE proofs.
pub fn xa_bce_off_plus_k(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr)) && (xa_list_len(tail(expr)) == 2)) {
        let hn = head(expr).to_string();
        if (((hn == "fx+") || (hn == "+")) && al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
            let a0 = nth(1, expr);
            let a1 = nth(2, expr);
            let isfx = (hn == "fx+");
            if (symbolp(a0) && numberp(a1) && (a1 >= 1) && (a1 <= 16)) {
                vec![isfx, a0.to_string(), a1]
            } else if (numberp(a0) && (a0 >= 1) && (a0 <= 16) && symbolp(a1)) {
                vec![isfx, a1.to_string(), a0]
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

/// Record an offset BCE fact proving `i + k < len v` for loop unrolling and adjacent-element accesses.
pub fn xa_bce_add_offltlen(iname: Val, vname: Val, k: Val, isfx: Val, fix: Val, ctx: Val) -> Val {
    let ist = xa_bce_var_stamp(iname, ctx);
    let vst = xa_bce_var_stamp(vname, ctx);
    if (ist.is_none() || vst.is_none()) {
        fix
    } else {
        cons(cons(cons(sym("bce_offltlen"), vec![iname, vname, k]), vec![ist, vst, isfx]), fix)
    }
}

/// Record a relational offset BCE fact proving `i + k < n`.
pub fn xa_bce_add_offltvar(iname: Val, nname: Val, k: Val, isfx: Val, fix: Val, ctx: Val) -> Val {
    let ist = xa_bce_var_stamp(iname, ctx);
    let nst = xa_bce_var_stamp(nname, ctx);
    if (ist.is_none() || nst.is_none()) {
        fix
    } else {
        cons(cons(cons(sym("bce_offltvar"), vec![iname, nname, k]), vec![ist, nst, isfx]), fix)
    }
}

/// Match `(- (len v) k)` or `(- n k)` on the RHS of a comparison so `<` / `<=` still proves in-bounds access.
pub fn xa_bce_rhs_len_minus_k(expr: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr)) && (xa_list_len(tail(expr)) == 2)) {
        let hn = head(expr).to_string();
        if (((hn == "fx-") || (hn == "-")) && al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
            let a0 = nth(1, expr);
            let k = nth(2, expr);
            if (numberp(k) && (k >= 1) && (k <= 1000000)) {
                let lv = xa_bce_len_arg(a0, ctx, mod_);
                if (!lv.is_none()) {
                    cons(sym("len"), lv)
                } else if (symbolp(a0) && al_truthy(xa_bce_ge0_p(a0.to_string(), fix, ctx))) {
                    cons(sym("var"), a0.to_string())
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

/// Normalize a comparison builtin and branch polarity (true/false) into a canonical relational operator (`lt`/`le`/`gt`/`ge`/`eq`).
pub fn xa_bce_cmp_op(hn: Val, wt: Val) -> Val {
    if ((hn == "fx<") || (hn == "<")) {
        if al_truthy(wt) {
            sym("lt")
        } else {
            sym("ge")
        }
    } else if ((hn == "fx<=") || (hn == "<=")) {
        if al_truthy(wt) {
            sym("le")
        } else {
            sym("gt")
        }
    } else if ((hn == "fx>") || (hn == ">")) {
        if al_truthy(wt) {
            sym("gt")
        } else {
            sym("le")
        }
    } else if ((hn == "fx>=") || (hn == ">=")) {
        if al_truthy(wt) {
            sym("ge")
        } else {
            sym("lt")
        }
    } else if (al_truthy(wt) && ((hn == "fx=") || (hn == "="))) {
        sym("eq")
    } else {
        None
    }
}

/// Harvest BCE facts (`>= 0`, `< len`, `< var`, `< const`, `i+k < len`, minlen) from a strict `<` condition.
pub fn xa_bce_apply_lt(e1: Val, e2: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && al_truthy(xa_fixnum_fits(e1))) {
        if ((e1 >= -1) && symbolp(e2)) {
            let f1 = xa_bce_add_ge0(e2.to_string(), fix, ctx);
            if ((e1 >= 0) && (e1 < 1000000)) {
                xa_bce_add_geconst(e2.to_string(), (e1 + 1), f1, ctx)
            } else {
                f1
            }
        } else {
            let lv = (if (e1 >= 0) { xa_bce_len_arg(e2, ctx, mod_) } else { None });
            if lv.is_none() {
                fix
            } else {
                xa_bce_add_minlen(lv, (e1 + 1), fix, ctx)
            }
        }
    } else if symbolp(e1) {
        let inm = e1.to_string();
        let lv = xa_bce_len_arg(e2, ctx, mod_);
        if (!lv.is_none()) {
            let ist = xa_bce_var_stamp(inm, ctx);
            xa_bce_add_lelen(inm, lv, ist, xa_bce_add_ltlen(inm, lv, fix, ctx), ctx)
        } else if symbolp(e2) {
            xa_bce_add_ltvar(inm, e2.to_string(), fix, ctx)
        } else if (numberp(e2) && (e2 >= 1) && (e2 <= 1000000)) {
            xa_bce_add_ltconst(inm, e2, fix, ctx)
        } else {
            let mk = xa_bce_rhs_len_minus_k(e2, fix, ctx, mod_);
            if mk.is_none() {
                fix
            } else if al_eq(head(mk), sym("len")) {
                let ist = xa_bce_var_stamp(inm, ctx);
                xa_bce_add_lelen(inm, tail(mk), ist, xa_bce_add_ltlen(inm, tail(mk), fix, ctx), ctx)
            } else {
                xa_bce_add_ltvar(inm, tail(mk), fix, ctx)
            }
        }
    } else {
        let okp = xa_bce_off_plus_k(e1, ctx, mod_);
        if okp.is_none() {
            fix
        } else {
            let isfx = nth(0, okp);
            let inm = nth(1, okp);
            let k = nth(2, okp);
            let lv = xa_bce_len_arg(e2, ctx, mod_);
            if (!lv.is_none()) {
                xa_bce_add_offltlen(inm, lv, k, isfx, fix, ctx)
            } else if symbolp(e2) {
                xa_bce_add_offltvar(inm, e2.to_string(), k, isfx, fix, ctx)
            } else {
                fix
            }
        }
    }
}

/// Harvest BCE facts (`>= 0`, `<= len`, transitive `<=`, minlen, `< const`) from a non-strict `<=` condition.
pub fn xa_bce_apply_le(e1: Val, e2: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && al_truthy(xa_fixnum_fits(e1))) {
        if ((e1 >= 0) && symbolp(e2)) {
            let f1 = xa_bce_add_ge0(e2.to_string(), fix, ctx);
            if ((e1 >= 1) && (e1 <= 1000000)) {
                xa_bce_add_geconst(e2.to_string(), e1, f1, ctx)
            } else {
                f1
            }
        } else {
            let lv = (if (e1 >= 1) { xa_bce_len_arg(e2, ctx, mod_) } else { None });
            if lv.is_none() {
                fix
            } else {
                xa_bce_add_minlen(lv, e1, fix, ctx)
            }
        }
    } else if symbolp(e1) {
        let inm = e1.to_string();
        let lv = xa_bce_len_arg(e2, ctx, mod_);
        if (!lv.is_none()) {
            xa_bce_add_lelen(inm, lv, xa_bce_var_stamp(inm, ctx), fix, ctx)
        } else if symbolp(e2) {
            xa_bce_copy_lelen_loop(inm, xa_bce_var_stamp(inm, ctx), e2.to_string(), fix, fix, ctx)
        } else if (numberp(e2) && (e2 >= 0) && (e2 < 1000000)) {
            xa_bce_add_ltconst(inm, (e2 + 1), fix, ctx)
        } else {
            let mk = xa_bce_rhs_len_minus_k(e2, fix, ctx, mod_);
            if mk.is_none() {
                fix
            } else if al_eq(head(mk), sym("len")) {
                let ist = xa_bce_var_stamp(inm, ctx);
                xa_bce_add_lelen(inm, tail(mk), ist, xa_bce_add_ltlen(inm, tail(mk), fix, ctx), ctx)
            } else {
                xa_bce_add_ltvar(inm, tail(mk), fix, ctx)
            }
        }
    } else {
        fix
    }
}

/// Harvest non-negativity, constant lower bounds, and `n == len v` facts from an equality guard.
pub fn xa_bce_apply_eq(e1: Val, e2: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if (symbolp(e1) && numberp(e2) && (e2 >= 0) && al_truthy(xa_fixnum_fits(e2))) {
        let f1 = xa_bce_add_ge0(e1.to_string(), fix, ctx);
        if ((e2 >= 1) && (e2 <= 1000000)) {
            xa_bce_add_geconst(e1.to_string(), e2, f1, ctx)
        } else {
            f1
        }
    } else if (symbolp(e2) && numberp(e1) && (e1 >= 0) && al_truthy(xa_fixnum_fits(e1))) {
        let f1 = xa_bce_add_ge0(e2.to_string(), fix, ctx);
        if ((e1 >= 1) && (e1 <= 1000000)) {
            xa_bce_add_geconst(e2.to_string(), e1, f1, ctx)
        } else {
            f1
        }
    } else {
        let lv2 = (if symbolp(e1) { xa_bce_len_arg(e2, ctx, mod_) } else { None });
        if (!lv2.is_none()) {
            let nst = xa_bce_var_stamp(e1.to_string(), ctx);
            xa_bce_add_leneq(e1.to_string(), lv2, nst, xa_bce_add_ge0(e1.to_string(), fix, ctx), ctx)
        } else {
            let lv1 = (if symbolp(e2) { xa_bce_len_arg(e1, ctx, mod_) } else { None });
            if (!lv1.is_none()) {
                let nst = xa_bce_var_stamp(e2.to_string(), ctx);
                xa_bce_add_leneq(e2.to_string(), lv1, nst, xa_bce_add_ge0(e2.to_string(), fix, ctx), ctx)
            } else {
                fix
            }
        }
    }
}

/// Extract BCE bounds facts from an unshadowed binary comparison predicate under the given branch polarity.
pub fn xa_bce_apply_cmp(hn: Val, args: Val, wt: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if ((!(xa_list_len(args) == 2)) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
        fix
    } else {
        let cop = xa_bce_cmp_op(hn, wt);
        if cop.is_none() {
            fix
        } else {
            let e1 = head(args);
            let e2 = nth(1, args);
            if al_eq(cop, sym("lt")) {
                xa_bce_apply_lt(e1, e2, fix, ctx, mod_)
            } else if al_eq(cop, sym("gt")) {
                xa_bce_apply_lt(e2, e1, fix, ctx, mod_)
            } else if al_eq(cop, sym("le")) {
                xa_bce_apply_le(e1, e2, fix, ctx, mod_)
            } else if al_eq(cop, sym("ge")) {
                xa_bce_apply_le(e2, e1, fix, ctx, mod_)
            } else {
                xa_bce_apply_eq(e1, e2, fix, ctx, mod_)
            }
        }
    }
}

/// Push a list of sub-conditions with a shared truth polarity onto the flow-narrowing worklist.
pub fn xa_bce_push_list<A, B>(xs: Vec<A>, wt: B, wl: XaCompExprPairList<A, B>) -> XaCompExprPairList<A, B> {
    if xs.is_none() {
        wl
    } else {
        xa_bce_push_list(tail(xs), wt, cons(cons(head(xs), wt), wl))
    }
}

/// Record a flow-sensitive fact proving an immutable unboxed local variable is non-nil (`!= 7`).
pub fn xa_bce_add_nonnil(vname: Val, fix: Val, ctx: Val) -> Val {
    let st = xa_bce_var_stamp(vname, ctx);
    if st.is_none() {
        fix
    } else {
        cons(cons(cons(sym("bce_nonnil"), vname), st), fix)
    }
}

/// Check whether an expression is a stamped local variable currently proven non-nil (`!= 7`).
pub fn xa_bce_nonnil_p(expr: Val, ctx: Val) -> Val {
    let fix = xa_fnctx_xfcfix(ctx);
    if (symbolp(expr).is_none() || fix.is_none()) {
        None
    } else {
        let vn = expr.to_string();
        let st = xa_lex_lookup(cons(sym("bce_nonnil"), vn), fix);
        (if (!st.is_none()) { xa_bce_stamp_ok_p(vn, st, ctx) } else { None })
    }
}

/// Record a flow-sensitive fact proving an immutable unboxed local variable is a boxed vector (tag 5, subtag 104).
pub fn xa_bce_add_bvec(vname: Val, fix: Val, ctx: Val) -> Val {
    let st = xa_bce_var_stamp(vname, ctx);
    if st.is_none() {
        fix
    } else {
        cons(cons(cons(sym("bce_bvec"), vname), st), fix)
    }
}

/// Check whether an expression is a stamped local variable proven to be a boxed vector (subtag 104) under `-O2`.
pub fn xa_bce_bvec_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() || symbolp(expr).is_none()) {
        None
    } else {
        let fix = xa_fnctx_xfcfix(ctx);
        if fix.is_none() {
            None
        } else {
            let vn = expr.to_string();
            let st = xa_lex_lookup(cons(sym("bce_bvec"), vn), fix);
            (if (!st.is_none()) { xa_bce_stamp_ok_p(vn, st, ctx) } else { None })
        }
    }
}

/// Check whether a builtin name is an unshadowed unary car/cdr accessor whose success on a non-nil value proves `pair`.
pub fn xa_narrow_carcdr_p(hn: Val) -> Val {
    (
        (hn == "car") ||
        ((hn == "cdr") || ((hn == "caar") || ((hn == "cadr") || ((hn == "cdar") || (hn == "cddr")))))
    )
}

/// Check whether a builtin name is a unary predicate/accessor whose argument evaluates unconditionally.
pub fn xa_narrow_uncond_unary_p(hn: Val) -> Val {
    (
        (hn == "not") ||
        (
            (hn == "null") ||
            (
                (hn == "pairp") ||
                (
                    (hn == "symbolp") ||
                    ((hn == "numberp") || ((hn == "stringp") || ((hn == "vecp") || (hn == "mapp"))))
                )
            )
        )
    )
}

/// Check whether a builtin name is a binary comparison/arithmetic op whose both operands evaluate unconditionally.
pub fn xa_narrow_uncond_bin_p(hn: Val) -> Val {
    (
        (hn == "eq") ||
        (
            (hn == "equal") ||
            (
                (hn == "=") ||
                (
                    (hn == "<") ||
                    (
                        (hn == ">") ||
                        (
                            (hn == "<=") ||
                            (
                                (hn == ">=") ||
                                (
                                    (hn == "fx=") ||
                                    (
                                        (hn == "fx<") ||
                                        (
                                            (hn == "fx>") ||
                                            (
                                                (hn == "fx<=") ||
                                                (
                                                    (hn == "fx>=") ||
                                                    (
                                                        (hn == "+") ||
                                                        ((hn == "-") || ((hn == "*") || ((hn == "fx+") || ((hn == "fx-") || (hn == "fx*")))))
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
}

/// Tail-recursively narrow non-nil locals to `pair` when a test unconditionally evaluates `(car/cdr v)` before branching.
pub fn xa_narrow_must_carcdr_loop(wl: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        fix
    } else {
        let e = head(wl);
        let rem = tail(wl);
        if (pairp(e).is_none() || symbolp(head(e)).is_none()) {
            xa_narrow_must_carcdr_loop(rem, fix, ctx, mod_)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if (al_truthy(xa_narrow_carcdr_p(hn)) &&
                pairp(args) &&
                tail(args).is_none() &&
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
                let a0 = head(args);
                let nfix = if (symbolp(a0) && al_truthy(xa_bce_nonnil_p(a0, ctx))) {
                    {
                        let vn = a0.to_string();
                        let cur = xa_lex_lookup(vn, fix);
                        if (cur.is_none() || (cur == 0)) {
                            cons(cons(vn, "pair"), fix)
                        } else {
                            fix
                        }
                    }
                } else {
                    fix
                };
                xa_narrow_must_carcdr_loop(cons(a0, rem), nfix, ctx, mod_)
            } else if (((hn == "and") || (hn == "or")) && pairp(args)) {
                xa_narrow_must_carcdr_loop(cons(head(args), rem), fix, ctx, mod_)
            } else if (al_truthy(xa_narrow_uncond_unary_p(hn)) &&
                pairp(args) &&
                tail(args).is_none() &&
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
                xa_narrow_must_carcdr_loop(cons(head(args), rem), fix, ctx, mod_)
            } else if (al_truthy(xa_narrow_uncond_bin_p(hn)) &&
                pairp(args) &&
                pairp(tail(args)) &&
                tail(tail(args)).is_none() &&
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
                xa_narrow_must_carcdr_loop(cons(head(args), cons(nth(1, args), rem)), fix, ctx, mod_)
            } else {
                xa_narrow_must_carcdr_loop(rem, fix, ctx, mod_)
            }
        }
    }
}

/// Worklist pass that decomposes `and`/`or`/`not`/`null`, type predicates, and comparisons to narrow types and BCE facts.
pub fn xa_narrow_fix_loop(wl: Val, fix: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        fix
    } else {
        let item = head(wl);
        let rem = tail(wl);
        let e = (if pairp(item) { head(item) } else { item });
        let wt = (if pairp(item) { tail(item) } else { true });
        if (al_truthy(wt) && symbolp(e) && (!(al_eq(e, true))) && (!e.is_none())) {
            let vn = e.to_string();
            let cur = xa_lex_lookup(vn, fix);
            let nfix = (if (cur.is_none() || (cur == 0)) { xa_bce_add_nonnil(vn, fix, ctx) } else { fix });
            xa_narrow_fix_loop(rem, nfix, ctx, mod_)
        } else if (pairp(e).is_none() || symbolp(head(e)).is_none()) {
            xa_narrow_fix_loop(rem, fix, ctx, mod_)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if (al_truthy(wt) && (hn == "and")) {
                xa_narrow_fix_loop(xa_bce_push_list(reverse(args), true, rem), fix, ctx, mod_)
            } else if (wt.is_none() && (hn == "or")) {
                xa_narrow_fix_loop(xa_bce_push_list(reverse(args), None, rem), fix, ctx, mod_)
            } else if (((hn == "not") || (hn == "null")) &&
                pairp(args) &&
                tail(args).is_none() &&
                al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
                xa_narrow_fix_loop(cons(cons(head(args), wt.is_none()), rem), fix, ctx, mod_)
            } else {
                let nt = if (al_truthy(wt) &&
                        pairp(args) &&
                        tail(args).is_none() &&
                        al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_))) {
                    xa_narrow_pred_type(hn)
                } else {
                    None
                };
                if ((!nt.is_none()) && symbolp(head(args))) {
                    let vn = head(args).to_string();
                    let nfix = if ((xa_lex_lookup(vn, xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                            (xa_avl_get(vn, xa_fnctx_xfcmut(ctx))).is_none() &&
                            al_truthy({
                                let cur = xa_lex_lookup(vn, fix);
                                (cur.is_none() || (cur == 0))
                            })) {
                        cons(cons(vn, nt), fix)
                    } else {
                        fix
                    };
                    xa_narrow_fix_loop(rem, nfix, ctx, mod_)
                } else {
                    xa_narrow_fix_loop(rem, xa_bce_apply_cmp(hn, args, wt, fix, ctx, mod_), ctx, mod_)
                }
            }
        }
    }
}

/// Derive a narrowed context carrying type and BCE facts implied when a branch test evaluates truthy.
pub fn xa_narrow_ctx_for_test(tst: Val, ctx: Val, mod_: Val) -> Val {
    let oldfix = xa_fnctx_xfcfix(ctx);
    let fix1 = xa_narrow_fix_loop(vec![cons(tst, true)], oldfix, ctx, mod_);
    let newfix = if (pairp(tst) && (!oldfix.is_none())) {
        xa_narrow_must_carcdr_loop(vec![tst], fix1, ctx, mod_)
    } else {
        fix1
    };
    if al_eq(newfix, oldfix) {
        ctx
    } else {
        xa_ctx_with_fix(ctx, newfix)
    }
}

/// Derive a narrowed context carrying BCE facts implied when a branch test evaluates falsy.
pub fn xa_narrow_ctx_for_false(tst: Val, ctx: Val, mod_: Val) -> Val {
    let oldfix = xa_fnctx_xfcfix(ctx);
    let fix1 = xa_narrow_fix_loop(vec![cons(tst, None)], oldfix, ctx, mod_);
    let newfix = if (pairp(tst) && (!oldfix.is_none())) {
        xa_narrow_must_carcdr_loop(vec![tst], fix1, ctx, mod_)
    } else {
        fix1
    };
    if al_eq(newfix, oldfix) {
        ctx
    } else {
        xa_ctx_with_fix(ctx, newfix)
    }
}

/// Check whether a variable name appears among a list of `let` binding pairs (used to detect shadowing).
pub fn xa_bce_name_in_bnds_p(nm: Val, bnds: Val) -> Val {
    if bnds.is_none() {
        None
    } else {
        let b = head(bnds);
        if (pairp(b) && symbolp(head(b)) && (head(b).to_string() == nm)) {
            true
        } else {
            xa_bce_name_in_bnds_p(nm, tail(bnds))
        }
    }
}

/// Check whether a variable name appears in a list of normalized binding tuples.
pub fn xa_bce_name_in_pairs_p(nm: Val, pairs: Val) -> Val {
    if pairs.is_none() {
        None
    } else if (nth(0, head(pairs)) == nm) {
        true
    } else {
        xa_bce_name_in_pairs_p(nm, tail(pairs))
    }
}

/// Detect an unshadowed indexed container read `(at/byte/vec-ref v i)` whose success proves `i < len v` afterward.
pub fn xa_bce_add_bnd_read_pair(urhs: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(urhs).is_none() || symbolp(head(urhs)).is_none() || (!(xa_list_len(tail(urhs)) == 2))) {
        None
    } else {
        let hn = head(urhs).to_string();
        if (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() {
            None
        } else {
            let a0 = nth(1, urhs);
            let a1 = nth(2, urhs);
            if (symbolp(a0).is_none() || symbolp(a1).is_none()) {
                None
            } else if ((hn == "byte") ||
                (hn == "char-code-at") ||
                (hn == "vec-ref") ||
                (hn == "i64-vec-ref") ||
                (hn == "f64-vec-ref") ||
                (hn == "f32-vec-ref") ||
                (hn == "i32-vec-ref") ||
                (hn == "u8-vec-ref")) {
                cons(a1.to_string(), a0.to_string())
            } else if (hn == "at") {
                let t0 = xa_expr_type(a0, ctx, mod_);
                if ((t0 == "str") ||
                    (t0 == "vec") ||
                    (t0 == "i64-vec") ||
                    (t0 == "f64-vec") ||
                    (t0 == "f32-vec") ||
                    (t0 == "i32-vec") ||
                    (t0 == "u8-vec") ||
                    al_truthy(xa_boxed_vec_type_p(t0, mod_))) {
                    cons(a1.to_string(), a0.to_string())
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Transfer `i + k < len v` / `i + k < n` facts onto a new local bound to `i + k` when `i` is non-negative and bounded.
pub fn xa_bce_inherit_off_loop(vname: Val, vst: Val, iname: Val, k: Val, scan: Val, fix: Val, ctx_rhs: Val) -> Val {
    if scan.is_none() {
        fix
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if pairp(ek) {
            if (al_eq(head(ek), sym("bce_offltlen")) && pairp(tail(ek)) && (nth(0, tail(ek)) == iname)) {
                let kd = tail(ek);
                let kp = nth(2, kd);
                let val = tail(ent);
                let nf = if ((kp >= k) &&
                        al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx_rhs)) &&
                        al_truthy(xa_bce_stamp_ok_p(nth(1, kd), nth(1, val), ctx_rhs)) &&
                        ((nth(2, val)).is_none() ||
                            al_truthy(xa_bce_var_bounded_p(iname, xa_fnctx_xfcfix(ctx_rhs), ctx_rhs)))) {
                    cons(
                        cons(cons(sym("bce_lelen"), vname), vec![vst, nth(1, kd), nth(1, val)]),
                        cons(cons(cons(sym("bce_ltlen"), cons(vname, nth(1, kd))), cons(vst, nth(1, val))), fix)
                    )
                } else {
                    fix
                };
                xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), nf, ctx_rhs)
            } else if (al_eq(head(ek), sym("bce_offltvar")) && pairp(tail(ek)) && (nth(0, tail(ek)) == iname)) {
                let kd = tail(ek);
                let kp = nth(2, kd);
                let val = tail(ent);
                let nf = if ((kp >= k) &&
                        al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx_rhs)) &&
                        al_truthy(xa_bce_stamp_ok_p(nth(1, kd), nth(1, val), ctx_rhs)) &&
                        ((nth(2, val)).is_none() ||
                            al_truthy(xa_bce_var_bounded_p(iname, xa_fnctx_xfcfix(ctx_rhs), ctx_rhs)))) {
                    cons(cons(cons(sym("bce_ltvar"), cons(vname, nth(1, kd))), cons(vst, nth(1, val))), fix)
                } else {
                    fix
                };
                xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), nf, ctx_rhs)
            } else {
                xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), fix, ctx_rhs)
            }
        } else {
            xa_bce_inherit_off_loop(vname, vst, iname, k, tail(scan), fix, ctx_rhs)
        }
    }
}

/// Augment the fix/BCE table on a new local binding from non-negative literals, `(len v)`, successful reads, or `i + k` offsets.
pub fn xa_bce_add_bnd_chk(vname: Val, loc: Val, rhs: Val, ctx_rhs: Val, cur_env: Val, cur_fix: Val, shadp: Val, mod_: Val) -> Val {
    let fix0 = xa_uq_fix_extend(vname, rhs, xa_cg_arena_depth(ctx_rhs), cur_fix);
    let urhs = (if al_truthy(xa_uq_wrap_p(rhs)) { nth(1, tail(rhs)) } else { rhs });
    let chkctx = xa_ctx_with_fix(xa_ctx_with_env(ctx_rhs, cur_env), fix0);
    let vst = xa_bce_var_stamp(vname, chkctx);
    if vst.is_none() {
        fix0
    } else if (numberp(urhs) && (urhs >= 0) && al_truthy(xa_fixnum_fits(urhs))) {
        cons(cons(cons(sym("bce_ge0"), vname), vst), fix0)
    } else {
        let lv = xa_bce_len_arg(urhs, ctx_rhs, mod_);
        if (!lv.is_none()) {
            let f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0);
            if al_truthy(shadp) {
                f1
            } else {
                xa_bce_add_leneq(vname, lv, vst, f1, ctx_rhs)
            }
        } else {
            let rp = xa_bce_add_bnd_read_pair(urhs, ctx_rhs, mod_);
            if (!rp.is_none()) {
                xa_bce_add_ltlen(head(rp), tail(rp), fix0, ctx_rhs)
            } else {
                let okp = xa_bce_off_plus_k(urhs, ctx_rhs, mod_);
                if okp.is_none() {
                    fix0
                } else {
                    let inm = nth(1, okp);
                    let k = nth(2, okp);
                    let rfix = xa_fnctx_xfcfix(ctx_rhs);
                    if ((xa_lex_lookup(inm, rfix) == 1) &&
                        al_truthy(xa_bce_ge0_p(inm, rfix, ctx_rhs)) &&
                        ((nth(0, okp)).is_none() || al_truthy(xa_bce_var_bounded_p(inm, rfix, ctx_rhs)))) {
                        let f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0);
                        xa_bce_inherit_off_loop(vname, vst, inm, k, rfix, f1, ctx_rhs)
                    } else {
                        fix0
                    }
                }
            }
        }
    }
}

/// Convenience wrapper around `xa-bce-add-bnd-chk` when the bound length source is not shadowed in the same `let`.
pub fn xa_bce_add_bnd(vname: Val, loc: Val, rhs: Val, ctx_rhs: Val, cur_env: Val, cur_fix: Val, mod_: Val) -> Val {
    xa_bce_add_bnd_chk(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, None, mod_)
}

/// Iteratively propagate BCE and FBIP uniqueness facts for all parallel `let` bindings while respecting mutual shadowing.
pub fn xa_bce_narrow_let_loop(bnds: Val, allbnds: Val, origctx: Val, origfix: Val, ctx: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        ctx
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none()) {
            xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, ctx, mod_)
        } else {
            let vn = head(b).to_string();
            if al_truthy(xa_bce_name_in_bnds_p(vn, tail(bnds))) {
                xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, ctx, mod_)
            } else {
                let loc = xa_lex_lookup(vn, xa_fnctx_xfcenv(ctx));
                let rhsctx = xa_ctx_with_fix(origctx, origfix);
                let rhs = nth(1, b);
                let urhs = (if al_truthy(xa_uq_wrap_p(rhs)) { nth(1, tail(rhs)) } else { rhs });
                let lv = xa_bce_len_arg(urhs, rhsctx, mod_);
                let shadp = (if lv.is_none() { None } else { xa_bce_name_in_bnds_p(lv, allbnds) });
                let nfix = xa_bce_add_bnd_chk(vn, loc, rhs, rhsctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), shadp, mod_);
                xa_bce_narrow_let_loop(tail(bnds), allbnds, origctx, origfix, xa_ctx_with_fix(ctx, nfix), mod_)
            }
        }
    }
}

/// Entry point to enrich a `let` body context with BCE and uniqueness facts derived from all binding RHS expressions.
pub fn xa_bce_narrow_let(bnds: Val, origctx: Val, origfix: Val, ctx: Val, mod_: Val) -> Val {
    xa_bce_narrow_let_loop(bnds, bnds, origctx, origfix, ctx, mod_)
}

/// Query whether a local variable has a valid unshadowed BCE proof of non-negativity (`>= 0`).
pub fn xa_bce_ge0_p(iname: Val, fix: Val, ctx: Val) -> Val {
    let st = xa_lex_lookup(cons(sym("bce_ge0"), iname), fix);
    xa_bce_stamp_ok_p(iname, st, ctx)
}

/// Check whether variable `n` is proven to satisfy `n == len v` or `n <= len v` for target container `v`.
pub fn xa_bce_n_has_v_loop(nname: Val, vname: Val, scan: Val, ctx: Val) -> Val {
    if scan.is_none() {
        None
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if (pairp(ek) &&
            (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
            (tail(ek) == nname)) {
            let val = tail(ent);
            if ((nth(1, val) == vname) &&
                al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) &&
                al_truthy(xa_bce_stamp_ok_p(vname, nth(2, val), ctx))) {
                true
            } else {
                xa_bce_n_has_v_loop(nname, vname, tail(scan), ctx)
            }
        } else {
            xa_bce_n_has_v_loop(nname, vname, tail(scan), ctx)
        }
    }
}

/// Check whether a variable has any valid upper bound (container length or constant) preventing fixnum overflow on `+ k`.
pub fn xa_bce_n_has_any_len_p(nname: Val, scan: Val, ctx: Val) -> Val {
    if scan.is_none() {
        None
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if pairp(ek) {
            let tag = head(ek);
            if ((al_eq(tag, sym("bce_leneq")) || al_eq(tag, sym("bce_lelen"))) && (tail(ek) == nname)) {
                let val = tail(ent);
                if (al_truthy(xa_bce_stamp_ok_p(nname, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(nth(1, val), nth(2, val), ctx))) {
                    true
                } else {
                    xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
                }
            } else if (al_eq(tag, sym("bce_ltlen")) && pairp(tail(ek)) && (head(tail(ek)) == nname)) {
                let val = tail(ent);
                if (al_truthy(xa_bce_stamp_ok_p(nname, head(val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(tail(tail(ek)), tail(val), ctx))) {
                    true
                } else {
                    xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
                }
            } else if (al_eq(tag, sym("bce_ltconst")) && (tail(ek) == nname)) {
                if al_truthy(xa_bce_stamp_ok_p(nname, head(tail(ent)), ctx)) {
                    true
                } else {
                    xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
                }
            } else {
                xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
            }
        } else {
            xa_bce_n_has_any_len_p(nname, tail(scan), ctx)
        }
    }
}

/// Scan BCE facts to prove a variable has a small upper bound (direct length, constant, or via a bounded variable).
pub fn xa_bce_var_bounded_loop(iname: Val, scan: Val, allfix: Val, ctx: Val) -> Val {
    if scan.is_none() {
        None
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if pairp(ek) {
            let tag = head(ek);
            if ((al_eq(tag, sym("bce_leneq")) || al_eq(tag, sym("bce_lelen"))) && (tail(ek) == iname)) {
                let val = tail(ent);
                if (al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(nth(1, val), nth(2, val), ctx))) {
                    true
                } else {
                    xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
                }
            } else if (al_eq(tag, sym("bce_ltlen")) && pairp(tail(ek)) && (head(tail(ek)) == iname)) {
                let val = tail(ent);
                if (al_truthy(xa_bce_stamp_ok_p(iname, head(val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(tail(tail(ek)), tail(val), ctx))) {
                    true
                } else {
                    xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
                }
            } else if (al_eq(tag, sym("bce_ltconst")) && (tail(ek) == iname)) {
                if al_truthy(xa_bce_stamp_ok_p(iname, head(tail(ent)), ctx)) {
                    true
                } else {
                    xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
                }
            } else if (al_eq(tag, sym("bce_ltvar")) && pairp(tail(ek)) && (head(tail(ek)) == iname)) {
                let nnm = tail(tail(ek));
                let pair = tail(ent);
                if (al_truthy(xa_bce_stamp_ok_p(iname, head(pair), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(nnm, tail(pair), ctx)) &&
                    al_truthy(xa_bce_n_has_any_len_p(nnm, allfix, ctx))) {
                    true
                } else {
                    xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
                }
            } else {
                xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
            }
        } else {
            xa_bce_var_bounded_loop(iname, tail(scan), allfix, ctx)
        }
    }
}

/// Predicate proving an index variable is bounded above so `fx+ i k` cannot wrap around fixnum limits.
pub fn xa_bce_var_bounded_p(iname: Val, fix: Val, ctx: Val) -> Val {
    xa_bce_var_bounded_loop(iname, fix, fix, ctx)
}

/// Prove `i < len v` transitively by matching `i < n` against a recorded `n <= len v` fact.
pub fn xa_bce_ltvar_matches_v_loop(vname: Val, iname: Val, scan: Val, allfix: Val, ctx: Val) -> Val {
    if scan.is_none() {
        None
    } else {
        let ent = head(scan);
        let k = head(ent);
        if (pairp(k) && al_eq(head(k), sym("bce_ltvar")) && pairp(tail(k)) && (head(tail(k)) == iname)) {
            let nnm = tail(tail(k));
            let pair = tail(ent);
            if (al_truthy(xa_bce_stamp_ok_p(iname, head(pair), ctx)) &&
                al_truthy(xa_bce_stamp_ok_p(nnm, tail(pair), ctx)) &&
                al_truthy(xa_bce_n_has_v_loop(nnm, vname, allfix, ctx))) {
                true
            } else {
                xa_bce_ltvar_matches_v_loop(vname, iname, tail(scan), allfix, ctx)
            }
        } else {
            xa_bce_ltvar_matches_v_loop(vname, iname, tail(scan), allfix, ctx)
        }
    }
}

/// Prove `i + k < len v` from `bce_offltlen` or transitive `bce_offltvar` facts with stronger-or-equal offset.
pub fn xa_bce_off_inbounds_loop(vname: Val, iname: Val, k: Val, scan: Val, allfix: Val, ctx: Val) -> Val {
    if scan.is_none() {
        None
    } else {
        let ent = head(scan);
        let ek = head(ent);
        if pairp(ek) {
            let tag = head(ek);
            if (al_eq(tag, sym("bce_offltlen")) && pairp(tail(ek)) && (nth(0, tail(ek)) == iname)) {
                let kd = tail(ek);
                let val = tail(ent);
                if ((nth(1, kd) == vname) &&
                    (nth(2, kd) >= k) &&
                    al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(vname, nth(1, val), ctx)) &&
                    ((nth(2, val)).is_none() || al_truthy(xa_bce_var_bounded_p(iname, allfix, ctx)))) {
                    true
                } else {
                    xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
                }
            } else if (al_eq(tag, sym("bce_offltvar")) && pairp(tail(ek)) && (nth(0, tail(ek)) == iname)) {
                let kd = tail(ek);
                let nnm = nth(1, kd);
                let val = tail(ent);
                if ((nth(2, kd) >= k) &&
                    al_truthy(xa_bce_stamp_ok_p(iname, nth(0, val), ctx)) &&
                    al_truthy(xa_bce_stamp_ok_p(nnm, nth(1, val), ctx)) &&
                    ((nth(2, val)).is_none() || al_truthy(xa_bce_var_bounded_p(iname, allfix, ctx))) &&
                    al_truthy(xa_bce_n_has_v_loop(nnm, vname, allfix, ctx))) {
                    true
                } else {
                    xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
                }
            } else {
                xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
            }
        } else {
            xa_bce_off_inbounds_loop(vname, iname, k, tail(scan), allfix, ctx)
        }
    }
}

/// Top-level BCE query proving a container access `(v, i)` is provably in-bounds for constant, variable, or `i + k` indices.
pub fn xa_bce_inbounds_p(vexpr: Val, iexpr: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(vexpr).is_none() {
        None
    } else {
        let vname = vexpr.to_string();
        if (xa_bce_var_stamp(vname, ctx)).is_none() {
            None
        } else {
            let fix = xa_fnctx_xfcfix(ctx);
            if (numberp(iexpr) && (iexpr >= 0) && (iexpr <= 1000000)) {
                let ml = xa_lex_lookup(cons(sym("bce_minlen"), vname), fix);
                if (!ml.is_none()) {
                    (if al_truthy(xa_bce_stamp_ok_p(vname, head(ml), ctx)) { (iexpr < tail(ml)) } else { None })
                } else {
                    None
                }
            } else if symbolp(iexpr) {
                if (xa_expr_fixnum_p(iexpr, ctx, mod_)).is_none() {
                    None
                } else {
                    let iname = iexpr.to_string();
                    if (xa_bce_ge0_p(iname, fix, ctx)).is_none() {
                        None
                    } else {
                        let lt = xa_lex_lookup(cons(sym("bce_ltlen"), cons(iname, vname)), fix);
                        if ((!lt.is_none()) &&
                            al_truthy(xa_bce_stamp_ok_p(iname, head(lt), ctx)) &&
                            al_truthy(xa_bce_stamp_ok_p(vname, tail(lt), ctx))) {
                            true
                        } else {
                            xa_bce_ltvar_matches_v_loop(vname, iname, fix, fix, ctx)
                        }
                    }
                }
            } else {
                let okp = xa_bce_off_plus_k(iexpr, ctx, mod_);
                if okp.is_none() {
                    None
                } else {
                    let iname = nth(1, okp);
                    let k = nth(2, okp);
                    if ((xa_lex_lookup(iname, xa_fnctx_xfcenv(ctx))).is_none() || (!(xa_lex_lookup(iname, fix) == 1))) {
                        None
                    } else if (xa_bce_ge0_p(iname, fix, ctx)).is_none() {
                        None
                    } else {
                        xa_bce_off_inbounds_loop(vname, iname, k, fix, fix, ctx)
                    }
                }
            }
        }
    }
}

/// Tail-recursively count AST pairs and `vec-len`/`vec-ref`/`at`/`len` uses of `vn` inside `thn` to gate `-O2` `vecp` splitting.
pub fn xa_cg_vecp_split_scan(wl: Val, vn: Val, pairs: Val, uses: Val) -> Val {
    if (pairs > 200) {
        None
    } else if wl.is_none() {
        (uses >= 2)
    } else {
        let e = head(wl);
        let rem = tail(wl);
        if pairp(e) {
            let hd = head(e);
            let tl = tail(e);
            let isvop = if symbolp(hd) {
                if pairp(tl) {
                    if symbolp(head(tl)) {
                        if (head(tl).to_string() == vn) {
                            {
                                let hn = hd.to_string();
                                ((hn == "vec-len") || ((hn == "vec-ref") || ((hn == "len") || (hn == "at"))))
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
            };
            xa_cg_vecp_split_scan(cons(hd, cons(tl, rem)), vn, (pairs + 1), (if al_truthy(isvop) { (uses + 1) } else { uses }))
        } else {
            xa_cg_vecp_split_scan(rem, vn, pairs, uses)
        }
    }
}

/// Extract immutable unboxed local symbol `v` when `tst` is `(vecp v)` eligible for `-O2` subtag-104 fast-path splitting.
pub fn xa_cg_if_vecp_split_var(tst: Val, thn: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_cmod_o2_p(mod_)) &&
        (xa_lex_lookup(sym("__vecp_nosplit"), xa_fnctx_xfcfix(ctx))).is_none() &&
        pairp(tst) &&
        symbolp(head(tst)) &&
        (head(tst).to_string() == "vecp") &&
        pairp(tail(tst)) &&
        tail(tail(tst)).is_none() &&
        symbolp(nth(1, tst)) &&
        al_truthy(xa_unshadowed_builtin_p("vecp", ctx, mod_))) {
        let v = nth(1, tst);
        if (al_truthy(xa_atom_in_p(v, ctx)) &&
            (xa_static_tag5p_fold(104, v, ctx, mod_)).is_none() &&
            (!(xa_bce_var_stamp(v.to_string(), ctx)).is_none()) &&
            al_truthy(xa_cg_vecp_split_scan(vec![thn], v.to_string(), 0, 0))) {
            v
        } else {
            None
        }
    } else {
        None
    }
}

/// Compile `(if (vecp v) thn els)` with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
pub fn xa_cg_if_vecp_split(v: Val, tst: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let lp1 = xa_cmod_label(".Le", mod_);
    let lels = head(lp1);
    let lp2 = xa_cmod_label(".Lvr", tail(lp1));
    let lraw = head(lp2);
    let lp3 = xa_cmod_label(".Lvt", tail(lp2));
    let lrawthn = head(lp3);
    let m0 = xa_emit_atom_into(v, 0, ctx, tail(lp3));
    let m1 = xa_emit(
        m0,
        lea_rm(1, 0, -5),
        test_ri(1, 7),
        jcc("ne", lels),
        mov_rm(1, 0, -5),
        and_ri(1, 248),
        cmp_ri(1, 104),
        jcc("ne", lraw)
    );
    let ctx_thn = xa_narrow_ctx_for_test(tst, ctx, m1);
    let fix_ns = cons(cons(sym("__vecp_nosplit"), true), xa_fnctx_xfcfix(ctx_thn));
    let ctx_bvec = xa_ctx_with_fix(ctx_thn, xa_bce_add_bvec(v.to_string(), fix_ns, ctx_thn));
    let rthn = xa_cg_expr(thn, intail, ctx_bvec, m1);
    let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), xa_fnctx_xfcfix(ctx));
    if (intail == true) {
        let mraw = xa_emit(
            tail(rthn),
            label(lraw),
            cmp_ri(1, 120),
            jcc("e", lrawthn),
            cmp_ri(1, 152),
            jcc("ne", lels),
            label(lrawthn)
        );
        let ctx_raw = xa_ctx_with_fix(ctx2, fix_ns);
        let rraw = xa_cg_expr(thn, intail, ctx_raw, mraw);
        let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx));
        let ctx_els = xa_narrow_ctx_for_false(tst, ctx3, tail(rraw));
        let rels = xa_cg_if_tail_alt(els, lels, ctx_els, tail(rraw));
        cons(xa_ctx_with_fix(head(rels), xa_fnctx_xfcfix(ctx)), tail(rels))
    } else {
        let ldp = xa_cmod_label(".Ld", tail(rthn));
        let ldone = head(ldp);
        let mraw = xa_emit(
            tail(ldp),
            jmp(ldone),
            label(lraw),
            cmp_ri(1, 120),
            jcc("e", lrawthn),
            cmp_ri(1, 152),
            jcc("ne", lels),
            label(lrawthn)
        );
        let ctx_raw = xa_ctx_with_fix(ctx2, fix_ns);
        let rraw = xa_cg_expr(thn, intail, ctx_raw, mraw);
        let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx));
        let m2 = xa_emit(tail(rraw), jmp(ldone), label(lels));
        let ctx_els = xa_narrow_ctx_for_false(tst, ctx3, m2);
        let rels = xa_cg_expr(els, intail, ctx_els, m2);
        let ctx4 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), xa_fnctx_xfcfix(ctx));
        cons(ctx4, xa_emit(tail(rels), label(ldone)))
    }
}

/// Compile `(if ...)` with conditional jump, applying flow-sensitive type/BCE narrowing separately to then and else arms.
pub fn xa_cg_if_branch(tst: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vsplit = xa_cg_if_vecp_split_var(tst, thn, ctx, mod_);
    if (!vsplit.is_none()) {
        xa_cg_if_vecp_split(vsplit, tst, thn, els, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let lepair = xa_cmod_label(".Le", mod_);
        let lels = head(lepair);
        let mod2 = tail(lepair);
        let rtst = xa_cg_branch(tst, None, lels, ctx, mod2);
        let ctx1 = xa_ctx_restore_car(saved, rtst);
        let mod5 = tail(rtst);
        let ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, mod5);
        let rthn = xa_cg_expr(thn, intail, ctx_thn, mod5);
        let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), xa_fnctx_xfcfix(ctx1));
        let mod6 = tail(rthn);
        let ctx_els = xa_narrow_ctx_for_false(tst, ctx2, mod6);
        if (intail == true) {
            let res = xa_cg_if_tail_alt(els, lels, ctx_els, mod6);
            cons(xa_ctx_with_fix(head(res), xa_fnctx_xfcfix(ctx1)), tail(res))
        } else {
            let ldpair = xa_cmod_label(".Ld", mod6);
            let ldone = head(ldpair);
            let mod7 = tail(ldpair);
            let mod8 = xa_emit(mod7, jmp(ldone));
            let mod9 = xa_emit(mod8, label(lels));
            let rels = xa_cg_expr(els, intail, ctx_els, mod9);
            let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), xa_fnctx_xfcfix(ctx1));
            let mod10 = xa_emit(tail(rels), label(ldone));
            cons(ctx3, mod10)
        }
    }
}

/// Emit branchless CMOV selection comparing an expression against a small immediate.
pub fn xa_cg_if_cmov_imm(expr: Val, imm: Val, cc: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(expr)) {
        xa_cg_if_cmov_imm_finish(xa_emit_atom_into(expr, 7, ctx, mod_), imm, cc, thn, els, intail, ctx)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(expr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        xa_cg_if_cmov_imm_finish(m1, imm, cc, thn, els, intail, ctx1)
    }
}

/// Emit the atomic-arm loads, `cmp reg, imm`, and `cmovcc` sequence for immediate-tested branchless `if`.
pub fn xa_cg_if_cmov_imm_finish(m1: Val, imm: Val, cc: Val, thn: Val, els: Val, intail: Val, ctx: Val) -> Val {
    cons(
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
}

/// Emit branchless CMOV selection comparing two evaluated operands in rdi/rsi.
pub fn xa_cg_if_cmov_pair(cc: Val, e1: Val, e2: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
    let ctx1 = head(pr);
    let __th_1 = pr;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_emit_atom_into(els, 0, ctx1, __th_2);
    let __th_4 = xa_emit_atom_into(thn, 1, ctx1, __th_3);
    let __th_5 = xa_cmod_emit(vec![22, 7, 6], __th_4);
    let __th_6 = xa_cmod_emit(vec![76, cc, 0, 1], __th_5);
    let __th_7 = xa_finish_tail(intail, ctx1, __th_6);
    cons(ctx1, __th_7)
}

/// Emit branchless CMOV selection testing a 3-bit low runtime value tag on an expression.
pub fn xa_cg_if_cmov_tagp(tag: Val, expr: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(expr)) {
        xa_cg_if_cmov_tagp_finish(tag, xa_emit_atom_into(expr, 7, ctx, mod_), thn, els, intail, ctx)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(expr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        xa_cg_if_cmov_tagp_finish(tag, m1, thn, els, intail, ctx1)
    }
}

/// Emit the low-tag subtraction/test and `cmovcc` sequence for tag-predicate branchless `if`.
pub fn xa_cg_if_cmov_tagp_finish(tag: Val, m1: Val, thn: Val, els: Val, intail: Val, ctx: Val) -> Val {
    cons(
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
}

/// Compile branchless CMOV for `(eq a b)`, folding small immediate operands to avoid register-register comparisons.
pub fn xa_cg_if_cmov_eq(e1: Val, e2: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let imm2 = xa_small_eq_imm(e2, ctx);
    if imm2.is_none().is_none() {
        xa_cg_if_cmov_imm(e1, tail(imm2), "e", thn, els, intail, ctx, mod_)
    } else {
        let imm1 = xa_small_eq_imm(e1, ctx);
        if imm1.is_none().is_none() {
            xa_cg_if_cmov_imm(e2, tail(imm1), "e", thn, els, intail, ctx, mod_)
        } else {
            xa_cg_if_cmov_pair("e", e1, e2, thn, els, intail, ctx, mod_)
        }
    }
}

/// Compile branchless CMOV for fixnum comparisons (`fx<`, `fx=`, etc.) when operands are proven fixnums.
pub fn xa_cg_if_cmov_fxcmp(cc: Val, tst: Val, e1: Val, e2: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_small_fix_imm_p(e2)) && al_truthy(xa_expr_fixnum_p(e1, ctx, mod_))) {
        xa_cg_if_cmov_imm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod_)
    } else if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_if_cmov_pair(cc, e1, e2, thn, els, intail, ctx, mod_)
    } else {
        xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
    }
}

/// Compile branchless CMOV for generic numeric comparisons when operands are proven fixnums, else fall back to branching.
pub fn xa_cg_if_cmov_cmp(cc: Val, tst: Val, e1: Val, e2: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_small_fix_imm_p(e2)) && al_truthy(xa_expr_fixnum_p(e1, ctx, mod_))) {
        xa_cg_if_cmov_imm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod_)
    } else if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_if_cmov_pair(cc, e1, e2, thn, els, intail, ctx, mod_)
    } else {
        xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
    }
}

/// Compile branchless CMOV for a bare symbol test against `nil` (7), avoiding literal `t`/`nil`.
pub fn xa_cg_if_atom_sym(tst: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vname = tst.to_string();
    let loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx));
    if (loc.is_none() && ((vname == "t") || (vname == "nil"))) {
        xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
    } else {
        xa_cg_if_cmov_imm(tst, 7, "ne", thn, els, intail, ctx, mod_)
    }
}

/// Match simple predicates and comparisons in `(if ...)` with atomic arms to lower into branchless CMOV instructions.
pub fn xa_cg_if_atom_try(tst: Val, thn: Val, els: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(tst) {
        xa_cg_if_atom_sym(tst, thn, els, intail, ctx, mod_)
    } else if pairp(tst).is_none() {
        xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
    } else {
        let hd = head(tst);
        let args = tail(tst);
        if symbolp(hd).is_none() {
            xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
        } else {
            let hname = hd.to_string();
            if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
            } else {
                let argc = xa_list_len(args);
                if ((argc == 1) && ((hname == "null") || (hname == "not"))) {
                    xa_cg_if_cmov_imm(head(args), 7, "e", thn, els, intail, ctx, mod_)
                } else if ((argc == 1) && (hname == "pairp")) {
                    xa_cg_if_cmov_tagp(1, head(args), thn, els, intail, ctx, mod_)
                } else if ((argc == 1) && (hname == "stringp")) {
                    xa_cg_if_cmov_tagp(2, head(args), thn, els, intail, ctx, mod_)
                } else if ((argc == 1) && (hname == "symbolp")) {
                    xa_cg_if_cmov_tagp(3, head(args), thn, els, intail, ctx, mod_)
                } else if ((argc == 1) && (hname == "functionp")) {
                    xa_cg_if_cmov_tagp(4, head(args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "eq")) {
                    xa_cg_if_cmov_eq(head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) &&
                    (hname == "equal") &&
                    (al_truthy(xa_eq_only_lit_p(nth(1, args), ctx)) || al_truthy(xa_eq_only_lit_p(head(args), ctx)))) {
                    xa_cg_if_cmov_eq(head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx<")) {
                    xa_cg_if_cmov_fxcmp("l", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx>")) {
                    xa_cg_if_cmov_fxcmp("g", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx<=")) {
                    xa_cg_if_cmov_fxcmp("le", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx>=")) {
                    xa_cg_if_cmov_fxcmp("ge", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx=")) {
                    xa_cg_if_cmov_fxcmp("e", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "<")) {
                    xa_cg_if_cmov_cmp("l", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == ">")) {
                    xa_cg_if_cmov_cmp("g", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "<=")) {
                    xa_cg_if_cmov_cmp("le", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == ">=")) {
                    xa_cg_if_cmov_cmp("ge", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else if ((argc == 2) && (hname == "=")) {
                    xa_cg_if_cmov_cmp("e", tst, head(args), nth(1, args), thn, els, intail, ctx, mod_)
                } else {
                    xa_cg_if_branch(tst, thn, els, intail, ctx, mod_)
                }
            }
        }
    }
}

/// Emit the else label and tail-compile the else branch when the then arm already returned.
pub fn xa_cg_if_tail_alt(els: Val, lels: Val, ctx: Val, mod_: Val) -> Val {
    let mod2 = xa_emit(mod_, label(lels));
    xa_cg_expr(els, true, ctx, mod2)
}

/// Return the final expression of a non-empty body sequence for static type inference.
pub fn xa_type_last_expr(forms: Val) -> Val {
    if tail(forms).is_none() {
        head(forms)
    } else {
        xa_type_last_expr(tail(forms))
    }
}

/// Extend a context's static type map with inferred types of parallel `let` bindings for downstream type inference.
pub fn xa_expr_type_bind_let(bnds: Val, origctx: Val, env: Val, fix: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        xa_fnctx_upd(origctx, _env, env, _fix, fix)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none()) {
            xa_expr_type_bind_let(tail(bnds), origctx, env, fix, mod_)
        } else {
            let vn = head(b).to_string();
            let ismut = (xa_avl_get(vn, xa_fnctx_xfcmut(origctx))).is_none().is_none();
            let vt = (if al_truthy(ismut) { 0 } else { xa_expr_type(nth(1, b), origctx, mod_) });
            let nenv = cons(cons(vn, vec![0, 0, 0]), env);
            let nfix = cons(cons(vn, vt), fix);
            xa_expr_type_bind_let(tail(bnds), origctx, nenv, nfix, mod_)
        }
    }
}

/// Sequentially extend a context's static type map across `let*` bindings for downstream type inference.
pub fn xa_expr_type_bind_letstar(bnds: Val, ctx: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        ctx
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none()) {
            xa_expr_type_bind_letstar(tail(bnds), ctx, mod_)
        } else {
            let vn = head(b).to_string();
            let ismut = (xa_avl_get(vn, xa_fnctx_xfcmut(ctx))).is_none().is_none();
            let vt = (if al_truthy(ismut) { 0 } else { xa_expr_type(nth(1, b), ctx, mod_) });
            let nenv = cons(cons(vn, vec![0, 0, 0]), xa_fnctx_xfcenv(ctx));
            let nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(ctx));
            let nctx = xa_fnctx_upd(ctx, _env, nenv, _fix, nfix);
            xa_expr_type_bind_letstar(tail(bnds), nctx, mod_)
        }
    }
}

/// Infer the static runtime type tag of a quoted literal datum (fixnum `1`, `str`, `sym`, `f64`, or dynamic `0`).
pub fn xa_expr_type_qval(qv: Val) -> Val {
    if numberp(qv) {
        if al_truthy(xa_fixnum_fits(qv)) {
            1
        } else {
            0
        }
    } else if stringp(qv) {
        "str"
    } else if symbolp(qv) {
        "sym"
    } else if f64p(qv) {
        "f64"
    } else {
        0
    }
}

/// Verify every field argument of a candidate `(vec '__struct_foo ...)` statically matches its declared field type.
pub fn xa_expr_type_vec_fields_ok(es: Val, st: Val, idx: Val, nf: Val, ctx: Val, mod_: Val) -> Val {
    if (es.is_none() || (idx > nf)) {
        true
    } else {
        let ft = xa_typ_struct_field_type(st, idx, mod_);
        if (ft.is_none() || (ft == 0) || (ft == "bool") || (xa_expr_type(head(es), ctx, mod_) == ft)) {
            xa_expr_type_vec_fields_ok(tail(es), st, (idx + 1), nf, ctx, mod_)
        } else {
            None
        }
    }
}

/// Recognize `(vec '__struct_foo ...)` struct constructors and infer their concrete `struct:foo` type when arity and field types match.
pub fn xa_expr_type_vec(args: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(args) &&
        pairp(head(args)) &&
        symbolp(head(head(args))) &&
        (head(head(args)).to_string() == "quote") &&
        pairp(tail(head(args))) &&
        tail(tail(head(args))).is_none() &&
        symbolp(nth(1, head(args)))) {
        let qs = string_downcase((nth(1, head(args))).to_string());
        if ((qs.len() >= 10) &&
            ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
            let st = concat("struct:", (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let nf = xa_typ_struct_nf(st, mod_);
            if (numberp(nf) &&
                (xa_list_len(args) == (nf + 1)) &&
                (xa_raw_f64_struct_p(st, mod_)).is_none() &&
                (xa_raw_i64_struct_p(st, mod_)).is_none() &&
                al_truthy(xa_expr_type_vec_fields_ok(tail(args), st, 1, nf, ctx, mod_))) {
                st
            } else {
                "vec"
            }
        } else {
            "vec"
        }
    } else {
        "vec"
    }
}

/// Preserve a concrete struct type across `(vec-set s idx val)` when the updated field value satisfies the struct's field type.
pub fn xa_expr_type_vecset_ret(vt: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if (stringp(vt) && numberp(xa_typ_struct_nf(vt, mod_))) {
        let nf = xa_typ_struct_nf(vt, mod_);
        if (pairp(tail(args)) &&
            pairp(tail(tail(args))) &&
            numberp(nth(1, args)) &&
            (nth(1, args) >= 1) &&
            (nth(1, args) <= nf)) {
            if al_truthy(xa_raw_f64_struct_p(vt, mod_)) {
                if (xa_expr_type(nth(2, args), ctx, mod_) == "f64") {
                    vt
                } else {
                    "vec"
                }
            } else if al_truthy(xa_raw_i64_struct_p(vt, mod_)) {
                if (xa_expr_type(nth(2, args), ctx, mod_) == 1) {
                    vt
                } else {
                    "vec"
                }
            } else {
                let ft = xa_typ_struct_field_type(vt, nth(1, args), mod_);
                if ((ft == 0) || (xa_expr_type(nth(2, args), ctx, mod_) == ft)) {
                    vt
                } else {
                    "vec"
                }
            }
        } else {
            "vec"
        }
    } else {
        "vec"
    }
}

/// Infer the return type of a `vec-set` call from its target vector/struct expression.
pub fn xa_expr_type_vecset(args: Val, ctx: Val, mod_: Val) -> Val {
    xa_expr_type_vecset_ret(xa_expr_type(head(args), ctx, mod_), args, ctx, mod_)
}

/// Infer `f64` when `vec-ref` reads a valid field from a raw all-f64 struct.
pub fn xa_expr_type_vecref(vexpr: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(vexpr, ctx, mod_);
    if (stringp(vt) && al_truthy(xa_raw_f64_struct_p(vt, mod_))) {
        let nf = xa_typ_struct_nf(vt, mod_);
        if (numberp(nf) && (idx >= 1) && (idx <= nf)) {
            "f64"
        } else {
            0
        }
    } else {
        0
    }
}

/// Infer the element type returned by polymorphic `(at container idx)`, leaving packed i64 reads potentially boxed.
pub fn xa_expr_type_at(args: Val, ctx: Val, mod_: Val) -> Val {
    let ct = xa_expr_type(head(args), ctx, mod_);
    if ((ct == "str") || (ct == "slice") || (ct == "i32-vec") || (ct == "u8-vec")) {
        1
    } else if ((ct == "f64-vec") || (ct == "f32-vec")) {
        "f64"
    } else if (stringp(ct) &&
        al_truthy(xa_raw_f64_struct_p(ct, mod_)) &&
        numberp(nth(1, args)) &&
        (nth(1, args) >= 1)) {
        let nf = xa_typ_struct_nf(ct, mod_);
        if (numberp(nf) && (nth(1, args) <= nf)) {
            "f64"
        } else {
            0
        }
    } else {
        0
    }
}

/// Infer the container type returned by polymorphic `(put container k v)` across maps, typed vectors, and structs.
pub fn xa_expr_type_put(args: Val, ctx: Val, mod_: Val) -> Val {
    let ct = xa_expr_type(head(args), ctx, mod_);
    if (ct == "map") {
        "map"
    } else if (ct == "i64-vec") {
        "i64-vec"
    } else if (ct == "f64-vec") {
        "f64-vec"
    } else if (ct == "f32-vec") {
        "f32-vec"
    } else if (ct == "i32-vec") {
        "i32-vec"
    } else if (ct == "u8-vec") {
        "u8-vec"
    } else if ((ct == "vec") || (stringp(ct) && numberp(xa_typ_struct_nf(ct, mod_)))) {
        xa_expr_type_vecset_ret(ct, args, ctx, mod_)
    } else {
        0
    }
}

/// Infer fixnum type `1` for `(int x)` when its argument is already statically known to be a fixnum.
pub fn xa_expr_type_int(args: Val, ctx: Val, mod_: Val) -> Val {
    let at = xa_expr_type(head(args), ctx, mod_);
    if (at == 1) {
        1
    } else {
        0
    }
}

/// Check whether every argument expression in a call is statically inferred as `f64`.
pub fn xa_all_f64_p(args: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        true
    } else if (xa_expr_type(head(args), ctx, mod_) == "f64") {
        xa_all_f64_p(tail(args), ctx, mod_)
    } else {
        None
    }
}

/// Infer return types for polymorphic and overloaded builtins (`len`, `at`, `put`, `cat`, f64 arithmetic, etc.).
pub fn xa_expr_type_poly(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if ((argc == 1) && (hname == "len")) {
        1
    } else if ((argc == 2) && (hname == "byte")) {
        1
    } else if (hname == "cat") {
        "str"
    } else if ((argc == 3) && (hname == "sub")) {
        "str"
    } else if ((argc == 1) && (hname == "str")) {
        "str"
    } else if ((argc == 1) && (hname == "sym")) {
        "sym"
    } else if ((argc == 2) && (hname == "has")) {
        "bool"
    } else if ((argc == 2) && (hname == "del")) {
        "map"
    } else if ((argc == 2) && (hname == "at")) {
        xa_expr_type_at(args, ctx, mod_)
    } else if ((argc == 3) && (hname == "put")) {
        xa_expr_type_put(args, ctx, mod_)
    } else if ((argc == 1) && (hname == "int")) {
        xa_expr_type_int(args, ctx, mod_)
    } else if ((((argc == 2) && ((hname == "+") || (hname == "-") || (hname == "*") || (hname == "/"))) ||
            ((argc >= 3) && ((hname == "+") || (hname == "*") || (hname == "-")))) &&
        al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        "f64"
    } else {
        None
    }
}

/// Infer the concrete `struct:<name>` type of an internal `__xa_raw_f64_struct` or `__xa_raw_i64_struct` constructor call.
pub fn xa_raw_f64_struct_type(hname: Val, args: Val, mod_: Val) -> Val {
    if (pairp(args) &&
        pairp(head(args)) &&
        symbolp(head(head(args))) &&
        (head(head(args)).to_string() == "quote") &&
        pairp(tail(head(args))) &&
        tail(tail(head(args))).is_none() &&
        symbolp(nth(1, head(args)))) {
        let qs = string_downcase((nth(1, head(args))).to_string());
        if ((qs.len() >= 10) &&
            ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
            let st = concat("struct:", (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let nf = xa_typ_struct_nf(st, mod_);
            if (numberp(nf) &&
                (xa_list_len(args) == (nf + 1)) &&
                al_truthy(if (hname == "__xa_raw_f64_struct") {
                    xa_raw_f64_struct_p(st, mod_)
                } else {
                    xa_raw_i64_struct_p(st, mod_)
                })) {
                st
            } else {
                0
            }
        } else {
            0
        }
    } else {
        0
    }
}

/// Infer the static result type of a function or builtin call using module return-type summaries and builtin rules.
pub fn xa_expr_type_call(hname: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if ((hname == "__xa_par_vec") || (hname == "__xa_par_run")) {
        "vec"
    } else if ((hname == "__xa_par_ref") || (hname == "__xa_future")) {
        0
    } else if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none().is_none() {
        0
    } else if ((hname == "xa-std-lparen") || (hname == "xa-std-rparen")) {
        "str"
    } else if (hname == "__xa_str_range_to_sym") {
        "sym"
    } else if (hname == "__xa_str_range_to_str") {
        "str"
    } else if ((hname == "__xa_raw_f64_struct") || (hname == "__xa_raw_i64_struct")) {
        xa_raw_f64_struct_type(hname, args, mod_)
    } else if (hname == "__xa_raw_f64_ref") {
        "f64"
    } else if (hname == "__xa_raw_i64_ref") {
        0
    } else if ((hname == "__xa_plain_vec_p") ||
        (hname == "__xa_raw_f64_struct_p") ||
        (hname == "__xa_raw_i64_struct_p")) {
        "bool"
    } else if al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod_))) {
        let rt = xa_typ_fn_ret(hname, mod_);
        if rt.is_none() {
            0
        } else if ((rt == 1) && al_truthy(xa_fn_returns_raw_i64_p(hname, mod_))) {
            0
        } else {
            rt
        }
    } else {
        let hname_2 = xa_bi_name(hname);
        if xa_builtin_info(hname_2).is_none() {
            0
        } else {
            let argc = xa_list_len(args);
            let prt = xa_expr_type_poly(hname_2, args, argc, ctx, mod_);
            if prt.is_none().is_none() {
                prt
            } else if ((hname_2 == "cons") && (argc == 2)) {
                "pair"
            } else if ((hname_2 == "list") && (argc > 0)) {
                "list"
            } else if (hname_2 == "vec") {
                if (argc >= 1) {
                    xa_expr_type_vec(args, ctx, mod_)
                } else {
                    "vec"
                }
            } else if ((hname_2 == "vec-set") && (argc >= 1)) {
                xa_expr_type_vecset(args, ctx, mod_)
            } else if ((hname_2 == "f64-vec-set") && (argc == 3)) {
                "f64-vec"
            } else if ((hname_2 == "vec-ref") && (argc == 2) && numberp(nth(1, args)) && (nth(1, args) >= 1)) {
                xa_expr_type_vecref(head(args), nth(1, args), ctx, mod_)
            } else if (hname_2 == "f64->int") {
                0
            } else if ((argc == 2) && ((hname_2 == "/") || (hname_2 == "mod"))) {
                if al_truthy(xa_expr_fixnum_divmod_p(args, ctx, mod_)) {
                    1
                } else {
                    let rt = xa_typ_builtin_ret(hname_2, argc);
                    if rt.is_none() {
                        0
                    } else {
                        rt
                    }
                }
            } else {
                let rt = xa_typ_builtin_ret(hname_2, argc);
                if ((!rt.is_none()) && (!(rt == 0))) {
                    rt
                } else if al_truthy(xa_expr_fixnum_builtin_p(hname_2, args, argc, ctx, mod_)) {
                    1
                } else {
                    0
                }
            }
        }
    }
}

/// Infer the static type of `(if ...)` when both then and else branches agree on the exact same type.
pub fn xa_expr_type_if(args: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_list_len(args) == 3) {
        let t1 = xa_expr_type(nth(1, args), ctx, mod_);
        let t2 = xa_expr_type(nth(2, args), ctx, mod_);
        if (t1 == t2) {
            t1
        } else {
            0
        }
    } else {
        0
    }
}

/// Join branch result types across `cond` clauses, requiring a catch-all clause and identical non-dynamic branch types.
pub fn xa_expr_type_cond_loop(cls: Val, acc: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        0
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || tail(cl).is_none()) {
            0
        } else {
            let tst = head(cl);
            let bty = xa_expr_type(xa_type_last_expr(tail(cl)), ctx, mod_);
            if (bty == 0) {
                0
            } else {
                let nacc = (if (acc == -1) { bty } else { (if (acc == bty) { acc } else { 0 }) });
                if (nacc == 0) {
                    0
                } else if (((tst == true) && (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx))).is_none()) ||
                    ((tst == sym("else")) && al_truthy(xa_cg_kw_free_p("else", ctx, mod_))) ||
                    ((tst == sym("otherwise")) && al_truthy(xa_cg_kw_free_p("otherwise", ctx, mod_)))) {
                    nacc
                } else {
                    xa_expr_type_cond_loop(tail(cls), nacc, ctx, mod_)
                }
            }
        }
    }
}

/// Entry point to infer a uniform static result type for a `cond` expression.
pub fn xa_expr_type_cond(cls: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        0
    } else {
        xa_expr_type_cond_loop(cls, -1, ctx, mod_)
    }
}

/// Flow-sensitive static expression type inferrer returning `1` (fixnum), type-name string, or `0` (dynamic/unknown).
pub fn xa_expr_type(expr: Val, ctx: Val, mod_: Val) -> Val {
    if expr.is_none() {
        0
    } else if f64p(expr) {
        "f64"
    } else if numberp(expr) {
        if al_truthy(xa_fixnum_fits(expr)) {
            1
        } else {
            0
        }
    } else if stringp(expr) {
        "str"
    } else if symbolp(expr) {
        let vname = expr.to_string();
        if (xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))).is_none() {
            0
        } else {
            let hit = xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx));
            if hit.is_none() {
                0
            } else {
                hit
            }
        }
    } else if pairp(expr).is_none() {
        0
    } else {
        let hd = head(expr);
        if symbolp(hd).is_none() {
            0
        } else {
            let hname = hd.to_string();
            let args = tail(expr);
            if (hname == "quote") {
                if pairp(args) {
                    xa_expr_type_qval(head(args))
                } else {
                    0
                }
            } else if (hname == "__xa_vec_lit") {
                "vec"
            } else if (hname == "if") {
                xa_expr_type_if(args, ctx, mod_)
            } else if (hname == "cond") {
                xa_expr_type_cond(args, ctx, mod_)
            } else if ((hname == "progn") || (hname == "with-arena")) {
                if args.is_none() {
                    0
                } else {
                    xa_expr_type(xa_type_last_expr(args), ctx, mod_)
                }
            } else if (hname == "__xa_uniq") {
                if pairp(tail(args)) {
                    xa_expr_type(nth(1, args), ctx, mod_)
                } else {
                    0
                }
            } else if (hname == "let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    0
                } else {
                    let ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod_);
                    xa_expr_type(xa_type_last_expr(tail(args)), ctx2, mod_)
                }
            } else if (hname == "let*") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    0
                } else {
                    let ctx2 = xa_expr_type_bind_letstar(head(args), ctx, mod_);
                    xa_expr_type(xa_type_last_expr(tail(args)), ctx2, mod_)
                }
            } else {
                xa_expr_type_call(hname, args, ctx, mod_)
            }
        }
    }
}

/// Determine whether a builtin call is guaranteed to return a tagged fixnum (never promoting to a bignum).
pub fn xa_expr_fixnum_builtin_p(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if ((argc == 1) && ((hname == "string-length") || (hname == "len"))) {
        true
    } else if ((argc == 1) && (hname == "char-code")) {
        true
    } else if ((argc == 1) && (hname == "length")) {
        true
    } else if ((argc == 1) && (hname == "vec-len")) {
        true
    } else if ((argc == 1) &&
        ((hname == "map-len") ||
            (hname == "i64-vec-len") ||
            (hname == "f32-vec-len") ||
            (hname == "i32-vec-len") ||
            (hname == "u8-vec-len") ||
            (hname == "u8-vec-sum"))) {
        true
    } else if ((argc == 2) &&
        ((hname == "char-code-at") ||
            (hname == "byte") ||
            (hname == "bytes-u32-at") ||
            (hname == "i32-vec-ref") ||
            (hname == "u8-vec-ref"))) {
        true
    } else if ((argc == 2) && (hname == "at")) {
        (xa_expr_type_at(args, ctx, mod_) == 1)
    } else if ((argc == 1) && (hname == "int")) {
        (xa_expr_type_int(args, ctx, mod_) == 1)
    } else if ((argc == 3) && ((hname == "string-find") || (hname == "u8-vec-find"))) {
        true
    } else if ((hname == "fx+") ||
        (hname == "fx-") ||
        (hname == "fx*") ||
        (hname == "fx/") ||
        (hname == "fxmod")) {
        true
    } else if ((hname == "fxand") ||
        (hname == "fxor") ||
        (hname == "fxxor") ||
        (hname == "fxshl") ||
        (hname == "fxshr")) {
        true
    } else if ((hname == "bytes-skip-ws") ||
        (hname == "bytes-scan-atom") ||
        (hname == "bytes-find-byte") ||
        (hname == "slice-len") ||
        (hname == "slice-ref") ||
        (hname == "f64-vec-len") ||
        al_truthy(None)) {
        true
    } else if ((hname == "f64->int") || (hname == "__xa_raw_i64_ref")) {
        None
    } else if ((argc == 2) && (hname == "/")) {
        xa_expr_fixnum_divmod_p(args, ctx, mod_)
    } else if ((argc == 2) && (hname == "mod")) {
        xa_expr_fixnum_divmod_p(args, ctx, mod_)
    } else if ((argc == 2) && (hname == "vec-ref") && numberp(nth(1, args)) && (nth(1, args) >= 1)) {
        (
            (xa_raw_i64_struct_p(xa_expr_type(head(args), ctx, mod_), mod_)).is_none() &&
            (xa_expr_type_vecref(head(args), nth(1, args), ctx, mod_) == 1)
        )
    } else {
        (xa_typ_builtin_ret(hname, argc) == 1)
    }
}

/// Predicate checking whether an expression is statically guaranteed to evaluate to a tagged fixnum.
pub fn xa_expr_fixnum_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if numberp(expr) {
        xa_fixnum_fits(expr)
    } else if symbolp(expr) {
        (xa_lex_lookup(expr.to_string(), xa_fnctx_xfcfix(ctx)) == 1)
    } else if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if symbolp(hd).is_none() {
            None
        } else {
            let hname = hd.to_string();
            if (hname == "quote") {
                xa_expr_fixnum_qval_p(nth(1, expr))
            } else if ((hname == "if") ||
                (hname == "cond") ||
                (hname == "let") ||
                (hname == "let*") ||
                (hname == "progn") ||
                (hname == "with-arena") ||
                (hname == "__xa_uniq")) {
                (xa_expr_type(expr, ctx, mod_) == 1)
            } else if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none().is_none() {
                None
            } else if al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod_))) {
                ((xa_typ_fn_ret(hname, mod_) == 1) && (xa_fn_returns_raw_i64_p(hname, mod_)).is_none())
            } else {
                let hname_2 = xa_bi_name(hname);
                if xa_builtin_info(hname_2).is_none() {
                    None
                } else {
                    let args = tail(expr);
                    xa_expr_fixnum_builtin_p(hname_2, args, xa_list_len(args), ctx, mod_)
                }
            }
        }
    }
}

/// Check whether a quoted datum is a number that fits within the tagged fixnum range.
pub fn xa_expr_fixnum_qval_p(qv: Val) -> Val {
    if numberp(qv) {
        xa_fixnum_fits(qv)
    } else {
        None
    }
}

/// Prove `(/ a d)` or `(mod a d)` stays a fixnum when `a` is a fixnum and `d` is a positive 32-bit integer literal.
pub fn xa_expr_fixnum_divmod_p(args: Val, ctx: Val, mod_: Val) -> Val {
    let d = nth(1, args);
    if numberp(d).is_none() {
        None
    } else if ((d < 1) || (d > 2147483647)) {
        None
    } else {
        xa_expr_fixnum_p(head(args), ctx, mod_)
    }
}

/// Compute the static type entry to record for a new binding, conservatively returning `0` for boxed or mutable variables.
pub fn xa_fix_flag(isbox: Val, ismut: Val, rhs: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(isbox) || al_truthy(ismut)) {
        0
    } else {
        xa_expr_type(rhs, ctx, mod_)
    }
}

/// Map callee-saved register ids (`rbx`=3, `r14`=14, `r15`=15) to their 3-bit liveness bitmask positions.
pub fn xa_o2_reg_bit(r: i64) -> i64 {
    if (r == 3) {
        1
    } else if (r == 14) {
        2
    } else if (r == 15) {
        4
    } else {
        0
    }
}

/// Membership test for an integer register id in a list.
pub fn xa_int_in_list_p(x: i64, xs: XaCompExprRegList) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xa_int_in_list_p(x, tail(xs))
    }
}

/// Compute the bitmask of callee-saved registers (`rbx`/`r14`/`r15`) holding lexical variables still referenced in remaining expressions.
pub fn xa_o2_live_reg_mask(env: Val, remexprs: Val, seen: Val, mask: Val) -> Val {
    if env.is_none() {
        mask
    } else if (mask == 7) {
        7
    } else {
        let ent = head(env);
        let vname = head(ent);
        if stringp(vname).is_none() {
            let loc = tail(ent);
            if (head(loc) == 0) {
                xa_o2_live_reg_mask(tail(env), remexprs, seen, (mask | xa_o2_reg_bit(nth(1, loc))))
            } else {
                xa_o2_live_reg_mask(tail(env), remexprs, seen, mask)
            }
        } else if (xa_avl_get(vname, seen)).is_none().is_none() {
            xa_o2_live_reg_mask(tail(env), remexprs, seen, mask)
        } else {
            let nseen = xa_avl_put(vname, true, seen);
            let loc = tail(ent);
            if (head(loc) == 0) {
                let bit = xa_o2_reg_bit(nth(1, loc));
                if ((!(bit == 0)) && al_truthy(xa_exprs_use_var_p(remexprs, vname))) {
                    xa_o2_live_reg_mask(tail(env), remexprs, nseen, (mask | bit))
                } else {
                    xa_o2_live_reg_mask(tail(env), remexprs, nseen, mask)
                }
            } else {
                xa_o2_live_reg_mask(tail(env), remexprs, nseen, mask)
            }
        }
    }
}

/// Append callee-saved registers not present in the live bitmask to the available free-register pool.
pub fn xa_o2_add_dead_regs(cands: XaCompExprRegList, mask: i64, freeregs: XaCompExprRegList, acc: XaCompExprRegList) -> XaCompExprRegList {
    if cands.is_none() {
        xa_append_fast(freeregs, reverse(acc))
    } else {
        let r = head(cands);
        let bit = xa_o2_reg_bit(r);
        if (((mask & bit) == 0) && (xa_int_in_list_p(r, freeregs)).is_none()) {
            xa_o2_add_dead_regs(tail(cands), mask, freeregs, cons(r, acc))
        } else {
            xa_o2_add_dead_regs(tail(cands), mask, freeregs, acc)
        }
    }
}

/// Reclaim dead callee-saved registers for reuse in `-O2` tail-position `let` bindings, respecting an already-claimed mask.
pub fn xa_o2_reclaim_tail_regs_mask(env: Val, freeregs: Val, remexprs: Val, initmask: Val) -> Val {
    let mask = xa_o2_live_reg_mask(env, remexprs, None, initmask);
    if (mask == 7) {
        freeregs
    } else {
        xa_o2_add_dead_regs(vec![3, 14, 15], mask, freeregs, None)
    }
}

/// Reclaim dead callee-saved registers with an empty initial reserved mask.
pub fn xa_o2_reclaim_tail_regs(env: Val, freeregs: Val, rem_exprs: Val) -> Val {
    xa_o2_reclaim_tail_regs_mask(env, freeregs, rem_exprs, 0)
}

/// Collect the register bitmask already assigned to earlier bindings in an in-progress `let` accumulator.
pub fn xa_o2_acc_reg_mask(acc: Val, mask: Val) -> Val {
    if acc.is_none() {
        mask
    } else {
        let loc = nth(1, head(acc));
        if (head(loc) == 0) {
            xa_o2_acc_reg_mask(tail(acc), (mask | xa_o2_reg_bit(nth(1, loc))))
        } else {
            xa_o2_acc_reg_mask(tail(acc), mask)
        }
    }
}

/// Extract the RHS expressions from a list of `let` binding pairs for liveness and call-free analysis.
pub fn xa_bnds_rhss(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        xa_bnds_rhss(tail(bnds), cons(nth(1, head(bnds)), acc))
    }
}

/// Return a copy of the function context with an updated free callee-saved register list.
pub fn xa_ctx_with_freeregs(ctx: Val, freeregs: Val) -> Val {
    xa_fnctx_upd(ctx, _freeregs, freeregs)
}

/// Return a copy of the function context with an updated lexical environment alist.
pub fn xa_ctx_with_env(ctx: Val, env: Val) -> Val {
    xa_fnctx_upd(ctx, _env, env)
}

/// Check whether every field type in a struct descriptor is `f64`.
pub fn xa_all_eq_f64_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if (head(ts) == "f64") {
        xa_all_eq_f64_p(tail(ts))
    } else {
        None
    }
}

/// Predicate identifying non-generic structs with 1-6 all-`f64` fields eligible for unboxed raw-f64 representation.
pub fn xa_raw_f64_struct_p(sname: Val, mod_: Val) -> Val {
    if (stringp(sname).is_none() || al_truthy(xa_typ_struct_generic_p(sname, mod_))) {
        None
    } else {
        let rec = xa_typ_struct_rec(sname, mod_);
        if rec.is_none() {
            None
        } else {
            let nf = head(rec);
            if ((nf >= 1) && (nf <= 6)) {
                xa_all_eq_f64_p(tail(rec))
            } else {
                None
            }
        }
    }
}

/// Check whether every field type in a struct descriptor is fixnum (`1`) or `i64`.
pub fn xa_all_eq_i64_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if ((head(ts) == 1) || (head(ts) == "i64")) {
        xa_all_eq_i64_p(tail(ts))
    } else {
        None
    }
}

/// Predicate identifying non-generic structs with 1-6 all-`i64` fields eligible for unboxed raw-i64 representation.
pub fn xa_raw_i64_struct_p(sname: Val, mod_: Val) -> Val {
    if (stringp(sname).is_none() || al_truthy(xa_typ_struct_generic_p(sname, mod_))) {
        None
    } else {
        let rec = xa_typ_struct_rec(sname, mod_);
        if rec.is_none() {
            None
        } else {
            let nf = head(rec);
            if ((nf >= 1) && (nf <= 6)) {
                xa_all_eq_i64_p(tail(rec))
            } else {
                None
            }
        }
    }
}

/// Check whether a struct type uses either the raw all-f64 or raw all-i64 unboxed heap layout.
pub fn xa_raw_struct_p(sname: Val, mod_: Val) -> Val {
    al_or(xa_raw_f64_struct_p(sname, mod_), || xa_raw_i64_struct_p(sname, mod_))
}

/// Check whether a type name denotes a registered algebraic data type (`data`).
pub fn xa_adt_type_p(ty: Val, mod_: Val) -> Val {
    if stringp(ty) {
        (xa_typ_data_rec(ty, mod_)).is_none().is_none()
    } else {
        None
    }
}

/// Check whether a type is a tagged vector-backed aggregate (ADT or non-raw struct) supporting inline vector length/field ops.
pub fn xa_boxed_vec_type_p(ty: Val, mod_: Val) -> Val {
    if stringp(ty).is_none() {
        None
    } else if al_truthy(xa_adt_type_p(ty, mod_)) {
        true
    } else {
        (numberp(xa_typ_struct_nf(ty, mod_)) && (xa_raw_struct_p(ty, mod_)).is_none())
    }
}

/// Check whether any active lexical binding in an environment currently occupies a specific register.
pub fn xa_env_uses_reg_p(env: Val, r: Val) -> Val {
    if env.is_none() {
        None
    } else {
        let loc = tail(head(env));
        if ((head(loc) == 0) && (nth(1, loc) == r)) {
            true
        } else {
            xa_env_uses_reg_p(tail(env), r)
        }
    }
}

/// Compare two lexical location tuples `(kind index extra)` for equality.
pub fn xa_loc_eq_p(l1: Val, l2: Val) -> Val {
    ((head(l1) == head(l2)) && ((nth(1, l1) == nth(1, l2)) && (nth(2, l1) == nth(2, l2))))
}

/// Pick the first unused caller-saved scratch register from `r8`, `r9`, `r11` for a call-free `-O2` binding.
pub fn xa_o2_pick_scratch_reg(env: Val) -> Val {
    if (xa_env_uses_reg_p(env, 8)).is_none() {
        8
    } else if (xa_env_uses_reg_p(env, 9)).is_none() {
        9
    } else if (xa_env_uses_reg_p(env, 11)).is_none() {
        11
    } else {
        None
    }
}

/// Check whether an expression is a non-negative fixnum literal (used to know whether `char-code-at` needs dynamic register `r8`).
pub fn xa_o2_nonneg_fixlit_p(expr: Val) -> Val {
    (if numberp(expr) { (if (expr >= 0) { xa_fixnum_fits(expr) } else { None }) } else { None })
}

/// Tag worklist `(expr . ctx)` items as non-tail for the extended call-free/self-TCO analyzer.
pub fn xa_o2_cf_wrap_nontail(items: Val, rem: Val) -> Val {
    if items.is_none() {
        rem
    } else {
        let it = head(items);
        xa_o2_cf_wrap_nontail(tail(items), cons(vec![head(it), tail(it), None], rem))
    }
}

/// Push a list of non-tail expressions onto the extended call-free analysis worklist.
pub fn xa_o2_cf2_push_nontail(es: Val, ctx: Val, wl: Val) -> Val {
    if es.is_none() {
        wl
    } else {
        xa_o2_cf2_push_nontail(tail(es), ctx, cons(vec![head(es), ctx, None], wl))
    }
}

/// Push an expression sequence onto the extended call-free worklist, preserving tail flag only on the final expression.
pub fn xa_o2_cf2_push_seq(es: Val, ctx: Val, tail_2: Val, wl: Val) -> Val {
    if es.is_none() {
        wl
    } else if tail(es).is_none() {
        cons(vec![head(es), ctx, tail_2], wl)
    } else {
        xa_o2_cf2_push_seq(tail(es), ctx, tail_2, cons(vec![head(es), ctx, None], wl))
    }
}

/// Push parallel `let` binding RHS expressions as non-tail items onto the extended call-free worklist.
pub fn xa_o2_cf2_push_bnds(bnds: Val, ctx: Val, wl: Val) -> Val {
    if bnds.is_none() {
        cons(true, wl)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none() || pairp(tail(b)).is_none()) {
            None
        } else {
            xa_o2_cf2_push_bnds(tail(bnds), ctx, cons(vec![nth(1, b), ctx, None], wl))
        }
    }
}

/// Walk `let*` bindings for extended call-free analysis, threading inferred types while queuing each RHS.
pub fn xa_o2_cf2_letstar_step(bnds: Val, curctx: Val, mod_: Val, wl: Val) -> Val {
    if bnds.is_none() {
        cons(curctx, wl)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none() || pairp(tail(b)).is_none()) {
            None
        } else {
            let vn = head(b).to_string();
            let ismut = (xa_avl_get(vn, xa_fnctx_xfcmut(curctx))).is_none().is_none();
            let vt = (if al_truthy(ismut) { 0 } else { xa_expr_type(nth(1, b), curctx, mod_) });
            let nenv = cons(cons(vn, vec![0, 0, 0]), xa_fnctx_xfcenv(curctx));
            let nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(curctx));
            let nctx = xa_ctx_with_fix(xa_ctx_with_env(curctx, nenv), nfix);
            xa_o2_cf2_letstar_step(tail(bnds), nctx, mod_, cons(vec![nth(1, b), curctx, None], wl))
        }
    }
}

/// Queue all tests and clause bodies of a `cond` expression onto the extended call-free worklist.
pub fn xa_o2_cf2_cond_loop(cls: Val, ctx: Val, tail_2: Val, wl: Val) -> Val {
    if cls.is_none() {
        cons(true, wl)
    } else if pairp(cls).is_none() {
        None
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let tst = head(cl);
            let isdef = xa_cond_is_default_p(tst, xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)));
            let wl1 = (if al_truthy(isdef) { wl } else { cons(vec![tst, ctx, None], wl) });
            xa_o2_cf2_cond_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl1))
        }
    }
}

/// Validate that a `case` form uses only immediate/symbol datums and queue its clause bodies for extended call-free analysis.
pub fn xa_o2_cf2_case_loop(cls: Val, ctx: Val, tail_2: Val, wl: Val) -> Val {
    if cls.is_none() {
        cons(true, wl)
    } else if pairp(cls).is_none() {
        None
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let hd = head(cl);
            if al_truthy(xa_case_is_def_head_p(hd)) {
                xa_o2_cf2_case_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl))
            } else if xa_o2_cf_case_datums_p(xa_case_norm_datums(hd)).is_none() {
                None
            } else {
                xa_o2_cf2_case_loop(tail(cls), ctx, tail_2, xa_o2_cf2_push_seq(tail(cl), ctx, tail_2, wl))
            }
        }
    }
}

/// Check whether a builtin compiles without clobbering caller-saved scratch registers, flagging `'dyn-cca` when `r8` is needed.
pub fn xa_o2_cf2_builtin(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val, allowcca: Val, mode: Val, rem: Val) -> Val {
    let br = xa_o2_cf_builtin_p(hname, args, argc, ctx, mod_, None);
    if br.is_none().is_none() {
        cons(mode, xa_o2_cf_wrap_nontail(tail(br), rem))
    } else if (al_truthy(allowcca) &&
        (argc == 2) &&
        ((hname == "byte") || (hname == "char-code-at") || (hname == "at")) &&
        (xa_expr_type(head(args), ctx, mod_) == "str") &&
        al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod_))) {
        let nmode = (if al_truthy(xa_o2_nonneg_fixlit_p(nth(1, args))) { mode } else { sym("dyn-cca") });
        cons(nmode, cons(vec![head(args), ctx, None], cons(vec![nth(1, args), ctx, None], rem)))
    } else {
        None
    }
}

/// Check whether any binding in a `let`/`let*` list requires a heap-allocated mutable/captured cell.
pub fn xa_bnds_any_boxed_p(bnds: Val, boxed: Val) -> Val {
    if (bnds.is_none() || boxed.is_none()) {
        None
    } else if pairp(bnds).is_none() {
        true
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none()) {
            true
        } else if (xa_avl_get(head(b).to_string(), boxed)).is_none().is_none() {
            true
        } else {
            xa_bnds_any_boxed_p(tail(bnds), boxed)
        }
    }
}

/// Check whether any accumulated `let` binding requires heap boxing.
pub fn xa_acc_any_boxed_p(acc: Val, boxed: Val) -> Val {
    if (acc.is_none() || boxed.is_none()) {
        None
    } else if (xa_avl_get(head(head(acc)), boxed)).is_none().is_none() {
        true
    } else {
        xa_acc_any_boxed_p(tail(acc), boxed)
    }
}

/// Extended call-free worklist analyzer proving a region (including self tail-loops) makes no runtime calls that clobber scratch regs.
pub fn xa_o2_cf_ext_loop(wl: Val, selffn: Val, allowcca: Val, mod_: Val, mode: Val) -> Val {
    if wl.is_none() {
        mode
    } else {
        let item = head(wl);
        let rem = tail(wl);
        let expr = nth(0, item);
        let ctx = nth(1, item);
        let tail_2 = nth(2, item);
        if (expr.is_none() || numberp(expr) || stringp(expr)) {
            xa_o2_cf_ext_loop(rem, selffn, allowcca, mod_, mode)
        } else if symbolp(expr) {
            let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
            if (loc.is_none().is_none() && (head(loc) == 3)) {
                None
            } else {
                xa_o2_cf_ext_loop(rem, selffn, allowcca, mod_, mode)
            }
        } else if pairp(expr).is_none() {
            xa_o2_cf_ext_loop(rem, selffn, allowcca, mod_, mode)
        } else {
            let hd = head(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hname = hd.to_string();
                let args = tail(expr);
                if ((hname == "quote") || (hname == "__xa_vec_lit")) {
                    xa_o2_cf_ext_loop(rem, selffn, allowcca, mod_, mode)
                } else if (hname == "__xa_uniq") {
                    xa_o2_cf_ext_loop((if pairp(tail(args)) { cons(vec![nth(1, args), ctx, tail_2], rem) } else { rem }), selffn, allowcca, mod_, mode)
                } else if ((hname == "and") || (hname == "or") || (hname == "progn")) {
                    xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(args, ctx, tail_2, rem), selffn, allowcca, mod_, mode)
                } else if (hname == "if") {
                    let argc = xa_list_len(args);
                    if ((argc < 2) || (argc > 3)) {
                        None
                    } else {
                        let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod_);
                        let wl1 = cons(vec![head(args), ctx, None], cons(vec![nth(1, args), ctx_thn, tail_2], rem));
                        let wl2 = (if (argc == 3) { cons(vec![nth(2, args), ctx, tail_2], wl1) } else { wl1 });
                        xa_o2_cf_ext_loop(wl2, selffn, allowcca, mod_, mode)
                    }
                } else if (hname == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))) {
                        None
                    } else {
                        let pr = xa_o2_cf2_push_bnds(head(args), ctx, rem);
                        if pr.is_none() {
                            None
                        } else {
                            let ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod_);
                            xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(tail(args), ctx2, tail_2, tail(pr)), selffn, allowcca, mod_, mode)
                        }
                    }
                } else if (hname == "let*") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))) {
                        None
                    } else {
                        let pr = xa_o2_cf2_letstar_step(head(args), ctx, mod_, rem);
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(tail(args), head(pr), tail_2, tail(pr)), selffn, allowcca, mod_, mode)
                        }
                    }
                } else if (hname == "cond") {
                    let pr = xa_o2_cf2_cond_loop(args, ctx, tail_2, rem);
                    if pr.is_none() {
                        None
                    } else {
                        xa_o2_cf_ext_loop(tail(pr), selffn, allowcca, mod_, mode)
                    }
                } else if (hname == "case") {
                    if pairp(args).is_none() {
                        None
                    } else {
                        let pr = xa_o2_cf2_case_loop(tail(args), ctx, tail_2, cons(vec![head(args), ctx, None], rem));
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_cf_ext_loop(tail(pr), selffn, allowcca, mod_, mode)
                        }
                    }
                } else if ((hname == "values") &&
                    (tail_2 == true) &&
                    (xa_list_len(args) <= 8) &&
                    (xa_lex_lookup("values", xa_fnctx_xfcenv(ctx))).is_none()) {
                    xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod_, mode)
                } else {
                    let argc = xa_list_len(args);
                    if ((selffn.len() > 0) &&
                        (hname == selffn) &&
                        (tail_2 == true) &&
                        (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none() &&
                        (argc == xa_list_len(xa_fnctx_xfcparams(ctx)))) {
                        xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod_, mode)
                    } else if ((tail_2 == true) &&
                        (xa_fnctx_xfcinlinedepth(ctx) == 0) &&
                        (xa_cg_arena_depth(ctx) == 0) &&
                        xa_cmod_xcmprof(mod_).is_none() &&
                        xa_fnctx_xfcleaf(ctx).is_none() &&
                        (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none() &&
                        al_truthy({
                            let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
                            (
                                (!frec.is_none()) &&
                                (
                                    (argc == nth(1, frec)) &&
                                    (
                                        (xa_o2_fn_f64abi_p(hname, mod_)).is_none() &&
                                        (
                                            (xa_cmod_declared_retcnt(hname, mod_) == 1) ||
                                            (xa_sb_get(hname, xa_cmod_xcminline(mod_))).is_none()
                                        )
                                    )
                                )
                            )
                        })) {
                        xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(args, ctx, rem), selffn, allowcca, mod_, mode)
                    } else if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                        None
                    } else {
                        let br = xa_o2_cf2_builtin(hname, args, argc, ctx, mod_, allowcca, mode, rem);
                        if br.is_none() {
                            None
                        } else {
                            xa_o2_cf_ext_loop(tail(br), selffn, allowcca, mod_, head(br))
                        }
                    }
                }
            }
        }
    }
}

/// Return the extended register pool (`rbx/r14/r15` plus caller-saved `r11/r9/[r8]`) safe to allocate in a call-free self-TCO loop.
pub fn xa_o2_cf_loop_ext_regs(fname: Val, body: Val, ctx: Val, mod_: Val) -> Val {
    let res = xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(body, ctx, true, None), fname, true, mod_, sym("safe"));
    if res.is_none() {
        None
    } else if (res == sym("dyn-cca")) {
        vec![3, 14, 15, 11, 9]
    } else {
        vec![3, 14, 15, 11, 9, 8]
    }
}

/// Push expressions with a shared context onto the basic call-free analysis worklist.
pub fn xa_o2_cf_push_list<A, B>(es: Vec<A>, ctx: B, wl: XaCompExprPairList<A, B>) -> XaCompExprPairList<A, B> {
    if es.is_none() {
        wl
    } else {
        xa_o2_cf_push_list(tail(es), ctx, cons(cons(head(es), ctx), wl))
    }
}

/// Push `let` binding RHS expressions onto the basic call-free analysis worklist.
pub fn xa_o2_cf_push_bnds(bnds: Val, ctx: Val, wl: Val) -> Val {
    if bnds.is_none() {
        cons(true, wl)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none() || pairp(tail(b)).is_none()) {
            None
        } else {
            xa_o2_cf_push_bnds(tail(bnds), ctx, cons(cons(nth(1, b), ctx), wl))
        }
    }
}

/// Thread static types through `let*` bindings while queuing RHS forms for basic call-free analysis.
pub fn xa_o2_cf_letstar_step(bnds: Val, curctx: Val, mod_: Val, wl: Val) -> Val {
    if bnds.is_none() {
        cons(curctx, wl)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none() || pairp(tail(b)).is_none()) {
            None
        } else {
            let vn = head(b).to_string();
            let ismut = (xa_avl_get(vn, xa_fnctx_xfcmut(curctx))).is_none().is_none();
            let vt = (if al_truthy(ismut) { 0 } else { xa_expr_type(nth(1, b), curctx, mod_) });
            let nenv = cons(cons(vn, vec![0, 0, 0]), xa_fnctx_xfcenv(curctx));
            let nfix = cons(cons(vn, vt), xa_fnctx_xfcfix(curctx));
            let nctx = xa_ctx_with_fix(xa_ctx_with_env(curctx, nenv), nfix);
            xa_o2_cf_letstar_step(tail(bnds), nctx, mod_, cons(cons(nth(1, b), curctx), wl))
        }
    }
}

/// Queue non-default `cond` tests and clause bodies onto the basic call-free analysis worklist.
pub fn xa_o2_cf_cond_loop(cls: Val, ctx: Val, wl: Val) -> Val {
    if cls.is_none() {
        cons(true, wl)
    } else if pairp(cls).is_none() {
        None
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let tst = head(cl);
            let isdef = xa_cond_is_default_p(tst, xa_lex_lookup("t", xa_fnctx_xfcenv(ctx)));
            let wl1 = (if al_truthy(isdef) { wl } else { cons(cons(tst, ctx), wl) });
            xa_o2_cf_cond_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl1))
        }
    }
}

/// Verify that all `case` datums are nil, symbols, or fixnums so comparison needs no runtime helper call.
pub fn xa_o2_cf_case_datums_p(ds: Val) -> Val {
    if ds.is_none() {
        true
    } else if pairp(ds).is_none() {
        None
    } else {
        let d = head(ds);
        if (d.is_none() || symbolp(d) || (numberp(d) && al_truthy(xa_fixnum_fits(d)))) {
            xa_o2_cf_case_datums_p(tail(ds))
        } else {
            None
        }
    }
}

/// Validate `case` datums and queue clause bodies for basic call-free analysis.
pub fn xa_o2_cf_case_loop(cls: Val, ctx: Val, wl: Val) -> Val {
    if cls.is_none() {
        cons(true, wl)
    } else if pairp(cls).is_none() {
        None
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let hd = head(cl);
            if al_truthy(xa_case_is_def_head_p(hd)) {
                xa_o2_cf_case_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl))
            } else if xa_o2_cf_case_datums_p(xa_case_norm_datums(hd)).is_none() {
                None
            } else {
                xa_o2_cf_case_loop(tail(cls), ctx, xa_o2_cf_push_list(tail(cl), ctx, wl))
            }
        }
    }
}

/// Recognize fixnum arithmetic, comparison, and bitwise builtins that emit inline instructions with no runtime calls.
pub fn xa_o2_cf_fxop_p(hname: Val, argc: Val) -> Val {
    if ((hname == "fx-") && ((argc == 1) || (argc == 2))) {
        true
    } else if (!(argc == 2)) {
        None
    } else {
        (
            (hname == "fx+") ||
            (
                (hname == "fx*") ||
                (
                    (hname == "fx<") ||
                    (
                        (hname == "fx<=") ||
                        (
                            (hname == "fx>") ||
                            (
                                (hname == "fx>=") ||
                                (
                                    (hname == "fx=") ||
                                    (
                                        (hname == "fxand") ||
                                        ((hname == "fxor") || ((hname == "fxxor") || ((hname == "fxshl") || (hname == "fxshr"))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    }
}

/// Recognize inline type-predicate builtins that never emit runtime calls.
pub fn xa_o2_cf_pred_p(hname: Val) -> Val {
    (
        (hname == "null") ||
        (
            (hname == "not") ||
            (
                (hname == "pairp") ||
                (
                    (hname == "symbolp") ||
                    (
                        (hname == "stringp") ||
                        (
                            (hname == "numberp") ||
                            (
                                (hname == "vecp") ||
                                (
                                    (hname == "mapp") ||
                                    (
                                        (hname == "slicep") ||
                                        (
                                            (hname == "f64p") ||
                                            (
                                                (hname == "f64-vecp") ||
                                                (
                                                    (hname == "i64-vecp") ||
                                                    ((hname == "f32-vecp") || ((hname == "i32-vecp") || (hname == "u8-vecp")))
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
}

/// Queue arguments of a fixnum builtin for call-free analysis, unwrapping zero-call terminal typed `i64-vec` loads.
pub fn xa_o2_cf_push_fxargs(args: Val, argc: Val, ctx: Val, mod_: Val, wl: Val) -> Val {
    if (argc == 1) {
        let e1 = head(args);
        if al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod_)) {
            xa_o2_cf_push_list(tail(e1), ctx, wl)
        } else {
            cons(cons(e1, ctx), wl)
        }
    } else {
        let e1 = head(args);
        let e2 = nth(1, args);
        let wl1 = if al_truthy(xa_o2_typed_i64vecref_p(e2, ctx, mod_)) {
            xa_o2_cf_push_list(tail(e2), ctx, wl)
        } else {
            cons(cons(e2, ctx), wl)
        };
        if (al_truthy(xa_atom_in_p(e2, ctx)) && al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod_))) {
            xa_o2_cf_push_list(tail(e1), ctx, wl1)
        } else {
            cons(cons(e1, ctx), wl1)
        }
    }
}

/// Check whether a builtin call compiles completely inline (call-free) under current inferred argument types.
pub fn xa_o2_cf_builtin_p(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val, wl: Val) -> Val {
    if al_truthy(xa_o2_cf_fxop_p(hname, argc)) {
        cons(true, xa_o2_cf_push_fxargs(args, argc, ctx, mod_, wl))
    } else if al_truthy(xa_o2_typed_pvecref_p(hname, args, argc, ctx, mod_)) {
        cons(true, xa_o2_cf_push_list(args, ctx, wl))
    } else if ((argc == 2) && (hname == "eq")) {
        cons(true, xa_o2_cf_push_list(args, ctx, wl))
    } else if ((argc == 1) && al_truthy(xa_o2_cf_pred_p(hname))) {
        cons(true, xa_o2_cf_push_list(args, ctx, wl))
    } else if ((argc == 1) && (hname == "string-length")) {
        if (xa_expr_type(head(args), ctx, mod_) == "str") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "vec-len")) {
        let vt = xa_expr_type(head(args), ctx, mod_);
        if al_truthy(xa_boxed_vec_type_p(vt, mod_)) {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "i64-vec-len")) {
        if (xa_expr_type(head(args), ctx, mod_) == "i64-vec") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "f32-vec-len")) {
        if (xa_expr_type(head(args), ctx, mod_) == "f32-vec") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "i32-vec-len")) {
        if (xa_expr_type(head(args), ctx, mod_) == "i32-vec") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "u8-vec-len")) {
        if (xa_expr_type(head(args), ctx, mod_) == "u8-vec") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && (hname == "len")) {
        let xt = xa_expr_type(head(args), ctx, mod_);
        if ((xt == "str") ||
            (xt == "i64-vec") ||
            (xt == "f32-vec") ||
            (xt == "i32-vec") ||
            (xt == "u8-vec") ||
            al_truthy(xa_boxed_vec_type_p(xt, mod_))) {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 1) && ((hname == "car") || (hname == "cdr"))) {
        if (xa_expr_type(head(args), ctx, mod_) == "pair") {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if ((argc == 2) && ((hname == "vec-ref") || (hname == "at"))) {
        let vt = xa_expr_type(head(args), ctx, mod_);
        let nf = (if stringp(vt) { xa_typ_struct_nf(vt, mod_) } else { None });
        if ((numberp(nf) &&
                (xa_raw_struct_p(vt, mod_)).is_none() &&
                numberp(nth(1, args)) &&
                (nth(1, args) >= 0) &&
                (nth(1, args) <= nf)) ||
            (al_truthy(xa_adt_type_p(vt, mod_)) && (nth(1, args) == 0))) {
            cons(true, cons(cons(head(args), ctx), wl))
        } else {
            None
        }
    } else if (al_truthy(xa_cmod_o2_p(mod_)) && (argc == 2) && (hname == "bytes-u32-at")) {
        cons(true, xa_o2_cf_push_list(args, ctx, wl))
    } else if ((argc == 2) &&
        ((hname == "<") || (hname == "<=") || (hname == ">") || (hname == ">=") || (hname == "=")) &&
        al_truthy(xa_expr_fixnum_p(head(args), ctx, mod_)) &&
        al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod_))) {
        cons(true, xa_o2_cf_push_list(args, ctx, wl))
    } else {
        None
    }
}

/// Worklist analyzer verifying an expression subtree emits zero function or runtime-helper calls.
pub fn xa_o2_callfree_loop(wl: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let item = head(wl);
        let rem = tail(wl);
        let expr = head(item);
        let ctx = tail(item);
        if (expr.is_none() || numberp(expr) || stringp(expr)) {
            xa_o2_callfree_loop(rem, mod_)
        } else if symbolp(expr) {
            let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
            if (loc.is_none().is_none() && (head(loc) == 3)) {
                None
            } else {
                xa_o2_callfree_loop(rem, mod_)
            }
        } else if pairp(expr).is_none() {
            xa_o2_callfree_loop(rem, mod_)
        } else {
            let hd = head(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hname = hd.to_string();
                let args = tail(expr);
                if ((hname == "quote") || (hname == "__xa_vec_lit")) {
                    xa_o2_callfree_loop(rem, mod_)
                } else if (hname == "__xa_uniq") {
                    xa_o2_callfree_loop((if pairp(tail(args)) { cons(cons(nth(1, args), ctx), rem) } else { rem }), mod_)
                } else if ((hname == "and") || (hname == "or") || (hname == "progn")) {
                    xa_o2_callfree_loop(xa_o2_cf_push_list(args, ctx, rem), mod_)
                } else if (hname == "if") {
                    let argc = xa_list_len(args);
                    if ((argc < 2) || (argc > 3)) {
                        None
                    } else {
                        let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod_);
                        let wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem));
                        let wl2 = (if (argc == 3) { cons(cons(nth(2, args), ctx), wl1) } else { wl1 });
                        xa_o2_callfree_loop(wl2, mod_)
                    }
                } else if (hname == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))) {
                        None
                    } else {
                        let pr = xa_o2_cf_push_bnds(head(args), ctx, rem);
                        if pr.is_none() {
                            None
                        } else {
                            let ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod_);
                            xa_o2_callfree_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod_)
                        }
                    }
                } else if (hname == "let*") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        al_truthy(xa_bnds_any_boxed_p(head(args), xa_fnctx_xfcboxed(ctx)))) {
                        None
                    } else {
                        let pr = xa_o2_cf_letstar_step(head(args), ctx, mod_, rem);
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_callfree_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod_)
                        }
                    }
                } else if (hname == "cond") {
                    let pr = xa_o2_cf_cond_loop(args, ctx, rem);
                    if pr.is_none() {
                        None
                    } else {
                        xa_o2_callfree_loop(tail(pr), mod_)
                    }
                } else if (hname == "case") {
                    if pairp(args).is_none() {
                        None
                    } else {
                        let pr = xa_o2_cf_case_loop(tail(args), ctx, cons(cons(head(args), ctx), rem));
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_callfree_loop(tail(pr), mod_)
                        }
                    }
                } else if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                    None
                } else {
                    let br = xa_o2_cf_builtin_p(hname, args, xa_list_len(args), ctx, mod_, rem);
                    if br.is_none() {
                        None
                    } else {
                        xa_o2_callfree_loop(tail(br), mod_)
                    }
                }
            }
        }
    }
}

/// Entry point testing whether a list of expressions compiles without any function or runtime calls.
pub fn xa_o2_callfree_exprs_p(exprs: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_callfree_loop(xa_o2_cf_push_list(exprs, ctx, None), mod_)
}

/// Add already-evaluated `let` sibling names as opaque entries so scratch-register call-free checks respect shadowing.
pub fn xa_env_add_acc_sibs(acc: Val, env: Val, fix: Val) -> Val {
    if acc.is_none() {
        cons(env, fix)
    } else {
        let aname = head(head(acc));
        xa_env_add_acc_sibs(tail(acc), cons(cons(aname, vec![0, 0, 0]), env), cons(cons(aname, 0), fix))
    }
}

/// Add remaining `let` binding names as opaque entries to preserve shadowing during call-free analysis.
pub fn xa_env_add_bnd_sibs(bnds: Val, env: Val, fix: Val) -> Val {
    if bnds.is_none() {
        cons(env, fix)
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none()) {
            xa_env_add_bnd_sibs(tail(bnds), env, fix)
        } else {
            let bn = head(b).to_string();
            xa_env_add_bnd_sibs(tail(bnds), cons(cons(bn, vec![0, 0, 0]), env), cons(cons(bn, 0), fix))
        }
    }
}

/// Find `(first-free . first-non8)` unused candidate scratch registers in one scan so call-free analysis runs at most once.
pub fn xa_pick_free_scratch_pair(cands: Val, env: Val, first_free: Val) -> Val {
    if cands.is_none() {
        cons(first_free, None)
    } else {
        let r = head(cands);
        if (xa_env_uses_reg_p(env, r)).is_none() {
            let ff = (if first_free.is_none() { r } else { first_free });
            if (!(r == 8)) {
                cons(ff, r)
            } else {
                xa_pick_free_scratch_pair(tail(cands), env, ff)
            }
        } else {
            xa_pick_free_scratch_pair(tail(cands), env, first_free)
        }
    }
}

/// Run call-free analysis once for a `let` binding's remaining scope, returning `nil`, `'dyn-cca`, or `'safe`.
pub fn xa_cg_let_scratch_res(vname: Val, isfix: Val, sreg: Val, acc: Val, rembnds: Val, body: Val, outerctx: Val, tailo2: Val, mod_: Val) -> Val {
    let boxed = xa_fnctx_xfcboxed(outerctx);
    if ((!(xa_avl_get(vname, boxed)).is_none()) ||
        al_truthy(xa_acc_any_boxed_p(acc, boxed)) ||
        al_truthy(xa_bnds_any_boxed_p(rembnds, boxed))) {
        None
    } else {
        let wl1 = xa_o2_cf2_push_nontail(xa_bnds_rhss(rembnds, None), outerctx, None);
        let p1 = xa_env_add_acc_sibs(reverse(acc), xa_fnctx_xfcenv(outerctx), xa_fnctx_xfcfix(outerctx));
        let nenv1 = cons(cons(vname, vec![0, sreg, 0]), head(p1));
        let nfix1 = cons(cons(vname, isfix), tail(p1));
        let p2 = xa_env_add_bnd_sibs(rembnds, nenv1, nfix1);
        let chkctx = xa_ctx_with_fix(xa_ctx_with_env(outerctx, head(p2)), tail(p2));
        let wl2 = xa_o2_cf2_push_seq(body, chkctx, tailo2, wl1);
        let selffn = if (al_truthy(tailo2) && (xa_fnctx_xfcbodylbl(outerctx).len() > 0)) {
            xa_fnctx_xfcfn(outerctx)
        } else {
            ""
        };
        xa_o2_cf_ext_loop(wl2, selffn, true, mod_, sym("safe"))
    }
}

/// Prove it is safe to home a `let` variable in a caller-saved scratch register (`r8`/`r9`/`r11`) across remaining RHSs and body.
pub fn xa_cg_let_scratch_ok_p(vname: Val, isfix: Val, sreg: Val, acc: Val, rembnds: Val, body: Val, outerctx: Val, tailo2: Val, mod_: Val) -> Val {
    if sreg.is_none() {
        None
    } else {
        let res = xa_cg_let_scratch_res(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod_);
        if res.is_none() {
            None
        } else if ((sreg == 8) && (res == sym("dyn-cca"))) {
            None
        } else {
            true
        }
    }
}

/// Choose the first free caller-saved scratch register proven safe for a `let` binding across the remaining scope.
pub fn xa_cg_let_pick_scratch(cands: Val, vname: Val, isfix: Val, acc: Val, rembnds: Val, body: Val, outerctx: Val, tailo2: Val, mod_: Val) -> Val {
    let fp = xa_pick_free_scratch_pair(cands, xa_fnctx_xfcenv(outerctx), None);
    let ff = head(fp);
    let fn8 = tail(fp);
    if ff.is_none() {
        None
    } else {
        let res = xa_cg_let_scratch_res(vname, isfix, ff, acc, rembnds, body, outerctx, tailo2, mod_);
        if res.is_none() {
            None
        } else if (res == sym("dyn-cca")) {
            fn8
        } else {
            ff
        }
    }
}

/// Evaluate parallel `let` binding RHSs into callee-saved regs, reclaimed tail regs, call-free scratch regs, or stack spill slots.
pub fn xa_cg_let_eval(bnds: Val, outerctx: Val, ctx: Val, mod_: Val, acc: Val, tailo2: Val, allowscr: Val, body: Val) -> Val {
    if bnds.is_none() {
        vec![reverse(acc), ctx, mod_]
    } else {
        let b = head(bnds);
        let vname = head(b).to_string();
        let rhs = nth(1, b);
        let fregs = xa_fnctx_xfcfreeregs(ctx);
        let isbox = (xa_avl_get(vname, xa_fnctx_xfcboxed(ctx))).is_none().is_none();
        let ismut = (xa_avl_get(vname, xa_fnctx_xfcmut(ctx))).is_none().is_none();
        if (fregs.is_none().is_none() && isbox.is_none() && ismut.is_none()) {
            xa_cg_let_eval_reg(vname, rhs, head(fregs), tail(fregs), tail(bnds), outerctx, ctx, mod_, acc, tailo2, allowscr, body)
        } else if (al_truthy(tailo2) && isbox.is_none() && ismut.is_none()) {
            xa_cg_let_eval_reclaim(vname, rhs, tail(bnds), outerctx, ctx, mod_, acc, allowscr, body)
        } else {
            let iscapt = (xa_avl_get(vname, xa_fnctx_xfccapt(ctx))).is_none().is_none();
            let isfix = xa_fix_flag(isbox, ismut, rhs, outerctx, mod_);
            let sreg = if (al_truthy(allowscr) && isbox.is_none() && ismut.is_none() && iscapt.is_none()) {
                xa_cg_let_pick_scratch(vec![8, 9, 11], vname, isfix, acc, tail(bnds), body, outerctx, tailo2, mod_)
            } else {
                None
            };
            if sreg.is_none().is_none() {
                xa_cg_let_eval_scratch(vname, rhs, isfix, sreg, tail(bnds), outerctx, ctx, mod_, acc, tailo2, allowscr, body)
            } else {
                let sp = xa_ctx_alloc_slot(ctx);
                let sl = head(sp);
                let ctx1 = tail(sp);
                let evctx = xa_fnctx_upd(
                    outerctx,
                    _slot,
                    xa_fnctx_xfcslot(ctx1),
                    _maxslot,
                    xa_fnctx_xfcmaxslot(ctx1),
                    _freeregs,
                    xa_fnctx_xfcfreeregs(ctx1)
                );
                let rr = xa_cg_expr(rhs, None, evctx, mod_);
                let ctx2 = xa_fnctx_upd(ctx1, _maxslot, xa_fnctx_xfcmaxslot(head(rr)));
                let mod2 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0));
                let loc = vec![1, sl, 0];
                let ent = vec![vname, loc, isfix];
                xa_cg_let_eval(tail(bnds), outerctx, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)
            }
        }
    }
}

/// Insert an unforgeable non-string placeholder binding into the context env to prevent inner allocations from reusing a claimed register.
pub fn xa_ctx_reserve_reg(ctx: Val, reg: Val) -> Val {
    xa_ctx_with_env(ctx, cons(cons(sym("__xa_reg_rsv"), vec![0, reg, 0]), xa_fnctx_xfcenv(ctx)))
}

/// Evaluate a `let` binding RHS directly into a proven-safe caller-saved scratch register and reserve it in outerctx.
pub fn xa_cg_let_eval_scratch(vname: Val, rhs: Val, isfix: Val, sreg: Val, rembnds: Val, outerctx: Val, ctx: Val, mod_: Val, acc: Val, tailo2: Val, allowscr: Val, body: Val) -> Val {
    let evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    );
    let ev = if al_truthy(xa_atom_p(rhs)) {
        cons(xa_fnctx_xfcmaxslot(ctx), xa_emit_atom_into(rhs, sreg, evctx, mod_))
    } else {
        {
            let rr = xa_cg_expr(rhs, None, evctx, mod_);
            cons(xa_fnctx_xfcmaxslot(head(rr)), xa_emit(tail(rr), mov_rr(sreg, 0)))
        }
    };
    let ctx2 = xa_fnctx_upd(ctx, _maxslot, head(ev));
    let outerctx2 = xa_ctx_reserve_reg(outerctx, sreg);
    let ent = vec![vname, vec![0, sreg, 0], isfix];
    xa_cg_let_eval(rembnds, outerctx2, ctx2, tail(ev), cons(ent, acc), tailo2, allowscr, body)
}

/// Evaluate a tail-position `-O2` `let` binding and place it into a reclaimed dead callee-saved register, scratch register, or stack slot.
pub fn xa_cg_let_eval_reclaim(vname: Val, rhs: Val, rembnds: Val, outerctx: Val, ctx: Val, mod_: Val, acc: Val, allowscr: Val, body: Val) -> Val {
    let isfix = xa_fix_flag(None, None, rhs, outerctx, mod_);
    let evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    );
    let ev = if al_truthy(xa_atom_p(rhs)) {
        cons(xa_fnctx_xfcmaxslot(ctx), xa_emit_atom_into(rhs, 0, evctx, mod_))
    } else {
        {
            let rr = xa_cg_expr(rhs, None, evctx, mod_);
            cons(xa_fnctx_xfcmaxslot(head(rr)), tail(rr))
        }
    };
    let mx = head(ev);
    let mod1 = tail(ev);
    let remexprs = xa_append_fast(xa_bnds_rhss(rembnds, None), body);
    let accmask = xa_o2_acc_reg_mask(acc, 0);
    let nfregs = xa_o2_reclaim_tail_regs_mask(xa_fnctx_xfcenv(outerctx), None, remexprs, accmask);
    if nfregs.is_none().is_none() {
        let reg = head(nfregs);
        let ctx2 = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, tail(nfregs));
        let outerctx2 = xa_ctx_reserve_reg(outerctx, reg);
        let mod2 = xa_emit(mod1, mov_rr(reg, 0));
        let ent = vec![vname, vec![0, reg, 0], isfix];
        xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), true, allowscr, body)
    } else {
        let iscapt = (xa_avl_get(vname, xa_fnctx_xfccapt(ctx))).is_none().is_none();
        let sreg = if (al_truthy(allowscr) && iscapt.is_none()) {
            xa_cg_let_pick_scratch(vec![8, 9, 11], vname, isfix, acc, rembnds, body, outerctx, true, mod1)
        } else {
            None
        };
        if sreg.is_none().is_none() {
            let ctx2 = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, None);
            let outerctx2 = xa_ctx_reserve_reg(outerctx, sreg);
            let mod2 = xa_emit(mod1, mov_rr(sreg, 0));
            let ent = vec![vname, vec![0, sreg, 0], isfix];
            xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), true, allowscr, body)
        } else {
            let ctxm = xa_fnctx_upd(ctx, _maxslot, mx, _freeregs, None);
            let sp = xa_ctx_alloc_slot(ctxm);
            let sl = head(sp);
            let ctx2 = tail(sp);
            let mod2 = xa_emit(mod1, mov_mr(5, xa_slot_off(sl), 0));
            let ent = vec![vname, vec![1, sl, 0], isfix];
            xa_cg_let_eval(rembnds, outerctx, ctx2, mod2, cons(ent, acc), true, allowscr, body)
        }
    }
}

/// Evaluate a `let` binding RHS into a free callee-saved register, dispatching to the atomic fast path when possible.
pub fn xa_cg_let_eval_reg(vname: Val, rhs: Val, reg: Val, remregs: Val, rembnds: Val, outerctx: Val, ctx: Val, mod_: Val, acc: Val, tailo2: Val, allowscr: Val, body: Val) -> Val {
    let evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(ctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(ctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(ctx)
    );
    if al_truthy(xa_atom_p(rhs)) {
        xa_cg_let_eval_reg_atom(vname, rhs, reg, remregs, rembnds, outerctx, ctx, evctx, mod_, acc, tailo2, allowscr, body)
    } else {
        let isfix = xa_fix_flag(None, None, rhs, outerctx, mod_);
        let rr = xa_cg_expr(rhs, None, evctx, mod_);
        let ctx2 = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rr)), _freeregs, remregs);
        let outerctx2 = xa_ctx_reserve_reg(outerctx, reg);
        let mod2 = xa_emit(tail(rr), mov_rr(reg, 0));
        let loc = vec![0, reg, 0];
        let ent = vec![vname, loc, isfix];
        xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)
    }
}

/// Fast path that loads an atomic `let` binding RHS directly into a free callee-saved register without using rax.
pub fn xa_cg_let_eval_reg_atom(vname: Val, rhs: Val, reg: Val, remregs: Val, rembnds: Val, outerctx: Val, ctx: Val, evctx: Val, mod_: Val, acc: Val, tailo2: Val, allowscr: Val, body: Val) -> Val {
    let isfix = xa_fix_flag(None, None, rhs, outerctx, mod_);
    let mod2 = xa_emit_atom_into(rhs, reg, evctx, mod_);
    let ctx2 = xa_fnctx_upd(ctx, _freeregs, remregs);
    let outerctx2 = xa_ctx_reserve_reg(outerctx, reg);
    let loc = vec![0, reg, 0];
    let ent = vec![vname, loc, isfix];
    xa_cg_let_eval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body)
}

/// Install evaluated parallel `let` binding locations and static type flags into the body context.
pub fn xa_cg_let_bind(pairs: Val, ctx: Val, mod_: Val) -> Val {
    if pairs.is_none() {
        cons(ctx, mod_)
    } else {
        let p = head(pairs);
        let vname = head(p);
        let loc = nth(1, p);
        let isfix = nth(2, p);
        xa_cg_let_bind_direct(vname, loc, isfix, tail(pairs), ctx, mod_)
    }
}

/// Bind one evaluated `let` variable into the lexical environment and static type table before continuing.
pub fn xa_cg_let_bind_direct(vname: Val, loc: Val, isfix: Val, rem: Val, ctx: Val, mod_: Val) -> Val {
    let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx));
    let nfix = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx));
    let ctx2 = xa_fnctx_upd(ctx, _env, nenv, _fix, nfix);
    xa_cg_let_bind(rem, ctx2, mod_)
}

/// Compile `(let ((v e) ...) body ...)` with `-O2` tail-register reclamation, call-free scratch regs, and BCE/FBIP narrowing.
pub fn xa_cg_let(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let savedenv = xa_fnctx_xfcenv(ctx);
    let savedslot = xa_fnctx_xfcslot(ctx);
    let savedregs = xa_fnctx_xfcfreeregs(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let tailo2 = if al_truthy(xa_cmod_o2_p(mod_)) {
        ((intail == true) && xa_fnctx_xfcleaf(ctx).is_none())
    } else {
        None
    };
    let allowscr = if al_truthy(xa_cmod_o2_p(mod_)) {
        (xa_fnctx_xfcleaf(ctx).is_none() && (!(intail == 2)))
    } else {
        None
    };
    let initregs = if al_truthy(tailo2) {
        xa_o2_reclaim_tail_regs(savedenv, savedregs, xa_append_fast(xa_bnds_rhss(bnds, None), body))
    } else {
        savedregs
    };
    let ctx0 = (if al_truthy(tailo2) { xa_ctx_with_freeregs(ctx, initregs) } else { ctx });
    let ev = xa_cg_let_eval(bnds, ctx, ctx0, mod_, None, tailo2, allowscr, body);
    let pairs = head(ev);
    let ctx1 = nth(1, ev);
    let mod1 = nth(2, ev);
    let bd = xa_cg_let_bind(pairs, ctx1, mod1);
    let ctx2 = xa_bce_narrow_let(bnds, ctx, savedfix, head(bd), tail(bd));
    let mod2 = tail(bd);
    let rb = xa_cg_seq(body, intail, ctx2, mod2);
    let ctx3 = {
        let __rec = head(rb);
        xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    };
    cons(ctx3, tail(rb))
}

/// Check whether any active (unshadowed) binding in `env` currently occupying register `r` is referenced in `remexprs`.
pub fn xa_o2_reg_live_in_env_p(env: Val, r: Val, remexprs: Val, seen: Val) -> Val {
    if env.is_none() {
        None
    } else {
        let ent = head(env);
        let nm = head(ent);
        let loc = tail(ent);
        if stringp(nm).is_none() {
            if ((head(loc) == 0) && (nth(1, loc) == r)) {
                true
            } else {
                xa_o2_reg_live_in_env_p(tail(env), r, remexprs, seen)
            }
        } else if (!(xa_avl_get(nm, seen)).is_none()) {
            xa_o2_reg_live_in_env_p(tail(env), r, remexprs, seen)
        } else {
            let nseen = xa_avl_put(nm, true, seen);
            if ((head(loc) == 0) && (nth(1, loc) == r) && al_truthy(xa_exprs_use_var_p(remexprs, nm))) {
                true
            } else {
                xa_o2_reg_live_in_env_p(tail(env), r, remexprs, nseen)
            }
        }
    }
}

/// Report whether scratch register `r` is free or holds only bindings dead in `remexprs` (reclaiming dead `savedenv` regs in tail position).
pub fn xa_o2_scratch_reg_free_p(r: Val, ctx: Val, savedenv: Val, remexprs: Val, tailo2: Val) -> Val {
    if (xa_env_uses_reg_p(xa_fnctx_xfcenv(ctx), r)).is_none() {
        true
    } else if ((tailo2 == true).is_none() && al_truthy(xa_env_uses_reg_p(savedenv, r))) {
        None
    } else {
        (xa_o2_reg_live_in_env_p(xa_fnctx_xfcenv(ctx), r, remexprs, None)).is_none()
    }
}

/// Find `(first-free . first-non8)` available scratch registers (including dead intra-`let*` and tail `savedenv` regs) in one scan.
pub fn xa_pick_free_scratch_pair_dead(cands: Val, ctx: Val, savedenv: Val, remexprs: Val, tailo2: Val, first_free: Val) -> Val {
    if cands.is_none() {
        cons(first_free, None)
    } else {
        let r = head(cands);
        if al_truthy(xa_o2_scratch_reg_free_p(r, ctx, savedenv, remexprs, tailo2)) {
            let ff = (if first_free.is_none() { r } else { first_free });
            if (!(r == 8)) {
                cons(ff, r)
            } else {
                xa_pick_free_scratch_pair_dead(tail(cands), ctx, savedenv, remexprs, tailo2, ff)
            }
        } else {
            xa_pick_free_scratch_pair_dead(tail(cands), ctx, savedenv, remexprs, tailo2, first_free)
        }
    }
}

/// Check whether a `let*` binding `vname` remains unshadowed through `rembnds` and is referenced in `body`.
pub fn xa_cg_letstar_live_to_body_p(vname: Val, rembnds: Val, body: Val) -> Val {
    if rembnds.is_none() {
        xa_exprs_use_var_p(body, vname)
    } else if (pairp(head(rembnds)) &&
        symbolp(head(head(rembnds))) &&
        (head(head(rembnds)).to_string() == vname)) {
        None
    } else {
        xa_cg_letstar_live_to_body_p(vname, tail(rembnds), body)
    }
}

/// Extract the shortest prefix of `rembnds` (stopping before any shadow of `vname`) containing all references to `vname`.
pub fn xa_cg_letstar_live_prefix_loop(vname: Val, rembnds: Val, cur: Val, best: Val) -> Val {
    if rembnds.is_none() {
        reverse(best)
    } else {
        let b = head(rembnds);
        if (pairp(b).is_none() || symbolp(head(b)).is_none() || pairp(tail(b)).is_none()) {
            reverse(best)
        } else {
            let ncur = cons(b, cur);
            let nbest = (if al_truthy(xa_exprs_use_var_p(vec![nth(1, b)], vname)) { ncur } else { best });
            if (head(b).to_string() == vname) {
                reverse(nbest)
            } else {
                xa_cg_letstar_live_prefix_loop(vname, tail(rembnds), ncur, nbest)
            }
        }
    }
}

/// Recognize a terminal unshadowed 3-arg container-update builtin (`put`/`*-vec-set`/`map-put`) with atomic args so `sreg` is read into `rdi/rsi/rdx` before any call.
pub fn xa_cg_atomic_call_rhs_p(rhs: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(rhs).is_none() || symbolp(head(rhs)).is_none()) {
        None
    } else {
        let hn = head(rhs).to_string();
        let args = tail(rhs);
        if (xa_list_len(args) == 3) {
            if ((hn == "put") ||
                    (hn == "i64-vec-set") ||
                    (hn == "vec-set") ||
                    (hn == "f64-vec-set") ||
                    (hn == "f32-vec-set") ||
                    (hn == "i32-vec-set") ||
                    (hn == "u8-vec-set") ||
                    (hn == "map-put")) {
                if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) {
                    xa_all_atoms_in_p(args, ctx)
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
}

/// Split a non-empty list into `(init . last)` via tail-recursive accumulation.
pub fn xa_list_init_last(xs: Val, acc: Val) -> Val {
    if tail(xs).is_none() {
        cons(reverse(acc), head(xs))
    } else {
        xa_list_init_last(tail(xs), cons(head(xs), acc))
    }
}

/// Run call-free analysis once over a `let*` binding's live range (full scope or live prefix), returning `nil`, `'dyn-cca`, or `'safe`.
pub fn xa_cg_letstar_scratch_res(vname: Val, isfix: Val, sreg: Val, rembnds: Val, body: Val, ctx: Val, tailo2: Val, mod_: Val) -> Val {
    let boxed = xa_fnctx_xfcboxed(ctx);
    if ((!(xa_avl_get(vname, boxed)).is_none()) || al_truthy(xa_bnds_any_boxed_p(rembnds, boxed))) {
        None
    } else {
        let nenv = cons(cons(vname, vec![0, sreg, 0]), xa_fnctx_xfcenv(ctx));
        let nfix = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx));
        let chkctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix);
        let to_body = xa_cg_letstar_live_to_body_p(vname, rembnds, body);
        if al_truthy(to_body) {
            let wexpr = vec![sym("let*"), rembnds, cons(sym("progn"), body)];
            let selffn = if (al_truthy(tailo2) && (xa_fnctx_xfcbodylbl(ctx).len() > 0)) {
                xa_fnctx_xfcfn(ctx)
            } else {
                ""
            };
            xa_o2_cf_ext_loop(vec![vec![wexpr, chkctx, tailo2]], selffn, true, mod_, sym("safe"))
        } else {
            let pref = xa_cg_letstar_live_prefix_loop(vname, rembnds, None, None);
            if pref.is_none() {
                sym("safe")
            } else {
                let il = xa_list_init_last(pref, None);
                let initb = head(il);
                let lastb = tail(il);
                let step = xa_o2_cf2_letstar_step(initb, chkctx, mod_, None);
                let lastctx = (if step.is_none() { None } else { head(step) });
                let chk_pref = if ((!lastctx.is_none()) && al_truthy(xa_cg_atomic_call_rhs_p(nth(1, lastb), lastctx, mod_))) {
                    initb
                } else {
                    pref
                };
                if chk_pref.is_none() {
                    sym("safe")
                } else {
                    xa_o2_cf_ext_loop(vec![vec![vec![sym("let*"), chk_pref, 0], chkctx, None]], "", true, mod_, sym("safe"))
                }
            }
        }
    }
}

/// Prove a `let*` binding can safely live in a caller-saved scratch register across its live range (or full remaining scope).
pub fn xa_cg_letstar_scratch_ok_p(vname: Val, isfix: Val, sreg: Val, rembnds: Val, body: Val, ctx: Val, tailo2: Val, mod_: Val) -> Val {
    if sreg.is_none() {
        None
    } else {
        let res = xa_cg_letstar_scratch_res(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod_);
        if res.is_none() {
            None
        } else if ((sreg == 8) && (res == sym("dyn-cca"))) {
            None
        } else {
            true
        }
    }
}

/// Select the first available caller-saved scratch register (including dead intra-`let*` and tail regs) proven call-free over `vname`'s live range.
pub fn xa_cg_letstar_pick_scratch(cands: Val, vname: Val, isfix: Val, rembnds: Val, body: Val, ctx: Val, savedenv: Val, remexprs: Val, tailo2: Val, mod_: Val) -> Val {
    let fp = xa_pick_free_scratch_pair_dead(cands, ctx, savedenv, remexprs, tailo2, None);
    let ff = head(fp);
    let fn8 = tail(fp);
    if ff.is_none() {
        None
    } else {
        let res = xa_cg_letstar_scratch_res(vname, isfix, ff, rembnds, body, ctx, tailo2, mod_);
        if res.is_none() {
            None
        } else if (res == sym("dyn-cca")) {
            fn8
        } else {
            ff
        }
    }
}

/// Sequentially evaluate and bind `let*` bindings into free regs, reclaimed regs, scratch regs, or stack slots with BCE facts.
pub fn xa_cg_letstar_loop(bnds: Val, tailo2: Val, allowscr: Val, body: Val, savedenv: Val, ctx: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        cons(ctx, mod_)
    } else {
        let b = head(bnds);
        let vname = head(b).to_string();
        let rhs = nth(1, b);
        let fregs = xa_fnctx_xfcfreeregs(ctx);
        let isbox = (xa_avl_get(vname, xa_fnctx_xfcboxed(ctx))).is_none().is_none();
        let ismut = (xa_avl_get(vname, xa_fnctx_xfcmut(ctx))).is_none().is_none();
        if (fregs.is_none().is_none() && isbox.is_none() && ismut.is_none()) {
            xa_cg_letstar_reg(vname, rhs, head(fregs), tail(fregs), tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod_)
        } else if (al_truthy(tailo2) && isbox.is_none() && ismut.is_none()) {
            xa_cg_letstar_reclaim(vname, rhs, tail(bnds), allowscr, body, savedenv, ctx, mod_)
        } else {
            let iscapt = (xa_avl_get(vname, xa_fnctx_xfccapt(ctx))).is_none().is_none();
            let isfix = xa_fix_flag(isbox, ismut, rhs, ctx, mod_);
            let remexprs = if (al_truthy(allowscr) && isbox.is_none() && ismut.is_none() && iscapt.is_none()) {
                cons(rhs, xa_append_fast(xa_bnds_rhss(tail(bnds), None), body))
            } else {
                None
            };
            let sreg = if (al_truthy(allowscr) && isbox.is_none() && ismut.is_none() && iscapt.is_none()) {
                xa_cg_letstar_pick_scratch(vec![8, 9, 11], vname, isfix, tail(bnds), body, ctx, savedenv, remexprs, tailo2, mod_)
            } else {
                None
            };
            if sreg.is_none().is_none() {
                xa_cg_letstar_scratch(vname, rhs, isfix, sreg, tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod_)
            } else {
                let sp = xa_ctx_alloc_slot(ctx);
                let sl = head(sp);
                let ctx1 = tail(sp);
                let rr = xa_cg_expr(rhs, None, ctx1, mod_);
                let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rr);
                let mod2 = tail(rr);
                let mod3 = xa_emit(mod2, mov_mr(5, xa_slot_off(sl), 0));
                let loc = vec![1, sl, 0];
                let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx2));
                let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx2));
                let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
                let ctx3 = xa_fnctx_upd(ctx2, _env, nenv, _fix, nfix);
                xa_cg_letstar_loop(tail(bnds), tailo2, allowscr, body, savedenv, ctx3, mod3)
            }
        }
    }
}

/// Evaluate a `let*` binding into a caller-saved scratch register and install it immediately into the lexical environment.
pub fn xa_cg_letstar_scratch(vname: Val, rhs: Val, isfix: Val, sreg: Val, rembnds: Val, tailo2: Val, allowscr: Val, body: Val, savedenv: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let ev = if al_truthy(xa_atom_p(rhs)) {
        cons(ctx, xa_emit_atom_into(rhs, sreg, ctx, mod_))
    } else {
        {
            let rr = xa_cg_expr(rhs, None, ctx, mod_);
            cons(xa_ctx_restore_car(saved, rr), xa_emit(tail(rr), mov_rr(sreg, 0)))
        }
    };
    let ctx1 = head(ev);
    let loc = vec![0, sreg, 0];
    let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1));
    let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1));
    let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, tail(ev));
    let ctx2 = xa_ctx_with_fix(xa_ctx_with_env(ctx1, nenv), nfix);
    xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, tail(ev))
}

/// Evaluate a tail-position `-O2` `let*` binding and place it in a reclaimed dead register, scratch register, or stack slot.
pub fn xa_cg_letstar_reclaim(vname: Val, rhs: Val, rembnds: Val, allowscr: Val, body: Val, savedenv: Val, ctx: Val, mod_: Val) -> Val {
    let isfix = xa_fix_flag(None, None, rhs, ctx, mod_);
    let saved = xa_fnctx_xfcslot(ctx);
    let ev = if al_truthy(xa_atom_p(rhs)) {
        cons(ctx, xa_emit_atom_into(rhs, 0, ctx, mod_))
    } else {
        {
            let rr = xa_cg_expr(rhs, None, ctx, mod_);
            cons(xa_ctx_restore_car(saved, rr), tail(rr))
        }
    };
    let ctx1 = head(ev);
    let mod1 = tail(ev);
    let remexprs = xa_append_fast(xa_bnds_rhss(rembnds, None), body);
    let nfregs = xa_o2_reclaim_tail_regs(xa_fnctx_xfcenv(ctx1), None, remexprs);
    if nfregs.is_none().is_none() {
        let reg = head(nfregs);
        let mod2 = xa_emit(mod1, mov_rr(reg, 0));
        let loc = vec![0, reg, 0];
        let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1));
        let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1));
        let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
        let ctx2 = xa_fnctx_upd(ctx1, _env, nenv, _freeregs, tail(nfregs), _fix, nfix);
        xa_cg_letstar_loop(rembnds, true, allowscr, body, savedenv, ctx2, mod2)
    } else {
        let iscapt = (xa_avl_get(vname, xa_fnctx_xfccapt(ctx1))).is_none().is_none();
        let sreg = if (al_truthy(allowscr) && iscapt.is_none()) {
            xa_cg_letstar_pick_scratch(vec![8, 9, 11], vname, isfix, rembnds, body, ctx1, savedenv, remexprs, true, mod1)
        } else {
            None
        };
        if sreg.is_none().is_none() {
            let mod2 = xa_emit(mod1, mov_rr(sreg, 0));
            let loc = vec![0, sreg, 0];
            let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1));
            let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1));
            let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
            let ctx2 = xa_ctx_with_fix(xa_ctx_with_env(ctx1, nenv), nfix);
            xa_cg_letstar_loop(rembnds, true, allowscr, body, savedenv, ctx2, mod2)
        } else {
            let sp = xa_ctx_alloc_slot(ctx1);
            let sl = head(sp);
            let ctx2 = tail(sp);
            let mod2 = xa_emit(mod1, mov_mr(5, xa_slot_off(sl), 0));
            let loc = vec![1, sl, 0];
            let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx2));
            let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx2));
            let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
            let ctx3 = xa_fnctx_upd(ctx2, _env, nenv, _freeregs, None, _fix, nfix);
            xa_cg_letstar_loop(rembnds, true, allowscr, body, savedenv, ctx3, mod2)
        }
    }
}

/// Evaluate a `let*` binding into a free callee-saved register, using the atomic fast path when possible.
pub fn xa_cg_letstar_reg(vname: Val, rhs: Val, reg: Val, remregs: Val, rembnds: Val, tailo2: Val, allowscr: Val, body: Val, savedenv: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(rhs)) {
        xa_cg_letstar_reg_atom(vname, rhs, reg, remregs, rembnds, tailo2, allowscr, body, savedenv, ctx, mod_)
    } else {
        let isfix = xa_fix_flag(None, None, rhs, ctx, mod_);
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_cg_expr(rhs, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rr);
        let mod2 = xa_emit(tail(rr), mov_rr(reg, 0));
        let loc = vec![0, reg, 0];
        let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx1));
        let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx1));
        let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
        let ctx2 = xa_fnctx_upd(ctx1, _env, nenv, _freeregs, remregs, _fix, nfix);
        xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)
    }
}

/// Fast path loading an atomic `let*` RHS directly into a callee-saved register and recording its BCE/type facts.
pub fn xa_cg_letstar_reg_atom(vname: Val, rhs: Val, reg: Val, remregs: Val, rembnds: Val, tailo2: Val, allowscr: Val, body: Val, savedenv: Val, ctx: Val, mod_: Val) -> Val {
    let isfix = xa_fix_flag(None, None, rhs, ctx, mod_);
    let mod2 = xa_emit_atom_into(rhs, reg, ctx, mod_);
    let loc = vec![0, reg, 0];
    let nenv = cons(cons(vname, loc), xa_fnctx_xfcenv(ctx));
    let nfix0 = cons(cons(vname, isfix), xa_fnctx_xfcfix(ctx));
    let nfix = xa_bce_add_bnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
    let ctx2 = xa_fnctx_upd(ctx, _env, nenv, _freeregs, remregs, _fix, nfix);
    xa_cg_letstar_loop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)
}

/// Compile `(let* ((v e) ...) body ...)` with sequential scoping, `-O2` register reclamation, and scope restoration on exit.
pub fn xa_cg_letstar(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let savedenv = xa_fnctx_xfcenv(ctx);
    let savedslot = xa_fnctx_xfcslot(ctx);
    let savedregs = xa_fnctx_xfcfreeregs(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let tailo2 = if al_truthy(xa_cmod_o2_p(mod_)) {
        ((intail == true) && xa_fnctx_xfcleaf(ctx).is_none())
    } else {
        None
    };
    let allowscr = if al_truthy(xa_cmod_o2_p(mod_)) {
        (xa_fnctx_xfcleaf(ctx).is_none() && (!(intail == 2)))
    } else {
        None
    };
    let initregs = if al_truthy(tailo2) {
        xa_o2_reclaim_tail_regs(savedenv, savedregs, xa_append_fast(xa_bnds_rhss(bnds, None), body))
    } else {
        savedregs
    };
    let ctx0 = (if al_truthy(tailo2) { xa_ctx_with_freeregs(ctx, initregs) } else { ctx });
    let bd = xa_cg_letstar_loop(bnds, tailo2, allowscr, body, savedenv, ctx0, mod_);
    let ctx1 = head(bd);
    let mod1 = tail(bd);
    let rb = xa_cg_seq(body, intail, ctx1, mod1);
    let ctx2 = {
        let __rec = head(rb);
        xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    };
    cons(ctx2, tail(rb))
}

/// Compile short-circuiting `(and ...)` with flow-sensitive narrowing across successive operands.
pub fn xa_cg_and(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_rrip(0, "rt_val_t"))))
    } else if tail(args).is_none() {
        xa_cg_expr(head(args), intail, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Land_d_", mod_);
        let ldone = head(lp);
        let mod2 = tail(lp);
        let sp = (if (intail == 2) { xa_cmod_label(".Land_s_", mod2) } else { cons(ldone, mod2) });
        let lshort = head(sp);
        let mod2s = tail(sp);
        let res = xa_cg_and_loop(args, lshort, intail, ctx, mod2s);
        let ctxf = xa_ctx_with_fix(head(res), savedfix);
        xa_cg_short_end(ldone, lshort, intail, ctxf, tail(res))
    }
}

/// Emit the shared short-circuit exit label and tail epilogue for tail-position `and`/`or` expressions.
pub fn xa_cg_and_tail_end(ldone: Val, ctx: Val, mod_: Val) -> Val {
    let mod2 = xa_emit(mod_, label(ldone));
    cons(ctx, xa_finish_tail(true, ctx, mod2))
}

/// Emit the short-circuit exit for `and`/`or`, clearing stale MV state on non-final short-circuits when `intail` is 2.
pub fn xa_cg_short_end(ldone: Val, lshort: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (intail == true) {
        xa_cg_and_tail_end(ldone, ctx, mod_)
    } else if (intail == 2) {
        let m1 = xa_emit(mod_, jmp(ldone), label(lshort));
        let m2 = xa_clear_mv_if2(2, m1);
        cons(ctx, xa_emit(m2, label(ldone)))
    } else {
        cons(ctx, xa_emit(mod_, label(ldone)))
    }
}

/// Emit sequential short-circuit checks for `(and ...)`, branching out on `nil` (7) and narrowing subsequent operands.
pub fn xa_cg_and_loop(args: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_expr(head(args), intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(head(args), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let mod2 = xa_emit(tail(r1), cmp_ri(0, 7));
        let mod3 = xa_emit(mod2, jcc("e", ldone));
        let ctx2 = xa_narrow_ctx_for_test(head(args), ctx1, mod3);
        xa_cg_and_loop(tail(args), ldone, intail, ctx2, mod3)
    }
}

/// Compile short-circuiting `(or ...)`, returning the first truthy operand and narrowing false branches as it advances.
pub fn xa_cg_or(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod_), mov_ri(0, 7))))
    } else if tail(args).is_none() {
        xa_cg_expr(head(args), intail, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Lor_d_", mod_);
        let ldone = head(lp);
        let mod2 = tail(lp);
        let sp = (if (intail == 2) { xa_cmod_label(".Lor_s_", mod2) } else { cons(ldone, mod2) });
        let lshort = head(sp);
        let mod2s = tail(sp);
        let res = xa_cg_or_loop(args, lshort, intail, ctx, mod2s);
        let ctxf = xa_ctx_with_fix(head(res), savedfix);
        xa_cg_short_end(ldone, lshort, intail, ctxf, tail(res))
    }
}

/// Emit sequential short-circuit checks for `(or ...)`, branching out on non-`nil` and narrowing falsy facts for remaining terms.
pub fn xa_cg_or_loop(args: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_expr(head(args), intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(head(args), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let mod2 = xa_emit(tail(r1), cmp_ri(0, 7));
        let mod3 = xa_emit(mod2, jcc("ne", ldone));
        let ctx2 = xa_narrow_ctx_for_false(head(args), ctx1, mod3);
        xa_cg_or_loop(tail(args), ldone, intail, ctx2, mod3)
    }
}

/// Compile `(cond (test body ...) ...)` with short-circuit branch fusion and flow-sensitive false-branch narrowing.
pub fn xa_cg_cond(cls: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(xa_clear_mv_if2(intail, mod_), mov_ri(0, 7))))
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Lcond_d_", mod_);
        let ldone = head(lp);
        let mod2 = tail(lp);
        let res = xa_cg_cond_loop(cls, ldone, intail, ctx, mod2);
        let ctxf = xa_ctx_with_fix(head(res), savedfix);
        if (intail == true) {
            cons(ctxf, tail(res))
        } else {
            let mod3 = xa_emit(tail(res), label(ldone));
            cons(ctxf, mod3)
        }
    }
}

/// else/otherwise act as the catch-all clause only when not bound as a local, global or function.
pub fn xa_cg_kw_free_p(nm: Val, ctx: Val, mod_: Val) -> Val {
    (
        (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none() &&
        (
            (xa_sb_has_p(nm, xa_cmod_xcmglobs(mod_))).is_none() &&
            (xa_sb_has_p(nm, xa_cmod_xcmfuns(mod_))).is_none()
        )
    )
}

/// Emit `cond` clauses in order, handling catch-all `t`/`else`/`otherwise`, test-only clauses, and fused-branch clauses.
pub fn xa_cg_cond_loop(cls: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 7))))
    } else {
        let cl = head(cls);
        let tst = head(cl);
        let body = tail(cl);
        if (((tst == true) && (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx))).is_none()) ||
            ((tst == sym("else")) && al_truthy(xa_cg_kw_free_p("else", ctx, mod_))) ||
            ((tst == sym("otherwise")) && al_truthy(xa_cg_kw_free_p("otherwise", ctx, mod_)))) {
            xa_cg_cond_tclause(body, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let np = xa_cmod_label(".Ln", mod_);
            let lnxt = head(np);
            let mod2 = tail(np);
            if body.is_none().is_none() {
                xa_cg_cond_fused(tst, body, tail(cls), lnxt, ldone, intail, ctx, mod2)
            } else {
                let rtst = xa_cg_expr(tst, None, ctx, mod2);
                let ctx1 = xa_ctx_restore_car(saved, rtst);
                let mod3 = xa_emit(tail(rtst), cmp_ri(0, 7));
                let mod4 = xa_emit(mod3, jcc("e", lnxt));
                let mod5 = xa_finish_tail(intail, ctx1, mod4);
                let mod6 = xa_cg_cond_jmpdone(intail, ldone, mod5);
                let mod7 = xa_emit(mod6, label(lnxt));
                let ctx_nx = xa_narrow_ctx_for_false(tst, ctx1, mod7);
                xa_cg_cond_loop(tail(cls), ldone, intail, ctx_nx, mod7)
            }
        }
    }
}

/// Compile a `cond` `(vecp v)` clause with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
pub fn xa_cg_cond_vecp_split(v: Val, tst: Val, body: Val, remcls: Val, lnxt: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let lp1 = xa_cmod_label(".Lvr", mod_);
    let lraw = head(lp1);
    let lp2 = xa_cmod_label(".Lvt", tail(lp1));
    let lrawthn = head(lp2);
    let m0 = xa_emit_atom_into(v, 0, ctx, tail(lp2));
    let m1 = xa_emit(
        m0,
        lea_rm(1, 0, -5),
        test_ri(1, 7),
        jcc("ne", lnxt),
        mov_rm(1, 0, -5),
        and_ri(1, 248),
        cmp_ri(1, 104),
        jcc("ne", lraw)
    );
    let ctx_thn = xa_narrow_ctx_for_test(tst, ctx, m1);
    let fix_ns = cons(cons(sym("__vecp_nosplit"), true), xa_fnctx_xfcfix(ctx_thn));
    let ctx_bvec = xa_ctx_with_fix(ctx_thn, xa_bce_add_bvec(v.to_string(), fix_ns, ctx_thn));
    let rb = xa_cg_seq(body, intail, ctx_bvec, m1);
    let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx));
    let m2 = xa_cg_cond_jmpdone(intail, ldone, tail(rb));
    let mraw = xa_emit(
        m2,
        label(lraw),
        cmp_ri(1, 120),
        jcc("e", lrawthn),
        cmp_ri(1, 152),
        jcc("ne", lnxt),
        label(lrawthn)
    );
    let ctx_raw = xa_ctx_with_fix(ctx2, fix_ns);
    let rraw = xa_cg_seq(body, intail, ctx_raw, mraw);
    let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rraw), xa_fnctx_xfcfix(ctx));
    let m3 = xa_cg_cond_jmpdone(intail, ldone, tail(rraw));
    let m4 = xa_emit(m3, label(lnxt));
    let ctx_nx = xa_narrow_ctx_for_false(tst, ctx3, m4);
    xa_cg_cond_loop(remcls, ldone, intail, ctx_nx, m4)
}

/// Compile a `cond` clause with a body by fusing its test directly into `xa-cg-branch` and narrowing both true and false paths.
pub fn xa_cg_cond_fused(tst: Val, body: Val, remcls: Val, lnxt: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vsplit = xa_cg_if_vecp_split_var(tst, body, ctx, mod_);
    if (!vsplit.is_none()) {
        xa_cg_cond_vecp_split(vsplit, tst, body, remcls, lnxt, ldone, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rtst = xa_cg_branch(tst, None, lnxt, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rtst);
        let ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst));
        let rb = xa_cg_seq(body, intail, ctx_thn, tail(rtst));
        let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1));
        let mod6 = xa_cg_cond_jmpdone(intail, ldone, tail(rb));
        let mod7 = xa_emit(mod6, label(lnxt));
        let ctx_nx = xa_narrow_ctx_for_false(tst, ctx2, mod7);
        xa_cg_cond_loop(remcls, ldone, intail, ctx_nx, mod7)
    }
}

/// Compile a catch-all `cond` clause, returning `rt_val_t` when the clause has no body expressions.
pub fn xa_cg_cond_tclause(body: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if body.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_rrip(0, "rt_val_t"))))
    } else {
        xa_cg_seq(body, intail, ctx, mod_)
    }
}

/// Compile a `cond` clause body sequence, defaulting to `rt_val_t` when empty.
pub fn xa_cg_cond_body(body: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if body.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_rrip(0, "rt_val_t"))))
    } else {
        xa_cg_seq(body, intail, ctx, mod_)
    }
}

/// Emit a jump to the `cond` join label for non-tail clauses while omitting it in tail position.
pub fn xa_cg_cond_jmpdone(intail: Val, ldone: Val, mod_: Val) -> Val {
    if (intail == true) {
        mod_
    } else {
        xa_emit(mod_, jmp(ldone))
    }
}

/// Compile internal `__xa_setq` mutation for unboxed local loop slots (user-level `setq` is rejected as impure).
pub fn xa_cg_setq(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vname = head(args).to_string();
    let rhs = nth(1, args);
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_cg_expr(rhs, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rr);
    let mod1 = tail(rr);
    let loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx1));
    if (loc.is_none() || (!(nth(2, loc) == 0)) || (head(loc) == 4)) {
        panic!("{}", concat("Pure error: __xa_setq requires unboxed local slot: ", vname));
    } else {
        let mod2 = xa_emit_store_loc(loc, 0, xa_clear_mv_if2(intail, mod1));
        cons(ctx1, xa_finish_tail(intail, ctx1, mod2))
    }
}

/// Emit per-iteration sandbox fuel decrement and stack-limit guard checks inside loops when compiling for sandbox execution.
pub fn xa_cg_emit_sandbox_fuel(mod_: Val) -> Val {
    if xa_cmod_sandbox_p(mod_).is_none() {
        mod_
    } else {
        xa_emit(
            mod_,
            mov_rgs(0, 328),
            sub_ri(0, 1),
            mov_gsr(328, 0),
            jcc("l", "rt_sandbox_fuel_err"),
            mov_rgs(0, 504),
            cmp_rr(4, 0),
            jcc("be", "rt_sb_stack_err")
        )
    }
}

/// Compile internal `__xa_while` loop with 16-byte loop-header alignment, sandbox fuel checks, and branch narrowing.
pub fn xa_cg_while(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let cond = head(args);
    let body = tail(args);
    let saved = xa_fnctx_xfcslot(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let lp1 = xa_cmod_label(".Lwt", mod_);
    let ltop = head(lp1);
    let lp2 = xa_cmod_label(".Lwd", tail(lp1));
    let ldone = head(lp2);
    let mod0 = xa_emit(tail(lp2), align16());
    let mod1 = xa_emit(mod0, label(ltop));
    let mod1f = xa_cg_emit_sandbox_fuel(mod1);
    let rc = xa_cg_branch(cond, None, ldone, ctx, mod1f);
    let ctx1 = xa_ctx_restore_car(saved, rc);
    let ctx_b = xa_narrow_ctx_for_test(cond, ctx1, tail(rc));
    let rb = xa_cg_seq(body, None, ctx_b, tail(rc));
    let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), savedfix);
    cons(
        ctx2,
        xa_emit(xa_emit(tail(rb), jmp(ltop)), label(ldone), mov_ri(0, 7), xa_finish_tail(intail, ctx2))
    )
}

/// Compile `(catch-return ...)`, pushing a frame onto the thread-local unwind stack (`gs:[208]`) and saving callee-saved regs.
pub fn xa_cg_catch(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let sp = xa_ctx_alloc_slots(3, ctx);
    let sb = head(sp);
    let ctx1 = tail(sp);
    let lp1 = xa_cmod_label(".Lct_h_", mod_);
    let lhnd = head(lp1);
    let lp2 = xa_cmod_label(".Lct_d_", tail(lp1));
    let ldone = head(lp2);
    let lp3 = xa_cmod_label(".Lct_z_", tail(lp2));
    let lzer = head(lp3);
    let lp4 = xa_cmod_label(".Lct_p_", tail(lp3));
    let lpush = head(lp4);
    let m0 = tail(lp4);
    let o0 = xa_slot_off(sb);
    let sb1 = (sb + 1);
    let o1 = xa_slot_off(sb1);
    let sb2 = (sb + 2);
    let o2 = xa_slot_off(sb2);
    let m1 = xa_emit(m0, mov_mr(5, o0, 3));
    let m2 = xa_emit(m1, mov_mr(5, o1, 14));
    let m3 = xa_emit(m2, mov_mr(5, o2, 15));
    let m4 = xa_emit(m3, mov_rgs(1, 208));
    let m5 = xa_emit(m4, cmp_ri(1, 0));
    let m6 = xa_emit(m5, jcc("e", lzer));
    let m7 = xa_emit(m6, lea_rm(2, 1, 32));
    let m7a = xa_emit(m7, mov_rgs(0, 0));
    let m7b = xa_emit(m7a, add_ri(0, 63392));
    let m7c = xa_emit(m7b, cmp_rr(2, 0));
    let m7d = xa_emit(m7c, jcc("ae", "rt_err_catch_depth"));
    let m8 = xa_emit(m7d, jmp(lpush));
    let m9 = xa_emit(m8, label(lzer));
    let m10 = xa_emit(m9, mov_rgs(2, 0));
    let m11 = xa_emit(m10, add_ri(2, 8704));
    let m12 = xa_emit(m11, label(lpush));
    let m13 = xa_emit(m12, mov_mr(2, 0, 1));
    let m14 = xa_emit(m13, mov_mr(2, 8, 5));
    let m15 = xa_emit(m14, mov_mr(2, 16, 4));
    let m16 = xa_emit(m15, lea_rip(0, lhnd));
    let m17 = xa_emit(m16, mov_mr(2, 24, 0));
    let m18 = xa_emit(m17, mov_gsr(208, 2));
    let rb = xa_cg_seq(args, xa_catch_sub_tail(intail), ctx1, m18);
    let ctx2 = xa_ctx_restore_car(saved, rb);
    xa_emit(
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
}

/// Map outer tail mode into mv-let preservation mode (`2`) inside `catch-return`/`with-arena` bodies so cleanup still runs.
pub fn xa_catch_sub_tail(intail: Val) -> Val {
    if ((intail == true) || (intail == 2)) {
        2
    } else {
        None
    }
}

/// Finalize a `catch-return` or `with-arena` block in tail position, relocating the thread-local MV marker (`gs:[224]`) before epilogue.
pub fn xa_cg_catch_finish(intail: Val, ctx: Val, mod_: Val) -> Val {
    if (!(intail == true)) {
        cons(ctx, mod_)
    } else if al_truthy(xa_cg_scalar_return_p(ctx, mod_)) {
        cons(ctx, xa_finish_tail(true, ctx, mod_))
    } else {
        let rg = xa_cmod_retguard(mod_);
        let mg = (if rg.is_none() { mod_ } else { xa_cg_emit_type_guard(rg, 0, 11, 10, None, mod_) });
        let lp = xa_cmod_label(".Lcf", mg);
        let lskip = head(lp);
        let m0 = xa_emit_prof_exit_in(ctx, tail(lp));
        let m1 = xa_emit(m0, mov_rgs(9, 224));
        let m2 = xa_emit(m1, cmp_rr(9, 4));
        let m3 = xa_emit(m2, jcc("ne", lskip));
        let m4 = xa_emit(m3, lea_rm(9, 5, 16));
        let m5 = xa_emit(m4, mov_gsr(224, 9));
        let m6 = xa_emit(m5, label(lskip));
        let nc = xa_rt_epi_onto(xa_cmod_xcmcode(m6));
        cons(ctx, xa_cmod_upd(m6, _code, nc))
    }
}

/// Compile `(return-val [expr])`, forwarding multi-value state to the enclosing catch frame and jumping to `rt_unwind_return`.
pub fn xa_cg_returnval(args: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        xa_cg_returnval_nil_in(ctx, mod_)
    } else {
        let rr = xa_cg_expr(head(args), 2, ctx, mod_);
        let lp = xa_cmod_label(".Lrv", tail(rr));
        let lskip = head(lp);
        let __th_1 = lp;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cmod_emit(vec![70, 9, 224], __th_2);
        let __th_4 = xa_cmod_emit(vec![22, 9, 4], __th_3);
        let __th_5 = xa_cmod_emit(vec![5, "ne", lskip], __th_4);
        let __th_6 = xa_cmod_emit(vec![70, 9, 208], __th_5);
        let __th_7 = xa_cmod_emit(vec![10, 9, 0], __th_6);
        let __th_8 = xa_cmod_emit(vec![5, "e", lskip], __th_7);
        let __th_9 = xa_cmod_emit(vec![2, 10, 9, 16], __th_8);
        let __th_10 = xa_cmod_emit(vec![71, 224, 10], __th_9);
        let __th_11 = xa_cmod_emit(vec![0, lskip], __th_10);
        let __th_12 = xa_cmod_emit(vec![1, 7, 0], __th_11);
        let __th_13 = xa_cmod_emit(vec![7, "rt_unwind_return"], __th_12);
        cons(head(rr), __th_13)
    }
}

/// Fast path for 0-argument `(return-val)` that unwinds directly with `nil` (7).
pub fn xa_cg_returnval_nil_in(ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, mov_ri(7, 7), jmp("rt_unwind_return")))
}

/// Pair each lambda free-variable name with its boxed flag from the enclosing lexical environment.
pub fn xa_make_fvar_specs(fvars: Val, lexenv: Val, acc: Val) -> Val {
    if fvars.is_none() {
        reverse(acc)
    } else {
        let nm = head(fvars);
        let loc = xa_lex_lookup(nm, lexenv);
        let box_ = nth(2, loc);
        let spec = cons(nm, box_);
        xa_make_fvar_specs(tail(fvars), lexenv, cons(spec, acc))
    }
}

/// Compile `(lambda params body ...)` by registering its lifted body and emitting `rt_alloc_clo` plus environment capture stores.
pub fn xa_cg_lambda(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ps = head(args);
    let body = tail(args);
    let fvars = xa_lambda_free_vars(ps, body, xa_fnctx_xfcenv(ctx));
    let fspecs = xa_make_fvar_specs(fvars, xa_fnctx_xfcenv(ctx), None);
    let idp = xa_cmod_next_id(mod_);
    let lid = head(idp);
    let m1 = tail(idp);
    let lrec = vec![lid, ps, body, fspecs];
    let m2 = xa_cmod_upd(m1, _lams, cons(lrec, xa_cmod_xcmlams(m1)));
    let llbl = xa_obj_sym("xlam_", lid, m2);
    let arity = xa_list_len(ps);
    let nenv = xa_list_len(fvars);
    cons(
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
}

/// Populate a freshly allocated closure's environment slots via write-barriered `rt_rem_slot` calls.
pub fn xa_cg_fill_cloenv(fvars: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if fvars.is_none() {
        mod_
    } else {
        let nm = head(fvars);
        let loc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx));
        let m1 = xa_emit_load_loc(loc, 6, mod_);
        let i8 = (idx * 8);
        let off = (36 + i8);
        xa_emit(
            m1,
            push(0),
            push(0),
            lea_rm(7, 0, off),
            call("rt_rem_slot"),
            pop(0),
            pop(0),
            xa_cg_fill_cloenv(tail(fvars), (idx + 1), ctx)
        )
    }
}

/// Compile `(vec ...)` inline for up to 12 elements or via the variadic `rt_b_vec` runtime helper for larger vectors.
pub fn xa_cg_vec(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let argc = xa_list_len(args);
    if (argc <= 12) {
        xa_cg_inline_vec(args, argc, intail, ctx, mod_)
    } else {
        xa_cg_variadic_builtin("rt_b_vec", args, intail, ctx, mod_)
    }
}

/// Dispatch a named call form to internal intrinsics, local closure calls, `__xa_b_` aliases, direct defuns, builtins, or indirect calls.
pub fn xa_cg_call(hname: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (hname == "__xa_par_vec") {
        xa_cg_vec(args, intail, ctx, mod_)
    } else if (hname == "__xa_par_ref") {
        let prbi = vec![2, "rt_b_vec_ref", "rt_clo_vec_ref"];
        xa_cg_builtin(hname, prbi, args, intail, ctx, xa_cg_arity_guard_bi(hname, prbi, args, xa_cg_cap_guard(hname, ctx, mod_)))
    } else if ((hname == "__xa_par_run") || (hname == "__xa_future")) {
        let pbi = xa_builtin_info(hname);
        xa_cg_builtin(hname, pbi, args, intail, ctx, xa_cg_arity_guard_bi(hname, pbi, args, xa_cg_cap_guard(hname, ctx, mod_)))
    } else {
        let lhit = xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx));
        if lhit.is_none().is_none() {
            xa_cg_indirect_call(string_to_symbol(hname), args, intail, ctx, mod_)
        } else if al_truthy(xa_bi_alias_p(hname)) {
            xa_cg_bi_alias_call(xa_bi_name(hname), args, intail, ctx, mod_)
        } else if ((hname == "xa-std-lparen") && args.is_none()) {
            xa_cg_charstr(33600, intail, ctx, mod_)
        } else if ((hname == "xa-std-rparen") && args.is_none()) {
            xa_cg_charstr(33608, intail, ctx, mod_)
        } else if ((hname == "__xa_str_range_to_sym") && (xa_list_len(args) == 3)) {
            xa_cg_fixed3("rt_str_range_to_sym", args, intail, ctx, mod_)
        } else if ((hname == "__xa_str_range_to_str") && (xa_list_len(args) == 3)) {
            xa_cg_fixed3("rt_str_range_to_str", args, intail, ctx, mod_)
        } else if ((hname == "__xa_slice_chk") && (xa_list_len(args) == 3)) {
            xa_cg_fixed3("rt_slice_chk", args, intail, ctx, mod_)
        } else if ((hname == "__xa_map_get_str_range") && (xa_list_len(args) == 4)) {
            xa_cg_fixed4("rt_map_get_str_range", args, intail, ctx, mod_)
        } else if ((hname == "__xa_str_range_eq") && (xa_list_len(args) == 4)) {
            xa_cg_fixed4("rt_str_range_eq", args, intail, ctx, mod_)
        } else {
            let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
            if (!frec.is_none()) {
                xa_cg_defun_call(hname, frec, args, intail, ctx, xa_cg_arity_guard_fn(hname, frec, args, mod_))
            } else {
                let binfo = xa_builtin_info(hname);
                if binfo.is_none().is_none() {
                    xa_cg_builtin(hname, binfo, args, intail, ctx, xa_cg_arity_guard_bi(hname, binfo, args, xa_cg_cap_guard(hname, ctx, mod_)))
                } else {
                    xa_cg_indirect_call(string_to_symbol(hname), args, intail, ctx, mod_)
                }
            }
        }
    }
}

/// Embedded-stdlib call sites that a user definition would otherwise hijack are spelled __xa_b_<builtin> (see
/// xa-prep-std-forms); they always resolve to the real builtin, never to a user function of the same name.
pub fn xa_cg_bi_alias_call(bn: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let binfo = xa_builtin_info(bn);
    if binfo.is_none() {
        xa_cg_indirect_call(string_to_symbol(bn), args, intail, ctx, mod_)
    } else {
        xa_cg_builtin(bn, binfo, args, intail, ctx, xa_cg_arity_guard_bi(bn, binfo, args, xa_cg_cap_guard(bn, ctx, mod_)))
    }
}

/// Load a pre-initialized singleton character string (`xa-std-lparen`/`xa-std-rparen`) from its fixed offset in `xa_bss_base`.
pub fn xa_cg_charstr(bssoff: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    cons(
        ctx,
        xa_emit(mod_, lea_rip(0, "xa_bss_base"), mov_rm(0, 0, bssoff), xa_finish_tail(intail, ctx))
    )
}

/// Evaluate call arguments left-to-right and spill each result into consecutive stack frame slots.
pub fn xa_cg_eval_args_to_slots(args: Val, curslot: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_cg_expr(head(args), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rr);
        let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(curslot), 0));
        xa_cg_eval_args_to_slots(tail(args), (curslot + 1), ctx1, m1)
    }
}

/// Evaluate indirect-call arguments left-to-right into descending stack slots matching `rt_call_clo`'s reverse-order argv layout.
pub fn xa_cg_eval_args_rev_slots(args: Val, topslot: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_cg_expr(head(args), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rr);
        let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(topslot), 0));
        xa_cg_eval_args_rev_slots(tail(args), (topslot - 1), ctx1, m1)
    }
}

/// Map 0-based call argument index (0..5) to the System V x86-64 register id (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`).
pub fn xa_arg_reg(idx: i64) -> i64 {
    if (idx == 0) {
        7
    } else if (idx == 1) {
        6
    } else if (idx == 2) {
        2
    } else if (idx == 3) {
        1
    } else if (idx == 4) {
        8
    } else {
        9
    }
}

/// Reload the first up to 6 spilled call arguments from stack slots into System V argument registers.
pub fn xa_cg_load_call_regs_from(base: Val, argc: Val, idx: Val, mod_: Val) -> Val {
    if ((idx >= argc) || (idx >= 6)) {
        mod_
    } else {
        let sl = (base + idx);
        let reg = xa_arg_reg(idx);
        let m1 = xa_emit(mod_, mov_rm(reg, 5, xa_slot_off(sl)));
        xa_cg_load_call_regs_from(base, argc, (idx + 1), m1)
    }
}

/// Copy spilled call arguments beyond index 5 into the thread-local extra-argument buffer at `gs:[512+]`.
pub fn xa_cg_store_extra_args_from(base: Val, argc: Val, idx: Val, mod_: Val) -> Val {
    if (idx >= argc) {
        mod_
    } else {
        let sl = (base + idx);
        let xidx = (idx - 6);
        let x8 = (xidx * 8);
        let xoff = (512 + x8);
        xa_emit(
            mod_,
            mov_rm(0, 5, xa_slot_off(sl)),
            mov_mr(11, xoff, 0),
            xa_cg_store_extra_args_from(base, argc, (idx + 1))
        )
    }
}

/// Stage arguments beyond 6 into the thread-local extra-arg area and record the extra-arg count in `gs:[200]` (max 1030 args).
pub fn xa_cg_setup_extra_args_from(base: Val, argc: Val, mod_: Val) -> Val {
    if (argc <= 6) {
        mod_
    } else {
        let xcnt = (argc - 6);
        if (xcnt > 1024) {
            panic!("{}", "Too many call arguments (max 1030)");
        } else {
            xa_emit(
                mod_,
                mov_rgs(11, 0),
                xa_cg_store_extra_args_from(base, argc, 6),
                mov_ri(0, xcnt),
                mov_gsr(200, 0)
            )
        }
    }
}

/// Copy spilled self-TCO argument values from temporary stack slots directly into parameter registers or home slots.
pub fn xa_cg_self_move_direct(locs: Val, base: Val, idx: Val, mod_: Val) -> Val {
    if locs.is_none() {
        mod_
    } else {
        let loc = head(locs);
        let sl = (base + idx);
        let off = xa_slot_off(sl);
        let kind = head(loc);
        let lidx = nth(1, loc);
        if (kind == 0) {
            xa_cg_self_move_direct(tail(locs), base, (idx + 1), xa_emit(mod_, mov_rm(lidx, 5, off)))
        } else {
            xa_emit(
                mod_,
                mov_rm(0, 5, off),
                mov_mr(5, xa_slot_off(lidx), 0),
                xa_cg_self_move_direct(tail(locs), base, (idx + 1))
            )
        }
    }
}

/// Detect self-tail-call arguments that pass an unshadowed immutable parameter back to itself unchanged so no move is needed.
pub fn xa_self_unchanged_p(arg: Val, pname: Val, loc: Val, ctx: Val) -> Val {
    if symbolp(arg).is_none() {
        None
    } else if (arg.to_string() == pname).is_none() {
        None
    } else if (xa_avl_get(pname, xa_fnctx_xfcmut(ctx))).is_none().is_none() {
        None
    } else {
        let curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx));
        if curloc.is_none() {
            None
        } else {
            (
                (head(curloc) == head(loc)) &&
                ((nth(1, curloc) == nth(1, loc)) && (nth(2, curloc) == nth(2, loc)))
            )
        }
    }
}

/// Filter self-tail-call arguments down to `(arg pname loc)` triples whose parameter value actually changes on the recursive step.
pub fn xa_self_collect_changed(args: Val, pnames: Val, parlocs: Val, ctx: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let arg = head(args);
        let pname = head(pnames);
        let loc = head(parlocs);
        if al_truthy(xa_self_unchanged_p(arg, pname, loc, ctx)) {
            xa_self_collect_changed(tail(args), tail(pnames), tail(parlocs), ctx, acc)
        } else {
            let item = vec![arg, pname, loc];
            xa_self_collect_changed(tail(args), tail(pnames), tail(parlocs), ctx, cons(item, acc))
        }
    }
}

/// Emit a parameter store instruction into the module's cold code buffer (used by FBIP slow-path fallback).
pub fn xa_emit_store_loc_cold(loc: Val, reg: Val, mod_: Val) -> Val {
    let kind = head(loc);
    let idx = nth(1, loc);
    if (kind == 0) {
        xa_cmod_emit_cold(vec![1, idx, reg], mod_)
    } else if (kind == 2) {
        panic!("{}", "Compiler error: unboxed closure slot store");
    } else {
        xa_cmod_emit_cold(vec![3, 5, xa_slot_off(idx), reg], mod_)
    }
}

/// Recognize an unshadowed `(cdr p)` expression targeting the same parameter `p` for FBIP cons-cell reuse.
pub fn xa_fbip_cdr_self_p(expr: Val, pname: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr) &&
        symbolp(head(expr)) &&
        (head(expr).to_string() == "cdr") &&
        (xa_list_len(tail(expr)) == 1)) {
        let sym_2 = nth(1, expr);
        if (symbolp(sym_2) && (sym_2.to_string() == pname)) {
            xa_unshadowed_builtin_p("cdr", ctx, mod_)
        } else {
            None
        }
    } else {
        None
    }
}

/// Match `-O2` linear-parameter self-TCO updates of the form `(cons newcar (cdr p))` eligible for in-place cons-car overwrite.
pub fn xa_fbip_cons_cdr_match(arg: Val, pname: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() || (!(xa_cg_arena_depth(ctx) == 0))) {
        None
    } else if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        None
    } else if (xa_o2_param_linear_p(xa_fnctx_xfcfn(ctx), pname, mod_)).is_none() {
        None
    } else if (pairp(arg) && symbolp(head(arg))).is_none() {
        None
    } else if ((head(arg).to_string() == "cons") && (xa_list_len(tail(arg)) == 2)).is_none() {
        None
    } else if ((!(xa_lex_lookup("cons", xa_fnctx_xfcenv(ctx))).is_none()) ||
        (!(xa_lex_lookup("cdr", xa_fnctx_xfcenv(ctx))).is_none()) ||
        (!(xa_lex_lookup(xa_fnctx_xfcfn(ctx), xa_fnctx_xfcenv(ctx))).is_none())) {
        None
    } else if (xa_unshadowed_builtin_p("cons", ctx, mod_)).is_none() {
        None
    } else if (xa_fbip_cdr_self_p(nth(2, arg), pname, ctx, mod_)).is_none() {
        None
    } else if (xa_env_count_name(pname, xa_fnctx_xfcenv(ctx), 0) == 1).is_none() {
        None
    } else if (xa_avl_get(pname, xa_fnctx_xfcmut(ctx))).is_none().is_none() {
        None
    } else {
        let curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx));
        if curloc.is_none() {
            None
        } else {
            (
                (head(curloc) == head(loc)) &&
                ((nth(1, curloc) == nth(1, loc)) && (nth(2, curloc) == nth(2, loc)))
            )
        }
    }
}

/// Emit in-place FBIP cons-car update on young pairs ([TLS[16], TLS[24]) above the arena mark) with a cold-path
/// write-barrier (`rt_rem_slot`) and `nil`-allocation fallback.
pub fn xa_cg_self_store_fbip(newcar: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_cg_expr(newcar, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rr);
    let lp1 = xa_cmod_label(".Lfbo", tail(rr));
    let lold = head(lp1);
    let lp2 = xa_cmod_label(".Lfbn", tail(lp1));
    let lnil = head(lp2);
    let lp3 = xa_cmod_label(".Lfbd", tail(lp2));
    let ldone = head(lp3);
    cons(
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
            xa_cmod_emit_cold(vec![0, lold]),
            xa_cmod_emit_cold(vec![10, 9, 7]),
            xa_cmod_emit_cold(vec![5, "e", lnil]),
            xa_cmod_emit_cold(vec![14, 7, 9, 7]),
            xa_cmod_emit_cold(vec![1, 6, 0]),
            xa_cmod_emit_cold(vec![9, "rt_rem_slot"]),
            xa_cmod_emit_cold(vec![7, ldone]),
            xa_cmod_emit_cold(vec![0, lnil]),
            xa_cmod_emit_cold(vec![1, 7, 0]),
            xa_cmod_emit_cold(vec![4, 6, 7]),
            xa_cmod_emit_cold(vec![9, "rt_b_cons"]),
            xa_emit_store_loc_cold(loc, 0),
            xa_cmod_emit_cold(vec![7, ldone])
        )
    )
}

/// Map a statically typed vector/struct parameter to its in-place FBIP vector-update runtime label for polymorphic `put`.
pub fn xa_o2_vlin_put_rtlbl(v: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(v, ctx, mod_);
    if (vt == "i64-vec") {
        "rt_fbip_i64_vec_set"
    } else if (vt == "f64-vec") {
        "rt_fbip_f64_vec_set"
    } else if (vt == "f32-vec") {
        "rt_fbip_f32_vec_set"
    } else if (vt == "i32-vec") {
        "rt_fbip_i32_vec_set"
    } else if (vt == "u8-vec") {
        "rt_fbip_u8_vec_set"
    } else if ((vt == "vec") || al_truthy(xa_boxed_vec_type_p(vt, mod_))) {
        "rt_fbip_vec_set"
    } else {
        None
    }
}

/// Match `-O2` linear vector parameter updates (`vec-set`, typed `*-vec-set`, `f64-vec-axpy`, `put`) in self-TCO position.
pub fn xa_o2_vlin_match(arg: Val, pname: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() || (!(xa_cg_arena_depth(ctx) == 0))) {
        None
    } else if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        None
    } else if (xa_o2_param_vlin_p(xa_fnctx_xfcfn(ctx), pname, mod_)).is_none() {
        None
    } else if (pairp(arg) && symbolp(head(arg))).is_none() {
        None
    } else if (xa_avl_get(pname, xa_fnctx_xfcmut(ctx))).is_none().is_none() {
        None
    } else {
        let curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx));
        if (curloc.is_none() || (!(al_truthy(xa_loc_eq_p(curloc, loc))))) {
            None
        } else {
            let op = head(arg).to_string();
            let args = tail(arg);
            if ((!(xa_list_len(args) == 3)) || (xa_unshadowed_builtin_p(op, ctx, mod_)).is_none()) {
                None
            } else if (op == "f64-vec-axpy") {
                if al_truthy(xa_o2_is_var_p(nth(2, args), pname)) {
                    cons("rt_fbip_f64_vec_axpy", args)
                } else {
                    None
                }
            } else if (!(al_truthy(xa_o2_is_var_p(head(args), pname)))) {
                None
            } else if (op == "i64-vec-set") {
                cons("rt_fbip_i64_vec_set", args)
            } else if (op == "vec-set") {
                cons("rt_fbip_vec_set", args)
            } else if (op == "f64-vec-set") {
                cons("rt_fbip_f64_vec_set", args)
            } else if (op == "f32-vec-set") {
                cons("rt_fbip_f32_vec_set", args)
            } else if (op == "i32-vec-set") {
                cons("rt_fbip_i32_vec_set", args)
            } else if (op == "u8-vec-set") {
                cons("rt_fbip_u8_vec_set", args)
            } else if (op == "put") {
                let rlbl = xa_o2_vlin_put_rtlbl(head(args), ctx, mod_);
                if rlbl.is_none() {
                    None
                } else {
                    cons(rlbl, args)
                }
            } else {
                None
            }
        }
    }
}

/// Match `-O2` linear map parameter updates (`map-put`, `put`) in self-TCO position for in-place `rt_fbip_map_put`.
pub fn xa_o2_mlin_match(arg: Val, pname: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() || (!(xa_cg_arena_depth(ctx) == 0))) {
        None
    } else if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        None
    } else if (xa_o2_param_mlin_p(xa_fnctx_xfcfn(ctx), pname, mod_)).is_none() {
        None
    } else if (pairp(arg) && symbolp(head(arg))).is_none() {
        None
    } else if (xa_avl_get(pname, xa_fnctx_xfcmut(ctx))).is_none().is_none() {
        None
    } else {
        let curloc = xa_lex_lookup(pname, xa_fnctx_xfcenv(ctx));
        if (curloc.is_none() || (!(al_truthy(xa_loc_eq_p(curloc, loc))))) {
            None
        } else {
            let op = head(arg).to_string();
            let args = tail(arg);
            if ((!(xa_list_len(args) == 3)) || (xa_unshadowed_builtin_p(op, ctx, mod_)).is_none()) {
                None
            } else if (((op == "map-put") || (op == "put")) && al_truthy(xa_o2_is_var_p(head(args), pname))) {
                cons("rt_fbip_map_put", args)
            } else {
                None
            }
        }
    }
}

/// Attempt either vector-linear or map-linear FBIP matching on a self-TCO argument update.
pub fn xa_o2_lin_match_any(arg: Val, pname: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    let vm = xa_o2_vlin_match(arg, pname, loc, ctx, mod_);
    if vm.is_none() {
        xa_o2_mlin_match(arg, pname, loc, ctx, mod_)
    } else {
        vm
    }
}

/// Emit an in-place FBIP 3-argument runtime call and store its returned container handle back into the parameter home.
pub fn xa_cg_self_store_vlin(vmatch: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    let rr = xa_cg_fixed3(head(vmatch), tail(vmatch), None, ctx, mod_);
    cons(head(rr), xa_emit_store_loc(loc, 0, tail(rr)))
}

/// Emit one self-TCO parameter update, selecting cons FBIP, vector/map linear FBIP, or general expression evaluation.
/// The written register leaves `:freeregs` (see `xa-self-claim-param-reg`) before any later update is generated.
pub fn xa_cg_self_store_param(arg: Val, pname: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    xa_self_claim_param_reg(loc, if al_truthy(xa_fbip_cons_cdr_match(arg, pname, loc, ctx, mod_)) {
        xa_cg_self_store_fbip(nth(1, arg), loc, ctx, mod_)
    } else {
        {
            let vm = xa_o2_lin_match_any(arg, pname, loc, ctx, mod_);
            if vm.is_none() {
                xa_cg_self_store_expr(arg, loc, ctx, mod_)
            } else {
                xa_cg_self_store_vlin(vm, loc, ctx, mod_)
            }
        }
    })
}

/// A tail `let*` may hand a dead parameter's home register back to `:freeregs`; once a self-TCO update has written
/// the new value there, drop and reserve it so an inlined callee or scratch binding in a later update cannot clobber it.
pub fn xa_self_claim_param_reg(loc: Val, r: Val) -> Val {
    if (head(loc) == 0) {
        let reg = nth(1, loc);
        let c = head(r);
        if al_truthy(xa_int_in_list_p(reg, xa_fnctx_xfcfreeregs(c))) {
            cons(
                xa_ctx_reserve_reg(xa_ctx_with_freeregs(c, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(c), reg, None)), reg),
                tail(r)
            )
        } else {
            r
        }
    } else {
        r
    }
}

/// Evaluate a self-TCO argument and write it into the parameter's register or stack slot, using atomic direct load when possible.
pub fn xa_cg_self_store_expr(arg: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    let kind = head(loc);
    let lidx = nth(1, loc);
    if ((kind == 0) && al_truthy(xa_atom_p(arg))) {
        cons(ctx, xa_emit_atom_into(arg, lidx, ctx, mod_))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rr);
        let m1 = xa_emit_store_loc(loc, 0, tail(rr));
        cons(ctx1, m1)
    }
}

/// Check whether any parameter of the current function lives unboxed in an XMM register (location kind 3).
pub fn xa_parlocs_has_kind3_p(parlocs: Val) -> Val {
    if parlocs.is_none() {
        None
    } else if (head(head(parlocs)) == 3) {
        true
    } else {
        xa_parlocs_has_kind3_p(tail(parlocs))
    }
}

/// Partition changed self-TCO parameter updates into unboxed XMM (`kind 3`) updates and GPR/slot updates.
pub fn xa_self_split_k3(chg: Val, k3acc: Val, gpracc: Val) -> Val {
    if chg.is_none() {
        cons(reverse(k3acc), reverse(gpracc))
    } else {
        let it = head(chg);
        if (head(nth(2, it)) == 3) {
            xa_self_split_k3(tail(chg), cons(it, k3acc), gpracc)
        } else {
            xa_self_split_k3(tail(chg), k3acc, cons(it, gpracc))
        }
    }
}

/// Verify all changed XMM f64 self-TCO arguments can be evaluated directly into scratch XMM registers without boxing.
pub fn xa_self_k3_all_unboxable_p(k3s: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if k3s.is_none() {
        true
    } else if al_truthy(xa_f64_unboxable_p(head(head(k3s)), ctx, mod_, idx)) {
        xa_self_k3_all_unboxable_p(tail(k3s), (idx + 1), ctx, mod_)
    } else {
        None
    }
}

/// Evaluate unboxed f64 self-TCO arguments sequentially into scratch registers `xmm0..xmmN`.
pub fn xa_cg_self_k3_eval_xmm(k3s: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if k3s.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(head(head(k3s)), idx, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_self_k3_eval_xmm(tail(k3s), (idx + 1), ctx1, tail(r1))
    }
}

/// Move evaluated scratch XMM values into their final unboxed parameter XMM home registers.
pub fn xa_cg_self_k3_copy_xmm(k3s: Val, idx: Val, mod_: Val) -> Val {
    if k3s.is_none() {
        mod_
    } else {
        let txmm = nth(1, nth(2, head(k3s)));
        let m1 = (if (txmm == idx) { mod_ } else { xa_emit(mod_, movsd_xx(txmm, idx)) });
        xa_cg_self_k3_copy_xmm(tail(k3s), (idx + 1), m1)
    }
}

/// Identify typed parameters in a self-TCO step whose new argument is not statically proven to match the declared parameter type.
pub fn xa_self_collect_guards(args: Val, pnames: Val, parlocs: Val, ptypes: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let arg = head(args);
        let pname = head(pnames);
        let loc = head(parlocs);
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (pt.is_none() || (pt == 0) || (pt == "bool")) {
            xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod_, acc)
        } else if (al_truthy(xa_self_unchanged_p(arg, pname, loc, ctx)) &&
            (xa_avl_get(pname, xa_fnctx_xfcmut(ctx))).is_none()) {
            xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod_, acc)
        } else if (xa_expr_type(arg, ctx, mod_) == pt) {
            xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod_, acc)
        } else {
            xa_self_collect_guards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod_, cons(cons(pt, loc), acc))
        }
    }
}

/// Emit a runtime parameter type guard on a register or stack-slot parameter before jumping back to the self-TCO loop header.
pub fn xa_cg_emit_self_loc_guard(pt: Val, loc: Val, mod_: Val) -> Val {
    let kind = head(loc);
    let lidx = nth(1, loc);
    if (kind == 0) {
        xa_cg_emit_type_guard(pt, lidx, 0, 7, None, mod_)
    } else if (kind == 1) {
        let m1 = xa_emit(mod_, mov_rm(0, 5, xa_slot_off(lidx)));
        xa_cg_emit_type_guard(pt, 0, 7, 6, None, m1)
    } else {
        mod_
    }
}

/// Emit all required parameter type guards for changed self-TCO arguments.
pub fn xa_cg_emit_self_guards(guards: Val, mod_: Val) -> Val {
    if guards.is_none() {
        mod_
    } else {
        let g = head(guards);
        xa_cg_emit_self_guards(tail(guards), xa_cg_emit_self_loc_guard(head(g), tail(g), mod_))
    }
}

/// Pop leaf-function self-TCO arguments off the stack, unboxing and type-checking kind-3 XMM f64 parameters.
pub fn xa_cg_self_pop_k3_or_gpr(revlocs: Val, mod_: Val) -> Val {
    if revlocs.is_none() {
        mod_
    } else {
        let loc = head(revlocs);
        let kind = head(loc);
        let lidx = nth(1, loc);
        if (kind == 3) {
            let m1 = xa_emit(mod_, pop(0));
            let m1g = xa_cg_emit_type_guard("f64", 0, 7, 6, None, m1);
            xa_cg_self_pop_k3_or_gpr(tail(revlocs), xa_emit(m1g, movsd_xm(lidx, 0, 3)))
        } else {
            xa_cg_self_pop_k3_or_gpr(tail(revlocs), xa_emit(mod_, pop(lidx)))
        }
    }
}

/// Reload spilled non-leaf self-TCO arguments into XMM (with f64 guard/unbox), GPR, or stack-slot parameter homes.
pub fn xa_cg_self_move_k3_or_gpr(locs: Val, base: Val, idx: Val, mod_: Val) -> Val {
    if locs.is_none() {
        mod_
    } else {
        let loc = head(locs);
        let sl = (base + idx);
        let off = xa_slot_off(sl);
        let kind = head(loc);
        let lidx = nth(1, loc);
        if (kind == 3) {
            xa_emit(
                mod_,
                mov_rm(0, 5, off),
                xa_cg_emit_type_guard("f64", 0, 7, 6, None),
                movsd_xm(lidx, 0, 3),
                xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1))
            )
        } else if (kind == 0) {
            xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1), xa_emit(mod_, mov_rm(lidx, 5, off)))
        } else {
            xa_emit(
                mod_,
                mov_rm(0, 5, off),
                mov_mr(5, xa_slot_off(lidx), 0),
                xa_cg_self_move_k3_or_gpr(tail(locs), base, (idx + 1))
            )
        }
    }
}

/// General spill-and-reload fallback for self-TCO functions that have unboxed XMM parameters when direct XMM evaluation cannot apply.
pub fn xa_cg_self_tco_k3_fallback(chg: Val, guards: Val, ctx: Val, mod_: Val) -> Val {
    let cargs = xa_self_extract_args(chg, None);
    let clocs = xa_self_extract_locs(chg, None);
    if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        let ev = xa_cg_self_push_args(cargs, ctx, mod_);
        let m1 = xa_cg_self_pop_k3_or_gpr(reverse(clocs), tail(ev));
        let m2 = xa_cg_emit_self_guards(guards, m1);
        cons(head(ev), xa_emit(m2, jmp(xa_fnctx_xfcbodylbl(head(ev)))))
    } else {
        let cnt = xa_list_len(chg);
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(cnt, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let ev = if (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(xa_self_has_vlin_or_mlin_p(chg, ctx1, mod_))) {
            xa_cg_self_eval_chg_to_slots(chg, base, xa_fnctx_xfcslot(ctx1), ctx1, mod_)
        } else {
            xa_cg_eval_args_to_slots(cargs, base, ctx1, mod_)
        };
        let ctx2 = xa_ctx_restore_car(saved, ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_self_move_k3_or_gpr(clocs, base, 0, __th_2);
        let __th_4 = xa_cg_emit_self_guards(guards, __th_3);
        let __th_5 = xa_cmod_emit(vec![7, xa_fnctx_xfcbodylbl(ctx2)], __th_4);
        cons(ctx2, __th_5)
    }
}

/// Compile self-TCO jumps for functions with unboxed XMM f64 parameters, avoiding heap boxing when GPR updates are call-free.
pub fn xa_cg_self_tco_k3(chg: Val, guards: Val, ctx: Val, mod_: Val) -> Val {
    let sp = xa_self_split_k3(chg, None, None);
    let k3s = head(sp);
    let gprs = tail(sp);
    if k3s.is_none() {
        let r1 = xa_cg_self_tco_gpr_body(gprs, ctx, mod_);
        let m1 = xa_cg_emit_self_guards(guards, tail(r1));
        cons(head(r1), xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(head(r1)))))
    } else if ((xa_list_len(k3s) <= 4) &&
        al_truthy(xa_self_k3_all_unboxable_p(k3s, 0, ctx, mod_)) &&
        al_truthy(xa_o2_callfree_exprs_p(xa_self_extract_args(gprs, None), ctx, mod_))) {
        let ek = xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod_);
        let rg = (if gprs.is_none() { ek } else { xa_cg_self_tco_gpr_body(gprs, head(ek), tail(ek)) });
        let m1 = xa_cg_self_k3_copy_xmm(k3s, 0, tail(rg));
        let m2 = xa_cg_emit_self_guards(guards, m1);
        cons(head(rg), xa_emit(m2, jmp(xa_fnctx_xfcbodylbl(head(rg)))))
    } else {
        xa_cg_self_tco_k3_fallback(chg, guards, ctx, mod_)
    }
}

/// Dispatch changed GPR/slot self-TCO parameter updates to the 1-arg, 2-arg conflict-aware, or multi-arg peeling emitters.
pub fn xa_cg_self_tco_gpr_body(chg: Val, ctx: Val, mod_: Val) -> Val {
    let nchg = xa_list_len(chg);
    if (nchg == 1) {
        xa_cg_self_tco1_body(head(chg), ctx, mod_)
    } else if (nchg == 2) {
        xa_cg_self_tco2_body(head(chg), nth(1, chg), ctx, mod_)
    } else {
        xa_cg_self_tco_multi_body(chg, ctx, mod_)
    }
}

/// Compile a self-recursive tail call into an in-place parameter update and jump to the loop body label with required type guards.
pub fn xa_cg_self_tco_smart(args: Val, ctx: Val, mod_: Val) -> Val {
    let chg = xa_self_collect_changed(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None);
    if chg.is_none() {
        cons(ctx, xa_emit(mod_, jmp(xa_fnctx_xfcbodylbl(ctx))))
    } else {
        let ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(ctx), mod_);
        let guards = if ptypes.is_none() {
            None
        } else {
            xa_self_collect_guards(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ptypes, ctx, mod_, None)
        };
        if al_truthy(xa_parlocs_has_kind3_p(xa_fnctx_xfcparlocs(ctx))) {
            xa_cg_self_tco_k3(chg, guards, ctx, mod_)
        } else {
            let r1 = xa_cg_self_tco_gpr_body(chg, ctx, mod_);
            let m1 = xa_cg_emit_self_guards(guards, tail(r1));
            cons(head(r1), xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(head(r1)))))
        }
    }
}

/// Emit a single changed parameter update for self-TCO.
pub fn xa_cg_self_tco1_body(c1: Val, ctx: Val, mod_: Val) -> Val {
    xa_cg_self_store_param(head(c1), nth(1, c1), nth(2, c1), ctx, mod_)
}

/// Collect all currently visible lexical variable names aliased to a given register or stack slot location.
pub fn xa_env_vars_at_loc(env: Val, kind: Val, lidx: Val, seen: Val, acc: Val) -> Val {
    if env.is_none() {
        acc
    } else {
        let ent = head(env);
        let vname = head(ent);
        if (stringp(vname).is_none() || (xa_avl_get(vname, seen)).is_none().is_none()) {
            xa_env_vars_at_loc(tail(env), kind, lidx, seen, acc)
        } else {
            let nseen = xa_avl_put(vname, true, seen);
            let vloc = tail(ent);
            if ((head(vloc) == kind) && (nth(1, vloc) == lidx)) {
                xa_env_vars_at_loc(tail(env), kind, lidx, nseen, cons(vname, acc))
            } else {
                xa_env_vars_at_loc(tail(env), kind, lidx, nseen, acc)
            }
        }
    }
}

/// Check whether an expression references any variable name from a given list.
pub fn xa_expr_uses_any_var_p(expr: Val, vnames: Val) -> Val {
    if vnames.is_none() {
        None
    } else if al_truthy(xa_expr_uses_var_p(expr, head(vnames))) {
        true
    } else {
        xa_expr_uses_any_var_p(expr, tail(vnames))
    }
}

/// Determine whether evaluating an expression reads the parameter or any lexical alias sharing its target location.
pub fn xa_expr_conflicts_loc_p(expr: Val, pname: Val, loc: Val, ctx: Val) -> Val {
    let aliases = xa_env_vars_at_loc(xa_fnctx_xfcenv(ctx), head(loc), nth(1, loc), None, None);
    xa_expr_uses_any_var_p(expr, cons(pname, aliases))
}

/// Emit two changed self-TCO updates without spilling whenever one order avoids location clobbering (reordering pure expressions).
pub fn xa_cg_self_tco2_body(c1: Val, c2: Val, ctx: Val, mod_: Val) -> Val {
    let a1 = head(c1);
    let p1 = nth(1, c1);
    let l1 = nth(2, c1);
    let a2 = head(c2);
    let p2 = nth(1, c2);
    let l2 = nth(2, c2);
    if (xa_expr_conflicts_loc_p(a2, p1, l1, ctx)).is_none() {
        xa_cg_self_tco2_seq_body(a1, p1, l1, a2, p2, l2, ctx, mod_)
    } else if ((xa_expr_conflicts_loc_p(a1, p2, l2, ctx)).is_none() &&
        al_truthy(xa_pure_expr_p(a1, ctx, mod_)) &&
        al_truthy(xa_pure_expr_p(a2, ctx, mod_))) {
        xa_cg_self_tco2_seq_body(a2, p2, l2, a1, p1, l1, ctx, mod_)
    } else {
        xa_cg_self_tco_spill_body(vec![c1, c2], ctx, mod_)
    }
}

/// Emit two non-conflicting self-TCO parameter updates directly in sequence.
pub fn xa_cg_self_tco2_seq_body(e1: Val, p1: Val, l1: Val, e2: Val, p2: Val, l2: Val, ctx: Val, mod_: Val) -> Val {
    let r1 = xa_cg_self_store_param(e1, p1, l1, ctx, mod_);
    xa_cg_self_store_param(e2, p2, l2, head(r1), tail(r1))
}

/// Project the argument expressions out of a list of changed self-TCO `(arg pname loc)` items.
pub fn xa_self_extract_args(chg: Val, acc: Val) -> Val {
    if chg.is_none() {
        reverse(acc)
    } else {
        xa_self_extract_args(tail(chg), cons(head(head(chg)), acc))
    }
}

/// Project the destination locations out of a list of changed self-TCO `(arg pname loc)` items.
pub fn xa_self_extract_locs(chg: Val, acc: Val) -> Val {
    if chg.is_none() {
        reverse(acc)
    } else {
        xa_self_extract_locs(tail(chg), cons(nth(2, head(chg)), acc))
    }
}

/// Check whether any remaining self-TCO update expression depends on a location about to be overwritten.
pub fn xa_self_items_conflict_loc_p(items: Val, pname: Val, loc: Val, ctx: Val) -> Val {
    if items.is_none() {
        None
    } else if al_truthy(xa_expr_conflicts_loc_p(head(head(items)), pname, loc, ctx)) {
        true
    } else {
        xa_self_items_conflict_loc_p(tail(items), pname, loc, ctx)
    }
}

/// Pick a conflict-free self-TCO parameter update that can be written directly in place (only reordering pure expressions).
pub fn xa_self_pick_peel(rem: Val, prev: Val, ctx: Val, mod_: Val) -> Val {
    if rem.is_none() {
        None
    } else {
        let it = head(rem);
        let tail_2 = tail(rem);
        let arg = head(it);
        let pname = nth(1, it);
        let loc = nth(2, it);
        if prev.is_none() {
            if (xa_self_items_conflict_loc_p(tail_2, pname, loc, ctx)).is_none() {
                cons(it, tail_2)
            } else if al_truthy(xa_pure_expr_p(arg, ctx, mod_)) {
                xa_self_pick_peel(tail_2, cons(it, prev), ctx, mod_)
            } else {
                None
            }
        } else if (xa_pure_expr_p(arg, ctx, mod_)).is_none() {
            None
        } else if ((xa_self_items_conflict_loc_p(prev, pname, loc, ctx)).is_none() &&
            (xa_self_items_conflict_loc_p(tail_2, pname, loc, ctx)).is_none()) {
            cons(it, xa_rev_prepend(prev, tail_2))
        } else {
            xa_self_pick_peel(tail_2, cons(it, prev), ctx, mod_)
        }
    }
}

/// Repeatedly peel conflict-free self-TCO updates in place and spill only the remaining cyclic/conflicting subset.
pub fn xa_cg_self_tco_multi_body(chg: Val, ctx: Val, mod_: Val) -> Val {
    if chg.is_none() {
        cons(ctx, mod_)
    } else if tail(chg).is_none() {
        xa_cg_self_tco1_body(head(chg), ctx, mod_)
    } else {
        let pick = xa_self_pick_peel(chg, None, ctx, mod_);
        if pick.is_none() {
            xa_cg_self_tco_spill_body(chg, ctx, mod_)
        } else {
            let it = head(pick);
            let nrem = tail(pick);
            let r1 = xa_cg_self_store_param(head(it), nth(1, it), nth(2, it), ctx, mod_);
            xa_cg_self_tco_multi_body(nrem, head(r1), tail(r1))
        }
    }
}

/// Evaluate leaf-function self-TCO arguments and push them onto the hardware stack to resolve cycles without frame slots.
pub fn xa_cg_self_push_args(cargs: Val, ctx: Val, mod_: Val) -> Val {
    if cargs.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_cg_expr(head(cargs), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rr);
        let m1 = xa_emit(tail(rr), push(0));
        xa_cg_self_push_args(tail(cargs), ctx1, m1)
    }
}

/// Pop pushed leaf-function self-TCO values in reverse order into their destination parameter registers.
pub fn xa_cg_self_pop_locs(revlocs: Val, mod_: Val) -> Val {
    if revlocs.is_none() {
        mod_
    } else {
        let loc = head(revlocs);
        let lidx = nth(1, loc);
        xa_cg_self_pop_locs(tail(revlocs), xa_emit(mod_, pop(lidx)))
    }
}

/// Check whether every expression in a list has the exact static type `ty`.
pub fn xa_o2_all_type_p(args: Val, ty: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        true
    } else if (xa_expr_type(head(args), ctx, mod_) == ty) {
        xa_o2_all_type_p(tail(args), ty, ctx, mod_)
    } else {
        None
    }
}

/// Check whether a static type supports `len` without throwing a runtime type error.
pub fn xa_o2_len_safe_type_p(ty: Val, mod_: Val) -> Val {
    if stringp(ty).is_none() {
        None
    } else if ((ty == "str") ||
        (ty == "vec") ||
        (ty == "map") ||
        (ty == "i64-vec") ||
        (ty == "f64-vec") ||
        (ty == "slice") ||
        (ty == "f32-vec") ||
        (ty == "i32-vec") ||
        (ty == "u8-vec")) {
        true
    } else {
        al_or(xa_adt_type_p(ty, mod_), || numberp(xa_typ_struct_nf(ty, mod_)))
    }
}

/// Recognize fixnum arithmetic/bitwise/comparison builtins that cannot throw once operands are proven fixnums.
pub fn xa_o2_spill_fx_op_p(hname: Val, argc: Val) -> Val {
    if ((hname == "fx-") && ((argc == 1) || (argc == 2))) {
        true
    } else if (!(argc == 2)) {
        None
    } else {
        (
            (hname == "fx+") ||
            (
                (hname == "fx*") ||
                (
                    (hname == "fxand") ||
                    (
                        (hname == "fxor") ||
                        (
                            (hname == "fxxor") ||
                            (
                                (hname == "fxshl") ||
                                (
                                    (hname == "fxshr") ||
                                    (
                                        (hname == "fx<") ||
                                        ((hname == "fx>") || ((hname == "fx<=") || ((hname == "fx>=") || (hname == "fx="))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    }
}

/// Recognize generic numeric builtins that are total/error-free once operands are proven fixnums or f64s.
pub fn xa_o2_spill_num_op_p(hname: Val, argc: Val) -> Val {
    if ((hname == "-") && ((argc == 1) || (argc == 2))) {
        true
    } else if (!(argc == 2)) {
        None
    } else {
        (
            (hname == "+") ||
            (
                (hname == "*") ||
                ((hname == "<") || ((hname == ">") || ((hname == "<=") || ((hname == ">=") || (hname == "=")))))
            )
        )
    }
}

/// Recognize `f64` arithmetic and comparison builtins that are total once operands are proven `f64`.
pub fn xa_o2_spill_f64_op_p(hname: Val, argc: Val) -> Val {
    if (!(argc == 2)) {
        None
    } else {
        (
            (hname == "f64+") ||
            (
                (hname == "f64-") ||
                (
                    (hname == "f64*") ||
                    (
                        (hname == "f64<") ||
                        ((hname == "f64>") || ((hname == "f64<=") || ((hname == "f64>=") || (hname == "f64="))))
                    )
                )
            )
        )
    }
}

/// Recognize pure, total type-predicate and equality builtins safe to reorder across FBIP spills.
pub fn xa_o2_spill_pred_op_p(hname: Val, argc: Val) -> Val {
    if ((argc == 2) && ((hname == "eq") || (hname == "equal"))) {
        true
    } else if (!(argc == 1)) {
        None
    } else {
        (
            (hname == "not") ||
            (
                (hname == "null") ||
                (
                    (hname == "pairp") ||
                    (
                        (hname == "numberp") ||
                        (
                            (hname == "stringp") ||
                            (
                                (hname == "symbolp") ||
                                (
                                    (hname == "vecp") ||
                                    (
                                        (hname == "mapp") ||
                                        (
                                            (hname == "f64p") ||
                                            (
                                                (hname == "i64-vecp") ||
                                                (
                                                    (hname == "f64-vecp") ||
                                                    (
                                                        (hname == "f32-vecp") ||
                                                        (
                                                            (hname == "i32-vecp") ||
                                                            ((hname == "u8-vecp") || ((hname == "functionp") || ((hname == "pidp") || (hname == "slicep"))))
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
    }
}

/// Verify a builtin call is pure and cannot raise a runtime error under the current inferred operand types.
pub fn xa_o2_spill_safe_op_p(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_o2_spill_pred_op_p(hname, argc)) {
        true
    } else if al_truthy(xa_o2_spill_fx_op_p(hname, argc)) {
        xa_o2_all_type_p(args, 1, ctx, mod_)
    } else if al_truthy(xa_o2_spill_num_op_p(hname, argc)) {
        if al_truthy(xa_o2_all_type_p(args, 1, ctx, mod_)) {
            true
        } else if ((argc == 2) &&
            ((hname == "+") ||
                (hname == "-") ||
                (hname == "*") ||
                (hname == "<") ||
                (hname == ">") ||
                (hname == "="))) {
            xa_o2_all_type_p(args, "f64", ctx, mod_)
        } else {
            None
        }
    } else if al_truthy(xa_o2_spill_f64_op_p(hname, argc)) {
        xa_o2_all_type_p(args, "f64", ctx, mod_)
    } else if ((argc == 1) && (hname == "len")) {
        xa_o2_len_safe_type_p(xa_expr_type(head(args), ctx, mod_), mod_)
    } else if ((argc == 1) && (hname == "string-length")) {
        (xa_expr_type(head(args), ctx, mod_) == "str")
    } else if ((argc == 1) && (hname == "vec-len")) {
        let ty = xa_expr_type(head(args), ctx, mod_);
        if (ty == "vec") {
            true
        } else {
            al_or(xa_adt_type_p(ty, mod_), || (stringp(ty) && numberp(xa_typ_struct_nf(ty, mod_))))
        }
    } else if ((argc == 1) && (hname == "i64-vec-len")) {
        (xa_expr_type(head(args), ctx, mod_) == "i64-vec")
    } else if ((argc == 1) && (hname == "f64-vec-len")) {
        (xa_expr_type(head(args), ctx, mod_) == "f64-vec")
    } else if ((argc == 1) && (hname == "f32-vec-len")) {
        (xa_expr_type(head(args), ctx, mod_) == "f32-vec")
    } else if ((argc == 1) && (hname == "i32-vec-len")) {
        (xa_expr_type(head(args), ctx, mod_) == "i32-vec")
    } else if ((argc == 1) && (hname == "u8-vec-len")) {
        (xa_expr_type(head(args), ctx, mod_) == "u8-vec")
    } else {
        None
    }
}

/// Worklist verifier proving expressions are side-effect-free and error-free so reordering around linear FBIP updates is sound.
pub fn xa_o2_spill_safe_loop(stk: Val, mod_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rem = tail(stk);
        let expr = head(item);
        let ctx = tail(item);
        if (expr.is_none() || numberp(expr) || stringp(expr)) {
            xa_o2_spill_safe_loop(rem, mod_)
        } else if symbolp(expr) {
            let sn = expr.to_string();
            if ((sn == "t") || (xa_lex_lookup(sn, xa_fnctx_xfcenv(ctx))).is_none().is_none()) {
                xa_o2_spill_safe_loop(rem, mod_)
            } else {
                None
            }
        } else if pairp(expr).is_none() {
            None
        } else {
            let hd = head(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hname = hd.to_string();
                let args = tail(expr);
                if ((hname == "quote") || (hname == "__xa_vec_lit")) {
                    xa_o2_spill_safe_loop(rem, mod_)
                } else if (hname == "__xa_uniq") {
                    xa_o2_spill_safe_loop((if pairp(tail(args)) { cons(cons(nth(1, args), ctx), rem) } else { rem }), mod_)
                } else if ((hname == "and") || (hname == "or") || (hname == "progn")) {
                    xa_o2_spill_safe_loop(xa_o2_cf_push_list(args, ctx, rem), mod_)
                } else if (hname == "if") {
                    let argc = xa_list_len(args);
                    if ((argc < 2) || (argc > 3)) {
                        None
                    } else {
                        let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod_);
                        let wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem));
                        let wl2 = (if (argc == 3) { cons(cons(nth(2, args), ctx), wl1) } else { wl1 });
                        xa_o2_spill_safe_loop(wl2, mod_)
                    }
                } else if (hname == "let") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let pr = xa_o2_cf_push_bnds(head(args), ctx, rem);
                        if pr.is_none() {
                            None
                        } else {
                            let ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod_);
                            xa_o2_spill_safe_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod_)
                        }
                    }
                } else if (hname == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let pr = xa_o2_cf_letstar_step(head(args), ctx, mod_, rem);
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_spill_safe_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod_)
                        }
                    }
                } else if (al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod_)) &&
                    al_truthy(xa_o2_spill_safe_op_p(hname, args, xa_list_len(args), ctx, mod_))) {
                    xa_o2_spill_safe_loop(xa_o2_cf_push_list(args, ctx, rem), mod_)
                } else {
                    None
                }
            }
        }
    }
}

/// Check that every expression in a list is pure and error-free for safe self-TCO spill reordering.
pub fn xa_o2_spill_safe_exprs_p(exprs: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_spill_safe_loop(xa_o2_cf_push_list(exprs, ctx, None), mod_)
}

/// Check that a single expression is pure and error-free for safe reordering.
pub fn xa_o2_spill_safe_expr_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_spill_safe_loop(vec![cons(expr, ctx)], mod_)
}

/// Alias for `xa-o2-spill-safe-exprs-p` proving total purity across a list of expressions.
pub fn xa_o2_truly_pure_exprs_p(exprs: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_spill_safe_exprs_p(exprs, ctx, mod_)
}

/// Alias for `xa-o2-spill-safe-expr-p` proving total purity for a single expression.
pub fn xa_o2_truly_pure_expr_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_spill_safe_expr_p(expr, ctx, mod_)
}

/// Check whether a linear-update target location is the final item in the changed self-TCO list.
pub fn xa_vlin_is_last_chg_p(chg: Val, vloc: Val) -> Val {
    if chg.is_none() {
        None
    } else if tail(chg).is_none() {
        xa_loc_eq_p(nth(2, head(chg)), vloc)
    } else {
        xa_vlin_is_last_chg_p(tail(chg), vloc)
    }
}

/// Verify both the linear-update operands and sibling self-TCO arguments are pure/error-free before reordering.
pub fn xa_vlin_args_pure_p(vp: Val, nvs: Val, ctx: Val, mod_: Val) -> Val {
    xa_o2_spill_safe_exprs_p(xa_append_fast(tail(head(vp)), xa_self_extract_args(nvs, None)), ctx, mod_)
}

/// Gate deciding whether a linear vector/map FBIP update can be deferred after evaluating sibling self-TCO arguments.
pub fn xa_vlin_spill_reorder_ok_p(vp: Val, nvs: Val, ctx: Val, mod_: Val) -> Val {
    xa_vlin_args_pure_p(vp, nvs, ctx, mod_)
}

/// Partition changed self-TCO updates into ordinary updates and linear vector/map FBIP updates.
pub fn xa_self_split_vlin(chg: Val, ctx: Val, mod_: Val, nvacc: Val, vacc: Val) -> Val {
    if chg.is_none() {
        cons(reverse(nvacc), reverse(vacc))
    } else {
        let it = head(chg);
        let vm = xa_o2_lin_match_any(head(it), nth(1, it), nth(2, it), ctx, mod_);
        if vm.is_none() {
            xa_self_split_vlin(tail(chg), ctx, mod_, cons(it, nvacc), vacc)
        } else {
            xa_self_split_vlin(tail(chg), ctx, mod_, nvacc, cons(cons(vm, nth(2, it)), vacc))
        }
    }
}

/// Check whether a self-TCO update list contains any vector-linear or map-linear FBIP candidate.
pub fn xa_self_has_vlin_or_mlin_p(chg: Val, ctx: Val, mod_: Val) -> Val {
    if chg.is_none() {
        None
    } else {
        let it = head(chg);
        if (xa_o2_lin_match_any(head(it), nth(1, it), nth(2, it), ctx, mod_)).is_none().is_none() {
            true
        } else {
            xa_self_has_vlin_or_mlin_p(tail(chg), ctx, mod_)
        }
    }
}

/// Check whether any self-TCO argument appearing after a linear FBIP update reads the linear parameter's location.
pub fn xa_self_vp_conflicts_after_p(vloc: Val, chg: Val, ctx: Val) -> Val {
    if chg.is_none() {
        None
    } else {
        let it = head(chg);
        if al_truthy(xa_loc_eq_p(nth(2, it), vloc)) {
            xa_self_items_conflict_loc_p(tail(chg), nth(1, it), vloc, ctx)
        } else {
            xa_self_vp_conflicts_after_p(vloc, tail(chg), ctx)
        }
    }
}

/// Evaluate spilled self-TCO updates into temp slots, firing linear FBIP in place once no later argument reads that location.
pub fn xa_cg_self_eval_chg_to_slots(chg: Val, curslot: Val, guard_slot: Val, ctx: Val, mod_: Val) -> Val {
    if chg.is_none() {
        cons(ctx, mod_)
    } else {
        let it = head(chg);
        let rest = tail(chg);
        let arg = nth(0, it);
        let pname = nth(1, it);
        let loc = nth(2, it);
        let lm = if (al_truthy(xa_cmod_o2_p(mod_)) && xa_fnctx_xfcleaf(ctx).is_none()) {
            xa_o2_lin_match_any(arg, pname, loc, ctx, mod_)
        } else {
            None
        };
        let rr = if (lm.is_none().is_none() && (xa_self_items_conflict_loc_p(rest, pname, loc, ctx)).is_none()) {
            xa_cg_fixed3(head(lm), tail(lm), None, ctx, mod_)
        } else {
            xa_cg_expr(arg, None, ctx, mod_)
        };
        let ctx1 = xa_ctx_restore_car(guard_slot, rr);
        let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(curslot), 0));
        xa_cg_self_eval_chg_to_slots(rest, (curslot + 1), guard_slot, ctx1, m1)
    }
}

/// Standard non-leaf self-TCO spill path: evaluate changed arguments to temp slots, then copy into parameter homes.
pub fn xa_cg_self_tco_spill_std(cargs: Val, clocs: Val, chg: Val, ctx: Val, mod_: Val) -> Val {
    let cnt = xa_list_len(chg);
    let saved = xa_fnctx_xfcslot(ctx);
    let sp = xa_ctx_alloc_slots(cnt, ctx);
    let base = head(sp);
    let ctx1 = tail(sp);
    let ev = if (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(xa_self_has_vlin_or_mlin_p(chg, ctx1, mod_))) {
        xa_cg_self_eval_chg_to_slots(chg, base, xa_fnctx_xfcslot(ctx1), ctx1, mod_)
    } else {
        xa_cg_eval_args_to_slots(cargs, base, ctx1, mod_)
    };
    let ctx2 = xa_ctx_restore_car(saved, ev);
    let m1 = xa_cg_self_move_direct(clocs, base, 0, tail(ev));
    cons(ctx2, m1)
}

/// Handle cyclic or conflicting self-TCO updates via leaf push/pop, reordered linear-FBIP spill, or standard temp-slot spill.
pub fn xa_cg_self_tco_spill_body(chg: Val, ctx: Val, mod_: Val) -> Val {
    let cargs = xa_self_extract_args(chg, None);
    let clocs = xa_self_extract_locs(chg, None);
    if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        let ev = xa_cg_self_push_args(cargs, ctx, mod_);
        let m1 = xa_cg_self_pop_locs(reverse(clocs), tail(ev));
        cons(head(ev), m1)
    } else {
        let spv = if al_truthy(xa_cmod_o2_p(mod_)) {
            xa_self_split_vlin(chg, ctx, mod_, None, None)
        } else {
            None
        };
        if (spv.is_none().is_none() && pairp(tail(spv)) && tail(tail(spv)).is_none()) {
            let nvs = head(spv);
            let vp = head(tail(spv));
            if nvs.is_none() {
                xa_cg_self_store_vlin(head(vp), tail(vp), ctx, mod_)
            } else if (al_truthy(xa_self_vp_conflicts_after_p(tail(vp), chg, ctx)) &&
                al_truthy(xa_vlin_spill_reorder_ok_p(vp, nvs, ctx, mod_))) {
                let cnt = xa_list_len(nvs);
                let saved = xa_fnctx_xfcslot(ctx);
                let sp = xa_ctx_alloc_slots(cnt, ctx);
                let base = head(sp);
                let ctx1 = tail(sp);
                let ev = xa_cg_eval_args_to_slots(xa_self_extract_args(nvs, None), base, ctx1, mod_);
                let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), ev);
                let vr = xa_cg_self_store_vlin(head(vp), tail(vp), ctx2, tail(ev));
                let ctx3 = xa_ctx_restore_car(saved, vr);
                let m1 = xa_cg_self_move_direct(xa_self_extract_locs(nvs, None), base, 0, tail(vr));
                cons(ctx3, m1)
            } else {
                xa_cg_self_tco_spill_std(cargs, clocs, chg, ctx, mod_)
            }
        } else {
            xa_cg_self_tco_spill_std(cargs, clocs, chg, ctx, mod_)
        }
    }
}

/// Tear down the callee-saved frame and jump through `rt_tail_guard` with target label `flbl` and guard code `tg`.
pub fn xa_emit_tail_guard_jmp_to(flbl: Val, tg: Val, mod_: Val) -> Val {
    xa_emit(
        mod_,
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5),
        lea_rip(11, flbl),
        mov_ri(0, tg),
        jmp("rt_tail_guard")
    )
}

/// Emit the final call or tail-call jump (restoring callee-saved frame) to a direct user function label.
pub fn xa_cg_defun_finish(flbl: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (al_eq(intail, sym("tail-jmp")) || ((intail == true) && xa_cmod_retguard(mod_).is_none())) {
        cons(ctx, xa_emit_tail_jmp_to(flbl, xa_emit_prof_exit_in(ctx, mod_)))
    } else if ((intail == true) || al_eq(intail, sym("scalar-tail"))) {
        let tg = xa_cg_tail_guard_code(xa_cmod_retguard(mod_), xa_cg_scalar_return_p(ctx, mod_));
        if (numberp(tg) && xa_fnctx_xfcleaf(ctx).is_none()) {
            cons(ctx, xa_emit_tail_guard_jmp_to(flbl, tg, xa_emit_prof_exit_in(ctx, mod_)))
        } else {
            cons(ctx, xa_finish_tail(true, ctx, xa_emit(mod_, call(flbl))))
        }
    } else {
        let m0 = xa_clear_mv_if2(intail, mod_);
        cons(ctx, xa_emit(m0, call(flbl)))
    }
}

/// Fast-path direct 1-argument user function call loading the argument into rdi (7) without spill slots.
pub fn xa_cg_defun_call1(flbl: Val, arg0: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(arg0)) {
        xa_cg_defun_finish(flbl, intail, ctx, xa_emit_atom_into(arg0, 7, ctx, mod_))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg0, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        xa_cg_defun_finish(flbl, intail, ctx1, m1)
    }
}

/// Check whether an atomic expression is a local variable living in a specific GPR `reg`.
pub fn xa_cg_atom_reads_reg_p(expr: Val, reg: Val, ctx: Val) -> Val {
    if symbolp(expr).is_none() {
        None
    } else {
        let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
        ((!loc.is_none()) && ((head(loc) == 0) && (nth(1, loc) == reg)))
    }
}

/// Check whether an atomic expression is pure, immutable, and survives arbitrary subexpression evaluation without clobber.
pub fn xa_cg_atom_call_safe_p(expr: Val, ctx: Val) -> Val {
    if (al_truthy(xa_atom_in_p(expr, ctx)) && al_truthy(xa_cg_atom_pure_p(expr, ctx))) {
        if symbolp(expr) {
            let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
            if ((!loc.is_none()) && (head(loc) == 0)) {
                xa_cg_callee_saved_p(nth(1, loc))
            } else {
                true
            }
        } else {
            true
        }
    } else {
        None
    }
}

/// Scan call arguments returning `nil` if all are atomic, the sole non-atomic index `0..argc-1`, or `-1` if 2+ are non-atomic.
pub fn xa_cg_find_nonatom_idx(args: Val, idx: Val, nonidx: Val, ctx: Val) -> Val {
    if args.is_none() {
        nonidx
    } else if al_truthy(xa_atom_in_p(head(args), ctx)) {
        xa_cg_find_nonatom_idx(tail(args), (idx + 1), nonidx, ctx)
    } else if nonidx.is_none() {
        xa_cg_find_nonatom_idx(tail(args), (idx + 1), idx, ctx)
    } else {
        -1
    }
}

/// Verify that every leading argument before index `k` is pure and call-safe so evaluating argument `k` first preserves semantics.
pub fn xa_cg_leading_call_safe_p(args: Val, idx: Val, k: Val, ctx: Val) -> Val {
    if (args.is_none() || (idx >= k)) {
        true
    } else if (xa_cg_atom_call_safe_p(head(args), ctx)).is_none() {
        None
    } else {
        xa_cg_leading_call_safe_p(tail(args), (idx + 1), k, ctx)
    }
}

/// Load all atomic arguments (skipping index `skipidx` if non-nil) directly into System V argument registers `0..argc-1`.
pub fn xa_cg_load_fast_atoms(args: Val, idx: Val, skipidx: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        mod_
    } else if ((!skipidx.is_none()) && (idx == skipidx)) {
        xa_cg_load_fast_atoms(tail(args), (idx + 1), skipidx, ctx, mod_)
    } else {
        xa_cg_load_fast_atoms(tail(args), (idx + 1), skipidx, ctx, xa_emit_atom_into(head(args), xa_arg_reg(idx), ctx, mod_))
    }
}

/// Zero-spill direct call fast path for `2..6` arguments when at most one argument (at index `0..3`) is non-atomic.
pub fn xa_cg_defun_call_fast(flbl: Val, args: Val, nonidx: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if nonidx.is_none() {
        xa_cg_defun_finish(flbl, intail, ctx, xa_cg_load_fast_atoms(args, 0, None, ctx, mod_))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rk = xa_cg_expr(nth(nonidx, args), None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, rk);
        let __th_1 = xa_emit(tail(rk), mov_rr(xa_arg_reg(nonidx), 0));
        let __th_2 = xa_cg_load_fast_atoms(args, 0, nonidx, ctx1, __th_1);
        xa_cg_defun_finish(flbl, intail, ctx1, __th_2)
    }
}

/// Evaluate arguments for an inlined callee, aliasing immutable local symbols directly and binding expressions to regs/slots.
pub fn xa_cg_inline_eval_args(params: Val, args: Val, outerctx: Val, curctx: Val, ienv: Val, mod_: Val) -> Val {
    if params.is_none() {
        vec![ienv, curctx, mod_]
    } else {
        let pname = head(params).to_string();
        let arg = head(args);
        if symbolp(arg) {
            xa_cg_inline_arg_sym(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod_)
        } else {
            xa_cg_inline_arg_expr(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod_)
        }
    }
}

/// Zero-copy fast path aliasing an inlined parameter directly to an unboxed immutable caller variable's location.
pub fn xa_cg_inline_arg_sym(pname: Val, arg: Val, remp: Val, rema: Val, outerctx: Val, curctx: Val, ienv: Val, mod_: Val) -> Val {
    let aname = arg.to_string();
    let aloc = xa_lex_lookup(aname, xa_fnctx_xfcenv(outerctx));
    let isbox = (xa_avl_get(aname, xa_fnctx_xfcboxed(outerctx))).is_none().is_none();
    let ismut = (xa_avl_get(aname, xa_fnctx_xfcmut(outerctx))).is_none().is_none();
    if (aloc.is_none().is_none() && isbox.is_none() && ismut.is_none()) {
        xa_cg_inline_eval_args(remp, rema, outerctx, curctx, cons(cons(pname, aloc), ienv), mod_)
    } else {
        xa_cg_inline_arg_expr(pname, arg, remp, rema, outerctx, curctx, ienv, mod_)
    }
}

/// Evaluate a non-aliased argument of an inlined callee into a free callee-saved register or a stack slot.
pub fn xa_cg_inline_arg_expr(pname: Val, arg: Val, remp: Val, rema: Val, outerctx: Val, curctx: Val, ienv: Val, mod_: Val) -> Val {
    let fregs = xa_fnctx_xfcfreeregs(curctx);
    if fregs.is_none().is_none() {
        xa_cg_inline_arg_reg(pname, arg, head(fregs), tail(fregs), remp, rema, outerctx, curctx, ienv, mod_)
    } else {
        let sp = xa_ctx_alloc_slot(curctx);
        let sl = head(sp);
        let ctx1 = tail(sp);
        let evctx = xa_fnctx_upd(
            outerctx,
            _slot,
            xa_fnctx_xfcslot(ctx1),
            _maxslot,
            xa_fnctx_xfcmaxslot(ctx1),
            _freeregs,
            xa_fnctx_xfcfreeregs(ctx1)
        );
        let rr = xa_cg_expr(arg, None, evctx, mod_);
        let ctx2 = xa_fnctx_upd(ctx1, _maxslot, xa_fnctx_xfcmaxslot(head(rr)));
        let mod2 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0));
        let nenv = cons(cons(pname, vec![1, sl, 0]), ienv);
        xa_cg_inline_eval_args(remp, rema, outerctx, ctx2, nenv, mod2)
    }
}

/// Evaluate an inlined argument expression into a free callee-saved register and reserve it against subsequent arguments.
pub fn xa_cg_inline_arg_reg(pname: Val, arg: Val, reg: Val, remregs: Val, remp: Val, rema: Val, outerctx: Val, curctx: Val, ienv: Val, mod_: Val) -> Val {
    let evctx = xa_fnctx_upd(
        outerctx,
        _slot,
        xa_fnctx_xfcslot(curctx),
        _maxslot,
        xa_fnctx_xfcmaxslot(curctx),
        _freeregs,
        xa_fnctx_xfcfreeregs(curctx)
    );
    if al_truthy(xa_atom_p(arg)) {
        xa_cg_inline_arg_reg_atom(pname, arg, reg, remregs, remp, rema, outerctx, curctx, evctx, ienv, mod_)
    } else {
        let rr = xa_cg_expr(arg, None, evctx, mod_);
        let ctx2 = xa_fnctx_upd(curctx, _maxslot, xa_fnctx_xfcmaxslot(head(rr)), _freeregs, remregs);
        let outerctx2 = xa_ctx_reserve_reg(outerctx, reg);
        let mod2 = xa_emit(tail(rr), mov_rr(reg, 0));
        let nenv = cons(cons(pname, vec![0, reg, 0]), ienv);
        xa_cg_inline_eval_args(remp, rema, outerctx2, ctx2, nenv, mod2)
    }
}

/// Atomic fast path loading an inlined argument directly into a free callee-saved register.
pub fn xa_cg_inline_arg_reg_atom(pname: Val, arg: Val, reg: Val, remregs: Val, remp: Val, rema: Val, outerctx: Val, curctx: Val, evctx: Val, ienv: Val, mod_: Val) -> Val {
    let mod2 = xa_emit_atom_into(arg, reg, evctx, mod_);
    let ctx2 = xa_fnctx_upd(curctx, _freeregs, remregs);
    let outerctx2 = xa_ctx_reserve_reg(outerctx, reg);
    let nenv = cons(cons(pname, vec![0, reg, 0]), ienv);
    xa_cg_inline_eval_args(remp, rema, outerctx2, ctx2, nenv, mod2)
}

/// Seed the inlined callee's static type and FBIP unique-ownership table from the caller's argument expressions.
pub fn xa_inline_fix_env(params: Val, args: Val, pu: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let pname = head(params).to_string();
        let arg = head(args);
        let flg = xa_fix_flag(None, None, arg, ctx, mod_);
        let pt = (if pu.is_none() { None } else { head(pu) });
        let rpu = (if pu.is_none() { None } else { tail(pu) });
        let acc1 = cons(cons(pname, flg), acc);
        let acc2 = if ((!pt.is_none()) && (!(xa_cg_unique_expr_base(arg, ctx, mod_)).is_none())) {
            cons(cons(concat("__u:", pname), cons(pt, xa_cg_arena_depth(ctx))), acc1)
        } else {
            acc1
        };
        xa_inline_fix_env(tail(params), tail(args), rpu, ctx, mod_, acc2)
    }
}

/// Inline a small user function directly at an expression call site in a fresh child `xa-fnctx`.
pub fn xa_cg_inline_call_expr(hname: Val, irec: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let params = nth(1, irec);
    let bexpr = nth(2, irec);
    let ispeel = (if (pairp(tail(tail(tail(irec)))) && al_truthy(nth(3, irec))) { true } else { None });
    let ad = xa_cg_arena_depth(ctx);
    let uhit = xa_uq_utbl_get(hname, xa_cmod_utbl(mod_));
    let pu = (if (uhit.is_none() || tail(uhit).is_none()) { None } else { head(tail(uhit)) });
    let initfix = (if (ad == 0) { None } else { vec![cons("__xa_arena_depth", ad)] });
    let ifix = xa_inline_fix_env(params, args, pu, ctx, mod_, initfix);
    let ev = xa_cg_inline_eval_args(params, args, ctx, ctx, None, mod_);
    let ienv = head(ev);
    let ctx1 = nth(1, ev);
    let mod1 = nth(2, ev);
    let ndepth = (if al_truthy(ispeel) { 4 } else { (xa_fnctx_xfcinlinedepth(ctx) + 1) });
    let ictx = make_xa_fnctx(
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
    );
    let rb = xa_cg_expr(bexpr, intail, ictx, mod1);
    let ctxf = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rb)));
    cons(ctxf, tail(rb))
}

/// Inline a small user predicate directly into branch-context (`xa-cg-branch`) to eliminate intermediate boolean materialization.
pub fn xa_cg_inline_call_branch(hname: Val, irec: Val, args: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let params = nth(1, irec);
    let bexpr = nth(2, irec);
    let ispeel = (if (pairp(tail(tail(tail(irec)))) && al_truthy(nth(3, irec))) { true } else { None });
    let ad = xa_cg_arena_depth(ctx);
    let uhit = xa_uq_utbl_get(hname, xa_cmod_utbl(mod_));
    let pu = (if (uhit.is_none() || tail(uhit).is_none()) { None } else { head(tail(uhit)) });
    let initfix = (if (ad == 0) { None } else { vec![cons("__xa_arena_depth", ad)] });
    let ifix = xa_inline_fix_env(params, args, pu, ctx, mod_, initfix);
    let ev = xa_cg_inline_eval_args(params, args, ctx, ctx, None, mod_);
    let ienv = head(ev);
    let ctx1 = nth(1, ev);
    let mod1 = nth(2, ev);
    let ndepth = (if al_truthy(ispeel) { 4 } else { (xa_fnctx_xfcinlinedepth(ctx) + 1) });
    let ictx = make_xa_fnctx(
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
    );
    let rb = xa_cg_branch(bexpr, wanttrue, lbl, ictx, mod1);
    let ctxf = xa_fnctx_upd(ctx, _maxslot, xa_fnctx_xfcmaxslot(head(rb)));
    cons(ctxf, tail(rb))
}

/// Compile a direct user function call, enforcing arity and choosing between inlining and direct/tail invocation.
pub fn xa_cg_defun_call(hname: Val, frec: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let fid = head(frec);
    let expected = nth(1, frec);
    let argc = xa_list_len(args);
    if (!(argc == expected)) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, call("rt_err_arity"))))
    } else {
        let flbl = xa_fn_lbl_of(fid, hname, mod_);
        let maxd = (if al_truthy(xa_cmod_o2_p(mod_)) { 4 } else { 2 });
        let caninl = (
            xa_cmod_xcmprof(mod_).is_none() &&
            (
                xa_fnctx_xfcleaf(ctx).is_none() &&
                (
                    (!(al_eq(xa_cg_call_tail_mode(hname, intail, ctx, mod_), sym("scalar-tail")))) &&
                    (
                        (((!(intail == true)) && (!(intail == 2))) || (!(xa_cmod_declared_retcnt(hname, mod_) == 1))) &&
                        ((xa_fnctx_xfcinlinedepth(ctx) < maxd) && (!(hname == xa_fnctx_xfcfn(ctx))))
                    )
                )
            )
        );
        if al_truthy(caninl) {
            xa_cg_defun_try_inline(hname, flbl, argc, args, intail, ctx, mod_)
        } else {
            xa_cg_defun_call_direct(hname, flbl, argc, args, intail, ctx, mod_)
        }
    }
}

/// Check whether a function's parameter-type list contains any non-trivial runtime type guard.
pub fn xa_ptypes_has_guard_p(ptypes: Val) -> Val {
    if ptypes.is_none() {
        None
    } else {
        let pt = head(ptypes);
        if (pt.is_none() || (pt == 0) || (pt == "bool")) {
            xa_ptypes_has_guard_p(tail(ptypes))
        } else {
            true
        }
    }
}

/// Check whether `--trace` instrumentation is currently active in the compilation module.
pub fn xa_trace_active_p(mod_: Val) -> Val {
    let tfn = xa_cmod_trace_fn(mod_);
    if tfn.is_none() {
        None
    } else {
        (tfn.len() > 0)
    }
}

/// Recognize literal `nil` or `'nil` (when `nil` is not lexically shadowed) for `list` parameter-type satisfaction.
pub fn xa_nil_lit_p(arg: Val, ctx: Val) -> Val {
    if arg.is_none() {
        true
    } else if (symbolp(arg) && (arg.to_string() == "nil")) {
        (xa_lex_lookup("nil", xa_fnctx_xfcenv(ctx))).is_none()
    } else {
        (
            pairp(arg) &&
            (
                symbolp(head(arg)) &&
                (
                    (head(arg).to_string() == "quote") &&
                    (pairp(tail(arg)) && (tail(tail(arg)).is_none() && (nth(1, arg)).is_none()))
                )
            )
        )
    }
}

/// Check whether a call argument's static type satisfies a callee parameter's declared type without a runtime guard.
pub fn xa_arg_typed_match_p(pt: Val, arg: Val, allowbig: Val, ctx: Val, mod_: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        true
    } else if (pt == 1) {
        if al_truthy(allowbig) {
            (xa_expr_type(arg, ctx, mod_) == 1)
        } else {
            xa_expr_fixnum_p(arg, ctx, mod_)
        }
    } else {
        let at = xa_expr_type(arg, ctx, mod_);
        if (pt == "vec") {
            if (at == "vec") {
                true
            } else {
                al_or(xa_boxed_vec_type_p(at, mod_), || xa_raw_struct_p(at, mod_))
            }
        } else if (pt == "list") {
            if (at == "list") {
                true
            } else {
                (if (at == "pair") { true } else { xa_nil_lit_p(arg, ctx) })
            }
        } else {
            (at == pt)
        }
    }
}

/// Verify every argument in a call statically satisfies the callee's declared parameter types.
pub fn xa_args_unchecked_ok_p(ptypes: Val, args: Val, allowbig: Val, ctx: Val, mod_: Val) -> Val {
    if (ptypes.is_none() || args.is_none()) {
        true
    } else if al_truthy(xa_arg_typed_match_p(head(ptypes), head(args), allowbig, ctx, mod_)) {
        xa_args_unchecked_ok_p(tail(ptypes), tail(args), allowbig, ctx, mod_)
    } else {
        None
    }
}

/// Verify arguments statically satisfy declared parameter types so an inlined callee can omit entry type guards.
pub fn xa_inline_args_typed_ok_p(ptypes: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    xa_args_unchecked_ok_p(ptypes, args, None, ctx, mod_)
}

/// Select the unchecked `$u` entry point of a typed callee at `-O2` when all arguments statically satisfy its parameter guards.
pub fn xa_call_u_lbl(hname: Val, flbl: Val, argc: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_cmod_o2_p(mod_)) &&
        (argc <= 6) &&
        xa_cmod_xcmprof(mod_).is_none() &&
        xa_cmod_sandbox_p(mod_).is_none() &&
        xa_trace_active_p(mod_).is_none()) {
        let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
        if frec.is_none() {
            flbl
        } else if (nth(3, frec)).is_none() {
            flbl
        } else {
            let ptypes = xa_typ_fn_params(hname, mod_);
            if xa_ptypes_has_guard_p(ptypes).is_none() {
                flbl
            } else {
                let allowbig = xa_body_is_raw_i64_ctor_p(hname, nth(3, frec), mod_);
                if al_truthy(xa_args_unchecked_ok_p(ptypes, args, allowbig, ctx, mod_)) {
                    concat(flbl, "$u")
                } else {
                    flbl
                }
            }
        }
    } else {
        flbl
    }
}

/// Inline a direct call if the callee is in the inline table and passes argument-type and return-guard checks; else call directly.
pub fn xa_cg_defun_try_inline(hname: Val, flbl: Val, argc: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ihit = xa_sb_get(hname, xa_cmod_xcminline(mod_));
    if (ihit.is_none().is_none() &&
        (head(tail(ihit)) == argc) &&
        al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(hname, mod_), args, ctx, mod_)) &&
        (xa_fn_needs_ret_guard_p(hname, mod_)).is_none()) {
        xa_cg_inline_call_expr(hname, tail(ihit), args, intail, ctx, mod_)
    } else {
        xa_cg_defun_call_direct(hname, flbl, argc, args, intail, ctx, mod_)
    }
}

/// Count how many parameters of a typed function pass in GPRs versus unboxed XMM registers under the `$f64` ABI.
pub fn xa_f64abi_count_parts(ptypes: Val, ng: Val, nf: Val) -> Val {
    if ptypes.is_none() {
        cons(ng, nf)
    } else if (head(ptypes) == "f64") {
        xa_f64abi_count_parts(tail(ptypes), ng, (nf + 1))
    } else {
        xa_f64abi_count_parts(tail(ptypes), (ng + 1), nf)
    }
}

/// Check whether every call argument is unboxable (`f64`) or type-matched (GPR) for calling a `$f64` unboxed-ABI entry.
pub fn xa_f64abi_call_args_unbox_ok_p(ptypes: Val, args: Val, ctx: Val, mod_: Val, depth: Val) -> Val {
    if (ptypes.is_none() || args.is_none()) {
        (ptypes.is_none() && args.is_none())
    } else {
        let pt = head(ptypes);
        let arg = head(args);
        let ok = if (pt == "f64") {
            al_or(
                (if (depth <= 7) { xa_f64_unboxable_p(arg, ctx, mod_, depth) } else { None }),
                || (xa_expr_type(arg, ctx, mod_) == "f64")
            )
        } else {
            xa_arg_typed_match_p(pt, arg, None, ctx, mod_)
        };
        if al_truthy(ok) {
            xa_f64abi_call_args_unbox_ok_p(tail(ptypes), tail(args), ctx, mod_, depth)
        } else {
            None
        }
    }
}

/// Spill live caller XMM scratch registers `xmm0..cnt-1` onto the stack before evaluating a nested `$f64` ABI call.
pub fn xa_cg_save_xmms_loop(idx: Val, cnt: Val, mod_: Val) -> Val {
    if (idx >= cnt) {
        mod_
    } else {
        xa_cg_save_xmms_loop((idx + 1), cnt, xa_emit(mod_, movsd_mx(4, (idx * 8), idx)))
    }
}

/// Restore previously saved caller XMM scratch registers `xmm0..cnt-1` after a nested `$f64` ABI call.
pub fn xa_cg_rest_xmms_loop(idx: Val, cnt: Val, mod_: Val) -> Val {
    if (idx >= cnt) {
        mod_
    } else {
        xa_cg_rest_xmms_loop((idx + 1), cnt, xa_emit(mod_, movsd_xm(idx, 4, (idx * 8))))
    }
}

/// Load staged unboxed `f64` call arguments from stack slots into `xmm0..nf64-1` right before calling `$f64`.
pub fn xa_cg_load_f64_rsp_loop(base: Val, idx: Val, cnt: Val, mod_: Val) -> Val {
    if (idx >= cnt) {
        mod_
    } else {
        xa_cg_load_f64_rsp_loop(base, (idx + 1), cnt, xa_emit(mod_, movsd_xm(idx, 4, ((base + idx) * 8))))
    }
}

/// Load staged GPR call arguments from frame slots into System V argument registers before calling `$f64`.
pub fn xa_cg_load_gpr_rbp_loop(base: Val, idx: Val, cnt: Val, mod_: Val) -> Val {
    if (idx >= cnt) {
        mod_
    } else {
        xa_cg_load_gpr_rbp_loop(base, (idx + 1), cnt, xa_emit(mod_, mov_rm(xa_arg_reg(idx), 5, xa_slot_off((base + idx)))))
    }
}

/// Evaluate mixed GPR and unboxed `f64` arguments left-to-right into their respective staging slots for a `$f64` ABI call.
pub fn xa_cg_f64abi_eval_call_args(ptypes: Val, args: Val, savecnt: Val, fi: Val, gprbase: Val, gi: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let pt = head(ptypes);
        let arg = head(args);
        let saved = xa_fnctx_xfcslot(ctx);
        if (pt == "f64") {
            let rr = if al_truthy(xa_f64_unboxable_p(arg, ctx, mod_, 0)) {
                xa_cg_f64_unboxed(arg, 0, ctx, mod_)
            } else {
                {
                    let er = xa_cg_expr(arg, None, ctx, mod_);
                    cons(head(er), xa_emit(tail(er), movsd_xm(0, 0, 3)))
                }
            };
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_emit(tail(rr), movsd_mx(4, ((savecnt + fi) * 8), 0));
            xa_cg_f64abi_eval_call_args(tail(ptypes), tail(args), savecnt, (fi + 1), gprbase, gi, ctx1, m1)
        } else {
            let rr = xa_cg_expr(arg, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off((gprbase + gi)), 0));
            xa_cg_f64abi_eval_call_args(tail(ptypes), tail(args), savecnt, fi, gprbase, (gi + 1), ctx1, m1)
        }
    }
}

/// Emit a full `$f64` unboxed-ABI call sequence, preserving caller XMMs, staging args, calling `flbl$f64`, and optionally boxing `xmm0`.
pub fn xa_cg_f64abi_call_emit(flbl: Val, ptypes: Val, args: Val, savecnt: Val, dstxmm: Val, intail: Val, isboxed: Val, ctx: Val, mod_: Val) -> Val {
    let cts = xa_f64abi_count_parts(ptypes, 0, 0);
    let ngpr = head(cts);
    let nf64 = tail(cts);
    let totstack = (savecnt + nf64);
    let evstack = (if (al_mod(totstack, 2) == 0) { totstack } else { (totstack + 1) });
    let stackbytes = (evstack * 8);
    let saved = xa_fnctx_xfcslot(ctx);
    let sp = (if (ngpr > 0) { xa_ctx_alloc_slots(ngpr, ctx) } else { cons(saved, ctx) });
    let gprbase = head(sp);
    let ctx1 = tail(sp);
    let m0 = (if (stackbytes > 0) { xa_emit(mod_, sub_ri(4, stackbytes)) } else { mod_ });
    let m1 = xa_cg_save_xmms_loop(0, savecnt, m0);
    let ev = xa_cg_f64abi_eval_call_args(ptypes, args, savecnt, 0, gprbase, 0, ctx1, m1);
    let ctx2 = xa_ctx_restore_car(saved, ev);
    let m2 = xa_cg_load_f64_rsp_loop(savecnt, 0, nf64, tail(ev));
    let m3 = (if ((savecnt == 0) && (stackbytes > 0)) { xa_emit(m2, add_ri(4, stackbytes)) } else { m2 });
    let m4 = xa_cg_load_gpr_rbp_loop(gprbase, 0, ngpr, m3);
    let m5 = (if al_truthy(isboxed) { xa_clear_mv_if2(intail, m4) } else { m4 });
    let m6 = xa_emit(m5, call(concat(flbl, "$f64")));
    if al_truthy(isboxed) {
        let m7 = xa_cg_f64_box_xmm0(m6);
        cons(ctx2, xa_finish_tail(intail, ctx2, m7))
    } else {
        let m7 = (if (dstxmm > 0) { xa_emit(m6, movsd_xx(dstxmm, 0)) } else { m6 });
        let m8 = xa_cg_rest_xmms_loop(0, savecnt, m7);
        let m9 = (if ((savecnt > 0) && (stackbytes > 0)) { xa_emit(m8, add_ri(4, stackbytes)) } else { m8 });
        cons(ctx2, m9)
    }
}

/// Compile a direct non-inlined user call via self-TCO, `$f64` unboxed ABI, `$u` unchecked entry, fast 1-6 arg paths, or general spill.
pub fn xa_cg_defun_call_direct(hname: Val, flbl: Val, argc: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (argc == 0) {
        xa_cg_defun_call0(hname, flbl, intail, ctx, mod_)
    } else {
        let isself = ((intail == true) && ((hname == xa_fnctx_xfcfn(ctx)) && (xa_fnctx_xfcbodylbl(ctx).len() > 0)));
        if al_truthy(isself) {
            xa_cg_self_tco_smart(args, ctx, mod_)
        } else if (al_truthy(xa_cmod_o2_p(mod_)) &&
            xa_fnctx_xfcleaf(ctx).is_none() &&
            xa_cmod_xcmprof(mod_).is_none() &&
            xa_cmod_sandbox_p(mod_).is_none() &&
            xa_trace_active_p(mod_).is_none() &&
            al_truthy(xa_o2_fn_f64abi_p(hname, mod_)) &&
            al_truthy(xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(hname, mod_), args, ctx, mod_, 0))) {
            xa_cg_f64abi_call_emit(flbl, xa_typ_fn_params(hname, mod_), args, 0, 0, intail, true, ctx, mod_)
        } else {
            let tflbl = xa_call_u_lbl(hname, flbl, argc, args, ctx, mod_);
            let tail_mode = xa_cg_call_tail_mode(hname, intail, ctx, mod_);
            if (argc == 1) {
                xa_cg_defun_call1(tflbl, head(args), tail_mode, ctx, mod_)
            } else if (argc <= 6) {
                let nonidx = xa_cg_find_nonatom_idx(args, 0, None, ctx);
                if ((!(nonidx == -1)) &&
                    ((argc < 6) || (xa_cg_atom_reads_reg_p(nth(5, args), 8, ctx)).is_none()) &&
                    (nonidx.is_none() ||
                        (nonidx == 0) ||
                        ((nonidx <= 3) && al_truthy(xa_cg_leading_call_safe_p(args, 0, nonidx, ctx))))) {
                    xa_cg_defun_call_fast(tflbl, args, nonidx, tail_mode, ctx, mod_)
                } else {
                    let saved = xa_fnctx_xfcslot(ctx);
                    let sp = xa_ctx_alloc_slots(argc, ctx);
                    let base = head(sp);
                    let ctx1 = tail(sp);
                    let ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod_);
                    let ctx2 = xa_ctx_restore_car(saved, ev);
                    let __th_1 = ev;
                    let __th_2 = tail(__th_1);
                    let __th_3 = xa_cg_setup_extra_args_from(base, argc, __th_2);
                    let __th_4 = xa_cg_load_call_regs_from(base, argc, 0, __th_3);
                    xa_cg_defun_finish(tflbl, tail_mode, ctx2, __th_4)
                }
            } else {
                let saved = xa_fnctx_xfcslot(ctx);
                let sp = xa_ctx_alloc_slots(argc, ctx);
                let base = head(sp);
                let ctx1 = tail(sp);
                let ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod_);
                let ctx2 = xa_ctx_restore_car(saved, ev);
                let __th_1 = ev;
                let __th_2 = tail(__th_1);
                let __th_3 = xa_cg_setup_extra_args_from(base, argc, __th_2);
                let __th_4 = xa_cg_load_call_regs_from(base, argc, 0, __th_3);
                xa_cg_defun_finish(tflbl, tail_mode, ctx2, __th_4)
            }
        }
    }
}

/// Compile a 0-argument direct user function call as a self-TCO loop jump or standard call/tail-jump.
pub fn xa_cg_defun_call0(hname: Val, flbl: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isself = ((intail == true) && ((hname == xa_fnctx_xfcfn(ctx)) && (xa_fnctx_xfcbodylbl(ctx).len() > 0)));
    if al_truthy(isself) {
        cons(ctx, xa_emit(mod_, jmp(xa_fnctx_xfcbodylbl(ctx))))
    } else {
        xa_cg_defun_finish(flbl, xa_cg_call_tail_mode(hname, intail, ctx, mod_), ctx, mod_)
    }
}

/// Tear down the current stack frame (restoring `r15`, `r14`, `rbx`, `rbp`) and emit a tail `jmp` to the callee.
pub fn xa_emit_tail_jmp_to(flbl: Val, mod_: Val) -> Val {
    xa_emit(
        mod_,
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5),
        jmp(flbl)
    )
}

/// Compile a higher-order closure call, lowering unshadowed known-fn tail calls directly and using `rt_tail_guard` for O(1) tail calls.
pub fn xa_cg_indirect_call(fnexpr: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if ((intail == true) &&
        symbolp(fnexpr) &&
        (!fnexpr.is_none()) &&
        (!(al_eq(fnexpr, true))) &&
        al_truthy({
            let fnm = fnexpr.to_string();
            if (!al_truthy(xa_bi_alias_p(fnm))) {
                if (xa_lex_lookup(fnm, xa_fnctx_xfcenv(ctx))).is_none() {
                    {
                        let frec = xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod_));
                        ((!frec.is_none()) && (xa_list_len(args) == nth(1, frec)))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        })) {
        let fnm = fnexpr.to_string();
        xa_cg_defun_call(fnm, xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod_)), args, intail, ctx, mod_)
    } else {
        let argc = xa_list_len(args);
        let saved = xa_fnctx_xfcslot(ctx);
        let tot = (argc + 1);
        let sp = xa_ctx_alloc_slots(tot, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let fnslot = (base + argc);
        let arg0sl = (fnslot - 1);
        let rfn = xa_cg_expr(fnexpr, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rfn);
        let m1 = xa_emit(tail(rfn), mov_mr(5, xa_slot_off(fnslot), 0));
        let ev = xa_cg_eval_args_rev_slots(args, arg0sl, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, ev);
        let m2 = tail(ev);
        let m3 = xa_emit(m2, mov_rm(7, 5, xa_slot_off(fnslot)));
        let m4 = xa_emit(m3, mov_ri(6, argc));
        let aoff = xa_slot_off(arg0sl);
        let m5 = xa_emit(m4, lea_rm(2, 5, aoff));
        if (intail == true) {
            let tg = xa_cg_tail_guard_code(xa_cmod_retguard(m5), xa_cg_scalar_return_p(ctx3, m5));
            if ((!(al_eq(tg, sym("unsupported")))) && (argc <= 1030) && xa_fnctx_xfcleaf(ctx3).is_none()) {
                xa_cg_indirect_tail(argc, fnslot, tg, ctx3, m5)
            } else {
                let m6 = xa_emit(m5, call("rt_call_clo"));
                cons(ctx3, xa_finish_tail(true, ctx3, m6))
            }
        } else {
            cons(ctx3, xa_emit(m5, xa_clear_mv_if2(intail), call("rt_call_clo")))
        }
    }
}

/// Emit tail-call dispatch for indirect calls: jump directly (or via `rt_tail_guard`) on tag-4 exact-arity match, else call `rt_call_clo`.
pub fn xa_cg_indirect_tail(argc: Val, fnslot: Val, tg: Val, ctx: Val, mod_: Val) -> Val {
    let lp = xa_cmod_label(".Lit_v_", mod_);
    let lvar = head(lp);
    let m1 = {
        let __th_1 = lp;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cmod_emit(vec![1, 0, 7], __th_2);
        let __th_4 = xa_cmod_emit(vec![31, 0, 7], __th_3);
        let __th_5 = xa_cmod_emit(vec![10, 0, 4], __th_4);
        let __th_6 = xa_cmod_emit(vec![5, "ne", lvar], __th_5);
        let __th_7 = xa_cmod_emit(vec![2, 0, 7, 12], __th_6);
        let __th_8 = xa_cmod_emit(vec![10, 0, argc], __th_7);
        let __th_9 = xa_cmod_emit(vec![5, "ne", lvar], __th_8);
        let __th_10 = xa_emit_prof_exit_in(ctx, __th_9);
        let __th_11 = xa_cmod_emit(vec![1, 10, 7], __th_10);
        let __th_12 = xa_cg_ind_tail_extra(argc, fnslot, __th_11);
        let __th_13 = xa_cg_ind_tail_regs(argc, fnslot, 0, __th_12);
        let __th_14 = xa_cmod_emit(vec![2, 11, 10, 4], __th_13);
        let __th_15 = xa_cmod_emit(vec![2, 15, 5, -32], __th_14);
        let __th_16 = xa_cmod_emit(vec![2, 14, 5, -24], __th_15);
        let __th_17 = xa_cmod_emit(vec![2, 3, 5, -16], __th_16);
        let __th_18 = xa_cmod_emit(vec![1, 4, 5], __th_17);
        xa_cmod_emit(vec![19, 5], __th_18)
    };
    let m2 = if tg.is_none() {
        xa_cmod_emit(vec![60, 11], m1)
    } else {
        {
            let __th_1 = m1;
            let __th_2 = xa_cmod_emit(vec![4, 0, tg], __th_1);
            xa_cmod_emit(vec![7, "rt_tail_guard"], __th_2)
        }
    };
    let __th_1 = m2;
    let __th_2 = xa_cmod_emit(vec![0, lvar], __th_1);
    let __th_3 = xa_cmod_emit(vec![9, "rt_call_clo"], __th_2);
    let __th_4 = xa_finish_tail(true, ctx, __th_3);
    cons(ctx, __th_4)
}

/// Stage arguments beyond index 5 into `gs:[512+]` for an indirect fixed-arity tail jump.
pub fn xa_cg_ind_tail_extra(argc: Val, fnslot: Val, mod_: Val) -> Val {
    if (argc <= 6) {
        mod_
    } else {
        let xcnt = (argc - 6);
        if (xcnt > 1024) {
            panic!("{}", "Too many call arguments (max 1030)");
        } else {
            xa_emit(
                mod_,
                mov_rgs(11, 0),
                xa_cg_ind_tail_xloop(argc, fnslot, 6),
                mov_ri(0, xcnt),
                mov_gsr(200, 0)
            )
        }
    }
}

/// Copy extra indirect-tail arguments from reverse-order frame slots into the thread-local extra-arg buffer.
pub fn xa_cg_ind_tail_xloop(argc: Val, fnslot: Val, idx: Val, mod_: Val) -> Val {
    if (idx >= argc) {
        mod_
    } else {
        let sl = ((fnslot - 1) - idx);
        let xidx = (idx - 6);
        let x8 = (xidx * 8);
        let xoff = (512 + x8);
        xa_emit(
            mod_,
            mov_rm(0, 5, xa_slot_off(sl)),
            mov_mr(11, xoff, 0),
            xa_cg_ind_tail_xloop(argc, fnslot, (idx + 1))
        )
    }
}

/// Load the first up to 6 indirect-tail arguments from reverse-order frame slots into System V argument registers.
pub fn xa_cg_ind_tail_regs(argc: Val, fnslot: Val, idx: Val, mod_: Val) -> Val {
    if ((idx >= argc) || (idx >= 6)) {
        mod_
    } else {
        let sl = ((fnslot - 1) - idx);
        let reg = xa_arg_reg(idx);
        let m1 = xa_emit(mod_, mov_rm(reg, 5, xa_slot_off(sl)));
        xa_cg_ind_tail_regs(argc, fnslot, (idx + 1), m1)
    }
}

/// Check whether a symbol is an unshadowed `t` or `nil` whose `equal` check reduces to pointer `eq`.
pub fn xa_eq_only_sym_lit_p(nm: Val, ctx: Val) -> Val {
    if ((!(nm == "t")) && (!(nm == "nil"))) {
        None
    } else {
        (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none()
    }
}

/// Check whether an expression is an immediate/symbol literal for which structural `equal` is equivalent to bitwise `eq`.
pub fn xa_eq_only_lit_p(expr: Val, ctx: Val) -> Val {
    if expr.is_none() {
        true
    } else if numberp(expr) {
        xa_fixnum_fits(expr)
    } else if symbolp(expr) {
        xa_eq_only_sym_lit_p(expr.to_string(), ctx)
    } else if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if (symbolp(hd) && (hd.to_string() == "quote")) {
            xa_eq_only_qval_p(nth(1, expr))
        } else {
            None
        }
    }
}

/// Check whether a quoted datum (nil, symbol, or fixnum) can be compared with bitwise `eq` instead of structural `equal`.
pub fn xa_eq_only_qval_p(qv: Val) -> Val {
    if qv.is_none() {
        true
    } else if symbolp(qv) {
        true
    } else if numberp(qv) {
        xa_fixnum_fits(qv)
    } else {
        None
    }
}

/// Extract a 32-bit immediate representation (`7` for nil or `n*8` for small fixnums) for `cmp reg, imm` equality tests.
pub fn xa_small_eq_imm(expr: Val, ctx: Val) -> Val {
    if expr.is_none() {
        cons(true, 7)
    } else if (symbolp(expr) &&
        (expr.to_string() == "nil") &&
        (xa_lex_lookup("nil", xa_fnctx_xfcenv(ctx))).is_none()) {
        cons(true, 7)
    } else if al_truthy(xa_small_fix_imm_p(expr)) {
        cons(true, (expr * 8))
    } else if (pairp(expr) && symbolp(head(expr)) && (head(expr).to_string() == "quote")) {
        xa_small_eq_qimm(nth(1, expr))
    } else {
        None
    }
}

/// Extract a 32-bit immediate encoding for a quoted `nil` or small fixnum.
pub fn xa_small_eq_qimm(qv: Val) -> Val {
    if qv.is_none() {
        cons(true, 7)
    } else if al_truthy(xa_small_fix_imm_p(qv)) {
        cons(true, (qv * 8))
    } else {
        None
    }
}

/// Iteratively compute `log2(n)` for a positive integer, returning `nil` if `n` is not a power of two <= 2^31.
pub fn xa_pow2_exp_loop(n: Val, k: Val) -> Val {
    if (n == 1) {
        k
    } else if (k >= 32) {
        None
    } else if (!(al_mod(n, 2) == 0)) {
        None
    } else {
        xa_pow2_exp_loop(al_div(n, 2), (k + 1))
    }
}

/// Return the integer exponent `k` when `n == 2^k` (`n >= 2`), enabling shift/mask lowering for multiply, divide, and mod.
pub fn xa_pow2_exp(n: Val) -> Val {
    if numberp(n).is_none() {
        None
    } else if (n < 2) {
        None
    } else {
        xa_pow2_exp_loop(n, 0)
    }
}

/// Invert an x86-64 condition code string (`e`<->`ne`, `l`<->`ge`, `g`<->`le`).
pub fn xa_inv_cc(cc: Val) -> Val {
    if (cc == "e") {
        "ne"
    } else if (cc == "ne") {
        "e"
    } else if (cc == "l") {
        "ge"
    } else if (cc == "ge") {
        "l"
    } else if (cc == "g") {
        "le"
    } else {
        "g"
    }
}

/// Select a condition code or its inverse according to whether the branch jumps on true or false.
pub fn xa_pick_cc(cc: Val, wanttrue: Val) -> Val {
    if al_truthy(wanttrue) {
        cc
    } else {
        xa_inv_cc(cc)
    }
}

/// Verify a builtin name is neither lexically bound nor shadowed by a top-level user function in the module.
pub fn xa_unshadowed_builtin_p(hname: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none().is_none() {
        None
    } else if al_truthy(xa_sb_has_p(hname, xa_cmod_xcmfuns(mod_))) {
        None
    } else {
        true
    }
}

/// Fused conditional-branch codegen jumping directly to `lbl` without materializing `t`/`nil` for predicates, `and`/`or`, and comparisons.
pub fn xa_cg_branch(expr: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if expr.is_none() {
        xa_cg_branch_const(None, wanttrue, lbl, ctx, mod_)
    } else if (numberp(expr) || stringp(expr)) {
        xa_cg_branch_const(true, wanttrue, lbl, ctx, mod_)
    } else if symbolp(expr) {
        xa_cg_branch_sym(expr.to_string(), wanttrue, lbl, ctx, mod_)
    } else if pairp(expr).is_none() {
        xa_cg_branch_const(None, wanttrue, lbl, ctx, mod_)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
        } else {
            let hname = hd.to_string();
            if (hname == "quote") {
                xa_cg_branch_const(nth(1, expr), wanttrue, lbl, ctx, mod_)
            } else if (hname == "and") {
                xa_cg_branch_and(args, wanttrue, lbl, ctx, mod_)
            } else if (hname == "or") {
                xa_cg_branch_or(args, wanttrue, lbl, ctx, mod_)
            } else if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                xa_cg_branch_user_or_fallback(expr, hname, args, wanttrue, lbl, ctx, mod_)
            } else {
                let argc = xa_list_len(args);
                if ((argc == 1) && (hname == "null")) {
                    xa_cg_branch_flip(head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "not")) {
                    xa_cg_branch_flip(head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "pairp")) {
                    xa_cg_branch_tagp(1, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "stringp")) {
                    xa_cg_branch_tagp(2, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "symbolp")) {
                    xa_cg_branch_tagp(3, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "functionp")) {
                    xa_cg_branch_tagp(4, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "numberp")) {
                    xa_cg_branch_nump_on(head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "vecp")) {
                    xa_cg_branch_tag5p(104, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "mapp")) {
                    xa_cg_branch_tag5p(168, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "pidp")) {
                    xa_cg_branch_tag5p(72, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "slicep")) {
                    xa_cg_branch_tag5p(200, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "f64p")) {
                    xa_cg_branch_tag5p(216, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "i64-vecp")) {
                    xa_cg_branch_tag5p(136, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "f32-vecp")) {
                    xa_cg_branch_tag5p(88, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && (hname == "i32-vecp")) {
                    xa_cg_branch_tag5p(184, head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 1) && ((hname == "u8-vecp") || (hname == "f64-vecp"))) {
                    xa_cg_branch_tag5p((if (hname == "f64-vecp") { 56 } else { 248 }), head(args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "eq")) {
                    xa_cg_branch_eq(head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "equal")) {
                    xa_cg_branch_equal(head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "<")) {
                    if al_truthy(xa_all_f64_p(args, ctx, mod_)) {
                        xa_cg_branch_f64_cmp(expr, "f64<", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    } else {
                        xa_cg_branch_cmp("l", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    }
                } else if ((argc == 2) && (hname == ">")) {
                    if al_truthy(xa_all_f64_p(args, ctx, mod_)) {
                        xa_cg_branch_f64_cmp(expr, "f64>", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    } else {
                        xa_cg_branch_cmp("g", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    }
                } else if ((argc == 2) && (hname == "<=")) {
                    xa_cg_branch_cmp("le", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == ">=")) {
                    xa_cg_branch_cmp("ge", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "=")) {
                    if al_truthy(xa_all_f64_p(args, ctx, mod_)) {
                        xa_cg_branch_f64_cmp(expr, "f64=", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    } else {
                        xa_cg_branch_cmp("e", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                    }
                } else if ((argc == 2) && (hname == "fx<")) {
                    xa_cg_branch_fx_cmp("l", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx>")) {
                    xa_cg_branch_fx_cmp("g", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx<=")) {
                    xa_cg_branch_fx_cmp("le", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx>=")) {
                    xa_cg_branch_fx_cmp("ge", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && (hname == "fx=")) {
                    xa_cg_branch_fx_cmp("e", head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else if ((argc == 2) && ((hname == "f64<") || (hname == "f64>") || (hname == "f64="))) {
                    xa_cg_branch_f64_cmp(expr, hname, head(args), nth(1, args), wanttrue, lbl, ctx, mod_)
                } else {
                    xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
                }
            }
        }
    }
}

/// Emit unboxed `ucomisd` floating-point comparison branches (preserving NaN semantics) when both operands unbox to XMM.
pub fn xa_cg_branch_f64_cmp(expr: Val, hname: Val, e1: Val, e2: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_f64_unboxable_p(e1, ctx, mod_, 0)) &&
        al_truthy(xa_f64_unboxable_p(e2, ctx, mod_, 1))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(e1, 0, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let r2 = xa_cg_f64_unboxed(e2, 1, ctx1, tail(r1));
        let ctx2 = xa_ctx_restore_car(saved, r2);
        let m0 = tail(r2);
        if (hname == "f64<") {
            let m1 = xa_emit(m0, ucomisd_xx(1, 0));
            let cc = (if al_truthy(wanttrue) { "a" } else { "be" });
            cons(ctx2, xa_emit(m1, jcc(cc, lbl)))
        } else if (hname == "f64>") {
            let m1 = xa_emit(m0, ucomisd_xx(0, 1));
            let cc = (if al_truthy(wanttrue) { "a" } else { "be" });
            cons(ctx2, xa_emit(m1, jcc(cc, lbl)))
        } else {
            let m1 = xa_emit(m0, ucomisd_xx(0, 1));
            if al_truthy(wanttrue) {
                let lp = xa_cmod_label(".Lfe", m1);
                let lskip = head(lp);
                cons(ctx2, xa_emit(xa_emit(tail(lp), jcc("b", lskip)), jcc("e", lbl), label(lskip)))
            } else {
                let m2 = xa_emit(m1, jcc("b", lbl));
                cons(ctx2, xa_emit(m2, jcc("ne", lbl)))
            }
        }
    } else {
        xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
    }
}

/// Attempt to inline a small user predicate directly into branch context before falling back to value-then-test.
pub fn xa_cg_branch_user_or_fallback(expr: Val, hname: Val, args: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none().is_none() {
        xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
    } else {
        let maxd = (if al_truthy(xa_cmod_o2_p(mod_)) { 4 } else { 2 });
        let caninl = (
            xa_cmod_xcmprof(mod_).is_none() &&
            (
                xa_fnctx_xfcleaf(ctx).is_none() &&
                ((xa_fnctx_xfcinlinedepth(ctx) < maxd) && (!(hname == xa_fnctx_xfcfn(ctx))))
            )
        );
        if caninl.is_none() {
            xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
        } else {
            let ihit = xa_sb_get(hname, xa_cmod_xcminline(mod_));
            if ihit.is_none() {
                xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
            } else {
                let irec = tail(ihit);
                if ((head(irec) == xa_list_len(args)) &&
                    al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(hname, mod_), args, ctx, mod_)) &&
                    (xa_fn_needs_ret_guard_p(hname, mod_)).is_none()) {
                    xa_cg_inline_call_branch(hname, irec, args, wanttrue, lbl, ctx, mod_)
                } else {
                    xa_cg_branch_fallback(expr, wanttrue, lbl, ctx, mod_)
                }
            }
        }
    }
}

/// Compile `(not x)` / `(null x)` in branch context by inverting `wanttrue` without emitting extra instructions.
pub fn xa_cg_branch_flip(arg: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let inv = wanttrue.is_none();
    xa_cg_branch(arg, inv, lbl, ctx, mod_)
}

/// Constant-fold a known truthy/falsy branch condition into either an unconditional `jmp` or a no-op fallthrough.
pub fn xa_cg_branch_const(val: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let truthy = val.is_none().is_none();
    if (truthy == wanttrue).is_none() {
        cons(ctx, mod_)
    } else {
        cons(ctx, xa_emit(mod_, jmp(lbl)))
    }
}

/// Fold unshadowed `t`/`nil` symbols in branch context and delegate bound variables to the general branch test.
pub fn xa_cg_branch_sym(vname: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let loc = xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx));
    if (loc.is_none() && (vname == "t")) {
        xa_cg_branch_const(true, wanttrue, lbl, ctx, mod_)
    } else if (loc.is_none() && (vname == "nil")) {
        xa_cg_branch_const(None, wanttrue, lbl, ctx, mod_)
    } else {
        xa_cg_branch_fallback(string_to_symbol(vname), wanttrue, lbl, ctx, mod_)
    }
}

/// General fallback for branch context: evaluate the expression into rax, compare against `nil` (7), and emit `jcc`.
pub fn xa_cg_branch_fallback(expr: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rr);
    let m1 = xa_emit(tail(rr), cmp_ri(0, 7));
    let cc = xa_pick_cc("ne", wanttrue);
    let m2 = xa_emit(m1, jcc(cc, lbl));
    cons(ctx1, m2)
}

/// Short-circuit `(and ...)` directly in branch context while propagating narrowed facts across conjuncts.
pub fn xa_cg_branch_and(args: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        xa_cg_branch_const(true, wanttrue, lbl, ctx, mod_)
    } else if tail(args).is_none() {
        xa_cg_branch(head(args), wanttrue, lbl, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        if wanttrue.is_none() {
            let r1 = xa_cg_branch_and_false_loop(args, lbl, ctx, mod_);
            cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        } else {
            let lp = xa_cmod_label(".Ls", mod_);
            let lskip = head(lp);
            let r1 = xa_cg_branch_and_true_loop(args, lbl, lskip, ctx, tail(lp));
            let m2 = xa_emit(tail(r1), label(lskip));
            cons(xa_ctx_with_fix(head(r1), savedfix), m2)
        }
    }
}

/// Emit jump-on-false short-circuit tests for `(and ...)`, narrowing each subsequent conjunct on the fallthrough path.
pub fn xa_cg_branch_and_false_loop(args: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_branch(head(args), None, lbl, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_branch_and_false_loop(tail(args), lbl, ctx1, tail(r1))
    }
}

/// Emit jump-on-true short-circuit tests for `(and ...)`, bailing to a local skip label on any false conjunct.
pub fn xa_cg_branch_and_true_loop(args: Val, lbl: Val, lskip: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_branch(head(args), true, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_branch(head(args), None, lskip, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_branch_and_true_loop(tail(args), lbl, lskip, ctx1, tail(r1))
    }
}

/// Short-circuit `(or ...)` directly in branch context while propagating false-branch facts across disjuncts.
pub fn xa_cg_branch_or(args: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        xa_cg_branch_const(None, wanttrue, lbl, ctx, mod_)
    } else if tail(args).is_none() {
        xa_cg_branch(head(args), wanttrue, lbl, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        if al_truthy(wanttrue) {
            let r1 = xa_cg_branch_or_true_loop(args, lbl, ctx, mod_);
            cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        } else {
            let lp = xa_cmod_label(".Ls", mod_);
            let lskip = head(lp);
            let r1 = xa_cg_branch_or_false_loop(args, lbl, lskip, ctx, tail(lp));
            let m2 = xa_emit(tail(r1), label(lskip));
            cons(xa_ctx_with_fix(head(r1), savedfix), m2)
        }
    }
}

/// Emit jump-on-true short-circuit tests for `(or ...)`, narrowing falsy facts for each remaining disjunct.
pub fn xa_cg_branch_or_true_loop(args: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_branch(head(args), true, lbl, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_branch_or_true_loop(tail(args), lbl, ctx1, tail(r1))
    }
}

/// Emit jump-on-false short-circuit tests for `(or ...)`, bailing to a local skip label on any true disjunct.
pub fn xa_cg_branch_or_false_loop(args: Val, lbl: Val, lskip: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_branch(head(args), None, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_branch(head(args), true, lskip, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_branch_or_false_loop(tail(args), lbl, lskip, ctx1, tail(r1))
    }
}

/// Emit a 3-bit low-tag branch check (with static folding when the operand's type is already known).
pub fn xa_cg_branch_tagp(tag: Val, arg: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_tagp_fold(tag, arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_branch_const((fold == 1), wanttrue, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), lea_rm(1, 0, (0 - tag)));
        let m2 = xa_emit(m1, test_ri(1, 7));
        let cc = xa_pick_cc("e", wanttrue);
        let m3 = xa_emit(m2, jcc(cc, lbl));
        cons(ctx1, m3)
    }
}

/// Emit a branch check for `numberp` (fixnum low tag 0 or bignum low tag 6), folding statically when type is known.
pub fn xa_cg_branch_nump_on(arg: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_nump_fold(arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_branch_const((fold == 1), wanttrue, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m0 = tail(r1);
        if al_truthy(wanttrue) {
            xa_cg_branch_nump_true_to(lbl, ctx1, m0)
        } else {
            let lp = xa_cmod_label(".Ln", m0);
            let lok = head(lp);
            cons(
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
        }
    }
}

/// Emit the jump-on-true sequence for `numberp` testing both fixnum (tag 0) and bignum (tag 6).
pub fn xa_cg_branch_nump_true_to(lbl: Val, ctx: Val, mod_: Val) -> Val {
    cons(
        ctx,
        xa_emit(mod_, test_ri(0, 7), jcc("e", lbl), lea_rm(1, 0, -6), test_ri(1, 7), jcc("e", lbl))
    )
}

/// Emit a fused `(eq a b)` conditional branch using immediate, register-direct, or single-load compares before falling back to `pair-args`.
pub fn xa_cg_branch_eq(e1: Val, e2: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let imm2 = xa_small_eq_imm(e2, ctx);
    if imm2.is_none().is_none() {
        xa_cg_branch_eq_imm(e1, tail(imm2), wanttrue, lbl, ctx, mod_)
    } else {
        let imm1 = xa_small_eq_imm(e1, ctx);
        if imm1.is_none().is_none() {
            xa_cg_branch_eq_imm(e2, tail(imm1), wanttrue, lbl, ctx, mod_)
        } else {
            let r1 = xa_cg_reg_atom(e1, ctx);
            let r2 = xa_cg_reg_atom(e2, ctx);
            let cc = xa_pick_cc("e", wanttrue);
            if ((!r1.is_none()) && (!r2.is_none())) {
                cons(ctx, xa_emit(mod_, cmp_rr(r1, r2), jcc(cc, lbl)))
            } else if (!r2.is_none()) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res1 = xa_cg_expr(e1, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res1);
                cons(ctx1, xa_emit(tail(res1), cmp_rr(0, r2), jcc(cc, lbl)))
            } else if ((!r1.is_none()) && al_truthy(xa_cg_callee_saved_p(r1))) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res2 = xa_cg_expr(e2, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res2);
                cons(ctx1, xa_emit(tail(res2), cmp_rr(0, r1), jcc(cc, lbl)))
            } else if al_truthy(xa_atom_in_p(e2, ctx)) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res1 = xa_cg_expr(e1, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res1);
                let m1 = xa_emit_atom_into(e2, 1, ctx1, tail(res1));
                cons(ctx1, xa_emit(m1, cmp_rr(0, 1), jcc(cc, lbl)))
            } else {
                let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
                let m1 = xa_emit(tail(pr), cmp_rr(7, 6));
                let m2 = xa_emit(m1, jcc(cc, lbl));
                cons(head(pr), m2)
            }
        }
    }
}

/// Emit a fused immediate equality branch (`cmp rax, imm` + `jcc`).
pub fn xa_cg_branch_eq_imm(expr: Val, imm: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m1 = xa_emit(tail(r1), cmp_ri(0, imm));
    let cc = xa_pick_cc("e", wanttrue);
    let m2 = xa_emit(m1, jcc(cc, lbl));
    cons(ctx1, m2)
}

/// Emit a fused `(equal a b)` branch, specializing for `eq`-only literals, empty/1-char/constant strings, or `rt_equal_bool`.
pub fn xa_cg_branch_equal(e1: Val, e2: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_eq_only_lit_p(e2, ctx)) || al_truthy(xa_eq_only_lit_p(e1, ctx))) {
        xa_cg_branch_eq(e1, e2, wanttrue, lbl, ctx, mod_)
    } else if (stringp(e2) && (e2.len() == 1)) {
        xa_cg_branch_eq_ch1(e1, char_code(e2), wanttrue, lbl, ctx, mod_)
    } else if (stringp(e1) && (e1.len() == 1)) {
        xa_cg_branch_eq_ch1(e2, char_code(e1), wanttrue, lbl, ctx, mod_)
    } else if (stringp(e2) && (e2.len() == 0)) {
        xa_cg_branch_eq_str0(e1, wanttrue, lbl, ctx, mod_)
    } else if (stringp(e1) && (e1.len() == 0)) {
        xa_cg_branch_eq_str0(e2, wanttrue, lbl, ctx, mod_)
    } else if stringp(e2) {
        xa_cg_branch_eq_cstr(e1, e2, wanttrue, lbl, ctx, mod_)
    } else if stringp(e1) {
        xa_cg_branch_eq_cstr(e2, e1, wanttrue, lbl, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        cons(
            head(pr),
            xa_emit(tail(pr), call("rt_equal_bool"), cmp_ri(0, 0), jcc(xa_pick_cc("ne", wanttrue), lbl))
        )
    }
}

/// Emit an inline empty-string equality branch checking string low tag (2) and zero byte length without calling `rt_equal_bool`.
pub fn xa_cg_branch_eq_str0(expr: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = tail(r1);
    if wanttrue.is_none() {
        xa_cg_branch_eq_str0_false_to(lbl, ctx1, m0)
    } else {
        let lp = xa_cmod_label(".Lf", m0);
        let lfail = head(lp);
        cons(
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
    }
}

/// Emit the jump-on-false sequence for empty-string equality (jump if non-string tag or non-zero byte length).
pub fn xa_cg_branch_eq_str0_false_to(lbl: Val, ctx: Val, mod_: Val) -> Val {
    cons(
        ctx,
        xa_emit(
            mod_,
            lea_rm(1, 0, -2),
            test_ri(1, 7),
            jcc("ne", lbl),
            mov_rm(1, 0, 6),
            cmp_ri(1, 0),
            jcc("ne", lbl)
        )
    )
}

/// Emit a fast-reject constant-string equality branch checking pointer eq, string tag, length, and first byte before `rt_equal_bool`.
pub fn xa_cg_branch_eq_cstr(expr: Val, lit: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = xa_cg_str_into(lit, 6, tail(r1));
    let slen = lit.len();
    let c0 = char_code(string_ref(lit, 0));
    if al_truthy(wanttrue) {
        xa_cg_branch_eq_cstr_true_with(slen, c0, lbl, ctx1, m0)
    } else {
        let lp = xa_cmod_label(".Lk", m0);
        let lok = head(lp);
        cons(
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
    }
}

/// Emit the jump-on-true path of a constant-string equality branch using pointer, length, and first-byte prefilters.
pub fn xa_cg_branch_eq_cstr_true_with(slen: Val, c0: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let lp = xa_cmod_label(".Lf", mod_);
    let lfail = head(lp);
    cons(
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
}

/// Emit a completely inline equality branch against a 1-byte string literal (checking string tag, len == 1, and byte 0).
pub fn xa_cg_branch_eq_ch1(expr: Val, chcode: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = tail(r1);
    if wanttrue.is_none() {
        xa_cg_branch_eq_ch1_false_against(chcode, lbl, ctx1, m0)
    } else {
        let lp = xa_cmod_label(".Lf", m0);
        let lfail = head(lp);
        cons(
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
    }
}

/// Emit the jump-on-false path for 1-byte string equality without calling `rt_equal_bool`.
pub fn xa_cg_branch_eq_ch1_false_against(chcode: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    cons(
        ctx,
        xa_emit(
            mod_,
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
}

/// <= and >= never accept a pair of boxed f64 (typed f64 <= / >= is an error), so they use rt_cmp_i; < > = use rt_cmp.
pub fn xa_cmp_callee(cc: Val) -> Val {
    if ((cc == "le") || (cc == "ge")) {
        "rt_cmp_i"
    } else {
        "rt_cmp"
    }
}

/// Emit a fused numeric comparison branch with inline fixnum fast path and cold-path `rt_cmp`/`rt_cmp_i` fallback (handling NaN).
pub fn xa_cg_branch_cmp(cc: Val, e1: Val, e2: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let jccuse = xa_pick_cc(cc, wanttrue);
    if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_branch_cmp_imm(jccuse, e1, e2, lbl, ctx, mod_)
    } else if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_branch_cmp_fast(jccuse, e1, e2, lbl, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        let ctx1 = head(pr);
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Lp", tail(lp1));
        let lpass = head(lp2);
        let lp3 = xa_cmod_label(".Ln", tail(lp2));
        let lnan = head(lp3);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp3), mov_rr(0, 7)),
                or_rr(0, 6),
                test_ri(0, 7),
                jcc("ne", lslow),
                cmp_rr(7, 6),
                jcc(jccuse, lbl),
                label(lpass),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![9, xa_cmp_callee(cc)]),
                xa_cmod_emit_cold(vec![10, 0, 2]),
                xa_cmod_emit_cold(vec![5, "e", lnan]),
                xa_cmod_emit_cold(vec![10, 0, 0]),
                xa_cmod_emit_cold(vec![5, jccuse, lbl]),
                xa_cmod_emit_cold(vec![7, lpass]),
                xa_cmod_emit_cold(vec![0, lnan]),
                xa_cmod_emit_cold(vec![7, (if al_truthy(wanttrue) { lpass } else { lbl })])
            )
        )
    }
}

/// Fast path for fused comparison branches when both operands are statically proven fixnums.
pub fn xa_cg_branch_cmp_fast(jccuse: Val, e1: Val, e2: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let r1 = xa_cg_reg_atom(e1, ctx);
    let r2 = xa_cg_reg_atom(e2, ctx);
    if (r1.is_none().is_none() && r2.is_none().is_none()) {
        cons(ctx, xa_emit(mod_, cmp_rr(r1, r2), jcc(jccuse, lbl)))
    } else if (r2.is_none().is_none() &&
        (al_truthy(xa_atom_in_p(e1, ctx)) || al_truthy(xa_cg_callee_saved_p(r2)))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let ev = if al_truthy(xa_atom_in_p(e1, ctx)) {
            cons(ctx, xa_emit_atom_into(e1, 0, ctx, mod_))
        } else {
            {
                let rr = xa_cg_expr(e1, None, ctx, mod_);
                cons(xa_ctx_restore_car(saved, rr), tail(rr))
            }
        };
        cons(head(ev), xa_emit(tail(ev), cmp_rr(0, r2), jcc(jccuse, lbl)))
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        cons(head(pr), xa_emit(xa_emit(tail(pr), cmp_rr(7, 6)), jcc(jccuse, lbl)))
    }
}

/// Emit a fused comparison branch against a small fixnum immediate with a cold `rt_cmp` slow path for non-fixnums.
pub fn xa_cg_branch_cmp_imm(jccuse: Val, e1: Val, k: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_branch_cmp_imm_fast(jccuse, e1, k, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Lp", tail(lp1));
        let lpass = head(lp2);
        let k8 = (k * 8);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), test_ri(0, 7)),
                jcc("ne", lslow),
                cmp_ri(0, k8),
                jcc(jccuse, lbl),
                label(lpass),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![1, 7, 0]),
                xa_cmod_emit_cold(vec![4, 6, k8]),
                xa_cmod_emit_cold(vec![9, "rt_cmp"]),
                xa_cmod_emit_cold(vec![10, 0, 0]),
                xa_cmod_emit_cold(vec![5, jccuse, lbl]),
                xa_cmod_emit_cold(vec![7, lpass])
            )
        )
    }
}

/// Fast path for immediate comparison branches when the operand is statically proven to be a fixnum.
pub fn xa_cg_branch_cmp_imm_fast(jccuse: Val, e1: Val, k: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let k8 = (k * 8);
    cons(ctx1, xa_emit(xa_emit(tail(r1), cmp_ri(0, k8)), jcc(jccuse, lbl)))
}

/// Left-fold an n-ary `f64` arithmetic call into nested binary calls so unboxed XMM codegen can compile it.
pub fn xa_f64_left_fold(fsym: Val, acc: Val, rem: Val) -> Val {
    if rem.is_none() {
        acc
    } else {
        xa_f64_left_fold(fsym, vec![fsym, acc, head(rem)], tail(rem))
    }
}

/// Compile an n-ary all-`f64` `+`, `*`, or `-` call by left-folding it into binary `f64` builtin expressions.
pub fn xa_cg_f64_arith_fold(fop: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let folded = xa_f64_left_fold(string_to_symbol(fop), head(args), tail(args));
    xa_cg_f64_builtin(fop, xa_builtin_info(fop), tail(folded), 2, intail, ctx, mod_)
}

/// Specialize polymorphic `(len x)` by static operand type into inline string/vec/typed-vec/map/slice length loads or runtime calls.
pub fn xa_cg_poly_len(a0: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ty = xa_expr_type(a0, ctx, mod_);
    if (ty == "str") {
        xa_cg_inline_strlen_on(a0, intail, ctx, mod_)
    } else if ((ty == "vec") ||
        al_truthy(xa_adt_type_p(ty, mod_)) ||
        (stringp(ty) && numberp(xa_typ_struct_nf(ty, mod_)))) {
        xa_cg_inline_veclen_on(a0, intail, ctx, mod_)
    } else if (ty == "i64-vec") {
        xa_cg_inline_i64veclen_on(a0, intail, ctx, mod_)
    } else if (ty == "f32-vec") {
        xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", a0, intail, ctx, mod_)
    } else if (ty == "i32-vec") {
        xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", a0, intail, ctx, mod_)
    } else if (ty == "u8-vec") {
        xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", a0, intail, ctx, mod_)
    } else if (ty == "map") {
        xa_cg_inline_tag5len(168, "rt_b_map_len", a0, intail, ctx, mod_)
    } else if (ty == "slice") {
        xa_cg_inline_tag5len_off(200, 19, "rt_b_slice_len", a0, intail, ctx, mod_)
    } else if (ty == "f64-vec") {
        xa_cg_fixed1("rt_b_f64_vec_len", args, intail, ctx, mod_)
    } else if ((ty == "pair") || (ty == "list")) {
        xa_cg_fixed1("rt_b_length", args, intail, ctx, mod_)
    } else {
        xa_cg_fixed1("rt_b_len", args, intail, ctx, mod_)
    }
}

/// Specialize polymorphic `(at c i)` by static container type into inline byte, vector, typed-vec, slice, `f64-vec`, or `nth` indexing.
pub fn xa_cg_poly_at(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let c = head(args);
    let i = nth(1, args);
    let ty = xa_expr_type(c, ctx, mod_);
    if (ty == "str") {
        xa_cg_inline_cca_over(args, intail, ctx, mod_)
    } else if ((ty == "vec") ||
        al_truthy(xa_adt_type_p(ty, mod_)) ||
        (stringp(ty) && numberp(xa_typ_struct_nf(ty, mod_)))) {
        xa_cg_inline_vecref_over(args, intail, ctx, mod_)
    } else if (ty == "i64-vec") {
        xa_cg_inline_i64vecref_over(args, intail, ctx, mod_)
    } else if (ty == "f32-vec") {
        xa_cg_fixed2("rt_b_f32_vec_ref", args, intail, ctx, mod_)
    } else if (ty == "i32-vec") {
        xa_cg_inline_pvecref_over("i32-vec", 184, true, "rt_b_i32_vec_ref", args, intail, ctx, mod_)
    } else if (ty == "u8-vec") {
        xa_cg_inline_pvecref_over("u8-vec", 248, None, "rt_b_u8_vec_ref", args, intail, ctx, mod_)
    } else if (ty == "slice") {
        xa_cg_inline_sliceref_over(args, intail, ctx, mod_)
    } else if (ty == "f64-vec") {
        xa_cg_f64_builtin("f64-vec-ref", xa_builtin_info("f64-vec-ref"), args, 2, intail, ctx, mod_)
    } else if ((ty == "pair") || (ty == "list")) {
        xa_cg_try_inline_nth_over(vec![i, c], intail, ctx, mod_)
    } else {
        xa_cg_fixed2("rt_b_at", args, intail, ctx, mod_)
    }
}

/// Specialize polymorphic `(put c k v)` to FBIP in-place updates when uniquely owned, or to type-specific map/vector update helpers.
pub fn xa_cg_poly_put(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let flbl = xa_cg_fbip_put_lbl(xa_cg_unique_expr_base(head(args), ctx, mod_));
    if (!flbl.is_none()) {
        xa_cg_fixed3(flbl, args, intail, ctx, mod_)
    } else {
        let ty = xa_expr_type(head(args), ctx, mod_);
        if (ty == "map") {
            xa_cg_fixed3("rt_b_map_put", args, intail, ctx, mod_)
        } else if (ty == "i64-vec") {
            xa_cg_fixed3("rt_b_i64_vec_set", args, intail, ctx, mod_)
        } else if (ty == "f64-vec") {
            xa_cg_fixed3("rt_b_f64_vec_set", args, intail, ctx, mod_)
        } else if (ty == "f32-vec") {
            xa_cg_fixed3("rt_b_f32_vec_set", args, intail, ctx, mod_)
        } else if (ty == "i32-vec") {
            xa_cg_fixed3("rt_b_i32_vec_set", args, intail, ctx, mod_)
        } else if (ty == "u8-vec") {
            xa_cg_fixed3("rt_b_u8_vec_set", args, intail, ctx, mod_)
        } else if ((ty == "vec") ||
            al_truthy(xa_adt_type_p(ty, mod_)) ||
            (stringp(ty) && numberp(xa_typ_struct_nf(ty, mod_)))) {
            xa_cg_fixed3("rt_b_vec_set", args, intail, ctx, mod_)
        } else {
            xa_cg_fixed3("rt_b_put", args, intail, ctx, mod_)
        }
    }
}

/// Specialize polymorphic `(str x)` by static type (no-op for strings, direct int/f64/sym/slice converters otherwise).
pub fn xa_cg_poly_str(a0: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ty = xa_expr_type(a0, ctx, mod_);
    if (ty == "str") {
        xa_cg_expr(a0, intail, ctx, mod_)
    } else if (ty == 1) {
        xa_cg_fixed1("rt_b_number_to_string", args, intail, ctx, mod_)
    } else if (ty == "f64") {
        xa_cg_fixed1("rt_b_f64_to_str", args, intail, ctx, mod_)
    } else if (ty == "sym") {
        xa_cg_fixed1("rt_b_symbol_to_string", args, intail, ctx, mod_)
    } else if (ty == "slice") {
        xa_cg_fixed1("rt_b_slice_to_string", args, intail, ctx, mod_)
    } else {
        xa_cg_fixed1("rt_b_str", args, intail, ctx, mod_)
    }
}

/// Specialize polymorphic `(sym x)` by static type (no-op for symbols, direct string/slice-to-symbol converters otherwise).
pub fn xa_cg_poly_sym(a0: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ty = xa_expr_type(a0, ctx, mod_);
    if (ty == "sym") {
        xa_cg_expr(a0, intail, ctx, mod_)
    } else if (ty == "str") {
        xa_cg_fixed1("rt_b_string_to_symbol", args, intail, ctx, mod_)
    } else if (ty == "slice") {
        xa_cg_fixed1("rt_b_slice_to_symbol", args, intail, ctx, mod_)
    } else {
        xa_cg_fixed1("rt_b_sym", args, intail, ctx, mod_)
    }
}

/// Specialize polymorphic `(int x)` by static type (no-op for fixnums, inline `f64->int`, or string parser).
pub fn xa_cg_poly_int(a0: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ty = xa_expr_type(a0, ctx, mod_);
    if (ty == 1) {
        xa_cg_expr(a0, intail, ctx, mod_)
    } else if (ty == "f64") {
        xa_cg_f64_builtin("f64->int", xa_builtin_info("f64->int"), args, 1, intail, ctx, mod_)
    } else if (ty == "str") {
        xa_cg_fixed1("rt_b_string_to_number", args, intail, ctx, mod_)
    } else {
        xa_cg_fixed1("rt_b_int", args, intail, ctx, mod_)
    }
}

/// Dispatch overloaded numeric operators (`+`, `-`, `*`, `/`, `<`, `>`, `=`) to unboxed `f64` codegen when all arguments are `f64`.
pub fn xa_cg_builtin_poly_f64(hname: Val, args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if ((hname == "+") && (argc >= 2) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        xa_cg_f64_arith_fold("f64+", args, intail, ctx, mod_)
    } else if ((hname == "*") && (argc >= 2) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        xa_cg_f64_arith_fold("f64*", args, intail, ctx, mod_)
    } else if ((hname == "-") && (argc >= 3) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        xa_cg_f64_arith_fold("f64-", args, intail, ctx, mod_)
    } else if ((argc == 2) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        if (hname == "-") {
            xa_cg_f64_builtin("f64-", xa_builtin_info("f64-"), args, 2, intail, ctx, mod_)
        } else if (hname == "/") {
            xa_cg_f64_builtin("f64/", xa_builtin_info("f64/"), args, 2, intail, ctx, mod_)
        } else if (hname == "<") {
            xa_cg_f64_builtin("f64<", xa_builtin_info("f64<"), args, 2, intail, ctx, mod_)
        } else if (hname == ">") {
            xa_cg_f64_builtin("f64>", xa_builtin_info("f64>"), args, 2, intail, ctx, mod_)
        } else if (hname == "=") {
            xa_cg_f64_builtin("f64=", xa_builtin_info("f64="), args, 2, intail, ctx, mod_)
        } else {
            None
        }
    } else {
        None
    }
}

/// Dispatch polymorphic and short-alias builtins (`cat`, `byte`, `sub`, `get`, `has`, `del`, `len`, `at`, `put`, `str`, `sym`, `int`, f64 ops).
pub fn xa_cg_builtin_poly(hname: Val, args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (hname == "cat") {
        if (argc == 0) {
            cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_rrip(0, "rt_val_empty_str"))))
        } else if (argc == 1) {
            xa_cg_cat1(head(args), intail, ctx, mod_)
        } else if (argc == 2) {
            xa_cg_fixed2("rt_str_append2", args, intail, ctx, mod_)
        } else {
            xa_cg_variadic_builtin("rt_b_string_append", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "byte")) {
        xa_cg_inline_cca_over(args, intail, ctx, mod_)
    } else if ((argc == 3) && (hname == "sub")) {
        xa_cg_fixed3("rt_b_substring", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "get")) {
        if (al_truthy(xa_cmod_o2_p(mod_)) && (xa_expr_type(head(args), ctx, mod_) == "map")) {
            xa_cg_inline_map_get_has("rt_b_map_get_raw", args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_map_get", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "has")) {
        if (al_truthy(xa_cmod_o2_p(mod_)) && (xa_expr_type(head(args), ctx, mod_) == "map")) {
            xa_cg_inline_map_get_has("rt_b_map_has_raw", args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_map_has", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "del")) {
        xa_cg_fixed2("rt_b_map_del", args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "len")) {
        xa_cg_poly_len(head(args), args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "at")) {
        xa_cg_poly_at(args, intail, ctx, mod_)
    } else if ((argc == 3) && (hname == "put")) {
        xa_cg_poly_put(args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "str")) {
        xa_cg_poly_str(head(args), args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "sym")) {
        xa_cg_poly_sym(head(args), args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "int")) {
        xa_cg_poly_int(head(args), args, intail, ctx, mod_)
    } else {
        xa_cg_builtin_poly_f64(hname, args, argc, intail, ctx, mod_)
    }
}

/// Entry point for builtin call codegen: enforce fixed arity (emitting `rt_err_arity` on mismatch) before specialized lowering.
pub fn xa_cg_builtin(hname: Val, binfo: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let argc = xa_list_len(args);
    let barity = head(binfo);
    if (numberp(barity) && (barity >= 0) && (!(argc == barity))) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, call("rt_err_arity"))))
    } else {
        xa_cg_builtin_checked(hname, binfo, args, argc, intail, ctx, mod_)
    }
}

/// Main builtin codegen dispatcher routing each builtin to its inline fast path, FBIP variant, `f64` path, or fixed/variadic runtime call.
pub fn xa_cg_builtin_checked(hname: Val, binfo: Val, args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let _chk_argc = argc;
    let poly = xa_cg_builtin_poly(hname, args, argc, intail, ctx, mod_);
    if poly.is_none().is_none() {
        poly
    } else if (hname == "list") {
        xa_cg_inline_list(args, intail, ctx, mod_)
    } else if (hname == "vec") {
        xa_cg_vec(args, intail, ctx, mod_)
    } else if (hname == "+") {
        xa_cg_arith_add(args, intail, ctx, mod_)
    } else if (hname == "-") {
        xa_cg_arith_sub(args, intail, ctx, mod_)
    } else if (hname == "*") {
        xa_cg_arith_mul(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "/")) {
        xa_cg_arith_divmod(None, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "mod")) {
        xa_cg_arith_divmod(true, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "string-append") && (argc == 0)) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_rrip(0, "rt_val_empty_str"))))
    } else if ((hname == "string-append") && (argc == 1)) {
        xa_cg_cat1(head(args), intail, ctx, mod_)
    } else if ((hname == "string-append") && (argc == 2)) {
        xa_cg_fixed2("rt_str_append2", args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "car")) {
        xa_cg_inline_carcdr(7, "rt_b_car", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "cdr")) {
        xa_cg_inline_carcdr(15, "rt_b_cdr", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "cadr")) {
        xa_cg_inline_carcdr2(15, "rt_b_cdr", 7, "rt_b_car", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "cddr")) {
        xa_cg_inline_carcdr2(15, "rt_b_cdr", 15, "rt_b_cdr", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "caar")) {
        xa_cg_inline_carcdr2(7, "rt_b_car", 7, "rt_b_car", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "cdar")) {
        xa_cg_inline_carcdr2(7, "rt_b_car", 15, "rt_b_cdr", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "null")) {
        xa_cg_inline_null_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "not")) {
        xa_cg_inline_null_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "pairp")) {
        xa_cg_inline_tagp(1, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "symbolp")) {
        xa_cg_inline_tagp(3, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "stringp")) {
        xa_cg_inline_tagp(2, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "numberp")) {
        xa_cg_inline_nump_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "functionp")) {
        xa_cg_inline_tagp(4, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "string-length")) {
        xa_cg_inline_strlen_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "char-code")) {
        xa_cg_inline_charcode_on(head(args), intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "nth")) {
        xa_cg_try_inline_nth_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "string-ref")) {
        xa_cg_inline_sref_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "cons")) {
        xa_cg_inline_cons_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "eq")) {
        xa_cg_inline_eq_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "equal")) {
        xa_cg_inline_equal_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "<")) {
        xa_cg_inline_cmp("l", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == ">")) {
        xa_cg_inline_cmp("g", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "<=")) {
        xa_cg_inline_cmp("le", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == ">=")) {
        xa_cg_inline_cmp("ge", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "=")) {
        xa_cg_inline_cmp("e", args, intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "vecp")) {
        xa_cg_inline_tag5p(104, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "mapp")) {
        xa_cg_inline_tag5p(168, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "pidp")) {
        xa_cg_inline_tag5p(72, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "slicep")) {
        xa_cg_inline_tag5p(200, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "f64p")) {
        xa_cg_inline_tag5p(216, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "i64-vecp")) {
        xa_cg_inline_tag5p(136, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "f32-vecp")) {
        xa_cg_inline_tag5p(88, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "i32-vecp")) {
        xa_cg_inline_tag5p(184, head(args), intail, ctx, mod_)
    } else if ((argc == 1) && ((hname == "u8-vecp") || (hname == "f64-vecp"))) {
        xa_cg_inline_tag5p((if (hname == "f64-vecp") { 56 } else { 248 }), head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "vec-len")) {
        xa_cg_inline_veclen_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "i64-vec-len")) {
        xa_cg_inline_i64veclen_on(head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "f32-vec-len")) {
        xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "i32-vec-len")) {
        xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "u8-vec-len")) {
        xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "map-len")) {
        xa_cg_inline_tag5len(168, "rt_b_map_len", head(args), intail, ctx, mod_)
    } else if ((argc == 1) && (hname == "slice-len")) {
        xa_cg_inline_tag5len_off(200, 19, nth(1, binfo), head(args), intail, ctx, mod_)
    } else if ((argc == 2) && ((hname == "vec-ref") || (hname == "__xa_par_ref"))) {
        xa_cg_inline_vecref_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "i64-vec-ref")) {
        xa_cg_inline_i64vecref_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "i32-vec-ref")) {
        xa_cg_inline_pvecref_over("i32-vec", 184, true, "rt_b_i32_vec_ref", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "u8-vec-ref")) {
        xa_cg_inline_pvecref_over("u8-vec", 248, None, "rt_b_u8_vec_ref", args, intail, ctx, mod_)
    } else if ((argc == 2) &&
        (hname == "map-get") &&
        al_truthy(xa_cmod_o2_p(mod_)) &&
        (xa_expr_type(head(args), ctx, mod_) == "map")) {
        xa_cg_inline_map_get_has("rt_b_map_get_raw", args, intail, ctx, mod_)
    } else if ((argc == 2) &&
        (hname == "map-has") &&
        al_truthy(xa_cmod_o2_p(mod_)) &&
        (xa_expr_type(head(args), ctx, mod_) == "map")) {
        xa_cg_inline_map_get_has("rt_b_map_has_raw", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "slice-ref")) {
        xa_cg_inline_sliceref_over(args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "char-code-at")) {
        xa_cg_inline_cca_over(args, intail, ctx, mod_)
    } else if ((argc == 3) && (hname == "string-eq-at")) {
        xa_cg_fixed3("rt_b_string_eq_at", args, intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "slice-eq")) {
        xa_cg_fixed2("rt_b_slice_eq", args, intail, ctx, mod_)
    } else if ((hname == "fx+") && (argc == 2)) {
        xa_cg_inline_fxaddsub(23, 11, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fx-") && (argc == 1)) {
        xa_cg_inline_fxneg_on(head(args), intail, ctx, mod_)
    } else if ((hname == "fx-") && (argc == 2)) {
        xa_cg_inline_fxaddsub(24, 12, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fx*") && (argc == 2)) {
        xa_cg_inline_fxmul_on(head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fx/") && (argc == 2)) {
        xa_cg_inline_fxdivmod(None, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fxmod") && (argc == 2)) {
        xa_cg_inline_fxdivmod(true, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fx<") && (argc == 2)) {
        xa_cg_inline_fxcmp("l", args, intail, ctx, mod_)
    } else if ((hname == "fx>") && (argc == 2)) {
        xa_cg_inline_fxcmp("g", args, intail, ctx, mod_)
    } else if ((hname == "fx<=") && (argc == 2)) {
        xa_cg_inline_fxcmp("le", args, intail, ctx, mod_)
    } else if ((hname == "fx>=") && (argc == 2)) {
        xa_cg_inline_fxcmp("ge", args, intail, ctx, mod_)
    } else if ((hname == "fx=") && (argc == 2)) {
        xa_cg_inline_fxcmp("e", args, intail, ctx, mod_)
    } else if ((hname == "fxand") && (argc == 2)) {
        xa_cg_inline_fxbit(26, 31, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fxor") && (argc == 2)) {
        xa_cg_inline_fxbit(25, 32, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fxxor") && (argc == 2)) {
        xa_cg_inline_fxbit(27, 33, head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fxshl") && (argc == 2)) {
        xa_cg_inline_fxshl_on(head(args), nth(1, args), intail, ctx, mod_)
    } else if ((hname == "fxshr") && (argc == 2)) {
        xa_cg_inline_fxshr_on(head(args), nth(1, args), intail, ctx, mod_)
    } else if ((argc == 2) && (hname == "bytes-skip-ws")) {
        if al_truthy(xa_cmod_o2_p(mod_)) {
            xa_cg_inline_bytes_skip_ws_over(args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_bytes_skip_ws", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "bytes-u32-at")) {
        if al_truthy(xa_cmod_o2_p(mod_)) {
            xa_cg_inline_bytes_at_over(4, 0, args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_bytes_u32_at", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "bytes-u64-at")) {
        if al_truthy(xa_cmod_o2_p(mod_)) {
            xa_cg_inline_bytes_at_over(8, 1, args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_bytes_u64_at", args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && (hname == "bytes-i64-at")) {
        if al_truthy(xa_cmod_o2_p(mod_)) {
            xa_cg_inline_bytes_at_over(8, 2, args, intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_b_bytes_i64_at", args, intail, ctx, mod_)
        }
    } else if ((argc == 3) && (hname == "bytes-find-byte")) {
        if (xa_env_has_xmm_p(xa_fnctx_xfcenv(ctx)).is_none() &&
            (xa_expr_type(head(args), ctx, mod_) == "str") &&
            al_truthy(xa_expr_fixnum_p(nth(1, args), ctx, mod_)) &&
            al_truthy(xa_expr_fixnum_p(nth(2, args), ctx, mod_))) {
            xa_cg_fixed3("rt_b_bytes_find_byte_raw", args, intail, ctx, mod_)
        } else {
            xa_cg_fixed3("rt_b_bytes_find_byte", args, intail, ctx, mod_)
        }
    } else if ((argc == 1) && (hname == "reverse")) {
        if (al_truthy(xa_cmod_o2_p(mod_)) &&
            symbolp(head(args)) &&
            al_truthy(xa_unshadowed_builtin_p("reverse", ctx, mod_)) &&
            al_truthy({
                let pname = head(args).to_string();
                if al_truthy(xa_o2_param_rlin_p(xa_fnctx_xfcfn(ctx), pname, mod_)) {
                    (xa_env_count_name(pname, xa_fnctx_xfcenv(ctx), 0) == 1)
                } else {
                    None
                }
            })) {
            xa_cg_fixed1("rt_fbip_reverse", args, intail, ctx, mod_)
        } else {
            xa_cg_fixed1("rt_b_reverse", args, intail, ctx, mod_)
        }
    } else if ((hname == "funcall") && (argc >= 1)) {
        xa_cg_indirect_call(head(args), tail(args), intail, ctx, mod_)
    } else if (hname == "apply") {
        xa_cg_apply_builtin_over(args, intail, ctx, mod_)
    } else if al_truthy(xa_f64_builtin_name_p(hname)) {
        xa_cg_f64_builtin(hname, binfo, args, argc, intail, ctx, mod_)
    } else {
        let barity = head(binfo);
        let flbl = nth(1, binfo);
        if (barity == -1) {
            xa_cg_variadic_builtin(flbl, args, intail, ctx, mod_)
        } else if (argc == 0) {
            xa_cg_fixed0(flbl, intail, ctx, mod_)
        } else if (argc == 1) {
            xa_cg_fixed1(flbl, args, intail, ctx, mod_)
        } else if (argc == 2) {
            xa_cg_fixed2(flbl, args, intail, ctx, mod_)
        } else if (argc == 4) {
            xa_cg_fixed4(flbl, args, intail, ctx, mod_)
        } else {
            let fblbl = xa_cg_fbip_3arg_lbl(hname, args, ctx, mod_);
            xa_cg_fixed3((if fblbl.is_none() { flbl } else { fblbl }), args, intail, ctx, mod_)
        }
    }
}

/// Emit an inline HAMT root-level symbol-key probe for `-O2` `map-get`/`map-has` with cold-path fallbacks for collisions/non-symbols.
pub fn xa_cg_inline_map_get_has(rawlbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isget = (rawlbl == "rt_b_map_get_raw");
    let symlbl = (if al_truthy(isget) { "rt_b_map_get_sym_raw" } else { "rt_b_map_has_sym_raw" });
    let issym = (xa_expr_type(nth(1, args), ctx, mod_) == "sym");
    let pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod_);
    let ctx1 = head(pr);
    let lp1 = xa_cmod_label(".Lme", tail(pr));
    let lempty = head(lp1);
    let lp2 = xa_cmod_label(".Lms", tail(lp1));
    let lslows = head(lp2);
    let lp3 = xa_cmod_label(".Lmd", tail(lp2));
    let ldone = head(lp3);
    let lp4 = (if al_truthy(issym) { cons(None, tail(lp3)) } else { xa_cmod_label(".Lma", tail(lp3)) });
    let lslowa = head(lp4);
    let m0 = xa_emit(tail(lp4), mov_rm(8, 7, 11));
    let m1 = xa_emit(m0, cmp_ri(8, 7));
    let m2 = xa_emit(m1, jcc("e", lempty));
    let m3 = if al_truthy(issym) {
        m2
    } else {
        xa_emit(m2, mov_rr(10, 6), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", lslowa))
    };
    let m4 = xa_emit(m3, mov_rm(9, 6, 13));
    let m5 = xa_emit(m4, mov_rm(11, 8, 3));
    let m6 = xa_emit(m5, mov_ri(10, 4294967296));
    let m7 = xa_emit(m6, test_rr(11, 10));
    let m8 = xa_emit(m7, jcc("ne", lslows));
    let m9 = xa_emit(m8, mov_rr(1, 9));
    let m10 = xa_emit(m9, and_ri(1, 31));
    let m11 = xa_emit(m10, mov_ri(2, 1));
    let m12 = xa_emit(m11, shl_rcl(2));
    let m13 = xa_emit(m12, test_rr(11, 2));
    let m14 = xa_emit(m13, jcc("e", lempty));
    let m15 = xa_emit(m14, sub_ri(2, 1));
    let m16 = xa_emit(m15, and_rr(2, 11));
    let m17 = xa_emit(m16, popcnt_rr(2, 2));
    let m18 = xa_emit(m17, lea_rm(0, 8, 11));
    let m19 = xa_emit(m18, mov_rx64(2, 0, 2));
    let m20 = xa_emit(m19, mov_rr(0, 2));
    let m21 = xa_emit(m20, and_ri(0, 7));
    let m22 = xa_emit(m21, cmp_ri(0, 1));
    let m23 = xa_emit(m22, jcc("ne", lslows));
    let m24 = xa_emit(m23, mov_rm(0, 2, 7));
    let m25 = xa_emit(m24, cmp_rr(0, 6));
    let m26 = xa_emit(m25, jcc("ne", lempty));
    let m27 = if al_truthy(isget) {
        xa_emit(m26, mov_rm(0, 2, 15))
    } else {
        xa_emit(m26, mov_rrip(0, "rt_val_t"))
    };
    let m28 = xa_emit(m27, label(ldone));
    let mc1 = xa_cmod_emit_cold(vec![0, lempty], m28);
    let mc2 = xa_cmod_emit_cold(vec![4, 0, 7], mc1);
    let mc3 = xa_cmod_emit_cold(vec![7, ldone], mc2);
    let mc4 = xa_cmod_emit_cold(vec![0, lslows], mc3);
    let mc5 = xa_cmod_emit_cold(vec![9, symlbl], mc4);
    let mc6 = xa_cmod_emit_cold(vec![7, ldone], mc5);
    let mc7 = if al_truthy(issym) {
        mc6
    } else {
        {
            let __th_1 = mc6;
            let __th_2 = xa_cmod_emit_cold(vec![0, lslowa], __th_1);
            let __th_3 = xa_cmod_emit_cold(vec![9, rawlbl], __th_2);
            xa_cmod_emit_cold(vec![7, ldone], __th_3)
        }
    };
    cons(ctx1, xa_finish_tail(intail, ctx1, mc7))
}

/// Emit inline `vec-len`: constant-fold raw structs, load raw length directly on proven boxed vectors, skip tag-5 on `"vec"`, or check tag-5 subtag 104.
pub fn xa_cg_inline_veclen_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(arg, ctx, mod_);
    let nf = (if stringp(vt) { xa_typ_struct_nf(vt, mod_) } else { None });
    if (numberp(nf) && al_truthy(xa_raw_struct_p(vt, mod_)) && al_truthy(xa_atom_in_p(arg, ctx))) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_cg_int((nf + 1), mod_)))
    } else {
        let isvec = al_or(xa_boxed_vec_type_p(vt, mod_), || xa_bce_bvec_p(arg, ctx, mod_));
        if al_truthy(isvec) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(arg, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
        } else {
            xa_cg_inline_tag5len(104, "rt_b_vec_len", arg, intail, ctx, mod_)
        }
    }
}

/// Emit inline `i64-vec-len` (direct length load when statically proven `i64-vec`, else tag-5 subtag 136 guard).
pub fn xa_cg_inline_i64veclen_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(arg, ctx, mod_);
    if (vt == "i64-vec") {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    } else {
        xa_cg_inline_tag5len(136, "rt_b_i64_vec_len", arg, intail, ctx, mod_)
    }
}

/// Emit a runtime tag-5 + subtag-136 (`i64-vec`) check jumping to `lslow` unless already statically proven.
pub fn xa_cg_i64vec_tag5_chk(isi64v: Val, reg: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isi64v) {
        mod_
    } else {
        xa_emit(
            mod_,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, 136),
            jcc("ne", lslow)
        )
    }
}

/// Emit inline length load for packed numeric vectors (`f32-vec`, `i32-vec`, `u8-vec`), skipping the tag check when statically typed.
pub fn xa_cg_inline_pveclen_on(ty: Val, sub: Val, slowlbl: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(arg, ctx, mod_);
    if (vt == ty) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    } else {
        xa_cg_inline_tag5len(sub, slowlbl, arg, intail, ctx, mod_)
    }
}

/// Emit a runtime tag-5 + packed-vector subtag guard jumping to `lslow` unless statically proven.
pub fn xa_cg_pvec_tag5_chk(ispv: Val, sub: Val, reg: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(ispv) {
        mod_
    } else {
        xa_emit(
            mod_,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, sub),
            jcc("ne", lslow)
        )
    }
}

/// Emit `-O2` zero-call inline `i32-vec-ref` / `u8-vec-ref` load for proven typed vector and fixnum index, handling negative wraparound in a cold stub.
pub fn xa_cg_inline_pvecref_body_o2(isi32: Val, vreg: Val, ireg: Val, inb: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(inb) {
        cons(
            ctx,
            xa_emit(
                mod_,
                mov_rr(1, ireg),
                sar_ri(1, 3),
                lea_rm(2, vreg, 11),
                xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                shl_ri(0, 3),
                xa_finish_tail(intail, ctx)
            )
        )
    } else {
        let lp1 = xa_cmod_label(".Ln", mod_);
        let lneg = head(lp1);
        let lp2 = xa_cmod_label(".Ll", tail(lp1));
        let lload = head(lp2);
        cons(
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
                xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                shl_ri(0, 3),
                xa_cmod_emit_cold(vec![0, lneg]),
                xa_cmod_emit_cold(vec![10, 1, 0]),
                xa_cmod_emit_cold(vec![5, "ge", "rt_prim_oob"]),
                xa_cmod_emit_cold(vec![23, 1, 2]),
                xa_cmod_emit_cold(vec![10, 1, 0]),
                xa_cmod_emit_cold(vec![5, "l", "rt_prim_oob"]),
                xa_cmod_emit_cold(vec![7, lload]),
                xa_finish_tail(intail, ctx)
            )
        )
    }
}

/// Emit inline `i32-vec-ref` / `u8-vec-ref` indexed element load, eliding tag and bounds checks when proven by static types and BCE.
pub fn xa_cg_inline_pvecref_over(ty: Val, sub: Val, isi32: Val, slowlbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vexpr = head(args);
    let iexpr = nth(1, args);
    let vt = xa_expr_type(vexpr, ctx, mod_);
    let ispv = (vt == ty);
    let ifix = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod_);
    if (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(ispv) && al_truthy(ifix)) {
        let rv = xa_cg_reg_atom(vexpr, ctx);
        let ri = xa_cg_reg_atom(iexpr, ctx);
        if ((!rv.is_none()) && (!ri.is_none())) {
            xa_cg_inline_pvecref_body_o2(isi32, rv, ri, inb, intail, ctx, mod_)
        } else if ((!rv.is_none()) && al_truthy(xa_atom_in_p(iexpr, ctx))) {
            xa_cg_inline_pvecref_body_o2(isi32, rv, 0, inb, intail, ctx, xa_emit_atom_into(iexpr, 0, ctx, mod_))
        } else if ((!rv.is_none()) && al_truthy(xa_cg_callee_saved_p(rv))) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(iexpr, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            xa_cg_inline_pvecref_body_o2(isi32, rv, 0, inb, intail, ctx1, tail(r1))
        } else {
            let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
            xa_cg_inline_pvecref_body_o2(isi32, 7, 6, inb, intail, head(pr), tail(pr))
        }
    } else {
        let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
        let ctx1 = head(pr);
        if (al_truthy(ispv) && al_truthy(ifix) && al_truthy(inb)) {
            cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), mov_rr(1, 6)),
                    sar_ri(1, 3),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                    shl_ri(0, 3),
                    xa_finish_tail(intail, ctx1)
                )
            )
        } else {
            let lp1 = xa_cmod_label(".Ls", tail(pr));
            let lslow = head(lp1);
            let lp2 = xa_cmod_label(".Ld", tail(lp1));
            let ldone = head(lp2);
            let m7 = xa_cg_pvec_tag5_chk(ispv, sub, 7, lslow, tail(lp2));
            let m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7);
            let m9 = xa_emit(m8, mov_rr(1, 6));
            let m10 = xa_emit(m9, sar_ri(1, 3));
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m10
                    } else {
                        xa_emit(m10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", lslow))
                    },
                    lea_rm(2, 7, 11),
                    xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                    shl_ri(0, 3),
                    label(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![9, slowlbl]),
                    xa_cmod_emit_cold(vec![7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )
        }
    }
}

/// Emit `-O2` typed `i64-vec` load with zero-call cold negative-index wraparound and either BigInt boxing or direct `rt_err_not_num` trap (`fxonly`).
pub fn xa_cg_inline_i64vecref_body_o2(vreg: Val, ireg: Val, inb: Val, fxonly: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(inb) {
        let m0 = xa_emit(mod_, lea_rm(2, vreg, 11), add_rr(2, ireg), mov_rm(0, 2, 0));
        if al_truthy(fxonly) {
            cons(ctx, xa_emit(m0, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"), xa_finish_tail(intail, ctx)))
        } else {
            let lp = xa_cmod_label(".Ld", m0);
            let ldone = head(lp);
            cons(ctx, xa_emit(tail(lp), xa_cg_raw_i64_box_rax(ldone), xa_finish_tail(intail, ctx)))
        }
    } else {
        let m0 = (if (ireg == 6) { mod_ } else { xa_emit(mod_, mov_rr(6, ireg)) });
        let lp1 = xa_cmod_label(".Ln", m0);
        let lneg = head(lp1);
        let lp2 = xa_cmod_label(".Ll", tail(lp1));
        let lload = head(lp2);
        let m1 = xa_emit(
            tail(lp2),
            mov_rm(1, vreg, 3),
            shl_ri(1, 3),
            cmp_rr(6, 1),
            jcc("ae", lneg),
            label(lload),
            lea_rm(2, vreg, 11),
            add_rr(2, 6),
            mov_rm(0, 2, 0)
        );
        let m2 = if al_truthy(fxonly) {
            xa_emit(m1, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"))
        } else {
            {
                let lp3 = xa_cmod_label(".Ld", m1);
                let ldone = head(lp3);
                xa_cg_raw_i64_box_rax(ldone, tail(lp3))
            }
        };
        cons(
            ctx,
            xa_emit(
                m2,
                xa_cmod_emit_cold(vec![0, lneg]),
                xa_cmod_emit_cold(vec![10, 6, 0]),
                xa_cmod_emit_cold(vec![5, "ge", "rt_prim_oob"]),
                xa_cmod_emit_cold(vec![23, 6, 1]),
                xa_cmod_emit_cold(vec![10, 6, 0]),
                xa_cmod_emit_cold(vec![5, "l", "rt_prim_oob"]),
                xa_cmod_emit_cold(vec![7, lload]),
                xa_finish_tail(intail, ctx)
            )
        )
    }
}

/// Emit an `-O2` typed `i64-vec` element load that traps directly to `rt_err_not_num` on 61-bit fixnum overflow for fixnum-only consumers.
pub fn xa_cg_inline_i64vecref_fx_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vexpr = head(args);
    let iexpr = nth(1, args);
    let inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod_);
    let rv = xa_cg_reg_atom(vexpr, ctx);
    let ri = xa_cg_reg_atom(iexpr, ctx);
    if ((!rv.is_none()) && (!ri.is_none())) {
        xa_cg_inline_i64vecref_body_o2(rv, ri, inb, true, intail, ctx, mod_)
    } else if ((!rv.is_none()) && al_truthy(xa_atom_in_p(iexpr, ctx))) {
        xa_cg_inline_i64vecref_body_o2(rv, 6, inb, true, intail, ctx, xa_emit_atom_into(iexpr, 6, ctx, mod_))
    } else if ((!rv.is_none()) && al_truthy(xa_cg_callee_saved_p(rv))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(iexpr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_inline_i64vecref_body_o2(rv, 0, inb, true, intail, ctx1, tail(r1))
    } else {
        let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
        xa_cg_inline_i64vecref_body_o2(7, 6, inb, true, intail, head(pr), tail(pr))
    }
}

/// Emits a checked packed i64 load, boxing it on fixnum overflow and eliding bounds checks when proven.
pub fn xa_cg_inline_i64vecref_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vexpr = head(args);
    let iexpr = nth(1, args);
    let vt = xa_expr_type(vexpr, ctx, mod_);
    let isi64v = (vt == "i64-vec");
    let ifix = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod_);
    if (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(isi64v) && al_truthy(ifix)) {
        let rv = xa_cg_reg_atom(vexpr, ctx);
        let ri = xa_cg_reg_atom(iexpr, ctx);
        if ((!rv.is_none()) && (!ri.is_none())) {
            xa_cg_inline_i64vecref_body_o2(rv, ri, inb, None, intail, ctx, mod_)
        } else if ((!rv.is_none()) && al_truthy(xa_atom_in_p(iexpr, ctx))) {
            xa_cg_inline_i64vecref_body_o2(rv, 6, inb, None, intail, ctx, xa_emit_atom_into(iexpr, 6, ctx, mod_))
        } else if ((!rv.is_none()) && al_truthy(xa_cg_callee_saved_p(rv))) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(iexpr, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            xa_cg_inline_i64vecref_body_o2(rv, 0, inb, None, intail, ctx1, tail(r1))
        } else {
            let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
            xa_cg_inline_i64vecref_body_o2(7, 6, inb, None, intail, head(pr), tail(pr))
        }
    } else {
        let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
        let ctx1 = head(pr);
        let lp = xa_cmod_label(".Ld", tail(pr));
        let ldone = head(lp);
        if (al_truthy(isi64v) && al_truthy(ifix) && al_truthy(inb)) {
            cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(lp), lea_rm(2, 7, 11)),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )
        } else {
            let lp1 = xa_cmod_label(".Ls", tail(lp));
            let lslow = head(lp1);
            let m7 = xa_cg_i64vec_tag5_chk(isi64v, 7, lslow, tail(lp1));
            let m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7);
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m8
                    } else {
                        xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    },
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![9, "rt_b_i64_vec_ref"]),
                    xa_cmod_emit_cold(vec![7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )
        }
    }
}

/// Worklist verifier proving an integer subexpression compiles call-free without clobbering live XMM scratch registers.
pub fn xa_f64_safe_fixexpr_loop(wl: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let expr = head(wl);
        let rem = tail(wl);
        if numberp(expr) {
            if al_truthy(xa_fixnum_fits(expr)) {
                xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
            } else {
                None
            }
        } else if symbolp(expr) {
            let vname = expr.to_string();
            if ((xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                (xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx)) == 1)) {
                xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
            } else {
                None
            }
        } else if pairp(expr).is_none() {
            None
        } else {
            let hd = head(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hname = hd.to_string();
                if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                    None
                } else {
                    let args = tail(expr);
                    let argc = xa_list_len(args);
                    if ((argc == 1) && (hname == "fx-")) {
                        xa_f64_safe_fixexpr_loop(cons(head(args), rem), ctx, mod_)
                    } else if ((argc == 2) &&
                        ((hname == "fx+") ||
                            (hname == "fx-") ||
                            (hname == "fx*") ||
                            (hname == "fxand") ||
                            (hname == "fxor") ||
                            (hname == "fxxor") ||
                            (hname == "fxshl") ||
                            (hname == "fxshr"))) {
                        xa_f64_safe_fixexpr_loop(cons(head(args), cons(nth(1, args), rem)), ctx, mod_)
                    } else if ((argc == 1) && (hname == "string-length")) {
                        let s = head(args);
                        if (symbolp(s) &&
                            (xa_lex_lookup(s.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                            (xa_expr_type(s, ctx, mod_) == "str")) {
                            xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
                        } else {
                            None
                        }
                    } else if ((argc == 1) && (hname == "vec-len")) {
                        let v = head(args);
                        if (symbolp(v) &&
                            (xa_lex_lookup(v.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                            al_truthy(xa_boxed_vec_type_p(xa_expr_type(v, ctx, mod_), mod_))) {
                            xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
                        } else {
                            None
                        }
                    } else if ((argc == 1) &&
                        ((hname == "i64-vec-len") ||
                            (hname == "f32-vec-len") ||
                            (hname == "i32-vec-len") ||
                            (hname == "u8-vec-len"))) {
                        let v = head(args);
                        let want = (if (hname == "i64-vec-len") { "i64-vec" } else { (if (hname == "f32-vec-len") { "f32-vec" } else { (if (hname == "i32-vec-len") { "i32-vec" } else { "u8-vec" }) }) });
                        if (symbolp(v) &&
                            (xa_lex_lookup(v.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                            (xa_expr_type(v, ctx, mod_) == want)) {
                            xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
                        } else {
                            None
                        }
                    } else if ((argc == 1) && (hname == "len")) {
                        let x = head(args);
                        if (symbolp(x) &&
                            (xa_lex_lookup(x.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
                            al_truthy({
                                let xt = xa_expr_type(x, ctx, mod_);
                                if (xt == "str") {
                                    true
                                } else {
                                    if (xt == "i64-vec") {
                                        true
                                    } else {
                                        if (xt == "f32-vec") {
                                            true
                                        } else {
                                            if (xt == "i32-vec") {
                                                true
                                            } else {
                                                (if (xt == "u8-vec") { true } else { xa_boxed_vec_type_p(xt, mod_) })
                                            }
                                        }
                                    }
                                }
                            })) {
                            xa_f64_safe_fixexpr_loop(rem, ctx, mod_)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Check whether an integer expression (for `(f64 n)` or `f64-vec-ref` index) can run safely inside an unboxed XMM expression tree.
pub fn xa_f64_safe_fixexpr_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    xa_f64_safe_fixexpr_loop(vec![expr], ctx, mod_)
}

/// Check whether `(vec-ref v ci)` reads a valid field from a statically typed local raw all-`f64` struct.
pub fn xa_f64_struct_vecref_p(v: Val, ci: Val, ctx: Val, mod_: Val) -> Val {
    if (symbolp(v) &&
        (xa_lex_lookup(v.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
        numberp(ci) &&
        (ci >= 1)) {
        let vt = xa_expr_type(v, ctx, mod_);
        if (stringp(vt) && al_truthy(xa_raw_f64_struct_p(vt, mod_))) {
            let nf = xa_typ_struct_nf(vt, mod_);
            (numberp(nf) && (ci <= nf))
        } else {
            None
        }
    } else {
        None
    }
}

/// Recognize 1-argument user struct field getter functions so unboxed `f64` codegen can load their field directly into XMM.
pub fn xa_f64_struct_acc_idx(hname: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if ((!(xa_list_len(args) == 1)) ||
        (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none().is_none() ||
        al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(mod_), hname))) {
        None
    } else {
        let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
        if frec.is_none() {
            None
        } else {
            let ps = nth(2, frec);
            let bd = nth(3, frec);
            if (pairp(ps) && tail(ps).is_none() && pairp(bd) && tail(bd).is_none()) {
                let b0 = head(bd);
                if (pairp(b0) && symbolp(head(b0)) && (xa_list_len(tail(b0)) == 2)) {
                    let bh = head(b0).to_string();
                    let ba0 = nth(1, b0);
                    let ba1 = nth(2, b0);
                    if (((bh == "__xa_raw_f64_ref") ||
                            (((bh == "vec-ref") || (bh == "at")) &&
                                (!(bh == head(ps).to_string())) &&
                                (xa_sb_has_p(bh, xa_cmod_xcmfuns(mod_))).is_none())) &&
                        symbolp(ba0) &&
                        (ba0.to_string() == head(ps).to_string()) &&
                        al_truthy(xa_f64_struct_vecref_p(head(args), ba1, ctx, mod_))) {
                        if ((bh == "__xa_raw_f64_ref") ||
                            al_truthy(xa_raw_f64_struct_p(xa_expr_type(head(args), ctx, mod_), mod_))) {
                            cons(sym("raw"), ba1)
                        } else {
                            cons(sym("boxed"), ba1)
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
    }
}

/// Determine whether a builtin/arithmetic operation can execute directly in XMM registers within the 8-register scratch depth limit.
pub fn xa_f64_unboxable_op_p(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val, depth: Val) -> Val {
    if (depth > 7) {
        None
    } else if ((argc == 1) && (hname == "f64sqrt")) {
        xa_f64_unboxable_p(head(args), ctx, mod_, depth)
    } else if ((argc == 1) && (hname == "quote") && f64p(head(args))) {
        true
    } else if ((argc == 1) && (hname == "f64")) {
        xa_f64_safe_fixexpr_p(head(args), ctx, mod_)
    } else if ((argc == 2) && (hname == "__xa_raw_f64_ref")) {
        let s = head(args);
        let ci = nth(1, args);
        if (symbolp(s) &&
            (xa_lex_lookup(s.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
            numberp(ci) &&
            (ci >= 1) &&
            (ci <= 6)) {
            let st = xa_expr_type(s, ctx, mod_);
            if al_truthy(xa_raw_f64_struct_p(st, mod_)) {
                let nf = xa_typ_struct_nf(st, mod_);
                (numberp(nf) && (ci <= nf))
            } else {
                None
            }
        } else {
            None
        }
    } else if (((argc == 2) && (hname == "f64-vec-ref")) ||
        ((argc == 2) && (hname == "at") && (xa_expr_type(head(args), ctx, mod_) == "f64-vec"))) {
        let v = head(args);
        if symbolp(v) {
            if (xa_lex_lookup(v.to_string(), xa_fnctx_xfcenv(ctx))).is_none().is_none() {
                if (xa_expr_type(v, ctx, mod_) == "f64-vec") {
                    xa_f64_safe_fixexpr_p(nth(1, args), ctx, mod_)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if ((argc == 2) && ((hname == "vec-ref") || (hname == "at"))) {
        xa_f64_struct_vecref_p(head(args), nth(1, args), ctx, mod_)
    } else if ((argc >= 3) && ((hname == "+") || (hname == "*")) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
        let folded = xa_f64_left_fold((if (hname == "+") { sym("f64+") } else { sym("f64*") }), head(args), tail(args));
        xa_f64_unboxable_p(folded, ctx, mod_, depth)
    } else if ((argc == 2) &&
        ((hname == "f64+") ||
            (hname == "f64-") ||
            (hname == "f64*") ||
            (hname == "f64/") ||
            (((hname == "+") || (hname == "-") || (hname == "*") || (hname == "/")) &&
                al_truthy(xa_all_f64_p(args, ctx, mod_))))) {
        if (depth >= 7) {
            None
        } else {
            if al_truthy(xa_f64_unboxable_p(head(args), ctx, mod_, depth)) {
                xa_f64_unboxable_p(nth(1, args), ctx, mod_, (depth + 1))
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Determine whether an expression (local, struct getter, `$f64` ABI call, or `f64` op tree) can be evaluated unboxed into an XMM register.
pub fn xa_f64_unboxable_p(expr: Val, ctx: Val, mod_: Val, depth: Val) -> Val {
    if (depth > 7) {
        None
    } else if symbolp(expr) {
        let vname = expr.to_string();
        (
            (xa_lex_lookup(vname, xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
            (xa_lex_lookup(vname, xa_fnctx_xfcfix(ctx)) == "f64")
        )
    } else if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if symbolp(hd).is_none() {
            None
        } else {
            let hname = hd.to_string();
            let args = tail(expr);
            if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
                if pairp(xa_f64_struct_acc_idx(hname, args, ctx, mod_)) {
                    true
                } else {
                    if al_truthy(xa_cmod_o2_p(mod_)) {
                        if xa_fnctx_xfcleaf(ctx).is_none() {
                            if xa_cmod_xcmprof(mod_).is_none() {
                                if xa_cmod_sandbox_p(mod_).is_none() {
                                    if xa_trace_active_p(mod_).is_none() {
                                        if (xa_lex_lookup(hname, xa_fnctx_xfcenv(ctx))).is_none() {
                                            if (!(hname == xa_fnctx_xfcfn(ctx))) {
                                                if al_truthy(xa_o2_fn_f64abi_p(hname, mod_)) {
                                                    xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(hname, mod_), args, ctx, mod_, (depth + 1))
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
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            } else {
                xa_f64_unboxable_op_p(hname, args, xa_list_len(args), ctx, mod_, depth)
            }
        }
    }
}

/// Return the 0-based parameter index of a variable name in the current function's parameter list.
pub fn xa_pnames_find_idx(pname: Val, pnames: Val, idx: Val) -> Val {
    if pnames.is_none() {
        None
    } else if (head(pnames) == pname) {
        idx
    } else {
        xa_pnames_find_idx(pname, tail(pnames), (idx + 1))
    }
}

/// Count how many times a variable name is bound in the lexical environment (to detect shadowing).
pub fn xa_env_count_name(vname: Val, env: Val, cnt: Val) -> Val {
    if env.is_none() {
        cnt
    } else if (head(head(env)) == vname) {
        xa_env_count_name(vname, tail(env), (cnt + 1))
    } else {
        xa_env_count_name(vname, tail(env), cnt)
    }
}

/// Prove a local symbol refers directly to an unshadowed, immutable parameter whose entry guard already verified its raw struct tag/size.
pub fn xa_verified_raw_struct_param_p(s: Val, sub: Val, ci: Val, ctx: Val, mod_: Val) -> Val {
    if (symbolp(s).is_none() || numberp(ci).is_none() || (ci < 1)) {
        None
    } else {
        let fn_ = xa_fnctx_xfcfn(ctx);
        if (fn_.len() == 0) {
            None
        } else {
            let sname = s.to_string();
            if ((!(xa_avl_get(sname, xa_fnctx_xfcmut(ctx))).is_none()) ||
                (!(xa_avl_get(sname, xa_fnctx_xfcboxed(ctx))).is_none())) {
                None
            } else if (!(xa_env_count_name(sname, xa_fnctx_xfcenv(ctx), 0) == 1)) {
                None
            } else {
                let pidx = xa_pnames_find_idx(sname, xa_fnctx_xfcparams(ctx), 0);
                if pidx.is_none() {
                    None
                } else {
                    let parloc = nth(pidx, xa_fnctx_xfcparlocs(ctx));
                    let curloc = xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx));
                    if (curloc.is_none() || (!(al_truthy(xa_loc_eq_p(curloc, parloc))))) {
                        None
                    } else {
                        let pt = nth(pidx, xa_typ_fn_params(fn_, mod_));
                        let isok = (if (sub == 120) { xa_raw_f64_struct_p(pt, mod_) } else { xa_raw_i64_struct_p(pt, mod_) });
                        if (isok.is_none() || (!(xa_lex_lookup(sname, xa_fnctx_xfcfix(ctx)) == pt))) {
                            None
                        } else {
                            let nf = xa_typ_struct_nf(pt, mod_);
                            if (numberp(nf) && (ci <= nf)) {
                                curloc
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Emit a direct field load (and boxing) from an entry-verified raw `f64` or `i64` struct parameter without re-checking header tags.
pub fn xa_cg_raw_verified_ref(vloc: Val, sub: Val, ci: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isreg = ((head(vloc) == 0) && (nth(2, vloc) == 0));
    let fastreg = (if al_truthy(isreg) { nth(1, vloc) } else { 0 });
    let m0 = (if al_truthy(isreg) { mod_ } else { xa_emit_read_var(vloc, 0, mod_) });
    let off = (11 + ((ci - 1) * 8));
    if (sub == 120) {
        cons(ctx, xa_emit(m0, movsd_xm(0, fastreg, off), xa_cg_f64_box_xmm0, xa_finish_tail(intail, ctx)))
    } else {
        let lp = xa_cmod_label(".Ld", m0);
        let ldone = head(lp);
        let __th_1 = xa_emit(tail(lp), mov_rm(0, fastreg, off));
        let __th_2 = xa_cg_raw_i64_box_rax(ldone, __th_1);
        let __th_3 = xa_finish_tail(intail, ctx, __th_2);
        cons(ctx, __th_3)
    }
}

/// Load an unboxed `f64` struct field directly into `dstxmm`, skipping header checks on verified params and emitting cold fallback otherwise.
pub fn xa_cg_f64_load_raw_field(s: Val, ci: Val, dstxmm: Val, ctx: Val, mod_: Val) -> Val {
    let vloc = xa_verified_raw_struct_param_p(s, 120, ci, ctx, mod_);
    if vloc.is_none().is_none() {
        let isreg = ((head(vloc) == 0) && (nth(2, vloc) == 0));
        let fastreg = (if al_truthy(isreg) { nth(1, vloc) } else { 0 });
        let m0 = (if al_truthy(isreg) { mod_ } else { xa_emit_read_var(vloc, 0, mod_) });
        let off = (11 + ((ci - 1) * 8));
        cons(ctx, xa_emit(m0, movsd_xm(dstxmm, fastreg, off)))
    } else {
        let loc = xa_lex_lookup(s.to_string(), xa_fnctx_xfcenv(ctx));
        let isreg = ((head(loc) == 0) && (nth(2, loc) == 0));
        let fastreg = (if al_truthy(isreg) { nth(1, loc) } else { 0 });
        let m0 = (if al_truthy(isreg) { mod_ } else { xa_emit_read_var(loc, 0, mod_) });
        let lp1 = xa_cmod_label(".Lrf", m0);
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Lrd", tail(lp1));
        let ldone = head(lp2);
        cons(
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
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![1, 7, fastreg]),
                xa_cmod_emit_cold(vec![4, 6, (ci * 8)]),
                xa_cmod_emit_cold(vec![9, "rt_b_vec_ref"]),
                xa_cmod_emit_cold(vec![14, 1, 0, -5]),
                xa_cmod_emit_cold(vec![13, 1, 7]),
                xa_cmod_emit_cold(vec![5, "ne", "rt_err_type"]),
                xa_cmod_emit_cold(vec![2, 1, 0, -5]),
                xa_cmod_emit_cold(vec![31, 1, 248]),
                xa_cmod_emit_cold(vec![10, 1, 216]),
                xa_cmod_emit_cold(vec![5, "ne", "rt_err_type"]),
                xa_cmod_emit_cold(vec![2, 0, 0, 3]),
                xa_cmod_emit_cold(vec![79, dstxmm, 0]),
                xa_cmod_emit_cold(vec![7, ldone])
            )
        )
    }
}

/// Emit SSE2/XMM instructions for unboxed `f64` operations (`+`/`-`/`*`/`/`/`sqrt`, struct/vec loads, `f64` casts, and `$f64` ABI calls).
pub fn xa_cg_f64_unboxed_op(hname: Val, args: Val, dstxmm: Val, ctx: Val, mod_: Val) -> Val {
    let acc_ci = if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
        xa_f64_struct_acc_idx(hname, args, ctx, mod_)
    } else {
        None
    };
    if pairp(acc_ci) {
        if al_eq(head(acc_ci), sym("raw")) {
            xa_cg_f64_load_raw_field(head(args), tail(acc_ci), dstxmm, ctx, mod_)
        } else {
            cons(
                ctx,
                xa_emit(
                    mod_,
                    xa_emit_atom_into(head(args), 0, ctx),
                    mov_rm(0, 0, (11 + (tail(acc_ci) * 8))),
                    mov_rm(0, 0, 3),
                    movq_xr(dstxmm, 0)
                )
            )
        }
    } else if ((xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() &&
        al_truthy(xa_o2_fn_f64abi_p(hname, mod_))) {
        let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
        let flbl = xa_fn_lbl_of(head(frec), hname, mod_);
        xa_cg_f64abi_call_emit(flbl, xa_typ_fn_params(hname, mod_), args, dstxmm, dstxmm, None, None, ctx, mod_)
    } else if (hname == "__xa_raw_f64_ref") {
        xa_cg_f64_load_raw_field(head(args), nth(1, args), dstxmm, ctx, mod_)
    } else if ((hname == "quote") && f64p(head(args))) {
        let __th_1 = mod_;
        let __th_2 = xa_cg_quote_into(head(args), 0, __th_1);
        let __th_3 = xa_cmod_emit(vec![2, 0, 0, 3], __th_2);
        let __th_4 = xa_cmod_emit(vec![79, dstxmm, 0], __th_3);
        cons(ctx, __th_4)
    } else if (hname == "f64") {
        let a0 = head(args);
        if (numberp(a0) && al_truthy(xa_fixnum_fits(a0))) {
            let m1 = xa_emit(mod_, mov_ri(0, a0));
            cons(ctx, xa_emit(m1, cvtsi2sd_xr(dstxmm, 0)))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(a0, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), sar_ri(0, 3));
            cons(ctx1, xa_emit(m1, cvtsi2sd_xr(dstxmm, 0)))
        }
    } else if ((hname == "f64-vec-ref") ||
        ((hname == "at") && (xa_expr_type(head(args), ctx, mod_) == "f64-vec"))) {
        xa_cg_f64_vecref_unboxed(head(args), nth(1, args), dstxmm, ctx, mod_)
    } else if ((hname == "vec-ref") || (hname == "at")) {
        let ci = nth(1, args);
        if al_truthy(xa_raw_f64_struct_p(xa_expr_type(head(args), ctx, mod_), mod_)) {
            xa_cg_f64_load_raw_field(head(args), ci, dstxmm, ctx, mod_)
        } else {
            cons(
                ctx,
                xa_emit(
                    mod_,
                    xa_emit_atom_into(head(args), 0, ctx),
                    mov_rm(0, 0, (11 + (ci * 8))),
                    mov_rm(0, 0, 3),
                    movq_xr(dstxmm, 0)
                )
            )
        }
    } else if ((xa_list_len(args) >= 3) && ((hname == "+") || (hname == "*"))) {
        let folded = xa_f64_left_fold((if (hname == "+") { sym("f64+") } else { sym("f64*") }), head(args), tail(args));
        xa_cg_f64_unboxed(folded, dstxmm, ctx, mod_)
    } else if (hname == "f64sqrt") {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(head(args), dstxmm, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(ctx1, xa_emit(tail(r1), sqrtsd_xx(dstxmm, dstxmm)))
    } else {
        let sseop = (if ((hname == "f64+") || (hname == "+")) { 86 } else { (if ((hname == "f64-") || (hname == "-")) { 87 } else { (if ((hname == "f64*") || (hname == "*")) { 88 } else { 89 }) }) });
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(head(args), dstxmm, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let r2 = xa_cg_f64_unboxed(nth(1, args), (dstxmm + 1), ctx1, tail(r1));
        let ctx2 = xa_ctx_restore_car(saved, r2);
        cons(ctx2, xa_cmod_emit(vec![sseop, dstxmm, (dstxmm + 1)], tail(r2)))
    }
}

/// Evaluate an unboxable `f64` expression into `dstxmm`, reading unboxed XMM locals, unboxing boxed locals, or dispatching ops.
pub fn xa_cg_f64_unboxed(expr: Val, dstxmm: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(expr) {
        let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
        if (head(loc) == 3) {
            cons(ctx, xa_emit(mod_, movsd_xx(dstxmm, nth(1, loc))))
        } else if ((head(loc) == 0) && (nth(2, loc) == 0)) {
            let m1 = xa_emit(mod_, mov_rm(0, nth(1, loc), 3));
            cons(ctx, xa_emit(m1, movq_xr(dstxmm, 0)))
        } else {
            cons(ctx, xa_emit(mod_, xa_emit_read_var(loc, 0), mov_rm(0, 0, 3), movq_xr(dstxmm, 0)))
        }
    } else {
        xa_cg_f64_unboxed_op(head(expr).to_string(), tail(expr), dstxmm, ctx, mod_)
    }
}

/// Emit an unboxed `f64-vec-ref` directly into `dstxmm` with BCE bounds-check elision and negative-index support.
pub fn xa_cg_f64_vecref_unboxed(v: Val, i: Val, dstxmm: Val, ctx: Val, mod_: Val) -> Val {
    let inb = xa_bce_inbounds_p(v, i, ctx, mod_);
    if (numberp(i) && (i >= 0) && (i <= 268435455)) {
        let m0 = xa_emit_atom_into(v, 0, ctx, mod_);
        cons(
            ctx,
            xa_emit(
                if al_truthy(inb) {
                    m0
                } else {
                    xa_emit(m0, mov_rm(1, 0, 3), cmp_ri(1, i), jcc("be", "rt_prim_oob"))
                },
                mov_rm(0, 0, (11 + (i * 8))),
                movq_xr(dstxmm, 0)
            )
        )
    } else {
        let pr = xa_cg_pair_args(v, i, ctx, mod_);
        let m3 = if al_truthy(inb) {
            tail(pr)
        } else {
            {
                let m1 = xa_emit(tail(pr), mov_rm(1, 7, 3), shl_ri(1, 3));
                let lp = xa_cmod_label(".Lfvp", m1);
                let lpos = head(lp);
                xa_emit(
                    xa_emit(tail(lp), cmp_ri(6, 0)),
                    jcc("ge", lpos),
                    add_rr(6, 1),
                    label(lpos),
                    cmp_rr(6, 1),
                    jcc("ae", "rt_prim_oob")
                )
            }
        };
        let m4 = xa_emit(m3, lea_rm(2, 7, 11));
        let m5 = xa_emit(m4, add_rr(2, 6));
        let m6 = xa_emit(m5, mov_rm(0, 2, 0));
        cons(head(pr), xa_emit(m6, movq_xr(dstxmm, 0)))
    }
}

/// Allocate a 16-byte tagged `f64` box (header 4312, tag 5) in the nursery from `xmm0` with a cold `rt_f64_box_slow` fallback.
pub fn xa_cg_f64_box_xmm0(mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Lfbs", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lfbd", tail(lp1));
    let ldone = head(lp2);
    xa_emit(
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
        xa_cmod_emit_cold(vec![0, lslow]),
        xa_cmod_emit_cold(vec![9, "rt_f64_box_slow"]),
        xa_cmod_emit_cold(vec![7, ldone])
    )
}

/// Recognize explicit `f64*` arithmetic, conversion, vector-ref, and comparison builtin names.
pub fn xa_f64_builtin_name_p(hname: Val) -> Val {
    (
        (hname == "f64+") ||
        (
            (hname == "f64-") ||
            (
                (hname == "f64*") ||
                (
                    (hname == "f64/") ||
                    (
                        (hname == "f64sqrt") ||
                        (
                            (hname == "f64") ||
                            (
                                (hname == "f64-vec-ref") ||
                                ((hname == "f64->int") || ((hname == "f64<") || ((hname == "f64>") || (hname == "f64="))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Emit unboxed `ucomisd` comparisons materializing `t`/`nil` in rax while preserving IEEE-754 NaN-false semantics.
pub fn xa_cg_f64_cmp_val(hname: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_f64_unboxed(e1, 0, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let r2 = xa_cg_f64_unboxed(e2, 1, ctx1, tail(r1));
    let ctx2 = xa_ctx_restore_car(saved, r2);
    let m0 = tail(r2);
    if (hname == "f64<") {
        let m1 = xa_emit(m0, ucomisd_xx(1, 0));
        cons(ctx2, xa_finish_tail(intail, ctx2, xa_emit_bool_cmov("a", m1)))
    } else if (hname == "f64>") {
        let m1 = xa_emit(m0, ucomisd_xx(0, 1));
        cons(ctx2, xa_finish_tail(intail, ctx2, xa_emit_bool_cmov("a", m1)))
    } else {
        let lp = xa_cmod_label(".Lfev", m0);
        let ldone = head(lp);
        cons(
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
    }
}

/// Compile `f64` builtins using unboxed XMM evaluation + boxing whenever operands unbox, else falling back to runtime helpers.
pub fn xa_cg_f64_builtin(hname: Val, binfo: Val, args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let barity = head(binfo);
    if (numberp(barity) && (barity >= 0) && (!(argc == barity))) {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, call("rt_err_arity"))))
    } else if ((argc == 1) && (hname == "f64->int")) {
        if al_truthy(xa_f64_unboxable_p(head(args), ctx, mod_, 0)) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64_unboxed(head(args), 0, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), call("rt_f64_xmm0_to_int"));
            cons(ctx1, xa_finish_tail(intail, ctx1, m1))
        } else {
            xa_cg_fixed1(nth(1, binfo), args, intail, ctx, mod_)
        }
    } else if ((argc == 2) && ((hname == "f64<") || (hname == "f64>") || (hname == "f64="))) {
        if (al_truthy(xa_f64_unboxable_p(head(args), ctx, mod_, 0)) &&
            al_truthy(xa_f64_unboxable_p(nth(1, args), ctx, mod_, 1))) {
            xa_cg_f64_cmp_val(hname, head(args), nth(1, args), intail, ctx, mod_)
        } else {
            xa_cg_fixed2(nth(1, binfo), args, intail, ctx, mod_)
        }
    } else if al_truthy(xa_f64_unboxable_op_p(hname, args, argc, ctx, mod_, 0)) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(cons(string_to_symbol(hname), args), 0, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_cg_f64_box_xmm0(tail(r1));
        cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    } else if (argc == 1) {
        xa_cg_fixed1(nth(1, binfo), args, intail, ctx, mod_)
    } else {
        xa_cg_fixed2(nth(1, binfo), args, intail, ctx, mod_)
    }
}

/// Flatten prefix arguments and trailing `(list ...)` elements from an `apply` call into a direct argument list.
pub fn xa_cg_apply_spread_args(args: Val, acc: Val) -> Val {
    if tail(args).is_none() {
        xa_append_fast(reverse(acc), tail(head(args)))
    } else {
        xa_cg_apply_spread_args(tail(args), cons(head(args), acc))
    }
}

/// True when `(apply fn p... (list ...))` targets an unshadowed known user function with matching spread arity.
pub fn xa_cg_apply_direct_fn_p(args: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xa_proper_list_p(args)) &&
        symbolp(head(args)) &&
        (!head(args).is_none()) &&
        (!(al_eq(head(args), true)))) {
        let fnm = head(args).to_string();
        let l = head(reverse(args));
        if (!al_truthy(xa_bi_alias_p(fnm))) {
            if (xa_lex_lookup(fnm, xa_fnctx_xfcenv(ctx))).is_none() {
                if pairp(l) {
                    if al_truthy(xa_proper_list_p(l)) {
                        if symbolp(head(l)) {
                            if (head(l).to_string() == "list") {
                                if al_truthy(xa_unshadowed_builtin_p("list", ctx, mod_)) {
                                    {
                                        let frec = xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod_));
                                        ((!frec.is_none()) && (xa_list_len(xa_cg_apply_spread_args(tail(args), None)) == nth(1, frec)))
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

/// Compile `(apply fn arg ... list)`, lowering known-fn `(list ...)` tail calls directly and using `xa-cg-apply-tail` for O(1) tail calls.
pub fn xa_cg_apply_builtin_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if ((intail == true) && al_truthy(xa_cg_apply_direct_fn_p(args, ctx, mod_))) {
        let fnm = head(args).to_string();
        let frec = xa_sb_get_val(fnm, xa_cmod_xcmfuns(mod_));
        let sargs = xa_cg_apply_spread_args(tail(args), None);
        xa_cg_defun_call(fnm, frec, sargs, intail, ctx, mod_)
    } else {
        let argc = xa_list_len(args);
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(argc, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let topsl = ((base + argc) - 1);
        let ev = xa_cg_eval_args_rev_slots(args, topsl, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(saved, ev);
        let m0 = xa_clear_mv_if2(intail, tail(ev));
        let m1 = xa_emit(m0, mov_ri(7, argc));
        let m2 = xa_emit(m1, lea_rm(6, 5, xa_slot_off(topsl)));
        let tg = xa_cg_tail_guard_code(xa_cmod_retguard(m2), xa_cg_scalar_return_p(ctx2, m2));
        if ((intail == true) &&
            (argc >= 2) &&
            (!(al_eq(tg, sym("unsupported")))) &&
            xa_cmod_xcmprof(m2).is_none() &&
            xa_fnctx_xfcleaf(ctx2).is_none()) {
            xa_cg_apply_tail(argc, topsl, tg, ctx2, m2)
        } else {
            let m3 = xa_emit(m2, call("rt_b_apply"));
            if (intail == 2) {
                cons(ctx2, m3)
            } else {
                cons(ctx2, xa_finish_tail(intail, ctx2, m3))
            }
        }
    }
}

/// Tail-position apply: rt_apply_tp stages a fixed-arity closure call into the argument registers (r10 = closure);
/// the frame is then torn down and entered with a jump (or via rt_tail_guard when a return-type guard or
/// single-value truncation applies), keeping tail apply O(1) stack. Anything declined falls back to rt_b_apply.
pub fn xa_cg_apply_tail(argc: Val, topsl: Val, tg: Val, ctx: Val, mod_: Val) -> Val {
    let lp = xa_cmod_label(".Lap_fb_", mod_);
    let lfb = head(lp);
    let lp2 = xa_cmod_label(".Lap_mv_", tail(lp));
    let lmv = head(lp2);
    let m1 = xa_emit(
        xa_emit(tail(lp2), call("rt_apply_tp")),
        cmp_ri(0, 0),
        jcc("e", lfb),
        mov_rm(11, 10, 4),
        mov_rm(15, 5, -32),
        mov_rm(14, 5, -24),
        mov_rm(3, 5, -16),
        mov_rr(4, 5),
        pop(5)
    );
    let m2 = if tg.is_none() {
        xa_emit(m1, jmp_r(11))
    } else {
        xa_emit(m1, mov_ri(0, tg), jmp("rt_tail_guard"))
    };
    let m3 = xa_emit(m2, label(lfb), mov_ri(7, argc), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_apply"));
    let m4 = if tg.is_none() {
        xa_emit(
            m3,
            mov_rgs(9, 224),
            cmp_rr(9, 4),
            jcc("ne", lmv),
            lea_rm(9, 5, 16),
            mov_gsr(224, 9),
            label(lmv)
        )
    } else {
        m3
    };
    cons(ctx, xa_finish_tail(true, ctx, m4))
}

/// Emit a 0-argument runtime helper call and finalize tail position.
pub fn xa_cg_fixed0(flbl: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let m1 = xa_emit(mod_, call(flbl));
    cons(ctx, xa_finish_tail(intail, ctx, m1))
}

/// Emit a 1-argument runtime helper call (staging arg in `rdi`), using the atomic fast path when applicable.
pub fn xa_cg_fixed1(flbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let arg0 = head(args);
    if al_truthy(xa_atom_p(arg0)) {
        xa_cg_fixed1_atom(flbl, arg0, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg0, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rr(7, 0)), call(flbl), xa_finish_tail(intail, ctx1)))
    }
}

/// Fast path loading an atomic single argument directly into `rdi` before calling a runtime helper.
pub fn xa_cg_fixed1_atom(flbl: Val, arg0: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, xa_emit_atom_into(arg0, 7, ctx), call(flbl), xa_finish_tail(intail, ctx)))
}

/// Emit a 2-argument runtime helper call with operands evaluated into `rdi` and `rsi`.
pub fn xa_cg_fixed2(flbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod_);
    let m1 = xa_emit(tail(pr), call(flbl));
    cons(head(pr), xa_finish_tail(intail, head(pr), m1))
}

/// Check whether an atomic expression is pure, non-mutable, and guaranteed not to trap as an unbound global.
pub fn xa_cg_atom_pure_local_p(expr: Val, ctx: Val) -> Val {
    if (expr.is_none() || numberp(expr) || stringp(expr)) {
        true
    } else if symbolp(expr) {
        let sname = expr.to_string();
        (
            (xa_lex_lookup(sname, xa_fnctx_xfcenv(ctx))).is_none().is_none() &&
            (
                (xa_avl_get(sname, xa_fnctx_xfcmut(ctx))).is_none() &&
                (xa_avl_get(sname, xa_fnctx_xfcboxed(ctx))).is_none()
            )
        )
    } else if (pairp(expr) && symbolp(head(expr)) && (head(expr).to_string() == "quote")) {
        true
    } else {
        None
    }
}

/// Evaluate 3 arguments into `rdi` (7), `rsi` (6), `rdx` (2), avoiding stack spills when `a3` or both `(a1, a2)` are pure atoms.
pub fn xa_cg_load3_args(a1: Val, a2: Val, a3: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_in_p(a3, ctx)) {
        let pr = xa_cg_pair_args(a1, a2, ctx, mod_);
        let m1 = xa_emit_atom_into(a3, 2, head(pr), tail(pr));
        cons(head(pr), m1)
    } else if (al_truthy(xa_atom_in_p(a1, ctx)) &&
        al_truthy(xa_cg_atom_pure_local_p(a1, ctx)) &&
        al_truthy(xa_atom_in_p(a2, ctx)) &&
        al_truthy(xa_cg_atom_pure_local_p(a2, ctx))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r3 = xa_cg_expr(a3, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r3);
        let __th_1 = xa_emit(tail(r3), mov_rr(2, 0));
        let __th_2 = xa_emit_atom_into(a1, 7, ctx1, __th_1);
        let __th_3 = xa_emit_atom_into(a2, 6, ctx1, __th_2);
        cons(ctx1, __th_3)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(2, ctx);
        let s0 = head(sp);
        let s1 = (s0 + 1);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(a1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr(a2, None, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2);
        let m2 = xa_emit(tail(r2), mov_mr(5, xa_slot_off(s1), 0));
        let r3 = xa_cg_expr(a3, None, ctx3, m2);
        let ctx4 = xa_ctx_restore_car(saved, r3);
        cons(
            ctx4,
            xa_emit(
                xa_emit(tail(r3), mov_rr(2, 0)),
                mov_rm(7, 5, xa_slot_off(s0)),
                mov_rm(6, 5, xa_slot_off(s1))
            )
        )
    }
}

/// Emit an `-O2` inline nursery fast path for FBIP `i64-vec-set` / `put`, falling back to cold `rt_fbip_i64_vec_set` when tenured/OOB/negative.
pub fn xa_cg_inline_fbip_i64vecset(a1: Val, a2: Val, a3: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isi64v = (xa_expr_type(a1, ctx, mod_) == "i64-vec");
    let ifix = xa_expr_fixnum_p(a2, ctx, mod_);
    let vfix = xa_expr_fixnum_p(a3, ctx, mod_);
    let inb = xa_bce_inbounds_p(a1, a2, ctx, mod_);
    let pr = xa_cg_load3_args(a1, a2, a3, ctx, mod_);
    let ctx1 = head(pr);
    let lp1 = xa_cmod_label(".Ls", tail(pr));
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let m1 = xa_cg_i64vec_tag5_chk(isi64v, 7, lslow, tail(lp2));
    let m2 = (if al_truthy(ifix) { m1 } else { xa_emit(m1, test_ri(6, 7), jcc("ne", lslow)) });
    let m3 = (if al_truthy(vfix) { m2 } else { xa_emit(m2, test_ri(2, 7), jcc("ne", lslow)) });
    let m4 = xa_emit(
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
    );
    let m5 = if al_truthy(inb) {
        m4
    } else {
        xa_emit(m4, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
    };
    cons(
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
            xa_cmod_emit_cold(vec![0, lslow]),
            xa_cmod_emit_cold(vec![9, "rt_fbip_i64_vec_set"]),
            xa_cmod_emit_cold(vec![7, ldone]),
            xa_finish_tail(intail, ctx1)
        )
    )
}

/// Emit a 3-argument runtime helper call (`rdi`, `rsi`, `rdx`), specializing `-O2` FBIP `i64-vec-set` inline and avoiding unnecessary spills.
pub fn xa_cg_fixed3(flbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let a1 = head(args);
    let a2 = nth(1, args);
    let a3 = nth(2, args);
    if (al_truthy(xa_cmod_o2_p(mod_)) &&
        (flbl == "rt_fbip_i64_vec_set") &&
        xa_fnctx_xfcleaf(ctx).is_none()) {
        xa_cg_inline_fbip_i64vecset(a1, a2, a3, intail, ctx, mod_)
    } else {
        let pr = xa_cg_load3_args(a1, a2, a3, ctx, mod_);
        let m1 = xa_emit(tail(pr), call(flbl));
        cons(head(pr), xa_finish_tail(intail, head(pr), m1))
    }
}

/// Emit a 4-argument runtime helper call (`rdi`, `rsi`, `rdx`, `rcx`), spilling earlier args when args 3-4 are non-atomic.
pub fn xa_cg_fixed4(flbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let a1 = head(args);
    let a2 = nth(1, args);
    let a3 = nth(2, args);
    let a4 = nth(3, args);
    if (al_truthy(xa_atom_in_p(a3, ctx)) && al_truthy(xa_atom_in_p(a4, ctx))) {
        xa_cg_fixed4_atoms(flbl, a1, a2, a3, a4, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(3, ctx);
        let s0 = head(sp);
        let s1 = (s0 + 1);
        let s2 = (s0 + 2);
        let ctx1 = tail(sp);
        let r1 = xa_cg_expr(a1, None, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(s0), 0));
        let r2 = xa_cg_expr(a2, None, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2);
        let m2 = xa_emit(tail(r2), mov_mr(5, xa_slot_off(s1), 0));
        let r3 = xa_cg_expr(a3, None, ctx3, m2);
        let ctx4 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r3);
        let m3 = xa_emit(tail(r3), mov_mr(5, xa_slot_off(s2), 0));
        let r4 = xa_cg_expr(a4, None, ctx4, m3);
        let ctx5 = xa_ctx_restore_car(saved, r4);
        cons(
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
    }
}

/// Fast path for 4-argument runtime calls when arguments 3 and 4 are atomic.
pub fn xa_cg_fixed4_atoms(flbl: Val, a1: Val, a2: Val, a3: Val, a4: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(a1, a2, ctx, mod_);
    let ctx1 = head(pr);
    let __th_1 = pr;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_emit_atom_into(a3, 2, ctx1, __th_2);
    let __th_4 = xa_emit_atom_into(a4, 1, ctx1, __th_3);
    let __th_5 = xa_cmod_emit(vec![9, flbl], __th_4);
    let __th_6 = xa_finish_tail(intail, ctx1, __th_5);
    cons(ctx1, __th_6)
}

/// Emit a variadic runtime builtin call passing argc in `rdi` and a pointer to reverse-order spilled args in `rsi`.
pub fn xa_cg_variadic_builtin(flbl: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let argc = xa_list_len(args);
    if (argc == 0) {
        xa_cg_variadic0(flbl, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(argc, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let topsl = ((base + argc) - 1);
        let ev = xa_cg_eval_args_rev_slots(args, topsl, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(saved, ev);
        cons(
            ctx2,
            xa_emit(
                xa_emit(tail(ev), mov_ri(7, argc)),
                lea_rm(6, 5, xa_slot_off(topsl)),
                call(flbl),
                xa_finish_tail(intail, ctx2)
            )
        )
    }
}

/// Fast path for 0-argument calls to variadic runtime builtins (`rdi = 0`, `rsi = 0`).
pub fn xa_cg_variadic0(flbl: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, mov_ri(7, 0), mov_ri(6, 0), call(flbl), xa_finish_tail(intail, ctx)))
}

/// Emit one inline `car`/`cdr` dereference step (passing `nil` through, checking tag 1, and cold-calling on type error).
pub fn xa_cg_carcdr_step(off: Val, slowlbl: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Ld", mod_);
    let ldone = head(lp1);
    let lp2 = xa_cmod_label(".Ls", tail(lp1));
    let lslow = head(lp2);
    xa_emit(
        xa_emit(tail(lp2), cmp_ri(0, 7)),
        jcc("e", ldone),
        lea_rm(1, 0, -1),
        test_ri(1, 7),
        jcc("ne", lslow),
        mov_rm(0, 0, off),
        label(ldone),
        xa_cmod_emit_cold(vec![0, lslow]),
        xa_cmod_emit_cold(vec![1, 7, 0]),
        xa_cmod_emit_cold(vec![9, slowlbl]),
        xa_cmod_emit_cold(vec![7, ldone])
    )
}

/// Emit one inline `car`/`cdr` dereference step for a value already proven non-nil (omitting the `cmp rax, 7` guard).
pub fn xa_cg_carcdr_step_nonnil(off: Val, slowlbl: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Ld", mod_);
    let ldone = head(lp1);
    let lp2 = xa_cmod_label(".Ls", tail(lp1));
    let lslow = head(lp2);
    xa_emit(
        tail(lp2),
        lea_rm(1, 0, -1),
        test_ri(1, 7),
        jcc("ne", lslow),
        mov_rm(0, 0, off),
        label(ldone),
        xa_cmod_emit_cold(vec![0, lslow]),
        xa_cmod_emit_cold(vec![1, 7, 0]),
        xa_cmod_emit_cold(vec![9, slowlbl]),
        xa_cmod_emit_cold(vec![7, ldone])
    )
}

/// Emit inline `car` or `cdr`, eliding tag checks on proven `pair` and nil checks on proven non-nil locals.
pub fn xa_cg_inline_carcdr(off: Val, slowlbl: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ispair = (xa_expr_type(arg, ctx, mod_) == "pair");
    let isnonnil = (if al_truthy(ispair) { None } else { xa_bce_nonnil_p(arg, ctx) });
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m1 = (if al_truthy(ispair) { xa_emit(tail(r1), mov_rm(0, 0, off)) } else { (if al_truthy(isnonnil) { xa_cg_carcdr_step_nonnil(off, slowlbl, tail(r1)) } else { xa_cg_carcdr_step(off, slowlbl, tail(r1)) }) });
    cons(ctx1, xa_finish_tail(intail, ctx1, m1))
}

/// Emit fused two-step inline `caar`/`cadr`/`cdar`/`cddr` dereferences without intermediate function calls.
pub fn xa_cg_inline_carcdr2(off1: Val, slow1: Val, off2: Val, slow2: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let ispair = (xa_expr_type(arg, ctx, mod_) == "pair");
    let isnonnil = (if al_truthy(ispair) { None } else { xa_bce_nonnil_p(arg, ctx) });
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let __th_1 = (if al_truthy(ispair) { xa_emit(tail(r1), mov_rm(0, 0, off1)) } else { (if al_truthy(isnonnil) { xa_cg_carcdr_step_nonnil(off1, slow1, tail(r1)) } else { xa_cg_carcdr_step(off1, slow1, tail(r1)) }) });
    let __th_2 = xa_cg_carcdr_step(off2, slow2, __th_1);
    let __th_3 = xa_finish_tail(intail, ctx1, __th_2);
    cons(ctx1, __th_3)
}

/// Unroll `(nth k lst)` inline for constant indices `0 <= k <= 7`, falling back to `rt_b_nth` otherwise.
pub fn xa_cg_try_inline_nth_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let k = head(args);
    let lst = nth(1, args);
    if (numberp(k) && (k >= 0) && (k <= 7)) {
        xa_cg_inline_nth(k, lst, intail, ctx, mod_)
    } else {
        xa_cg_fixed2("rt_b_nth", args, intail, ctx, mod_)
    }
}

/// Emit `k` unrolled pair-tag checks and `cdr` loads for inline `(nth k lst)`.
pub fn xa_cg_nth_cdr_steps(k: Val, lnil: Val, mod_: Val) -> Val {
    if (k <= 0) {
        mod_
    } else {
        xa_emit(
            mod_,
            lea_rm(1, 0, -1),
            test_ri(1, 7),
            jcc("ne", lnil),
            mov_rm(0, 0, 15),
            xa_cg_nth_cdr_steps((k - 1), lnil)
        )
    }
}

/// Compile `(nth k lst)` for small constant `k` into unrolled `cdr` steps followed by `car`, returning `nil` if the list ends early.
pub fn xa_cg_inline_nth(k: Val, lst: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(lst, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let lp1 = xa_cmod_label(".Ln", tail(r1));
    let lnil = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let __th_1 = lp2;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_cg_nth_cdr_steps(k, lnil, __th_2);
    let __th_4 = xa_cmod_emit(vec![14, 1, 0, -1], __th_3);
    let __th_5 = xa_cmod_emit(vec![13, 1, 7], __th_4);
    let __th_6 = xa_cmod_emit(vec![5, "ne", lnil], __th_5);
    let __th_7 = xa_cmod_emit(vec![2, 0, 0, 7], __th_6);
    let __th_8 = xa_cmod_emit(vec![7, ldone], __th_7);
    let __th_9 = xa_cmod_emit(vec![0, lnil], __th_8);
    let __th_10 = xa_cmod_emit(vec![4, 0, 7], __th_9);
    let __th_11 = xa_cmod_emit(vec![0, ldone], __th_10);
    let __th_12 = xa_finish_tail(intail, ctx1, __th_11);
    cons(ctx1, __th_12)
}

/// Materialize a Lisp boolean (`rt_val_t` vs `nil` = 7) into rax from CPU flags using branchless `cmovcc`.
pub fn xa_emit_bool_cmov(cc: Val, mod_: Val) -> Val {
    xa_emit(mod_, mov_ri(0, 7), mov_rrip(1, "rt_val_t"), cmovcc(cc, 0, 1))
}

/// Emit the branchless `cmovcc` boolean materialization sequence into the cold code buffer.
pub fn xa_emit_bool_cmov_cold(cc: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_cmod_emit_cold(vec![4, 0, 7], __th_1);
    let __th_3 = xa_cmod_emit_cold(vec![16, 1, "rt_val_t"], __th_2);
    xa_cmod_emit_cold(vec![76, cc, 0, 1], __th_3)
}

/// Emit inline `(null x)` / `(not x)` comparing rax against `nil` (7) and selecting boolean via `cmov`.
pub fn xa_cg_inline_null_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let __th_1 = xa_emit(tail(r1), cmp_ri(0, 7));
    let __th_2 = xa_emit_bool_cmov("e", __th_1);
    let __th_3 = xa_finish_tail(intail, ctx1, __th_2);
    cons(ctx1, __th_3)
}

/// Canonicalize inferred expression types into coarse runtime tag kinds for static predicate folding.
pub fn xa_static_type_kind(ty: Val, mod_: Val) -> Val {
    if (ty == 1) {
        "num"
    } else if stringp(ty).is_none() {
        None
    } else if ((ty == "bool") || (ty == "list")) {
        None
    } else if ((ty == "str") || (ty == "sym") || (ty == "pair") || (ty == "fn")) {
        ty
    } else if ((ty == "f64-vec") || (ty == "vec") || (ty == "map") || (ty == "slice")) {
        ty
    } else if ((ty == "f64") || (ty == "pid") || (ty == "i64-vec")) {
        ty
    } else if ((ty == "f32-vec") || (ty == "i32-vec") || (ty == "u8-vec")) {
        ty
    } else if al_truthy(xa_raw_f64_struct_p(ty, mod_)) {
        "raw-f64-struct"
    } else if al_truthy(xa_raw_i64_struct_p(ty, mod_)) {
        "raw-i64-struct"
    } else if (al_truthy(xa_adt_type_p(ty, mod_)) || numberp(xa_typ_struct_nf(ty, mod_))) {
        "vec"
    } else {
        None
    }
}

/// Statically fold low-tag predicates (`pairp`, `stringp`, `symbolp`, `functionp`) on atomic operands to `1`/`0` when type is known.
pub fn xa_static_tagp_fold(tag: Val, arg: Val, ctx: Val, mod_: Val) -> Val {
    if xa_atom_p(arg).is_none() {
        None
    } else {
        let k = xa_static_type_kind(xa_expr_type(arg, ctx, mod_), mod_);
        if k.is_none() {
            None
        } else if (tag == 1) {
            if (k == "pair") {
                1
            } else {
                0
            }
        } else if (tag == 2) {
            if (k == "str") {
                1
            } else {
                0
            }
        } else if (tag == 3) {
            if (k == "sym") {
                1
            } else {
                0
            }
        } else if (tag == 4) {
            if (k == "fn") {
                1
            } else {
                0
            }
        } else {
            None
        }
    }
}

/// Statically fold `numberp` on atomic operands to `1` or `0` when the operand's runtime kind is known.
pub fn xa_static_nump_fold(arg: Val, ctx: Val, mod_: Val) -> Val {
    if xa_atom_p(arg).is_none() {
        None
    } else {
        let k = xa_static_type_kind(xa_expr_type(arg, ctx, mod_), mod_);
        if k.is_none() {
            None
        } else if (k == "num") {
            1
        } else {
            0
        }
    }
}

/// Statically fold tag-5 heap subtag predicates (`vecp`, `mapp`, `f64p`, typed-vec predicates, etc.) on atomic operands.
pub fn xa_static_tag5p_fold(sub: Val, arg: Val, ctx: Val, mod_: Val) -> Val {
    if xa_atom_p(arg).is_none() {
        None
    } else {
        let k = xa_static_type_kind(xa_expr_type(arg, ctx, mod_), mod_);
        if k.is_none() {
            None
        } else if (sub == 104) {
            if ((k == "vec") || (k == "raw-f64-struct") || (k == "raw-i64-struct")) {
                1
            } else {
                0
            }
        } else if (sub == 168) {
            if (k == "map") {
                1
            } else {
                0
            }
        } else if (sub == 200) {
            if (k == "slice") {
                1
            } else {
                0
            }
        } else if (sub == 216) {
            if (k == "f64") {
                1
            } else {
                0
            }
        } else if (sub == 72) {
            if (k == "pid") {
                1
            } else {
                0
            }
        } else if (sub == 136) {
            if (k == "i64-vec") {
                1
            } else {
                0
            }
        } else if (sub == 88) {
            if (k == "f32-vec") {
                1
            } else {
                0
            }
        } else if (sub == 184) {
            if (k == "i32-vec") {
                1
            } else {
                0
            }
        } else if (sub == 248) {
            if (k == "u8-vec") {
                1
            } else {
                0
            }
        } else if (sub == 56) {
            if (k == "f64-vec") {
                1
            } else {
                0
            }
        } else {
            None
        }
    }
}

/// Materialize a statically folded boolean constant (`rt_val_t` or `nil`) into rax and apply tail handling.
pub fn xa_cg_emit_static_bool(isone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let m1 = if (isone == 1) {
        xa_emit(mod_, mov_rrip(0, "rt_val_t"))
    } else {
        xa_emit(mod_, mov_ri(0, 7))
    };
    cons(ctx, xa_finish_tail(intail, ctx, m1))
}

/// Emit inline 3-bit low-tag predicate check (`pairp`/`stringp`/`symbolp`/`functionp`) with static folding.
pub fn xa_cg_inline_tagp(tag: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_tagp_fold(tag, arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_emit_static_bool(fold, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(r1), lea_rm(1, 0, (0 - tag))),
                test_ri(1, 7),
                xa_emit_bool_cmov("e"),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Emit branchless inline `numberp` testing both fixnum (tag 0) and bignum (tag 6) via two `cmov` instructions.
pub fn xa_cg_inline_nump_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_nump_fold(arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_emit_static_bool(fold, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(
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
    }
}

/// Emit a string low-tag (2) guard on rax jumping to `rt_bytes_notstr` unless statically known to be a string.
pub fn xa_cg_str_tag_chk_rax(isstr: Val, mod_: Val) -> Val {
    if al_truthy(isstr) {
        mod_
    } else {
        xa_emit(mod_, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    }
}

/// Emit a string low-tag (2) guard on rdi jumping to `rt_bytes_notstr` unless statically known to be a string.
pub fn xa_cg_str_tag_chk_rdi(isstr: Val, mod_: Val) -> Val {
    if al_truthy(isstr) {
        mod_
    } else {
        xa_emit(mod_, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    }
}

/// Compile 1-argument `(cat x)` / `(string-append x)` as a type-checked identity (zero-cost when already statically `str`).
pub fn xa_cg_cat1(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_expr_type(arg, ctx, mod_) == "str") {
        xa_cg_expr(arg, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_cg_str_tag_chk_rax(None, tail(r1));
        cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    }
}

/// Emit inline `string-length` loading the byte length at `[rax+6]` and tagging it, with cold fallback unless statically `str`.
pub fn xa_cg_inline_strlen_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isstr = (xa_expr_type(arg, ctx, mod_) == "str");
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    if al_truthy(isstr) {
        cons(ctx1, xa_emit(xa_emit(tail(r1), mov_rm(0, 0, 6)), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    } else {
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), lea_rm(1, 0, -2)),
                test_ri(1, 7),
                jcc("ne", lslow),
                mov_rm(0, 0, 6),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![1, 7, 0]),
                xa_cmod_emit_cold(vec![9, "rt_b_string_length"]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Emit a string low-tag guard on rax jumping to a local slow label unless statically proven `str`.
pub fn xa_cg_rax_str_chk(isstr: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isstr) {
        mod_
    } else {
        xa_emit(mod_, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", lslow))
    }
}

/// Emit inline `char-code` (fusing `(char-code (string-ref s i))` into `char-code-at` to avoid allocating a 1-char string).
pub fn xa_cg_inline_charcode_on(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(arg) &&
        symbolp(head(arg)) &&
        (head(arg).to_string() == "string-ref") &&
        (xa_list_len(tail(arg)) == 2) &&
        al_truthy(xa_unshadowed_builtin_p("string-ref", ctx, mod_))) {
        xa_cg_inline_cca_over(vec![nth(1, arg), nth(2, arg)], intail, ctx, mod_)
    } else {
        let isstr = (xa_expr_type(arg, ctx, mod_) == "str");
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let __th_1 = lp2;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_rax_str_chk(isstr, lslow, __th_2);
        let __th_4 = xa_cmod_emit(vec![2, 1, 0, 6], __th_3);
        let __th_5 = xa_cmod_emit(vec![10, 1, 0], __th_4);
        let __th_6 = xa_cmod_emit(vec![5, "le", lslow], __th_5);
        let __th_7 = xa_cmod_emit(vec![38, 0, 0, 14], __th_6);
        let __th_8 = xa_cmod_emit(vec![34, 0, 3], __th_7);
        let __th_9 = xa_cmod_emit(vec![0, ldone], __th_8);
        let __th_10 = xa_cmod_emit_cold(vec![0, lslow], __th_9);
        let __th_11 = xa_cmod_emit_cold(vec![1, 7, 0], __th_10);
        let __th_12 = xa_cmod_emit_cold(vec![9, "rt_b_char_code"], __th_11);
        let __th_13 = xa_cmod_emit_cold(vec![7, ldone], __th_12);
        let __th_14 = xa_finish_tail(intail, ctx1, __th_13);
        cons(ctx1, __th_14)
    }
}

/// Emit inline `string-ref` indexing directly into the preallocated 256-entry single-byte string table in `xa_bss_base`.
pub fn xa_cg_inline_sref_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let sexpr = head(args);
    let iexpr = nth(1, args);
    let isstr = (xa_expr_type(sexpr, ctx, mod_) == "str");
    let isidx = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod_);
    let ctx1 = head(pr);
    let lp1 = xa_cmod_label(".Ls", tail(pr));
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let __th_1 = lp2;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_cg_cca_str_chk(isstr, lslow, __th_2);
    let __th_4 = xa_cg_cca_idx_chk(isidx, lslow, __th_3);
    let __th_5 = xa_cmod_emit(vec![1, 1, 6], __th_4);
    let __th_6 = xa_cmod_emit(vec![36, 1, 3], __th_5);
    let __th_7 = xa_cmod_emit(vec![2, 2, 7, 6], __th_6);
    let __th_8 = xa_cmod_emit(vec![22, 1, 2], __th_7);
    let __th_9 = xa_cmod_emit(vec![5, "ae", lslow], __th_8);
    let __th_10 = xa_cmod_emit(vec![14, 2, 7, 14], __th_9);
    let __th_11 = xa_cmod_emit(vec![40, 1, 2, 1], __th_10);
    let __th_12 = xa_cmod_emit(vec![15, 2, "xa_bss_base"], __th_11);
    let __th_13 = xa_cmod_emit(vec![11, 2, 33280], __th_12);
    let __th_14 = xa_cmod_emit(vec![44, 0, 2, 1], __th_13);
    let __th_15 = xa_cmod_emit(vec![0, ldone], __th_14);
    let __th_16 = xa_cmod_emit_cold(vec![0, lslow], __th_15);
    let __th_17 = xa_cmod_emit_cold(vec![9, "rt_b_string_ref"], __th_16);
    let __th_18 = xa_cmod_emit_cold(vec![7, ldone], __th_17);
    let __th_19 = xa_finish_tail(intail, ctx1, __th_18);
    cons(ctx1, __th_19)
}

/// Match an unshadowed `(cons a b)` with atomic operands eligible for `-O2` batched 2-cons nursery allocation.
pub fn xa_o2_cons_call_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr) &&
        symbolp(head(expr)) &&
        (head(expr).to_string() == "cons") &&
        (xa_list_len(tail(expr)) == 2) &&
        al_truthy(xa_unshadowed_builtin_p("cons", ctx, mod_))) {
        if al_truthy(xa_atom_in_p(nth(1, expr), ctx)) {
            xa_atom_in_p(nth(2, expr), ctx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Emit a single 48-byte nursery bump allocation for nested `(cons (cons a b) c)` or `(cons a (cons b c))` at `-O2`.
pub fn xa_cg_cons2_batch(outerfirst: Val, a: Val, b: Val, c: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Ls", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lg", tail(lp1));
    let lgo = head(lp2);
    let m1 = xa_emit(tail(lp2), mov_rr(10, 12));
    let m2 = xa_emit(m1, lea_rm(0, 12, 48));
    let m3 = xa_emit(m2, cmp_rr(0, 13));
    let m4 = xa_emit(m3, jcc("a", lslow));
    let m5 = xa_emit(m4, mov_rr(12, 0));
    let m6 = xa_emit(m5, label(lgo));
    let m7 = xa_cmod_emit_cold(vec![0, lslow], m6);
    let m8 = xa_cmod_emit_cold(vec![4, 7, 48], m7);
    let m9 = xa_cmod_emit_cold(vec![9, "rt_alloc"], m8);
    let m10 = xa_cmod_emit_cold(vec![1, 10, 0], m9);
    let m11 = xa_cmod_emit_cold(vec![7, lgo], m10);
    let m12 = xa_emit(m11, mov_ri(1, 6152));
    let m13 = xa_emit(m12, mov_mr(10, 0, 1));
    if al_truthy(outerfirst) {
        cons(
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
    } else {
        cons(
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
    }
}

/// Emit inline 24-byte nursery bump allocation for `(cons a b)` (or 48-byte `-O2` pair batching) with cold `rt_cons_slow` fallback.
pub fn xa_cg_inline_cons_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let e0 = head(args);
    let e1 = nth(1, args);
    if (al_truthy(xa_cmod_o2_p(mod_)) &&
        al_truthy(xa_o2_cons_call_p(e0, ctx, mod_)) &&
        al_truthy(xa_atom_in_p(e1, ctx))) {
        xa_cg_cons2_batch(None, nth(1, e0), nth(2, e0), e1, intail, ctx, mod_)
    } else if (al_truthy(xa_cmod_o2_p(mod_)) &&
        al_truthy(xa_atom_in_p(e0, ctx)) &&
        al_truthy(xa_o2_cons_call_p(e1, ctx, mod_))) {
        xa_cg_cons2_batch(true, e0, nth(1, e1), nth(2, e1), intail, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e0, e1, ctx, mod_);
        let ctx3 = head(pr);
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        cons(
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
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![9, "rt_cons_slow"]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx3)
            )
        )
    }
}

/// Check that every expression in a list is syntactically atomic (`xa-atom-p`).
pub fn xa_all_atoms_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if xa_atom_p(head(xs)).is_none() {
        None
    } else {
        xa_all_atoms_p(tail(xs))
    }
}

/// Fill pre-allocated contiguous 24-byte cons cells for an atomic `(list ...)` batch, linking each cell's `cdr` to the next.
pub fn xa_cg_batch_list_fill(args: Val, off: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        mod_
    } else {
        let a0 = head(args);
        let rem = tail(args);
        let m1 = xa_emit(mod_, mov_mr(10, off, 1));
        let m2 = xa_emit_atom_into(a0, 0, ctx, m1);
        let m3 = xa_emit(m2, mov_mr(10, (off + 8), 0));
        if rem.is_none() {
            xa_cg_batch_list_last_at(off, m3)
        } else {
            let nextoff = (off + 25);
            xa_emit(
                m3,
                lea_rm(0, 10, nextoff),
                mov_mr(10, (off + 16), 0),
                xa_cg_batch_list_fill(rem, (off + 24), ctx)
            )
        }
    }
}

/// Terminate the final cons cell of a batched `(list ...)` allocation by storing `nil` (7) in its `cdr` slot.
pub fn xa_cg_batch_list_last_at(off: Val, mod_: Val) -> Val {
    let m1 = xa_emit(mod_, mov_ri(0, 7));
    xa_emit(m1, mov_mr(10, (off + 16), 0))
}

/// Allocate and initialize an atomic `(list ...)` of up to 6 elements with a single nursery bump check.
pub fn xa_cg_inline_list_batch(args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let totb = (argc * 24);
    let lp1 = xa_cmod_label(".Ls", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lg", tail(lp1));
    let lgo = head(lp2);
    cons(
        ctx,
        xa_emit(
            xa_emit(tail(lp2), mov_rr(10, 12)),
            lea_rm(0, 12, totb),
            cmp_rr(0, 13),
            jcc("a", lslow),
            mov_rr(12, 0),
            label(lgo),
            xa_cmod_emit_cold(vec![0, lslow]),
            xa_cmod_emit_cold(vec![4, 7, totb]),
            xa_cmod_emit_cold(vec![9, "rt_alloc"]),
            xa_cmod_emit_cold(vec![1, 10, 0]),
            xa_cmod_emit_cold(vec![7, lgo]),
            mov_ri(1, 6152),
            xa_cg_batch_list_fill(args, 0, ctx),
            lea_rm(0, 10, 1),
            xa_finish_tail(intail, ctx)
        )
    )
}

/// Compile `(list ...)` via `nil`, single `cons`, batched 2-6 atomic conses, or spilled reverse `rt_b_cons` loop.
pub fn xa_cg_inline_list(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 7))))
    } else {
        let argc = xa_list_len(args);
        if (argc == 1) {
            xa_cg_inline_cons_over(vec![head(args), None], intail, ctx, mod_)
        } else if ((argc <= 6) && al_truthy(xa_all_atoms_in_p(args, ctx))) {
            xa_cg_inline_list_batch(args, argc, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let sp = xa_ctx_alloc_slots(argc, ctx);
            let base = head(sp);
            let ctx1 = tail(sp);
            let ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod_);
            let ctx2 = xa_ctx_restore_car(saved, ev);
            let __th_1 = xa_emit(tail(ev), mov_ri(0, 7));
            let __th_2 = xa_cg_list_cons_loop_from(base, (argc - 1), __th_1);
            let __th_3 = xa_finish_tail(intail, ctx2, __th_2);
            cons(ctx2, __th_3)
        }
    }
}

/// Build a list right-to-left from spilled element slots via repeated `rt_b_cons` calls.
pub fn xa_cg_list_cons_loop_from(base: Val, idx: Val, mod_: Val) -> Val {
    if (idx < 0) {
        mod_
    } else {
        let sl = (base + idx);
        xa_emit(
            mod_,
            mov_rr(6, 0),
            mov_rm(7, 5, xa_slot_off(sl)),
            call("rt_b_cons"),
            xa_cg_list_cons_loop_from(base, (idx - 1))
        )
    }
}

/// Emit an inline nursery bump allocation and header/length initialization for a boxed vector (tag-5 subtag 104).
pub fn xa_cg_vec_alloc_bump(totb: Val, argc: Val, mod_: Val) -> Val {
    let hdr = ((totb * 256) + 104);
    let lp1 = xa_cmod_label(".Ls", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lg", tail(lp1));
    let lgo = head(lp2);
    xa_emit(
        xa_emit(tail(lp2), mov_rr(10, 12)),
        lea_rm(0, 12, totb),
        cmp_rr(0, 13),
        jcc("a", lslow),
        mov_rr(12, 0),
        label(lgo),
        xa_cmod_emit_cold(vec![0, lslow]),
        xa_cmod_emit_cold(vec![4, 7, totb]),
        xa_cmod_emit_cold(vec![9, "rt_alloc"]),
        xa_cmod_emit_cold(vec![1, 10, 0]),
        xa_cmod_emit_cold(vec![7, lgo]),
        mov_ri(1, hdr),
        mov_mr(10, 0, 1),
        mov_ri(1, argc),
        mov_mr(10, 8, 1)
    )
}

/// Populate a freshly bump-allocated vector directly from atomic element expressions.
pub fn xa_cg_vec_fill_atoms(args: Val, off: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        mod_
    } else {
        xa_emit(
            mod_,
            xa_emit_atom_into(head(args), 0, ctx),
            mov_mr(10, off, 0),
            xa_cg_vec_fill_atoms(tail(args), (off + 8), ctx)
        )
    }
}

/// Populate a freshly bump-allocated vector from previously spilled element stack slots.
pub fn xa_cg_vec_fill_slots(base: Val, idx: Val, argc: Val, off: Val, mod_: Val) -> Val {
    if (idx >= argc) {
        mod_
    } else {
        xa_emit(
            mod_,
            mov_rm(0, 5, xa_slot_off((base + idx))),
            mov_mr(10, off, 0),
            xa_cg_vec_fill_slots(base, (idx + 1), argc, (off + 8))
        )
    }
}

/// Compile `(vec ...)` inline with a single nursery bump allocation for up to 12 elements.
pub fn xa_cg_inline_vec(args: Val, argc: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let totb = (16 + (argc * 8));
    if ((argc == 0) || al_truthy(xa_all_atoms_in_p(args, ctx))) {
        cons(
            ctx,
            xa_emit(
                mod_,
                xa_cg_vec_alloc_bump(totb, argc),
                xa_cg_vec_fill_atoms(args, 16, ctx),
                lea_rm(0, 10, 5),
                xa_finish_tail(intail, ctx)
            )
        )
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(argc, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod_);
        let ctx2 = head(ev);
        let m1 = xa_cg_vec_alloc_bump(totb, argc, tail(ev));
        let m2 = xa_cg_vec_fill_slots(base, 0, argc, 16, m1);
        let ctx3 = xa_ctx_restore_slot(saved, ctx2);
        let m3 = xa_emit(m2, lea_rm(0, 10, 5));
        cons(ctx3, xa_finish_tail(intail, ctx3, m3))
    }
}

/// Check whether all field expressions of a raw `f64` struct constructor can be evaluated unboxed into `xmm0..k-1`.
pub fn xa_raw_f64_all_unboxable_p(es: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if es.is_none() {
        true
    } else if al_truthy(xa_f64_unboxable_p(head(es), ctx, mod_, idx)) {
        xa_raw_f64_all_unboxable_p(tail(es), (idx + 1), ctx, mod_)
    } else {
        None
    }
}

/// Evaluate raw `f64` struct field expressions sequentially into `xmm0..k-1` before allocating the struct.
pub fn xa_cg_raw_f64_eval_xmm(es: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if es.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64_unboxed(head(es), idx, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_raw_f64_eval_xmm(tail(es), (idx + 1), ctx1, tail(r1))
    }
}

/// Emit an inline nursery bump allocation for a raw unboxed struct (`sub` 120 for f64, 152 for i64) and store its tag symbol.
pub fn xa_cg_raw_struct_alloc(sub: Val, totb: Val, tag_q: Val, mod_: Val) -> Val {
    let hdr = ((totb * 256) + sub);
    let lp1 = xa_cmod_label(".Ls", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lg", tail(lp1));
    let lgo = head(lp2);
    let m1 = xa_emit(tail(lp2), mov_rr(10, 12));
    let m2 = xa_emit(m1, lea_rm(0, 12, totb));
    let m3 = xa_emit(m2, cmp_rr(0, 13));
    let m4 = xa_emit(m3, jcc("a", lslow));
    let m5 = xa_emit(m4, mov_rr(12, 0));
    let m6 = xa_emit(m5, label(lgo));
    let m7 = xa_cmod_emit_cold(vec![0, lslow], m6);
    let m8 = xa_cmod_emit_cold(vec![4, 7, totb], m7);
    let m9 = xa_cmod_emit_cold(vec![9, "rt_alloc"], m8);
    let m10 = xa_cmod_emit_cold(vec![1, 10, 0], m9);
    let m11 = xa_cmod_emit_cold(vec![7, lgo], m10);
    let m12 = xa_emit(m11, mov_ri(0, hdr));
    let m13 = xa_emit(m12, mov_mr(10, 0, 0));
    let qv = if (pairp(tag_q) && symbolp(head(tag_q)) && (head(tag_q).to_string() == "quote")) {
        nth(1, tag_q)
    } else {
        tag_q
    };
    let m14 = xa_cg_quote_into(qv, 0, m13);
    xa_emit(m14, mov_mr(10, 8, 0))
}

/// Convenience wrapper allocating a raw all-`f64` struct header (subtag 120) with its struct tag symbol.
pub fn xa_cg_raw_f64_struct_alloc(totb: Val, tag_q: Val, mod_: Val) -> Val {
    xa_cg_raw_struct_alloc(120, totb, tag_q, mod_)
}

/// Store unboxed `xmm0..k-1` values directly into raw `f64` struct payload offsets `[r10+16+8*i]`.
pub fn xa_cg_raw_f64_store_xmm(idx: Val, k: Val, mod_: Val) -> Val {
    if (idx >= k) {
        mod_
    } else {
        let m1 = xa_emit(mod_, movsd_mx(10, (16 + (idx * 8)), idx));
        xa_cg_raw_f64_store_xmm((idx + 1), k, m1)
    }
}

/// Type-check and unbox spilled `f64` arguments into raw `f64` struct payload slots when expressions could not stay in XMM.
pub fn xa_cg_raw_f64_store_slots(base: Val, idx: Val, k: Val, mod_: Val) -> Val {
    if (idx >= k) {
        mod_
    } else {
        xa_emit(
            mod_,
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
    }
}

/// Compile internal `__xa_raw_f64_struct` constructor using direct XMM field evaluation when possible, else spill+unbox.
pub fn xa_cg_raw_f64_struct(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let tag_q = head(args);
    let fexprs = tail(args);
    let k = xa_list_len(fexprs);
    let totb = (16 + (k * 8));
    if ((k >= 1) && (k <= 6) && al_truthy(xa_raw_f64_all_unboxable_p(fexprs, 0, ctx, mod_))) {
        let ev = xa_cg_raw_f64_eval_xmm(fexprs, 0, ctx, mod_);
        let ctx1 = head(ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_raw_f64_struct_alloc(totb, tag_q, __th_2);
        let __th_4 = xa_cg_raw_f64_store_xmm(0, k, __th_3);
        let __th_5 = xa_cmod_emit(vec![14, 0, 10, 5], __th_4);
        let __th_6 = xa_finish_tail(intail, ctx1, __th_5);
        cons(ctx1, __th_6)
    } else if (k == 0) {
        cons(
            ctx,
            xa_emit(mod_, xa_cg_raw_f64_struct_alloc(16, tag_q), lea_rm(0, 10, 5), xa_finish_tail(intail, ctx))
        )
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(k, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let ev = xa_cg_eval_args_to_slots(fexprs, base, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(saved, ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_raw_f64_struct_alloc(totb, tag_q, __th_2);
        let __th_4 = xa_cg_raw_f64_store_slots(base, 0, k, __th_3);
        let __th_5 = xa_cmod_emit(vec![14, 0, 10, 5], __th_4);
        let __th_6 = xa_finish_tail(intail, ctx2, __th_5);
        cons(ctx2, __th_6)
    }
}

/// Emit a tag-5 + raw-struct subtag and minimum byte-size guard on rax, branching to `lslow` on mismatch.
pub fn xa_cg_emit_raw_vec_chk(sub: Val, reqb: Val, lslow: Val, mod_: Val) -> Val {
    xa_emit(
        mod_,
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
}

/// Emit the cold-path `rt_b_vec_ref` fallback for a raw struct field access when the runtime tag/size check fails.
pub fn xa_cg_emit_raw_vecref_cold(idx: Val, lslow: Val, ldone: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_cmod_emit_cold(vec![0, lslow], __th_1);
    let __th_3 = xa_cmod_emit_cold(vec![1, 7, 0], __th_2);
    let __th_4 = xa_cmod_emit_cold(vec![4, 6, (idx * 8)], __th_3);
    let __th_5 = xa_cmod_emit_cold(vec![9, "rt_b_vec_ref"], __th_4);
    xa_cmod_emit_cold(vec![7, ldone], __th_5)
}

/// Emit a guarded raw struct field read (tag symbol at idx 0, or unboxed f64/i64 payload boxed on return) with cold fallback.
pub fn xa_cg_raw_checked_ref(sub: Val, idx: Val, intail: Val, ctx1: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Ls", mod_);
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let reqb = (if (idx == 0) { 16 } else { (16 + (idx * 8)) });
    let mc = xa_cg_emit_raw_vec_chk(sub, reqb, lslow, tail(lp2));
    if (idx == 0) {
        cons(
            ctx1,
            xa_emit(
                mc,
                mov_rm(0, 0, 3),
                label(ldone),
                xa_cg_emit_raw_vecref_cold(0, lslow, ldone),
                xa_finish_tail(intail, ctx1)
            )
        )
    } else {
        let off = (11 + ((idx - 1) * 8));
        if (sub == 120) {
            cons(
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
        } else {
            cons(
                ctx1,
                xa_emit(
                    mc,
                    mov_rm(0, 0, off),
                    xa_cg_raw_i64_box_rax(ldone),
                    xa_cg_emit_raw_vecref_cold(idx, lslow, ldone),
                    xa_finish_tail(intail, ctx1)
                )
            )
        }
    }
}

/// Compile internal `__xa_raw_f64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
pub fn xa_cg_raw_f64_ref(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let s = head(args);
    let ci = nth(1, args);
    if (numberp(ci).is_none() || (ci < 1) || (ci > 6)) {
        xa_cg_fixed2("rt_b_vec_ref", args, intail, ctx, mod_)
    } else {
        let vloc = xa_verified_raw_struct_param_p(s, 120, ci, ctx, mod_);
        if vloc.is_none().is_none() {
            xa_cg_raw_verified_ref(vloc, 120, ci, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(s, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            xa_cg_raw_checked_ref(120, ci, intail, ctx1, tail(r1))
        }
    }
}

/// Unbox rax into a raw 64-bit integer field via inline fixnum shift or checked bignum conversion.
pub fn xa_cg_raw_i64_unbox_rax(isfix: Val, off: Val, mod_: Val) -> Val {
    if al_truthy(isfix) {
        let m1 = xa_emit(mod_, sar_ri(0, 3));
        xa_emit(m1, mov_mr(10, off, 0))
    } else {
        let lp1 = xa_cmod_label(".Li64u", mod_);
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Li64s", tail(lp1));
        let lstore = head(lp2);
        xa_emit(
            xa_emit(tail(lp2), test_ri(0, 7)),
            jcc("ne", lslow),
            sar_ri(0, 3),
            label(lstore),
            mov_mr(10, off, 0),
            xa_cmod_emit_cold(vec![0, lslow]),
            xa_cmod_emit_cold(vec![1, 7, 0]),
            xa_cmod_emit_cold(vec![18, 10]),
            xa_cmod_emit_cold(vec![18, 10]),
            xa_cmod_emit_cold(vec![9, "rt_val_to_raw_i64"]),
            xa_cmod_emit_cold(vec![19, 10]),
            xa_cmod_emit_cold(vec![19, 10]),
            xa_cmod_emit_cold(vec![7, lstore])
        )
    }
}

/// Unbox and store atomic field expressions directly into a freshly allocated raw `i64` struct.
pub fn xa_cg_raw_i64_store_atoms(fexprs: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if fexprs.is_none() {
        mod_
    } else {
        let fk = head(fexprs);
        let off = (16 + (idx * 8));
        let m1 = if (numberp(fk) && al_truthy(xa_fixnum_fits(fk))) {
            {
                let ma = xa_emit(mod_, mov_ri(0, fk));
                xa_emit(ma, mov_mr(10, off, 0))
            }
        } else {
            {
                let ma = xa_emit_atom_into(fk, 0, ctx, mod_);
                xa_cg_raw_i64_unbox_rax(None, off, ma)
            }
        };
        xa_cg_raw_i64_store_atoms(tail(fexprs), (idx + 1), ctx, m1)
    }
}

/// Unbox and store spilled field slots into a freshly allocated raw `i64` struct.
pub fn xa_cg_raw_i64_store_slots(fexprs: Val, base: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if fexprs.is_none() {
        mod_
    } else {
        xa_emit(
            mod_,
            mov_rm(0, 5, xa_slot_off((base + idx))),
            xa_cg_raw_i64_unbox_rax(None, (16 + (idx * 8))),
            xa_cg_raw_i64_store_slots(tail(fexprs), base, (idx + 1), ctx)
        )
    }
}

/// Compile internal `__xa_raw_i64_struct` constructor (subtag 152) with fast paths for empty and all-atomic field lists.
pub fn xa_cg_raw_i64_struct(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let tag_q = head(args);
    let fexprs = tail(args);
    let k = xa_list_len(fexprs);
    let totb = (16 + (k * 8));
    if (k == 0) {
        cons(
            ctx,
            xa_emit(mod_, xa_cg_raw_struct_alloc(152, 16, tag_q), lea_rm(0, 10, 5), xa_finish_tail(intail, ctx))
        )
    } else if al_truthy(xa_all_atoms_in_p(fexprs, ctx)) {
        cons(
            ctx,
            xa_emit(
                mod_,
                xa_cg_raw_struct_alloc(152, totb, tag_q),
                xa_cg_raw_i64_store_atoms(fexprs, 0, ctx),
                lea_rm(0, 10, 5),
                xa_finish_tail(intail, ctx)
            )
        )
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(k, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let ev = xa_cg_eval_args_to_slots(fexprs, base, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(saved, ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_raw_struct_alloc(152, totb, tag_q, __th_2);
        let __th_4 = xa_cg_raw_i64_store_slots(fexprs, base, 0, ctx2, __th_3);
        let __th_5 = xa_cmod_emit(vec![14, 0, 10, 5], __th_4);
        let __th_6 = xa_finish_tail(intail, ctx2, __th_5);
        cons(ctx2, __th_6)
    }
}

/// Tag a raw 64-bit signed integer in rax as a fixnum (`imul rax, 8`) with cold `rt_i64_to_val` fallback on overflow.
pub fn xa_cg_raw_i64_box_rax(ldone: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Li64b", mod_);
    let lcold = head(lp1);
    xa_emit(
        xa_emit(tail(lp1), mov_rr(7, 0)),
        imul_rri(0, 0, 8),
        jcc("o", lcold),
        label(ldone),
        xa_cmod_emit_cold(vec![0, lcold]),
        xa_cmod_emit_cold(vec![9, "rt_i64_to_val"]),
        xa_cmod_emit_cold(vec![7, ldone])
    )
}

/// Compile internal `__xa_raw_i64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
pub fn xa_cg_raw_i64_ref(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let s = head(args);
    let ci = nth(1, args);
    if (numberp(ci).is_none() || (ci < 1) || (ci > 6)) {
        xa_cg_fixed2("rt_b_vec_ref", args, intail, ctx, mod_)
    } else {
        let vloc = xa_verified_raw_struct_param_p(s, 152, ci, ctx, mod_);
        if vloc.is_none().is_none() {
            xa_cg_raw_verified_ref(vloc, 152, ci, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(s, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            xa_cg_raw_checked_ref(152, ci, intail, ctx1, tail(r1))
        }
    }
}

/// Compile internal `__xa_plain_vec_p`, matching tag-5 boxed vector subtag 104 only (excluding raw structs 120/152).
pub fn xa_cg_plain_vec_p(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(head(args), None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let lp = xa_cmod_label(".Lpv", tail(r1));
    let ldone = head(lp);
    cons(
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
}

/// Compile internal `__xa_raw_{f64,i64}_struct_p`, matching tag-5 subtag (`120`/`152`), byte size (`16 + nf*8`),
/// and slot-0 interned struct tag symbol using only `rax`/`rcx`/`rdx`.
pub fn xa_cg_raw_struct_p(sub: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let nf = nth(1, args);
    let totb = (16 + (nf * 8));
    let tag_q = nth(2, args);
    let qv = if (pairp(tag_q) && symbolp(head(tag_q)) && (head(tag_q).to_string() == "quote")) {
        nth(1, tag_q)
    } else {
        tag_q
    };
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(head(args), None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let lp = xa_cmod_label(".Lrp", tail(r1));
    let ldone = head(lp);
    let m1 = xa_emit(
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
    );
    let m2 = xa_cg_sym_lit_into(qv.to_string(), 2, m1);
    cons(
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
}

/// Compile `(eq a b)` inline via immediate, register-direct, or single-load compare + `cmovcc` boolean materialization.
pub fn xa_cg_inline_eq_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let e1 = head(args);
    let e2 = nth(1, args);
    let imm2 = xa_small_eq_imm(e2, ctx);
    if imm2.is_none().is_none() {
        xa_cg_inline_eq_imm(e1, tail(imm2), intail, ctx, mod_)
    } else {
        let imm1 = xa_small_eq_imm(e1, ctx);
        if imm1.is_none().is_none() {
            xa_cg_inline_eq_imm(e2, tail(imm1), intail, ctx, mod_)
        } else {
            let r1 = xa_cg_reg_atom(e1, ctx);
            let r2 = xa_cg_reg_atom(e2, ctx);
            if ((!r1.is_none()) && (!r2.is_none())) {
                cons(ctx, xa_finish_tail(intail, ctx, xa_emit_bool_cmov("e", xa_emit(mod_, cmp_rr(r1, r2)))))
            } else if (!r2.is_none()) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res1 = xa_cg_expr(e1, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res1);
                cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(tail(res1), cmp_rr(0, r2)))))
            } else if ((!r1.is_none()) && al_truthy(xa_cg_callee_saved_p(r1))) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res2 = xa_cg_expr(e2, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res2);
                cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(tail(res2), cmp_rr(0, r1)))))
            } else if al_truthy(xa_atom_in_p(e2, ctx)) {
                let saved = xa_fnctx_xfcslot(ctx);
                let res1 = xa_cg_expr(e1, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, res1);
                let m1 = xa_emit_atom_into(e2, 1, ctx1, tail(res1));
                cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("e", xa_emit(m1, cmp_rr(0, 1)))))
            } else {
                let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
                let m3 = xa_emit(tail(pr), cmp_rr(7, 6));
                let m4 = xa_emit_bool_cmov("e", m3);
                cons(head(pr), xa_finish_tail(intail, head(pr), m4))
            }
        }
    }
}

/// Fast path for `(eq expr imm)` comparing rax against a 32-bit immediate and materializing `t`/`nil`.
pub fn xa_cg_inline_eq_imm(expr: Val, imm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(expr, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let __th_1 = xa_emit(tail(r1), cmp_ri(0, imm));
    let __th_2 = xa_emit_bool_cmov("e", __th_1);
    let __th_3 = xa_finish_tail(intail, ctx1, __th_2);
    cons(ctx1, __th_3)
}

/// Reduce `equal` against immediate or symbol literals to `eq`, using structural equality otherwise.
pub fn xa_cg_inline_equal_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let e1 = head(args);
    let e2 = nth(1, args);
    if (al_truthy(xa_eq_only_lit_p(e2, ctx)) || al_truthy(xa_eq_only_lit_p(e1, ctx))) {
        xa_cg_inline_eq_over(args, intail, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        let ctx1 = head(pr);
        let m1 = xa_emit(tail(pr), call("rt_equal_bool"), cmp_ri(0, 0));
        cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit_bool_cmov("ne", m1)))
    }
}

/// Compile generic numeric comparison (`<`, `>`, `<=`, `>=`, `=`) with inline fixnum fast path and cold `rt_cmp`/`rt_cmp_i` fallback.
pub fn xa_cg_inline_cmp(cc: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let e1 = head(args);
    let e2 = nth(1, args);
    if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_inline_cmp_imm(cc, e1, e2, intail, ctx, mod_)
    } else if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_inline_cmp_fast(cc, e1, e2, intail, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let lp3 = xa_cmod_label(".Ln", tail(lp2));
        let lnan = head(lp3);
        let m4 = xa_emit(tail(lp3), mov_rr(0, 7));
        let m5 = xa_emit(m4, or_rr(0, 6));
        let m6 = xa_emit(m5, test_ri(0, 7));
        let m7 = xa_emit(m6, jcc("ne", lslow));
        let m8 = xa_emit(m7, cmp_rr(7, 6));
        let m9 = xa_emit_bool_cmov(cc, m8);
        let m10 = xa_emit(m9, label(ldone));
        let m11 = xa_cmod_emit_cold(vec![0, lslow], m10);
        let m12 = xa_cmod_emit_cold(vec![9, xa_cmp_callee(cc)], m11);
        let m12a = xa_cmod_emit_cold(vec![10, 0, 2], m12);
        let m12b = xa_cmod_emit_cold(vec![5, "e", lnan], m12a);
        let m13 = xa_cmod_emit_cold(vec![10, 0, 0], m12b);
        let m14 = xa_emit_bool_cmov_cold(cc, m13);
        let m15 = xa_cmod_emit_cold(vec![7, ldone], m14);
        let m16 = xa_cmod_emit_cold(vec![0, lnan], m15);
        let m17 = xa_cmod_emit_cold(vec![4, 0, 7], m16);
        let m18 = xa_cmod_emit_cold(vec![7, ldone], m17);
        cons(head(pr), xa_finish_tail(intail, head(pr), m18))
    }
}

/// Fast path for value-producing numeric comparisons when both operands are statically proven fixnums.
pub fn xa_cg_inline_cmp_fast(cc: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
    let m1 = xa_emit(tail(pr), cmp_rr(7, 6));
    let m2 = xa_emit_bool_cmov(cc, m1);
    cons(head(pr), xa_finish_tail(intail, head(pr), m2))
}

/// Compile value-producing numeric comparison against a small fixnum immediate with cold `rt_cmp` fallback for non-fixnums.
pub fn xa_cg_inline_cmp_imm(cc: Val, e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_inline_cmp_imm_fast(cc, e1, k, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let k8 = (k * 8);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), test_ri(0, 7)),
                jcc("ne", lslow),
                cmp_ri(0, k8),
                xa_emit_bool_cmov(cc),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![1, 7, 0]),
                xa_cmod_emit_cold(vec![4, 6, k8]),
                xa_cmod_emit_cold(vec![9, "rt_cmp"]),
                xa_cmod_emit_cold(vec![10, 0, 0]),
                xa_emit_bool_cmov_cold(cc),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Fast path for value-producing immediate comparison when the operand is statically proven to be a fixnum.
pub fn xa_cg_inline_cmp_imm_fast(cc: Val, e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let k8 = (k * 8);
    let __th_1 = xa_emit(tail(r1), cmp_ri(0, k8));
    let __th_2 = xa_emit_bool_cmov(cc, __th_1);
    let __th_3 = xa_finish_tail(intail, ctx1, __th_2);
    cons(ctx1, __th_3)
}

/// Check whether an integer literal's shifted tagged value (`n * 8`) fits in a signed 32-bit x86-64 immediate.
pub fn xa_small_fix_imm_p(expr: Val) -> Val {
    if numberp(expr).is_none() {
        None
    } else {
        ((expr >= -268435456) && (expr <= 268435455))
    }
}

/// Compute the bit length of a non-negative integer for magic-multiplier constant-division codegen.
pub fn xa_bit_len_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_bit_len_loop(al_div(n, 2), (acc + 1))
    }
}

/// Compute `2^k` by repeated doubling for magic-multiplier constant-division codegen.
pub fn xa_pow2_n_loop(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_pow2_n_loop((k - 1), (acc * 2))
    }
}

/// Compile `/` or `mod` via constant folding, power-of-two shift/mask, Granlund-Montgomery magic multiply, or `rt_div2`/`rt_mod2`.
pub fn xa_cg_arith_divmod(ismod: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && numberp(e2) && (!(e2 == 0))) {
        xa_cg_fold_divmod(ismod, e1, e2, intail, ctx, mod_)
    } else {
        let p2 = xa_pow2_exp(e2);
        if p2.is_none().is_none() {
            xa_cg_divmod_pow2(ismod, e1, e2, p2, intail, ctx, mod_)
        } else if (numberp(e2) && (e2 >= 1) && (e2 <= 2147483647)) {
            xa_cg_divmod_posconst(ismod, e1, e2, intail, ctx, mod_)
        } else if al_truthy(ismod) {
            xa_cg_fixed2("rt_mod2", vec![e1, e2], intail, ctx, mod_)
        } else {
            xa_cg_fixed2("rt_div2", vec![e1, e2], intail, ctx, mod_)
        }
    }
}

/// Constant-fold integer division or modulo when both operands are numeric literals (divisor non-zero).
pub fn xa_cg_fold_divmod(ismod: Val, n1: Val, n2: Val, intail: Val, ctx: Val, cmod: Val) -> Val {
    if al_truthy(ismod) {
        xa_cg_fold_const(al_mod(n1, n2), intail, ctx, cmod)
    } else {
        xa_cg_fold_const(al_div(n1, n2), intail, ctx, cmod)
    }
}

/// Compile division or modulo by a constant power of two with a fixnum fast path and cold `rt_div2`/`rt_mod2` fallback.
pub fn xa_cg_divmod_pow2(ismod: Val, e1: Val, d: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_divmod_pow2_fast(ismod, e1, d, k, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m1 = xa_emit(tail(lp2), test_ri(0, 7));
        let m2 = xa_emit(m1, jcc("ne", lslow));
        let m3 = xa_cg_divmod_pow2_body(ismod, d, k, m2);
        let m4 = xa_emit(m3, label(ldone));
        let m5 = xa_cmod_emit_cold(vec![0, lslow], m4);
        let m6 = xa_cmod_emit_cold(vec![1, 7, 0], m5);
        let d8 = (d * 8);
        let m7 = xa_cmod_emit_cold(vec![4, 6, d8], m6);
        if al_truthy(ismod) {
            xa_cg_divmod_finish_cold("rt_mod2", ldone, intail, ctx1, m7)
        } else {
            xa_cg_divmod_finish_cold("rt_div2", ldone, intail, ctx1, m7)
        }
    }
}

/// Fast path for power-of-two division or modulo when the dividend is statically proven to be a fixnum.
pub fn xa_cg_divmod_pow2_fast(ismod: Val, e1: Val, d: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m1 = xa_cg_divmod_pow2_body(ismod, d, k, tail(r1));
    cons(ctx1, xa_finish_tail(intail, ctx1, m1))
}

/// Emit shift/mask instructions for tagged fixnum floor-division or modulo by `2^k`.
pub fn xa_cg_divmod_pow2_body(ismod: Val, d: Val, k: Val, mod_: Val) -> Val {
    if ismod.is_none() {
        xa_cg_div_pow2_body(k, mod_)
    } else if (k <= 28) {
        xa_cg_mod_pow2_mask(d, mod_)
    } else {
        let sh = (61 - k);
        let m1 = xa_emit(mod_, shl_ri(0, sh));
        xa_emit(m1, shr_ri(0, sh))
    }
}

/// Emit tagged fixnum arithmetic right-shift by `k` followed by tag-bit clear (`and rax, -8`) for floor division by `2^k`.
pub fn xa_cg_div_pow2_body(k: Val, mod_: Val) -> Val {
    let m1 = xa_emit(mod_, sar_ri(0, k));
    xa_emit(m1, and_ri(0, -8))
}

/// Emit single-instruction bitmask (`and rax, (d-1)*8`) for tagged fixnum modulo by a small power of two.
pub fn xa_cg_mod_pow2_mask(d: Val, mod_: Val) -> Val {
    let dm1 = (d - 1);
    let mask = (dm1 * 8);
    xa_emit(mod_, and_ri(0, mask))
}

/// Compile division or modulo by a positive 32-bit constant via magic multiplication with cold fallback for non-fixnums.
pub fn xa_cg_divmod_posconst(ismod: Val, e1: Val, d: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_divmod_posconst_fast(ismod, e1, d, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m1 = xa_emit(tail(lp2), test_ri(0, 7));
        let m2 = xa_emit(m1, jcc("ne", lslow));
        let m3 = xa_cg_divmod_posconst_body(ismod, d, m2);
        let m4 = xa_emit(m3, label(ldone));
        let m5 = xa_cmod_emit_cold(vec![0, lslow], m4);
        let m6 = xa_cmod_emit_cold(vec![1, 7, 0], m5);
        let d8 = (d * 8);
        let m7 = xa_cmod_emit_cold(vec![4, 6, d8], m6);
        if al_truthy(ismod) {
            xa_cg_divmod_finish_cold("rt_mod2", ldone, intail, ctx1, m7)
        } else {
            xa_cg_divmod_finish_cold("rt_div2", ldone, intail, ctx1, m7)
        }
    }
}

/// Fast path for positive-constant division/modulo when the dividend is statically proven to be a fixnum.
pub fn xa_cg_divmod_posconst_fast(ismod: Val, e1: Val, d: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m1 = xa_cg_divmod_posconst_body(ismod, d, tail(r1));
    cons(ctx1, xa_finish_tail(intail, ctx1, m1))
}

/// Emit optional post-multiply arithmetic right shift on `rdx` when the magic-division shift count is positive.
pub fn xa_cg_opt_sar_rdx(sh: Val, mod_: Val) -> Val {
    if (sh <= 0) {
        mod_
    } else {
        xa_emit(mod_, sar_ri(2, sh))
    }
}

/// Compute the 64-bit magic multiplier and emit `imul` + floor-division/modulo adjustment for a positive constant divisor.
pub fn xa_cg_divmod_posconst_body(ismod: Val, d: Val, mod_: Val) -> Val {
    if ((d == 1) && al_truthy(ismod)) {
        xa_emit(mod_, mov_ri(0, 0))
    } else if (d == 1) {
        mod_
    } else {
        let dm1 = (d - 1);
        let bl = xa_bit_len_loop(dm1, 0);
        let sh = (bl - 2);
        let k64 = (64 + sh);
        let p2 = xa_pow2_n_loop(k64, 1);
        let qm = al_div(p2, d);
        let magic = (qm + 1);
        let m1 = xa_emit(mod_, sar_ri(0, 3));
        let m2 = xa_emit(m1, mov_rr(8, 0));
        let m3 = xa_emit(m2, mov_ri(1, magic));
        let m4 = xa_emit(m3, imul_r(1));
        let m5 = xa_cg_opt_sar_rdx(sh, m4);
        if al_truthy(ismod) {
            xa_cg_magic_mod_tail_by(d, m5)
        } else {
            xa_cg_magic_div_tail_by(d, m5)
        }
    }
}

/// Finish magic-multiplier modulo by subtracting `q * d` and adjusting in a cold path if the remainder overshoots `d`.
pub fn xa_cg_magic_mod_tail_by(d: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Lm", mod_);
    let ladj = head(lp1);
    let lp2 = xa_cmod_label(".Lk", tail(lp1));
    let lok = head(lp2);
    xa_emit(
        xa_emit(tail(lp2), imul_rri(0, 2, d)),
        sub_rr(8, 0),
        cmp_ri(8, d),
        jcc("ge", ladj),
        label(lok),
        mov_rr(0, 8),
        shl_ri(0, 3),
        xa_cmod_emit_cold(vec![0, ladj]),
        xa_cmod_emit_cold(vec![12, 8, d]),
        xa_cmod_emit_cold(vec![7, lok])
    )
}

/// Finish magic-multiplier floor division with a cold-path fixup when the negative dividend remainder reaches `d`.
pub fn xa_cg_magic_div_tail_by(d: Val, mod_: Val) -> Val {
    let lp1 = xa_cmod_label(".Lm", mod_);
    let lneg = head(lp1);
    let lp2 = xa_cmod_label(".Lk", tail(lp1));
    let lok = head(lp2);
    xa_emit(
        xa_emit(tail(lp2), cmp_ri(8, 0)),
        jcc("l", lneg),
        label(lok),
        mov_rr(0, 2),
        shl_ri(0, 3),
        xa_cmod_emit_cold(vec![0, lneg]),
        xa_cmod_emit_cold(vec![77, 0, 2, d]),
        xa_cmod_emit_cold(vec![24, 8, 0]),
        xa_cmod_emit_cold(vec![10, 8, d]),
        xa_cmod_emit_cold(vec![5, "l", lok]),
        xa_cmod_emit_cold(vec![11, 2, 1]),
        xa_cmod_emit_cold(vec![7, lok])
    )
}

/// Append the cold slow-path call (`rt_div2` or `rt_mod2`) and jump back to `ldone`.
pub fn xa_cg_divmod_finish_cold(slbl: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_cmod_emit_cold(vec![9, slbl], __th_1);
    let __th_3 = xa_cmod_emit_cold(vec![7, ldone], __th_2);
    let __th_4 = xa_finish_tail(intail, ctx, __th_3);
    cons(ctx, __th_4)
}

/// Compile unary `(+ x)` / `(* x)` with a runtime fixnum/bignum tag check unless statically proven a fixnum.
pub fn xa_cg_num1_checked(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(arg, ctx, mod_)) {
        xa_cg_expr(arg, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp = xa_cmod_label(".Ln", tail(r1));
        let lok = head(lp);
        cons(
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
    }
}

/// Compile n-ary `+` (0-arg -> `0`, 1-arg checked identity, 2-arg inline add, >2 left-folded).
pub fn xa_cg_arith_add(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 0))))
    } else if tail(args).is_none() {
        xa_cg_num1_checked(head(args), intail, ctx, mod_)
    } else if tail(tail(args)).is_none() {
        xa_cg_add2(head(args), nth(1, args), intail, ctx, mod_)
    } else {
        let fold = vec![sym("+"), head(args), nth(1, args)];
        xa_cg_arith_add(cons(fold, tail(tail(args))), intail, ctx, mod_)
    }
}

/// Compile binary `+` via constant folding, small-immediate add, or binary fixnum add with cold `rt_add2` fallback.
pub fn xa_cg_add2(e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && numberp(e2)) {
        xa_cg_fold_const((e1 + e2), intail, ctx, mod_)
    } else if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_addsub_imm(11, "rt_add2", e1, e2, intail, ctx, mod_)
    } else if al_truthy(xa_small_fix_imm_p(e1)) {
        xa_cg_addsub_imm(11, "rt_add2", e2, e1, intail, ctx, mod_)
    } else {
        xa_cg_binfix(23, "rt_add2", e1, e2, intail, ctx, mod_)
    }
}

/// Emit a constant-folded integer result into rax and apply tail handling.
pub fn xa_cg_fold_const(val: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let m1 = xa_cg_int(val, mod_);
    cons(ctx, xa_finish_tail(intail, ctx, m1))
}

/// Compile n-ary `-` (0-arg arity error, 1-arg `rt_neg`, 2-arg inline sub, >2 left-folded).
pub fn xa_cg_arith_sub(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, call("rt_err_arity"))))
    } else if tail(args).is_none() {
        xa_cg_fixed1("rt_neg", args, intail, ctx, mod_)
    } else if tail(tail(args)).is_none() {
        xa_cg_sub2(head(args), nth(1, args), intail, ctx, mod_)
    } else {
        let fold = vec![sym("-"), head(args), nth(1, args)];
        xa_cg_arith_sub(cons(fold, tail(tail(args))), intail, ctx, mod_)
    }
}

/// Compile binary `-` via constant folding, small-immediate subtract, or binary fixnum sub with cold `rt_sub2` fallback.
pub fn xa_cg_sub2(e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && numberp(e2)) {
        xa_cg_fold_const((e1 - e2), intail, ctx, mod_)
    } else if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_addsub_imm(12, "rt_sub2", e1, e2, intail, ctx, mod_)
    } else {
        xa_cg_binfix(24, "rt_sub2", e1, e2, intail, ctx, mod_)
    }
}

/// Compile n-ary `*` (0-arg -> `1`, 1-arg checked identity, 2-arg inline mul, >2 left-folded).
pub fn xa_cg_arith_mul(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 8))))
    } else if tail(args).is_none() {
        xa_cg_num1_checked(head(args), intail, ctx, mod_)
    } else if tail(tail(args)).is_none() {
        xa_cg_mul2(head(args), nth(1, args), intail, ctx, mod_)
    } else {
        let fold = vec![sym("*"), head(args), nth(1, args)];
        xa_cg_arith_mul(cons(fold, tail(tail(args))), intail, ctx, mod_)
    }
}

/// Check whether an integer literal is within the range usable for inline constant-multiplier codegen.
pub fn xa_mul_const_ok_p(expr: Val) -> Val {
    if numberp(expr).is_none() {
        None
    } else {
        ((expr >= -2147483648) && (expr <= 4294967295))
    }
}

/// Compile binary `*` via constant folding, constant multiply, or inline tagged `imul` with overflow/tag fallback to `rt_mul2`.
pub fn xa_cg_mul2(e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (numberp(e1) && numberp(e2)) {
        xa_cg_fold_const((e1 * e2), intail, ctx, mod_)
    } else if al_truthy(xa_mul_const_ok_p(e2)) {
        xa_cg_mul_const_on(e1, e2, intail, ctx, mod_)
    } else if al_truthy(xa_mul_const_ok_p(e1)) {
        xa_cg_mul_const_on(e2, e1, intail, ctx, mod_)
    } else if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_mul2_fast_on(e1, e2, intail, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m4 = xa_emit(tail(lp2), mov_rr(0, 7));
        let m5 = xa_emit(m4, or_rr(0, 6));
        let m6 = xa_emit(m5, test_ri(0, 7));
        let m7 = xa_emit(m6, jcc("ne", lslow));
        let m8 = xa_emit(m7, mov_rr(0, 7));
        let m9 = xa_emit(m8, sar_ri(0, 3));
        let m10 = xa_emit(m9, imul_rr(0, 6));
        let m11 = xa_emit(m10, jcc("o", lslow));
        let m12 = xa_emit(m11, label(ldone));
        let m13 = xa_cmod_emit_cold(vec![0, lslow], m12);
        let m14 = xa_cmod_emit_cold(vec![9, "rt_mul2"], m13);
        let m15 = xa_cmod_emit_cold(vec![7, ldone], m14);
        cons(head(pr), xa_finish_tail(intail, head(pr), m15))
    }
}

/// Fast path for binary `*` on two proven fixnums: skip tag checks and trap only signed overflow to `rt_mul2`.
pub fn xa_cg_mul2_fast_on(e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
    let lp1 = xa_cmod_label(".Ls", tail(pr));
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let m8 = xa_emit(tail(lp2), mov_rr(0, 7));
    let m9 = xa_emit(m8, sar_ri(0, 3));
    let m10 = xa_emit(m9, imul_rr(0, 6));
    let m11 = xa_emit(m10, jcc("o", lslow));
    let m12 = xa_emit(m11, label(ldone));
    let m13 = xa_cmod_emit_cold(vec![0, lslow], m12);
    let m14 = xa_cmod_emit_cold(vec![9, "rt_mul2"], m13);
    let m15 = xa_cmod_emit_cold(vec![7, ldone], m14);
    cons(head(pr), xa_finish_tail(intail, head(pr), m15))
}

/// Compile `*` with one constant factor via inline `imul` and cold `rt_mul2` fallback on non-fixnum or overflow.
pub fn xa_cg_mul_const_on(e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_mul_const_fast_on(e1, k, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m1 = xa_emit(tail(lp2), mov_rr(7, 0));
        let m2 = xa_emit(m1, test_ri(0, 7));
        let m3 = xa_emit(m2, jcc("ne", lslow));
        let m4 = xa_cg_mul_const_body(k, lslow, m3);
        let m5 = xa_emit(m4, label(ldone));
        let m6 = xa_cmod_emit_cold(vec![0, lslow], m5);
        let k8 = (k * 8);
        let __th_1 = m6;
        let __th_2 = xa_cmod_emit_cold(vec![4, 6, k8], __th_1);
        let __th_3 = xa_cmod_emit_cold(vec![9, "rt_mul2"], __th_2);
        let __th_4 = xa_cmod_emit_cold(vec![7, ldone], __th_3);
        let __th_5 = xa_finish_tail(intail, ctx1, __th_4);
        cons(ctx1, __th_5)
    }
}

/// Fast path for multiplying a proven fixnum by a constant (handling `0`, `1`, and overflow-checked `imul`).
pub fn xa_cg_mul_const_fast_on(e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = tail(r1);
    if (k == 1) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else if (k == 0) {
        cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, mov_ri(0, 0))))
    } else {
        let lp1 = xa_cmod_label(".Ls", m0);
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m1 = xa_emit(tail(lp2), mov_rr(7, 0));
        let m4 = xa_cg_mul_const_body(k, lslow, m1);
        let m5 = xa_emit(m4, label(ldone));
        let m6 = xa_cmod_emit_cold(vec![0, lslow], m5);
        let k8 = (k * 8);
        let __th_1 = m6;
        let __th_2 = xa_cmod_emit_cold(vec![4, 6, k8], __th_1);
        let __th_3 = xa_cmod_emit_cold(vec![9, "rt_mul2"], __th_2);
        let __th_4 = xa_cmod_emit_cold(vec![7, ldone], __th_3);
        let __th_5 = xa_finish_tail(intail, ctx1, __th_4);
        cons(ctx1, __th_5)
    }
}

/// Emit the core constant multiply instruction (`mov 0`, no-op for `1`, `imul-rri`, or 64-bit `imul-rr`) with overflow jump.
pub fn xa_cg_mul_const_body(k: Val, lslow: Val, mod_: Val) -> Val {
    if (k == 0) {
        xa_emit(mod_, mov_ri(0, 0))
    } else if (k == 1) {
        mod_
    } else if al_truthy(xa_i32_fits(k)) {
        let m1 = xa_emit(mod_, imul_rri(0, 0, k));
        xa_emit(m1, jcc("o", lslow))
    } else {
        xa_emit(mod_, mov_ri(1, k), imul_rr(0, 1), jcc("o", lslow))
    }
}

/// Compile binary `+`/`-` with a small immediate, checking fixnum tag and signed overflow with cold slow-path fallback.
pub fn xa_cg_addsub_imm(op: Val, slowlbl: Val, e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
        xa_cg_addsub_imm_fast(op, slowlbl, e1, k, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let k8 = (k * 8);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), mov_rr(7, 0)),
                test_ri(0, 7),
                jcc("ne", lslow),
                xa_cmod_emit(vec![op, 0, k8]),
                jcc("o", lslow),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![4, 6, k8]),
                xa_cmod_emit_cold(vec![9, slowlbl]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Fast path for adding/subtracting a small immediate on a proven fixnum (eliding `+ 0` and tag check, keeping overflow check).
pub fn xa_cg_addsub_imm_fast(op: Val, slowlbl: Val, e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(e1, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = tail(r1);
    if (k == 0) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else {
        let lp1 = xa_cmod_label(".Ls", m0);
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let k8 = (k * 8);
        cons(
            ctx1,
            xa_emit(
                xa_emit(tail(lp2), mov_rr(7, 0)),
                xa_cmod_emit(vec![op, 0, k8]),
                jcc("o", lslow),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![4, 6, k8]),
                xa_cmod_emit_cold(vec![9, slowlbl]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Compile binary fixnum add/sub checking both tags and signed overflow with cold fallback to `rt_add2`/`rt_sub2`.
pub fn xa_cg_binfix(op: Val, slowlbl: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if (al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) && al_truthy(xa_expr_fixnum_p(e2, ctx, mod_))) {
        xa_cg_binfix_fast(op, slowlbl, e1, e2, intail, ctx, mod_)
    } else {
        let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m4 = xa_emit(tail(lp2), mov_rr(0, 7));
        let m5 = xa_emit(m4, or_rr(0, 6));
        let m6 = xa_emit(m5, test_ri(0, 7));
        let m7 = xa_emit(m6, jcc("ne", lslow));
        let m8 = xa_emit(m7, mov_rr(0, 7));
        let m9 = xa_cmod_emit(vec![op, 0, 6], m8);
        let m10 = xa_emit(m9, jcc("o", lslow));
        let m11 = xa_emit(m10, label(ldone));
        let m12 = xa_cmod_emit_cold(vec![0, lslow], m11);
        let m13 = xa_cmod_emit_cold(vec![9, slowlbl], m12);
        let m14 = xa_cmod_emit_cold(vec![7, ldone], m13);
        cons(head(pr), xa_finish_tail(intail, head(pr), m14))
    }
}

/// Fast path for binary add/sub on two proven fixnums, checking only signed overflow.
pub fn xa_cg_binfix_fast(op: Val, slowlbl: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_cg_pair_args(e1, e2, ctx, mod_);
    let lp1 = xa_cmod_label(".Ls", tail(pr));
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Ld", tail(lp1));
    let ldone = head(lp2);
    let m8 = xa_emit(tail(lp2), mov_rr(0, 7));
    let m9 = xa_cmod_emit(vec![op, 0, 6], m8);
    let m10 = xa_emit(m9, jcc("o", lslow));
    let m11 = xa_emit(m10, label(ldone));
    let m12 = xa_cmod_emit_cold(vec![0, lslow], m11);
    let m13 = xa_cmod_emit_cold(vec![9, slowlbl], m12);
    let m14 = xa_cmod_emit_cold(vec![7, ldone], m13);
    cons(head(pr), xa_finish_tail(intail, head(pr), m14))
}

/// Map extra multi-value return indices 4..7 to their thread-local GC-rooted spill offsets in `gs:[232..256]`.
pub fn xa_mv_root_off(idx: Val) -> Val {
    if (idx == 4) {
        232
    } else if (idx == 5) {
        240
    } else if (idx == 6) {
        248
    } else if (idx == 7) {
        256
    } else {
        panic!("{}", "values: more than 8 return values not supported");
    }
}

/// Finalize `(values ...)` according to caller position (scalar drop, tail return, mv-let direct, or normal single-value).
pub fn xa_cg_values_finish(nv: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if ((intail == true) && al_truthy(xa_cg_scalar_return_p(ctx, mod_))) {
        cons(ctx, xa_finish_tail(true, ctx, mod_))
    } else if (intail == true) {
        xa_cg_values_finish_tail(nv, ctx, mod_)
    } else if (intail == 2) {
        xa_cg_values_finish_mv(nv, ctx, mod_)
    } else {
        cons(ctx, mod_)
    }
}

/// Publish the multi-value frame marker (`gs:[224] = rsp`) and count (`gs:[216] = nv`) for an enclosing `mv-let`.
pub fn xa_cg_values_finish_mv(nv: Val, ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, mov_gsr(224, 4), mov_ri(9, nv), mov_gsr(216, 9)))
}

/// Tear down a non-leaf frame and stamp `gs:[224]` with the caller's post-`ret` `rsp` so `mv-let` recognizes the multi-value return.
pub fn xa_cg_values_finish_tail(nv: Val, ctx: Val, mod_: Val) -> Val {
    let rg = xa_cmod_retguard(mod_);
    let mg = (if rg.is_none() { mod_ } else { xa_cg_emit_type_guard(rg, 0, 11, 10, None, mod_) });
    if al_truthy(xa_fnctx_xfcleaf(ctx)) {
        xa_cg_values_finish_leaf(nv, ctx, mg)
    } else {
        cons(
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
    }
}

/// Publish multi-value metadata for a leaf function returning directly via `ret`.
pub fn xa_cg_values_finish_leaf(nv: Val, ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, lea_rm(9, 4, 8), mov_gsr(224, 9), mov_ri(9, nv), mov_gsr(216, 9), ret()))
}

/// Load spilled `(values ...)` results into return registers (`rax`, `rdx`, `rcx`, `r8`) and extra TLS slots (indices 4..7).
pub fn xa_cg_values_load_regs_from(base: Val, nv: Val, idx: Val, mod_: Val) -> Val {
    if (idx >= nv) {
        mod_
    } else {
        let sl = (base + idx);
        let off = xa_slot_off(sl);
        if (idx == 0) {
            xa_cg_values_load_regs_from(base, nv, 1, xa_emit(mod_, mov_rm(0, 5, off)))
        } else if (idx == 1) {
            xa_cg_values_load_regs_from(base, nv, 2, xa_emit(mod_, mov_rm(2, 5, off)))
        } else if (idx == 2) {
            xa_cg_values_load_regs_from(base, nv, 3, xa_emit(mod_, mov_rm(1, 5, off)))
        } else if (idx == 3) {
            xa_cg_values_load_regs_from(base, nv, 4, xa_emit(mod_, mov_rm(8, 5, off)))
        } else if (idx <= 7) {
            xa_cg_values_load_extra_from(base, off, nv, idx, mod_)
        } else {
            panic!("{}", "values: more than 8 return values not supported");
        }
    }
}

/// Store a 5th-8th multi-value result from its stack spill slot into its TLS GC-rooted slot.
pub fn xa_cg_values_load_extra_from(base: Val, off: Val, nv: Val, idx: Val, mod_: Val) -> Val {
    xa_emit(
        mod_,
        mov_rm(11, 5, off),
        mov_gsr(xa_mv_root_off(idx), 11),
        xa_cg_values_load_regs_from(base, nv, (idx + 1))
    )
}

/// Compile `(values e0 ...)` supporting 0-8 return values with fast paths for 0, 1, and 2-with-atomic-second arguments.
pub fn xa_cg_values(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let nv = xa_list_len(args);
    if (nv > 8) {
        panic!("{}", "values: more than 8 return values not supported");
    } else if (nv == 0) {
        xa_cg_values_finish(0, intail, ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else if (nv == 1) {
        xa_cg_values1(head(args), intail, ctx, mod_)
    } else if ((nv == 2) && al_truthy(xa_atom_in_p(nth(1, args), ctx))) {
        xa_cg_values2_atom(head(args), nth(1, args), intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(nv, ctx);
        let base = head(sp);
        let ctx1 = tail(sp);
        let ev = xa_cg_eval_args_to_slots(args, base, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(saved, ev);
        let m1 = xa_cg_values_load_regs_from(base, nv, 0, tail(ev));
        xa_cg_values_finish(nv, intail, ctx2, m1)
    }
}

/// Fast path for 2-value `(values e0 a1)` when `a1` is atomic, loading `a1` directly into `rdx` without spilling.
pub fn xa_cg_values2_atom(e0: Val, a1: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_cg_expr(e0, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rr);
    let m1 = xa_emit_atom_into(a1, 2, ctx1, tail(rr));
    xa_cg_values_finish(2, intail, ctx1, m1)
}

/// Fast path for 1-value `(values e0)` avoiding stack spill slots.
pub fn xa_cg_values1(arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rr);
    xa_cg_values_finish(1, intail, ctx1, tail(rr))
}

/// Map secondary multi-value indices 1..3 to their ABI return registers (`rdx`, `rcx`, `r8`).
pub fn xa_cg_mvlet_val_reg(idx: Val) -> Val {
    if (idx == 1) {
        2
    } else if (idx == 2) {
        1
    } else {
        8
    }
}

/// Load the `idx`-th multi-value result into `dst`, defaulting missing values (when `r10 < idx + 1`) to `nil` (7).
pub fn xa_cg_mvlet_load_into(idx: Val, dst: Val, mod_: Val) -> Val {
    if (idx == 0) {
        xa_emit(mod_, mov_rr(dst, 0))
    } else if (idx <= 3) {
        let src = xa_cg_mvlet_val_reg(idx);
        let need = (idx + 1);
        xa_emit(mod_, mov_ri(dst, 7), cmp_ri(10, need), cmovcc("ge", dst, src))
    } else if (idx <= 7) {
        let lp = xa_cmod_label(".Lmvs", mod_);
        let lskip = head(lp);
        let m0 = xa_emit(tail(lp), mov_ri(dst, 7));
        let need = (idx + 1);
        xa_emit(m0, cmp_ri(10, need), jcc("l", lskip), mov_rgs(dst, xa_mv_root_off(idx)), label(lskip))
    } else {
        xa_emit(mod_, mov_ri(dst, 7))
    }
}

/// Store one dynamic multi-value result into its target local stack slot, defaulting missing values to `nil`.
pub fn xa_cg_mvlet_store_one(idx: Val, sl: Val, mod_: Val) -> Val {
    let off = xa_slot_off(sl);
    if (idx == 0) {
        xa_emit(mod_, mov_mr(5, off, 0))
    } else {
        let m1 = xa_cg_mvlet_load_into(idx, 11, mod_);
        xa_emit(m1, mov_mr(5, off, 11))
    }
}

/// Return the ABI register (`rax`/`rdx`/`rcx`/`r8`) holding result `idx` for exact-arity `-O2` `mv-let`.
pub fn xa_cg_mvlet_exact_src(idx: Val) -> Val {
    if (idx == 0) {
        0
    } else {
        xa_cg_mvlet_val_reg(idx)
    }
}

/// Store an `mv-let` result into a stack slot either directly (exact-arity fast path) or with runtime count checking.
pub fn xa_cg_mvlet_emit_slot(exactp: Val, idx: Val, sl: Val, mod_: Val) -> Val {
    if al_truthy(exactp) {
        xa_emit(mod_, mov_mr(5, xa_slot_off(sl), xa_cg_mvlet_exact_src(idx)))
    } else {
        xa_cg_mvlet_store_one(idx, sl, mod_)
    }
}

/// Move an `mv-let` result into a callee-saved register either directly (exact-arity fast path) or with runtime count checking.
pub fn xa_cg_mvlet_emit_reg(exactp: Val, idx: Val, reg: Val, mod_: Val) -> Val {
    if al_truthy(exactp) {
        let src = xa_cg_mvlet_exact_src(idx);
        if (reg == src) {
            mod_
        } else {
            xa_emit(mod_, mov_rr(reg, src))
        }
    } else {
        xa_cg_mvlet_load_into(idx, reg, mod_)
    }
}

/// Assign `mv-let` bound variables to free callee-saved registers or stack slots and emit moves from the MV return locations.
pub fn xa_cg_mvlet_store_loop(exactp: Val, vars: Val, idx: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    if vars.is_none() {
        vec![reverse(acc), ctx, mod_]
    } else {
        let vname = head(vars).to_string();
        let fregs = xa_fnctx_xfcfreeregs(ctx);
        let isbox = (xa_avl_get(vname, xa_fnctx_xfcboxed(ctx))).is_none().is_none();
        let ismut = (xa_avl_get(vname, xa_fnctx_xfcmut(ctx))).is_none().is_none();
        if (fregs.is_none().is_none() && isbox.is_none() && ismut.is_none()) {
            xa_cg_mvlet_store_reg(exactp, vname, idx, head(fregs), tail(fregs), tail(vars), ctx, mod_, acc)
        } else {
            let sp = xa_ctx_alloc_slot(ctx);
            let sl = head(sp);
            let ctx1 = tail(sp);
            let m1 = xa_cg_mvlet_emit_slot(exactp, idx, sl, mod_);
            let loc = vec![1, sl, 0];
            let ent = vec![vname, loc, 0];
            xa_cg_mvlet_store_loop(exactp, tail(vars), (idx + 1), ctx1, m1, cons(ent, acc))
        }
    }
}

/// Store one `mv-let` variable into a free callee-saved register and continue processing remaining bindings.
pub fn xa_cg_mvlet_store_reg(exactp: Val, vname: Val, idx: Val, reg: Val, remregs: Val, remvars: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    let m1 = xa_cg_mvlet_emit_reg(exactp, idx, reg, mod_);
    let ctx1 = xa_fnctx_upd(ctx, _freeregs, remregs);
    let loc = vec![0, reg, 0];
    let ent = vec![vname, loc, 0];
    xa_cg_mvlet_store_loop(exactp, remvars, (idx + 1), ctx1, m1, cons(ent, acc))
}

/// Bind stored `mv-let` variables (invalidating shadowed FBIP uniqueness), compile the body, and restore outer scope.
pub fn xa_cg_mvlet_finish(exactp: Val, vars: Val, body: Val, intail: Val, savedenv: Val, savedslot: Val, savedregs: Val, savedfix: Val, ctx1: Val, m1: Val) -> Val {
    let st = xa_cg_mvlet_store_loop(exactp, vars, 0, ctx1, m1, None);
    let pairs = head(st);
    let ctx2 = nth(1, st);
    let m2 = nth(2, st);
    let ctx2u = xa_ctx_with_fix(ctx2, xa_uq_shadow_fix_vars(vars, xa_fnctx_xfcfix(ctx2)));
    let bd = xa_cg_let_bind(pairs, ctx2u, m2);
    let ctx3 = head(bd);
    let m3 = tail(bd);
    let rb = xa_cg_seq(body, intail, ctx3, m3);
    let ctx4 = {
        let __rec = head(rb);
        xa_fnctx_upd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
    };
    cons(ctx4, tail(rb))
}

/// Fast `-O2` `mv-let` path when the producer is statically proven to return the exact arity (1..4), skipping TLS MV protocol.
pub fn xa_cg_mvlet_exact(vars: Val, prod: Val, body: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let savedenv = xa_fnctx_xfcenv(ctx);
    let savedslot = xa_fnctx_xfcslot(ctx);
    let savedregs = xa_fnctx_xfcfreeregs(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let rp = xa_cg_expr(prod, 3, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(savedslot, rp);
    xa_cg_mvlet_finish(true, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1, tail(rp))
}

/// General `mv-let` path using thread-local `gs:[224]`/`gs:[216]` frame-matched count validation and clearing `gs:[224]` after capture.
pub fn xa_cg_mvlet_tls(vars: Val, prod: Val, body: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let savedenv = xa_fnctx_xfcenv(ctx);
    let savedslot = xa_fnctx_xfcslot(ctx);
    let savedregs = xa_fnctx_xfcfreeregs(ctx);
    let savedfix = xa_fnctx_xfcfix(ctx);
    let m0 = xa_clear_mv_if2(2, mod_);
    let rp = xa_cg_expr(prod, 2, ctx, m0);
    let ctx1 = xa_ctx_restore_car(savedslot, rp);
    let m1 = tail(rp);
    let lp = xa_cmod_label(".Lmvc", m1);
    let lsng = head(lp);
    xa_emit(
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
}

/// Compile `(mv-let (vars...) producer body...)`, selecting the register-only exact path at `-O2` or the general TLS protocol.
pub fn xa_cg_mvlet(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vars = head(args);
    let prod = nth(1, args);
    let body = tail(tail(args));
    let nv = xa_list_len(vars);
    if (al_truthy(xa_cmod_o2_p(mod_)) &&
        xa_cmod_trace_fn(mod_).is_none() &&
        (nv >= 1) &&
        (nv <= 4) &&
        al_truthy(xa_o2_exact_mv_p(prod, nv, mod_, xa_fnctx_xfcenv(ctx)))) {
        xa_cg_mvlet_exact(vars, prod, body, intail, ctx, mod_)
    } else {
        xa_cg_mvlet_tls(vars, prod, body, intail, ctx, mod_)
    }
}

/// Normalize a `case` clause head (single datum or list of datums) into a flat list of match keys.
pub fn xa_case_norm_datums(hd: Val) -> Val {
    if hd.is_none() {
        None
    } else if pairp(hd) {
        hd
    } else {
        vec![hd]
    }
}

/// Track distinct fixnum keys, min/max bounds, and arm mapping while checking whether a `case` qualifies for a dense jump table.
pub fn xa_case_dense_add_keys(ks: Val, arm: Val, state: Val) -> Val {
    if ks.is_none() {
        state
    } else if head(state).is_none() {
        state
    } else {
        let k = head(ks);
        if numberp(k).is_none() {
            vec![None, 0, 0, 0, None]
        } else if xa_fixnum_fits(k).is_none() {
            vec![None, 0, 0, 0, None]
        } else {
            let cnt = nth(1, state);
            let mink = nth(2, state);
            let maxk = nth(3, state);
            let kmap = nth(4, state);
            let kstr = k.to_string();
            if al_truthy(xa_sb_has_p(kstr, kmap)) {
                xa_case_dense_add_keys(tail(ks), arm, state)
            } else {
                let nkmap = xa_sb_put(kstr, arm, kmap);
                if (cnt == 0) {
                    xa_case_dense_add_keys(tail(ks), arm, vec![true, 1, k, k, nkmap])
                } else {
                    let nmin = mink;
                    if (k < mink) {
                        xa_case_dense_add_keys(tail(ks), arm, vec![true, (cnt + 1), k, maxk, nkmap])
                    } else if (k > maxk) {
                        xa_case_dense_add_keys(tail(ks), arm, vec![true, (cnt + 1), mink, k, nkmap])
                    } else {
                        xa_case_dense_add_keys(tail(ks), arm, vec![true, (cnt + 1), nmin, maxk, nkmap])
                    }
                }
            }
        }
    }
}

/// Scan `case` clauses to collect integer jump-table metadata, arm bodies, and any trailing default clause.
pub fn xa_case_scan_dense(cls: Val, arm: Val, state: Val, arms: Val, defbody: Val) -> Val {
    if cls.is_none() {
        vec![state, reverse(arms), defbody]
    } else {
        let cl = head(cls);
        let hd = head(cl);
        let body = tail(cl);
        if al_truthy(xa_case_is_def_head_p(hd)) {
            vec![state, reverse(arms), cons(true, body)]
        } else {
            let ks = xa_case_norm_datums(hd);
            let nstate = xa_case_dense_add_keys(ks, arm, state);
            xa_case_scan_dense(tail(cls), (arm + 1), nstate, cons(cons(arm, body), arms), defbody)
        }
    }
}

/// Emit the `.data` pointer table for a dense integer `case` jump table, filling gaps with the default label.
pub fn xa_case_emit_jtbl_data(tid: Val, cur: Val, lim: Val, kmap: Val, dlbl: Val, mod_: Val) -> Val {
    if (cur >= lim) {
        mod_
    } else {
        let arm = xa_sb_get_val(cur.to_string(), kmap);
        if arm.is_none() {
            xa_case_emit_jtbl_data(tid, (cur + 1), lim, kmap, dlbl, xa_cmod_emit_data(vec![47, dlbl], mod_))
        } else {
            let albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod_), "_", arm.to_string());
            xa_case_emit_jtbl_data(tid, (cur + 1), lim, kmap, dlbl, xa_cmod_emit_data(vec![47, albl], mod_))
        }
    }
}

/// Emit labeled arm bodies for a jump-table `case` (used by both dense integer and perfect-hash symbol jump tables).
pub fn xa_case_emit_arms(arms: Val, tid: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if arms.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let ent = head(arms);
        let arm = head(ent);
        let body = tail(ent);
        let albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod_), "_", arm.to_string());
        let m1 = xa_emit(mod_, label(albl));
        let rb = xa_cg_seq(body, intail, ctx, m1);
        let ctx1 = xa_ctx_restore_car(saved, rb);
        let m2 = xa_cg_cond_jmpdone(intail, ldone, tail(rb));
        xa_case_emit_arms(tail(arms), tid, ldone, intail, ctx1, m2)
    }
}

/// Subtract the minimum key from the untagged discriminant in rax to zero-base the dense jump-table index.
pub fn xa_cg_case_sub_min(mink: Val, mod_: Val) -> Val {
    if (mink == 0) {
        mod_
    } else if al_truthy(xa_i32_fits(mink)) {
        xa_emit(mod_, sub_ri(0, mink))
    } else {
        let m1 = xa_emit(mod_, mov_ri(1, mink));
        xa_emit(m1, sub_rr(0, 1))
    }
}

/// Compile a dense integer `case` (`cnt >= 4`, `span <= 256`) into an O(1) bounds-checked indirect jump table.
pub fn xa_cg_case_jtbl(keye: Val, mink: Val, span: Val, kmap: Val, arms: Val, defbody: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let idp = xa_cmod_next_id(mod_);
    let tid = head(idp);
    let m0 = tail(idp);
    let tlbl = xa_obj_sym(".Lctbl_", tid, m0);
    let dlbl = xa_obj_sym(".Lctd_", tid, m0);
    let ldp = xa_cmod_label(".Lce", m0);
    let ldone = head(ldp);
    let m1 = tail(ldp);
    let rk = xa_cg_expr(keye, None, ctx, m1);
    let ctx1 = xa_ctx_restore_car(saved, rk);
    let m2 = xa_emit(tail(rk), test_ri(0, 7));
    let m3 = xa_emit(m2, jcc("ne", dlbl));
    let m4 = xa_emit(m3, sar_ri(0, 3));
    let m5 = xa_cg_case_sub_min(mink, m4);
    let m6 = xa_emit(m5, cmp_ri(0, span));
    let m7 = xa_emit(m6, jcc("ae", dlbl));
    let m8 = xa_emit(m7, lea_rip(1, tlbl));
    let m9 = xa_emit(m8, mov_rx64(2, 1, 0));
    let m10 = xa_emit(m9, jmp_r(2));
    let m11 = xa_cmod_emit_data(vec![50], m10);
    let m12 = xa_cmod_emit_data(vec![0, tlbl], m11);
    let lim = (mink + span);
    let m13 = xa_case_emit_jtbl_data(tid, mink, lim, kmap, dlbl, m12);
    let ra = xa_case_emit_arms(arms, tid, ldone, intail, ctx1, m13);
    let ctx2 = xa_ctx_restore_car(saved, ra);
    let m14 = xa_emit(tail(ra), label(dlbl));
    let rd = xa_cg_case_def_body(defbody, intail, ctx2, m14);
    let ctx3 = xa_ctx_restore_car(saved, rd);
    if (intail == true) {
        cons(ctx3, tail(rd))
    } else {
        let m15 = xa_emit(tail(rd), label(ldone));
        cons(ctx3, m15)
    }
}

/// Emit the default arm of a jump-table `case`, returning `nil` (7) when no default clause is present.
pub fn xa_cg_case_def_body(defbody: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if defbody.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 7))))
    } else {
        xa_cg_seq(tail(defbody), intail, ctx, mod_)
    }
}

/// Emit a match test for one datum in a sequential `case` chain (immediate, fixnum, symbol pointer eq, or `rt_equal_bool`).
pub fn xa_cg_case_cmp_one(datum: Val, koff: Val, lhit: Val, ctx: Val, mod_: Val) -> Val {
    if datum.is_none() {
        xa_cg_case_cmp_imm(7, koff, lhit, mod_)
    } else if (numberp(datum) && al_truthy(xa_small_fix_imm_p(datum))) {
        xa_cg_case_cmp_imm((datum * 8), koff, lhit, mod_)
    } else if (numberp(datum) && al_truthy(xa_fixnum_fits(datum))) {
        xa_cg_case_cmp_eqreg(xa_cg_int_into(datum, 6, mod_), koff, lhit)
    } else if symbolp(datum) {
        xa_cg_case_cmp_eqreg(xa_cg_sym_lit_into(datum.to_string(), 6, mod_), koff, lhit)
    } else {
        xa_emit(
            mod_,
            xa_cg_quote_into(datum, 6),
            mov_rm(7, 5, koff),
            cmp_rr(7, 6),
            jcc("e", lhit),
            call("rt_equal_bool"),
            cmp_ri(0, 0),
            jcc("ne", lhit)
        )
    }
}

/// Emit a stack-slot load and immediate comparison jumping to `lhit` on match.
pub fn xa_cg_case_cmp_imm(imm: Val, koff: Val, lhit: Val, mod_: Val) -> Val {
    xa_emit(mod_, mov_rm(0, 5, koff), cmp_ri(0, imm), jcc("e", lhit))
}

/// Emit a stack-slot load and register `eq` comparison against `rsi` jumping to `lhit` on match.
pub fn xa_cg_case_cmp_eqreg(mod_: Val, koff: Val, lhit: Val) -> Val {
    xa_emit(mod_, mov_rm(7, 5, koff), cmp_rr(7, 6), jcc("e", lhit))
}

/// Emit sequential match tests for all datums belonging to one `case` clause.
pub fn xa_cg_case_cmp_list(ks: Val, koff: Val, lhit: Val, ctx: Val, mod_: Val) -> Val {
    if ks.is_none() {
        mod_
    } else {
        let m1 = xa_cg_case_cmp_one(head(ks), koff, lhit, ctx, mod_);
        xa_cg_case_cmp_list(tail(ks), koff, lhit, ctx, m1)
    }
}

/// Compile fallback `case` clauses as a sequential test-and-branch chain against the spilled discriminant slot.
pub fn xa_cg_case_chain_loop(cls: Val, koff: Val, ldone: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, xa_finish_tail(intail, ctx, xa_emit(mod_, mov_ri(0, 7))))
    } else {
        let cl = head(cls);
        let hd = head(cl);
        let body = tail(cl);
        if al_truthy(xa_case_is_def_head_p(hd)) {
            xa_cg_seq(body, intail, ctx, mod_)
        } else {
            let ks = xa_case_norm_datums(hd);
            let lp1 = xa_cmod_label(".Lch", mod_);
            let lhit = head(lp1);
            let lp2 = xa_cmod_label(".Lcn", tail(lp1));
            let lnxt = head(lp2);
            let m1 = xa_cg_case_cmp_list(ks, koff, lhit, ctx, tail(lp2));
            let m2 = xa_emit(m1, jmp(lnxt));
            let m3 = xa_emit(m2, label(lhit));
            let saved = xa_fnctx_xfcslot(ctx);
            let rb = xa_cg_seq(body, intail, ctx, m3);
            let ctx1 = xa_ctx_restore_car(saved, rb);
            xa_emit(
                tail(rb),
                xa_cg_cond_jmpdone(intail, ldone),
                label(lnxt),
                xa_cg_case_chain_loop(tail(cls), koff, ldone, intail, ctx1)
            )
        }
    }
}

/// Validate distinct non-empty symbol keys (< 256 bytes) and track min/max name lengths for perfect-hash symbol `case` dispatch.
pub fn xa_symcase_add_keys(ks: Val, arm: Val, state: Val) -> Val {
    if ks.is_none() {
        state
    } else if head(state).is_none() {
        state
    } else {
        let k = head(ks);
        if symbolp(k).is_none() {
            vec![None, 0, 0, 0, None, None]
        } else {
            let low = string_downcase(k.to_string());
            let slen = low.len();
            if ((slen < 1) || (slen >= 256)) {
                vec![None, 0, 0, 0, None, None]
            } else {
                let cnt = nth(1, state);
                let minlen = nth(2, state);
                let maxlen = nth(3, state);
                let kmap = nth(4, state);
                let syms = nth(5, state);
                if al_truthy(xa_sb_has_p(low, kmap)) {
                    vec![None, 0, 0, 0, None, None]
                } else {
                    let nkmap = xa_sb_put(low, arm, kmap);
                    let nsyms = cons(cons(low, arm), syms);
                    if (cnt == 0) {
                        xa_symcase_add_keys(tail(ks), arm, vec![true, 1, slen, slen, nkmap, nsyms])
                    } else {
                        let nmin = (if (slen < minlen) { slen } else { minlen });
                        let nmax = (if (slen > maxlen) { slen } else { maxlen });
                        xa_symcase_add_keys(tail(ks), arm, vec![true, (cnt + 1), nmin, nmax, nkmap, nsyms])
                    }
                }
            }
        }
    }
}

/// Scan `case` clauses to verify all non-default arms are distinct symbols eligible for O(1) perfect-hash dispatch.
pub fn xa_case_scan_sym(cls: Val, arm: Val, state: Val, arms: Val, defbody: Val) -> Val {
    if cls.is_none() {
        vec![state, reverse(arms), defbody]
    } else if head(state).is_none() {
        vec![state, reverse(arms), defbody]
    } else {
        let cl = head(cls);
        let hd = head(cl);
        let body = tail(cl);
        if al_truthy(xa_case_is_def_head_p(hd)) {
            vec![state, reverse(arms), cons(true, body)]
        } else if hd.is_none() {
            vec![vec![None, 0, 0, 0, None, None], reverse(arms), defbody]
        } else {
            let ks = xa_case_norm_datums(hd);
            let nstate = xa_symcase_add_keys(ks, arm, state);
            xa_case_scan_sym(tail(cls), (arm + 1), nstate, cons(cons(arm, body), arms), defbody)
        }
    }
}

/// Sample a discriminating byte from a symbol name at index `sel` (`>=0` fixed offset, `-1` last byte, `-2` middle byte,
/// `-3` second-to-last byte or `0` for 1-byte names, `<= -100` clamped offset `k = -100 - sel`: byte `min(k, len-1)`).
pub fn xa_symcase_byte_at(s: Val, sel: Val) -> Val {
    if (sel >= 0) {
        al_at(s, sel)
    } else if (sel == -1) {
        al_at(s, al_wrap((s.len() - 1)))
    } else if (sel == -3) {
        if (s.len() < 2) {
            0
        } else {
            al_at(s, al_wrap((s.len() - 2)))
        }
    } else if (sel <= -100) {
        let k = al_wrap((-100 - sel));
        let lst = al_wrap((s.len() - 1));
        al_at(s, (if (k < lst) { k } else { lst }))
    } else {
        al_at(s, (s.len() >> 1))
    }
}

/// Pack symbol length and up to two discriminating bytes into a compact integer hash pre-key.
pub fn xa_symcase_key(s: Val, sel1: Val, sel2: Val) -> Val {
    let n = s.len();
    let b1 = (if sel1.is_none() { 0 } else { xa_symcase_byte_at(s, sel1) });
    let b2 = (if sel2.is_none() { 0 } else { xa_symcase_byte_at(s, sel2) });
    al_wrap((al_wrap((n << 16)) + al_wrap((al_wrap((b1 << 8)) + b2))))
}

/// Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint) for symbol discrimination.
pub fn xa_symcase_cands_loop(cur: Val, lim: Val, acc: Val) -> Val {
    if (cur >= lim) {
        reverse(cons(-2, cons(-1, acc)))
    } else {
        xa_symcase_cands_loop((cur + 1), lim, cons(cur, acc))
    }
}

/// Append clamped selectors (`-100 - k`) for offsets `k` in `cur..lim-1`, which only some (longer) names reach, so
/// sets mixing short and long names (e.g. `+` with `map-get`/`map-put`) can still be told apart.
pub fn xa_symcase_clamp_cands_loop(cur: Val, lim: Val, acc: Val) -> Val {
    if (cur >= lim) {
        reverse(acc)
    } else {
        xa_symcase_clamp_cands_loop((cur + 1), lim, cons((-100 - cur), acc))
    }
}

/// Search selector triples `a < b < c` drawn in order from `cs` for a collision-free 3-byte pre-key; nil if none.
pub fn xa_symcase_find_sels3(syms: Val, c1: Val, c2: Val, c3: Val) -> Val {
    if c1.is_none() {
        None
    } else if (c2.is_none() || tail(c2).is_none()) {
        if tail(c1).is_none() {
            None
        } else {
            xa_symcase_find_sels3(syms, tail(c1), tail(tail(c1)), (if pairp(tail(tail(c1))) { tail(tail(tail(c1))) } else { None }))
        }
    } else if c3.is_none() {
        xa_symcase_find_sels3(syms, c1, tail(c2), tail(tail(c2)))
    } else {
        let r = xa_symcase_pair_keys3(syms, head(c1), head(c2), head(c3), None, None);
        if r.is_none().is_none() {
            vec![head(c1), head(c2), head(c3), r]
        } else {
            xa_symcase_find_sels3(syms, c1, c2, tail(c3))
        }
    }
}

/// Take at most `n` leading items of `xs` (bounds the selector-triple search).
pub fn xa_symcase_take(xs: Val, n: Val, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        reverse(acc)
    } else {
        xa_symcase_take(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Test whether a 1- or 2-byte selector pair assigns a unique pre-key to every symbol in the `case`.
pub fn xa_symcase_pair_keys(syms: Val, sel1: Val, sel2: Val, seen: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let it = head(syms);
        let k = xa_symcase_key(head(it), sel1, sel2);
        let kstr = k.to_string();
        if al_truthy(xa_sb_has_p(kstr, seen)) {
            None
        } else {
            xa_symcase_pair_keys(tail(syms), sel1, sel2, xa_sb_put(kstr, true, seen), cons(cons(k, it), acc))
        }
    }
}

/// Search pairs of byte-offset selectors for a collision-free symbol pre-key.
pub fn xa_symcase_find_sels2(syms: Val, c1: Val, rem2: Val, allc: Val) -> Val {
    if c1.is_none() {
        None
    } else if rem2.is_none() {
        let nx = tail(c1);
        if (nx.is_none() || tail(nx).is_none()) {
            None
        } else {
            xa_symcase_find_sels2(syms, nx, tail(nx), allc)
        }
    } else {
        let res = xa_symcase_pair_keys(syms, head(c1), head(rem2), None, None);
        if res.is_none().is_none() {
            vec![head(c1), head(rem2), res]
        } else {
            xa_symcase_find_sels2(syms, c1, tail(rem2), allc)
        }
    }
}

/// Try single byte-offset selectors first before falling back to 2-byte selector pairs.
pub fn xa_symcase_find_sels1(syms: Val, cands: Val, allc: Val) -> Val {
    if cands.is_none() {
        xa_symcase_find_sels2(syms, allc, (if pairp(allc) { tail(allc) } else { None }), allc)
    } else {
        let res = xa_symcase_pair_keys(syms, head(cands), None, None, None);
        if res.is_none().is_none() {
            vec![head(cands), None, res]
        } else {
            xa_symcase_find_sels1(syms, tail(cands), allc)
        }
    }
}

/// Combine symbol length and three sampled bytes (`0`, mid, last) via shifts/XOR when 2 bytes cannot disambiguate all symbols.
pub fn xa_symcase_key3(s: Val, sel1: Val, sel2: Val, sel3: Val) -> Val {
    let n = s.len();
    let b1 = xa_symcase_byte_at(s, sel1);
    let b2 = xa_symcase_byte_at(s, sel2);
    let b3 = xa_symcase_byte_at(s, sel3);
    (((al_wrap((n << 18)) ^ al_wrap((b1 << 11))) ^ al_wrap((b2 << 5))) ^ b3)
}

/// Verify that the 3-byte hash pre-key produces unique keys across all case symbols.
pub fn xa_symcase_pair_keys3(syms: Val, sel1: Val, sel2: Val, sel3: Val, seen: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let it = head(syms);
        let k = xa_symcase_key3(head(it), sel1, sel2, sel3);
        let kstr = k.to_string();
        if al_truthy(xa_sb_has_p(kstr, seen)) {
            None
        } else {
            xa_symcase_pair_keys3(tail(syms), sel1, sel2, sel3, xa_sb_put(kstr, true, seen), cons(cons(k, it), acc))
        }
    }
}

/// Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols: in-range
/// offsets first, then clamped offsets (`xa-symcase-byte-at`) up to `min(maxlen, 16)`, then a bounded triple search.
pub fn xa_symcase_find_sels(syms: Val, minlen: Val, maxlen: Val) -> Val {
    let res0 = xa_symcase_pair_keys(syms, None, None, None, None);
    if res0.is_none().is_none() {
        vec![None, None, None, res0]
    } else {
        let lim = (if (minlen < 16) { minlen } else { 16 });
        let clim = (if (maxlen < 16) { maxlen } else { 16 });
        let cands = append(xa_symcase_cands_loop(0, lim, None), xa_symcase_clamp_cands_loop(lim, clim, None));
        let r12 = xa_symcase_find_sels1(syms, cands, cands);
        if r12.is_none().is_none() {
            vec![head(r12), nth(1, r12), None, nth(2, r12)]
        } else {
            let r3a = if ((minlen >= 1) && (maxlen <= 255)) {
                xa_symcase_pair_keys3(syms, 0, -3, -1, None, None)
            } else {
                None
            };
            if r3a.is_none().is_none() {
                vec![0, -3, -1, r3a]
            } else {
                let r3 = xa_symcase_pair_keys3(syms, 0, -2, -1, None, None);
                if r3.is_none().is_none() {
                    vec![0, -2, -1, r3]
                } else {
                    let tc = xa_symcase_take(cands, 12, None);
                    xa_symcase_find_sels3(syms, tc, tail(tc), (if pairp(tail(tc)) { tail(tail(tc)) } else { None }))
                }
            }
        }
    }
}

/// Round a count up to the next power of two (minimum 4) for perfect-hash table sizing.
pub fn xa_symcase_next_pow2(n: Val, p: Val) -> Val {
    if (p >= n) {
        p
    } else {
        xa_symcase_next_pow2(n, (p * 2))
    }
}

/// Test whether `(key * mult >> sh) & mask` maps every symbol pre-key to a distinct hash-table slot.
pub fn xa_symcase_try_slots(klist: Val, mask: Val, mult: Val, sh: Val, smap: Val) -> Val {
    if klist.is_none() {
        smap
    } else {
        let it = head(klist);
        let key = head(it);
        let slot = ((al_wrap((key * mult)) >> (sh & 63)) & mask);
        let sstr = slot.to_string();
        if al_truthy(xa_sb_has_p(sstr, smap)) {
            None
        } else {
            xa_symcase_try_slots(tail(klist), mask, mult, sh, xa_sb_put(sstr, tail(it), smap))
        }
    }
}

/// Search shift amounts for a collision-free multiplicative perfect hash with a given multiplier and table mask.
pub fn xa_symcase_try_shifts(klist: Val, mask: Val, mult: Val, shifts: Val) -> Val {
    if shifts.is_none() {
        None
    } else {
        let sh = head(shifts);
        let hit = xa_symcase_try_slots(klist, mask, mult, sh, None);
        if hit.is_none().is_none() {
            cons(sh, hit)
        } else {
            xa_symcase_try_shifts(klist, mask, mult, tail(shifts))
        }
    }
}

/// Search candidate hash multipliers for a collision-free slot mapping.
pub fn xa_symcase_try_mults(klist: Val, mask: Val, mults: Val, shifts: Val) -> Val {
    if mults.is_none() {
        None
    } else {
        let mult = head(mults);
        let hit = xa_symcase_try_shifts(klist, mask, mult, shifts);
        if hit.is_none().is_none() {
            cons(mult, hit)
        } else {
            xa_symcase_try_mults(klist, mask, tail(mults), shifts)
        }
    }
}

/// Search candidate power-of-two table sizes (up to 256) to find a minimal collision-free perfect hash.
pub fn xa_symcase_try_ms(klist: Val, ms: Val, mults: Val, shifts: Val) -> Val {
    if ms.is_none() {
        None
    } else {
        let m = head(ms);
        let hit = xa_symcase_try_mults(klist, (m - 1), mults, shifts);
        if hit.is_none().is_none() {
            vec![m, head(hit), head(tail(hit)), tail(tail(hit))]
        } else {
            xa_symcase_try_ms(klist, tail(ms), mults, shifts)
        }
    }
}

/// Solve an O(1) multiplicative perfect hash `(sel1, sel2, sel3, size, mult, shift, slotmap)` for a symbol `case`.
pub fn xa_symcase_solve(syms: Val, cnt: Val, minlen: Val, maxlen: Val) -> Val {
    let sels = xa_symcase_find_sels(syms, minlen, maxlen);
    if sels.is_none() {
        None
    } else {
        let sel1 = head(sels);
        let sel2 = nth(1, sels);
        let sel3 = nth(2, sels);
        let klist = nth(3, sels);
        let m0 = xa_symcase_next_pow2(cnt, 4);
        let m1 = (if ((m0 * 2) < 256) { (m0 * 2) } else { 256 });
        let m2 = (if ((m0 * 4) < 256) { (m0 * 4) } else { 256 });
        let ms = (if (m0 == 256) { vec![256] } else { (if (m1 == m2) { vec![m0, m1] } else { vec![m0, m1, m2] }) });
        let s1 = vec![16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36];
        let h1 = xa_symcase_try_ms(klist, ms, vec![1], vec![0, 8, 16, 1, 2, 4, 12, 20]);
        let sol = if h1.is_none().is_none() {
            h1
        } else {
            xa_symcase_try_ms(klist, ms, vec![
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
        };
        if sol.is_none() {
            None
        } else {
            vec![sel1, sel2, head(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3]
        }
    }
}

/// Intern all symbol literals referenced by a symbol-`case` dispatch table and return their `xsym_*` label map.
pub fn xa_symcase_intern_all(syms: Val, map: Val, mod_: Val) -> Val {
    if syms.is_none() {
        cons(map, mod_)
    } else {
        let low = head(head(syms));
        let pair = xa_cmod_intern_sym(low, mod_);
        let slbl = xa_obj_sym("xsym_", head(pair), tail(pair));
        xa_symcase_intern_all(tail(syms), xa_sb_put(low, slbl, map), tail(pair))
    }
}

/// Emit machine code loading one discriminating byte from a symbol's name string (rsi, length rcx) into `rdx`.
pub fn xa_symcase_emit_load_byte(sel: Val, mod_: Val) -> Val {
    if (sel >= 0) {
        xa_emit(mod_, movzx_rm8(2, 6, (14 + sel)))
    } else if (sel <= -100) {
        let k = (-100 - sel);
        let lp = xa_cmod_label(".Lcsk", mod_);
        let lok = head(lp);
        xa_emit(
            tail(lp),
            lea_rm(2, 1, -1),
            cmp_ri(2, k),
            jcc("be", lok),
            mov_ri(2, k),
            label(lok),
            add_ri(2, 14),
            movzx_rx8(2, 6, 2)
        )
    } else if (sel == -1) {
        let m1 = xa_emit(mod_, lea_rm(2, 1, 13));
        xa_emit(m1, movzx_rx8(2, 6, 2))
    } else if (sel == -3) {
        let m1 = xa_emit(mod_, lea_rm(2, 1, 12));
        xa_emit(m1, movzx_rx8(2, 6, 2))
    } else {
        xa_emit(mod_, mov_rr(2, 1), shr_ri(2, 1), add_ri(2, 14), movzx_rx8(2, 6, 2))
    }
}

/// Emit instructions computing the packed length+bytes hash pre-key into `r10` matching `xa-symcase-key`/`xa-symcase-key3`.
pub fn xa_symcase_emit_key_build(sel1: Val, sel2: Val, sel3: Val, mod_: Val) -> Val {
    if sel3.is_none().is_none() {
        xa_emit(
            mod_,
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
    } else {
        let m1 = xa_emit(mod_, mov_rr(10, 1));
        let m2 = xa_emit(m1, shl_ri(10, 16));
        let m3 = if sel1.is_none() {
            m2
        } else {
            xa_emit(m2, xa_symcase_emit_load_byte(sel1), shl_ri(2, 8), or_rr(10, 2))
        };
        if sel2.is_none() {
            m3
        } else {
            let mc = xa_symcase_emit_load_byte(sel2, m3);
            xa_emit(mc, or_rr(10, 2))
        }
    }
}

/// Emit the `.data` verification table of expected `xsym_*` addresses (or 0 for empty slots) for perfect-hash symbol `case`.
pub fn xa_symcase_emit_symtbl(cur: Val, lim: Val, smap: Val, symmap: Val, mod_: Val) -> Val {
    if (cur >= lim) {
        mod_
    } else {
        let hit = xa_sb_get_val(cur.to_string(), smap);
        if hit.is_none() {
            xa_symcase_emit_symtbl((cur + 1), lim, smap, symmap, xa_cmod_emit_data(vec![46, 0], mod_))
        } else {
            let slbl = xa_sb_get_val(head(hit), symmap);
            xa_symcase_emit_symtbl((cur + 1), lim, smap, symmap, xa_cmod_emit_data(vec![47, slbl], mod_))
        }
    }
}

/// Emit the `.data` jump-target table for a perfect-hash symbol `case`, pointing empty slots to the default label.
pub fn xa_symcase_emit_jtbl(tid: Val, cur: Val, lim: Val, smap: Val, dlbl: Val, mod_: Val) -> Val {
    if (cur >= lim) {
        mod_
    } else {
        let hit = xa_sb_get_val(cur.to_string(), smap);
        if hit.is_none() {
            xa_symcase_emit_jtbl(tid, (cur + 1), lim, smap, dlbl, xa_cmod_emit_data(vec![47, dlbl], mod_))
        } else {
            let arm = tail(hit);
            let albl = xa_cat3(xa_obj_sym(".Lcta_", tid, mod_), "_", arm.to_string());
            xa_symcase_emit_jtbl(tid, (cur + 1), lim, smap, dlbl, xa_cmod_emit_data(vec![47, albl], mod_))
        }
    }
}

/// Compile a symbol `case` (`4..128` symbols) into O(1) perfect-hash dispatch with exact interned-symbol pointer verification.
pub fn xa_cg_case_symjtbl(keye: Val, minlen: Val, maxlen: Val, syms: Val, arms: Val, defbody: Val, sol: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let sel1 = nth(0, sol);
    let sel2 = nth(1, sol);
    let msz = nth(2, sol);
    let mult = nth(3, sol);
    let sh = nth(4, sol);
    let smap = nth(5, sol);
    let issym = (xa_expr_type(keye, ctx, mod_) == "sym");
    let saved = xa_fnctx_xfcslot(ctx);
    let sip = xa_symcase_intern_all(syms, None, mod_);
    let symmap = head(sip);
    let idp = xa_cmod_next_id(tail(sip));
    let tid = head(idp);
    let m0 = tail(idp);
    let symlbl = xa_obj_sym(".Lcsy_", tid, m0);
    let tlbl = xa_obj_sym(".Lctbl_", tid, m0);
    let dlbl = xa_obj_sym(".Lctd_", tid, m0);
    let ldp = xa_cmod_label(".Lce", m0);
    let ldone = head(ldp);
    let rk = xa_cg_expr(keye, None, ctx, tail(ldp));
    let ctx1 = xa_ctx_restore_car(saved, rk);
    let m4 = if al_truthy(issym) {
        tail(rk)
    } else {
        xa_emit(tail(rk), mov_rr(10, 0), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", dlbl))
    };
    let m5 = xa_emit(m4, mov_rm(6, 0, 5));
    let m6 = xa_emit(m5, mov_rm(1, 6, 6));
    let m7 = if (minlen == maxlen) {
        xa_emit(m6, cmp_ri(1, minlen), jcc("ne", dlbl))
    } else {
        xa_emit(m6, cmp_ri(1, minlen), jcc("b", dlbl), cmp_ri(1, maxlen), jcc("a", dlbl))
    };
    let m8 = xa_symcase_emit_key_build(sel1, sel2, nth(6, sol), m7);
    let m9 = (if (mult == 1) { m8 } else { xa_emit(m8, imul_rri(10, 10, mult)) });
    let m10 = (if (sh == 0) { m9 } else { xa_emit(m9, shr_ri(10, sh)) });
    let m11 = xa_emit(m10, and_ri(10, (msz - 1)));
    let m12 = xa_emit(m11, lea_rip(6, symlbl));
    let m13 = xa_emit(m12, mov_rx64(2, 6, 10));
    let m14 = xa_emit(m13, test_rr(2, 2));
    let m15 = xa_emit(m14, jcc("e", dlbl));
    let m16 = xa_emit(m15, mov_rm(2, 2, 0));
    let m17 = xa_emit(m16, cmp_rr(0, 2));
    let m18 = xa_emit(m17, jcc("ne", dlbl));
    let m19 = xa_emit(m18, lea_rip(6, tlbl));
    let m20 = xa_emit(m19, mov_rx64(2, 6, 10));
    let m21 = xa_emit(m20, jmp_r(2));
    let md1 = xa_cmod_emit_data(vec![50], m21);
    let md2 = xa_cmod_emit_data(vec![0, symlbl], md1);
    let md3 = xa_symcase_emit_symtbl(0, msz, smap, symmap, md2);
    let md4 = xa_cmod_emit_data(vec![50], md3);
    let md5 = xa_cmod_emit_data(vec![0, tlbl], md4);
    let md6 = xa_symcase_emit_jtbl(tid, 0, msz, smap, dlbl, md5);
    let ra = xa_case_emit_arms(arms, tid, ldone, intail, ctx1, md6);
    let ctx2 = xa_ctx_restore_car(saved, ra);
    let me1 = xa_emit(tail(ra), label(dlbl));
    let rd = xa_cg_case_def_body(defbody, intail, ctx2, me1);
    let ctx3 = xa_ctx_restore_car(saved, rd);
    if (intail == true) {
        cons(ctx3, tail(rd))
    } else {
        cons(ctx3, xa_emit(tail(rd), label(ldone)))
    }
}

/// Attempt to compile a `case` expression as an O(1) perfect-hash symbol jump table, returning `nil` if ineligible.
pub fn xa_cg_case_try_sym(keye: Val, cls: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let sc = xa_case_scan_sym(cls, 0, vec![true, 0, 0, 0, None, None], None, None);
    let st = head(sc);
    let ok = head(st);
    let cnt = nth(1, st);
    if (al_truthy(ok) && (cnt >= 4) && (cnt <= 128)) {
        let syms = reverse(nth(5, st));
        let sol = xa_symcase_solve(syms, cnt, nth(2, st), nth(3, st));
        if sol.is_none() {
            None
        } else {
            xa_cg_case_symjtbl(keye, nth(2, st), nth(3, st), syms, nth(1, sc), nth(2, sc), sol, intail, ctx, mod_)
        }
    } else {
        None
    }
}

/// Compile `(case key clause ...)` via dense integer jump table, perfect-hash symbol jump table, or sequential chain.
pub fn xa_cg_case(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let keye = head(args);
    let cls = tail(args);
    if cls.is_none() {
        xa_cg_case_empty(keye, intail, ctx, mod_)
    } else {
        let initst = vec![true, 0, 0, 0, None];
        let sc = xa_case_scan_dense(cls, 0, initst, None, None);
        let st = head(sc);
        let ok = head(st);
        let cnt = nth(1, st);
        let mink = nth(2, st);
        let maxk = nth(3, st);
        let kmap = nth(4, st);
        let span = ((maxk - mink) + 1);
        if (al_truthy(ok) && (cnt >= 4) && (span <= 256)) {
            xa_cg_case_jtbl(keye, mink, span, kmap, nth(1, sc), nth(2, sc), intail, ctx, mod_)
        } else {
            let sres = xa_cg_case_try_sym(keye, cls, intail, ctx, mod_);
            if sres.is_none().is_none() {
                sres
            } else {
                let saved = xa_fnctx_xfcslot(ctx);
                let sp = xa_ctx_alloc_slot(ctx);
                let ks = head(sp);
                let ctx1 = tail(sp);
                let koff = xa_slot_off(ks);
                let rk = xa_cg_expr(keye, None, ctx1, mod_);
                let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), rk);
                let m1 = xa_emit(tail(rk), mov_mr(5, koff, 0));
                let lp = xa_cmod_label(".Lce", m1);
                let ldone = head(lp);
                let rc = xa_cg_case_chain_loop(cls, koff, ldone, intail, ctx2, tail(lp));
                let ctx3 = xa_ctx_restore_car(saved, rc);
                if (intail == true) {
                    cons(ctx3, tail(rc))
                } else {
                    let m2 = xa_emit(tail(rc), label(ldone));
                    cons(ctx3, m2)
                }
            }
        }
    }
}

/// Compile a clausal-less `(case key)` by evaluating `key` for side effects and returning `nil`.
pub fn xa_cg_case_empty(keye: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rk = xa_cg_expr(keye, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, rk);
    let m1 = xa_emit(tail(rk), mov_ri(0, 7));
    cons(ctx1, xa_finish_tail(intail, ctx1, m1))
}

/// Emit a fused tag-5 + header-subtag conditional branch (matching raw structs 120/152 alongside boxed vec 104 for `vecp`).
pub fn xa_cg_branch_tag5p(sub: Val, arg: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_tag5p_fold(sub, arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_branch_const((fold == 1), wanttrue, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m0 = tail(r1);
        if wanttrue.is_none() {
            xa_cg_branch_tag5p_false(sub, lbl, ctx1, m0)
        } else {
            let lp = xa_cmod_label(".Lf", m0);
            let lfail = head(lp);
            let m1 = xa_emit(tail(lp), lea_rm(1, 0, -5));
            let m2 = xa_emit(m1, test_ri(1, 7));
            let m3 = xa_emit(m2, jcc("ne", lfail));
            let m4 = xa_emit(m3, mov_rm(1, 0, -5));
            if (sub == 104) {
                cons(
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
            } else {
                cons(ctx1, xa_emit(m4, and_ri(1, 248), cmp_ri(1, sub), jcc("e", lbl), label(lfail)))
            }
        }
    }
}

/// Emit the jump-on-false path of a tag-5 + header-subtag branch check.
pub fn xa_cg_branch_tag5p_false(sub: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let m1 = xa_emit(mod_, lea_rm(1, 0, -5));
    let m2 = xa_emit(m1, test_ri(1, 7));
    let m3 = xa_emit(m2, jcc("ne", lbl));
    let m4 = xa_emit(m3, mov_rm(1, 0, -5));
    if (sub == 104) {
        let lp = xa_cmod_label(".Lok", m4);
        let lok = head(lp);
        cons(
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
    } else {
        cons(ctx, xa_emit(m4, and_ri(1, 248), cmp_ri(1, sub), jcc("ne", lbl)))
    }
}

/// Compile a value-producing tag-5 heap-subtag predicate (`vecp`, `mapp`, `f64p`, etc.) with static folding and branchless `cmov`.
pub fn xa_cg_inline_tag5p(sub: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let fold = xa_static_tag5p_fold(sub, arg, ctx, mod_);
    if fold.is_none().is_none() {
        xa_cg_emit_static_bool(fold, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(arg, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let lp = xa_cmod_label(".Ld", tail(r1));
        let ldone = head(lp);
        let m0 = xa_emit(tail(lp), mov_rr(2, 0));
        let m1 = xa_emit(m0, mov_ri(0, 7));
        let m2 = xa_emit(m1, lea_rm(1, 2, -5));
        let m3 = xa_emit(m2, test_ri(1, 7));
        let m4 = xa_emit(m3, jcc("ne", ldone));
        let m5 = xa_emit(m4, mov_rm(1, 2, -5));
        if (sub == 104) {
            let lp2 = xa_cmod_label(".Lh", m5);
            let lhit = head(lp2);
            cons(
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
        } else {
            cons(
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
        }
    }
}

/// Emit an inline tag-5 length load from object payload offset +3 with cold slow-path fallback.
pub fn xa_cg_inline_tag5len(sub: Val, slowlbl: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    xa_cg_inline_tag5len_off(sub, 3, slowlbl, arg, intail, ctx, mod_)
}

/// Emit an inline tag-5 length load from a caller-specified payload offset (e.g., `+19` for `slice-len`) with cold fallback.
pub fn xa_cg_inline_tag5len_off(sub: Val, off: Val, slowlbl: Val, arg: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let at = xa_expr_type(arg, ctx, mod_);
    let isslice = ((sub == 200) && (at == "slice"));
    let istag5 = ((sub == 104) && (at == "vec"));
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr(arg, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    if al_truthy(isslice) {
        cons(
            ctx1,
            xa_emit(xa_emit(tail(r1), mov_rm(0, 0, off)), shl_ri(0, 3), xa_finish_tail(intail, ctx1))
        )
    } else {
        let lp1 = xa_cmod_label(".Ls", tail(r1));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m0 = if al_truthy(istag5) {
            tail(lp2)
        } else {
            xa_emit(tail(lp2), lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", lslow))
        };
        cons(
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
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![1, 7, 0]),
                xa_cmod_emit_cold(vec![9, slowlbl]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Emit a fixnum tag check on index register `rsi` unless statically proven a fixnum.
pub fn xa_cg_vecref_idx_tag(isfix: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isfix) {
        mod_
    } else {
        let m1 = xa_emit(mod_, test_ri(6, 7));
        xa_emit(m1, jcc("ne", lslow))
    }
}

/// Emit a tag-5 + boxed-vector subtag (104) check on `reg`, skipping tag-5 when `istag5` (`"vec"`) or all checks when `isvec`.
pub fn xa_cg_vecref_tag5_chk_ex(isvec: Val, istag5: Val, reg: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isvec) {
        mod_
    } else if al_truthy(istag5) {
        xa_emit(mod_, mov_rm(1, reg, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", lslow))
    } else {
        xa_emit(
            mod_,
            lea_rm(1, reg, -5),
            test_ri(1, 7),
            jcc("ne", lslow),
            mov_rm(1, reg, -5),
            and_ri(1, 248),
            cmp_ri(1, 104),
            jcc("ne", lslow)
        )
    }
}

/// Emit a tag-5 + boxed-vector subtag (104) check on `reg` unless statically proven a boxed vector.
pub fn xa_cg_vecref_tag5_chk(isvec: Val, reg: Val, lslow: Val, mod_: Val) -> Val {
    xa_cg_vecref_tag5_chk_ex(isvec, None, reg, lslow, mod_)
}

/// Compile `vec-ref` inline, specializing constant indices and eliding tag/bounds checks when proven by static types and BCE.
pub fn xa_cg_inline_vecref_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vexpr = head(args);
    let iexpr = nth(1, args);
    if (numberp(iexpr) && (iexpr >= 0) && (iexpr <= 1000000)) {
        xa_cg_inline_vecref_const(vexpr, iexpr, intail, ctx, mod_)
    } else {
        let vt = xa_expr_type(vexpr, ctx, mod_);
        let isvec = al_or(xa_boxed_vec_type_p(vt, mod_), || xa_bce_bvec_p(vexpr, ctx, mod_));
        let istag5 = (vt == "vec");
        let ifix = xa_expr_fixnum_p(iexpr, ctx, mod_);
        let inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod_);
        let pr = xa_cg_pair_args(vexpr, iexpr, ctx, mod_);
        let ctx1 = head(pr);
        if (al_truthy(isvec) && al_truthy(ifix) && al_truthy(inb)) {
            cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), lea_rm(2, 7, 11)),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    xa_finish_tail(intail, ctx1)
                )
            )
        } else {
            let lp1 = xa_cmod_label(".Ls", tail(pr));
            let lslow = head(lp1);
            let lp2 = xa_cmod_label(".Ld", tail(lp1));
            let ldone = head(lp2);
            let m7 = xa_cg_vecref_tag5_chk_ex(isvec, istag5, 7, lslow, tail(lp2));
            let m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7);
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m8
                    } else {
                        xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    },
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    label(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![9, "rt_b_vec_ref"]),
                    xa_cmod_emit_cold(vec![7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )
        }
    }
}

/// Compile `vec-ref` with a non-negative constant index for ADT tags, raw/boxed structs, and BCE-verified vectors.
pub fn xa_cg_inline_vecref_const(vexpr: Val, idx: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let vt = xa_expr_type(vexpr, ctx, mod_);
    let nf = (if stringp(vt) { xa_typ_struct_nf(vt, mod_) } else { None });
    let israw = (if numberp(nf) { xa_raw_f64_struct_p(vt, mod_) } else { None });
    let isi64raw = (if numberp(nf) { xa_raw_i64_struct_p(vt, mod_) } else { None });
    if ((idx == 0) && al_truthy(xa_adt_type_p(vt, mod_))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(vexpr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rm(0, 0, 11));
        cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    } else if (numberp(nf) && (idx >= 0) && (idx <= nf)) {
        if al_truthy(israw) {
            let vloc = (if (idx >= 1) { xa_verified_raw_struct_param_p(vexpr, 120, idx, ctx, mod_) } else { None });
            if vloc.is_none().is_none() {
                xa_cg_raw_verified_ref(vloc, 120, idx, intail, ctx, mod_)
            } else {
                let saved = xa_fnctx_xfcslot(ctx);
                let r1 = xa_cg_expr(vexpr, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, r1);
                xa_cg_raw_checked_ref(120, idx, intail, ctx1, tail(r1))
            }
        } else if al_truthy(isi64raw) {
            let vloc = (if (idx >= 1) { xa_verified_raw_struct_param_p(vexpr, 152, idx, ctx, mod_) } else { None });
            if vloc.is_none().is_none() {
                xa_cg_raw_verified_ref(vloc, 152, idx, intail, ctx, mod_)
            } else {
                let saved = xa_fnctx_xfcslot(ctx);
                let r1 = xa_cg_expr(vexpr, None, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, r1);
                xa_cg_raw_checked_ref(152, idx, intail, ctx1, tail(r1))
            }
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(vexpr, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), mov_rm(0, 0, (11 + (idx * 8))));
            cons(ctx1, xa_finish_tail(intail, ctx1, m1))
        }
    } else {
        let isvec = al_or(
            xa_bce_bvec_p(vexpr, ctx, mod_),
            || if israw.is_none() {
                (if isi64raw.is_none() { al_or(xa_adt_type_p(vt, mod_), || numberp(nf)) } else { None })
            } else {
                None
            }
        );
        let istag5 = (vt == "vec");
        let inb = xa_bce_inbounds_p(vexpr, idx, ctx, mod_);
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(vexpr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let i8 = (idx * 8);
        if (al_truthy(isvec) && al_truthy(inb)) {
            let m11 = xa_emit(tail(r1), mov_rm(0, 0, (11 + i8)));
            cons(ctx1, xa_finish_tail(intail, ctx1, m11))
        } else {
            let lp1 = xa_cmod_label(".Ls", tail(r1));
            let lslow = head(lp1);
            let lp2 = xa_cmod_label(".Ld", tail(lp1));
            let ldone = head(lp2);
            let m7 = xa_cg_vecref_tag5_chk_ex(isvec, istag5, 0, lslow, tail(lp2));
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m7
                    } else {
                        xa_emit(m7, mov_rm(1, 0, 3), cmp_ri(1, idx), jcc("be", lslow))
                    },
                    mov_rm(0, 0, (11 + i8)),
                    label(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![1, 7, 0]),
                    xa_cmod_emit_cold(vec![4, 6, i8]),
                    xa_cmod_emit_cold(vec![9, "rt_b_vec_ref"]),
                    xa_cmod_emit_cold(vec![7, ldone]),
                    xa_finish_tail(intail, ctx1)
                )
            )
        }
    }
}

/// Emit a string low-tag (2) check on `rdi` jumping to `lslow` unless statically known to be `str`.
pub fn xa_cg_cca_str_chk(isstr: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isstr) {
        mod_
    } else {
        xa_emit(mod_, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", lslow))
    }
}

/// Emit a fixnum tag check on `rsi` jumping to `lslow` unless statically known to be a fixnum.
pub fn xa_cg_cca_idx_chk(isidx: Val, lslow: Val, mod_: Val) -> Val {
    if al_truthy(isidx) {
        mod_
    } else {
        let m1 = xa_emit(mod_, test_ri(6, 7));
        xa_emit(m1, jcc("ne", lslow))
    }
}

/// Compile `char-code-at` / `byte` inline with optional static type and BCE bounds-check elision.
pub fn xa_cg_inline_cca_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isstr = (xa_expr_type(head(args), ctx, mod_) == "str");
    let isidx = xa_expr_fixnum_p(nth(1, args), ctx, mod_);
    let inb = xa_bce_inbounds_p(head(args), nth(1, args), ctx, mod_);
    let pr = xa_cg_pair_args(head(args), nth(1, args), ctx, mod_);
    let ctx1 = head(pr);
    if (al_truthy(isstr) && al_truthy(isidx) && al_truthy(inb)) {
        cons(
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
    } else {
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m3 = xa_cg_cca_idx_chk(isidx, lslow, xa_cg_cca_str_chk(isstr, lslow, tail(lp2)));
        let m4 = xa_emit(m3, mov_rr(1, 6));
        let m5 = xa_emit(m4, sar_ri(1, 3));
        cons(
            ctx1,
            xa_emit(
                (if al_truthy(inb) { m5 } else { xa_emit(m5, mov_rm(2, 7, 6), cmp_rr(1, 2), jcc("ae", lslow)) }),
                lea_rm(2, 7, 14),
                movzx_rx8(0, 2, 1),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lslow]),
                xa_cmod_emit_cold(vec![9, "rt_b_char_code_at"]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx1)
            )
        )
    }
}

/// Emit an `-O2` inline fast path for `bytes-skip-ws` handling 0 or 1 leading ASCII space without a runtime call.
pub fn xa_cg_inline_bytes_skip_ws_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let sexpr = head(args);
    let iexpr = nth(1, args);
    let isstr = (xa_expr_type(sexpr, ctx, mod_) == "str");
    let isfix = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod_);
    let ctx1 = head(pr);
    let lp1 = xa_cmod_label(".Ls", tail(pr));
    let lslow = head(lp1);
    let lp2 = xa_cmod_label(".Lr", tail(lp1));
    let lret0 = head(lp2);
    let lp3 = xa_cmod_label(".Ld", tail(lp2));
    let ldone = head(lp3);
    let __th_1 = lp3;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_cg_cca_str_chk(isstr, lslow, __th_2);
    let __th_4 = xa_cg_cca_idx_chk(isfix, lslow, __th_3);
    let __th_5 = xa_cmod_emit(vec![1, 1, 6], __th_4);
    let __th_6 = xa_cmod_emit(vec![36, 1, 3], __th_5);
    let __th_7 = xa_cmod_emit(vec![2, 2, 7, 6], __th_6);
    let __th_8 = xa_cmod_emit(vec![22, 1, 2], __th_7);
    let __th_9 = xa_cmod_emit(vec![5, "e", lret0], __th_8);
    let __th_10 = xa_cmod_emit(vec![5, "a", lslow], __th_9);
    let __th_11 = xa_cmod_emit(vec![14, 11, 7, 14], __th_10);
    let __th_12 = xa_cmod_emit(vec![40, 0, 11, 1], __th_11);
    let __th_13 = xa_cmod_emit(vec![10, 0, 32], __th_12);
    let __th_14 = xa_cmod_emit(vec![5, "a", lret0], __th_13);
    let __th_15 = xa_cmod_emit(vec![5, "ne", lslow], __th_14);
    let __th_16 = xa_cmod_emit(vec![11, 1, 1], __th_15);
    let __th_17 = xa_cmod_emit(vec![22, 1, 2], __th_16);
    let __th_18 = xa_cmod_emit(vec![5, "a", lslow], __th_17);
    let __th_19 = xa_cmod_emit(vec![5, "e", lslow], __th_18);
    let __th_20 = xa_cmod_emit(vec![40, 0, 11, 1], __th_19);
    let __th_21 = xa_cmod_emit(vec![10, 0, 32], __th_20);
    let __th_22 = xa_cmod_emit(vec![5, "be", lslow], __th_21);
    let __th_23 = xa_cmod_emit(vec![14, 0, 6, 8], __th_22);
    let __th_24 = xa_cmod_emit(vec![7, ldone], __th_23);
    let __th_25 = xa_cmod_emit(vec![0, lret0], __th_24);
    let __th_26 = xa_cmod_emit(vec![1, 0, 6], __th_25);
    let __th_27 = xa_cmod_emit(vec![0, ldone], __th_26);
    let __th_28 = xa_cmod_emit_cold(vec![0, lslow], __th_27);
    let __th_29 = xa_cmod_emit_cold(vec![9, "rt_b_bytes_skip_ws"], __th_28);
    let __th_30 = xa_cmod_emit_cold(vec![7, ldone], __th_29);
    let __th_31 = xa_finish_tail(intail, ctx1, __th_30);
    cons(ctx1, __th_31)
}

/// Emit direct-trap tag checks and bounds-checked inline load for `-O2` `bytes-u32-at` (0), `bytes-u64-at` (1), and `bytes-i64-at` (2).
pub fn xa_cg_inline_bytes_at_body(width: Val, kind: Val, sreg: Val, ireg: Val, isstr: Val, isidx: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let m1 = if al_truthy(isstr) {
        mod_
    } else {
        xa_emit(mod_, lea_rm(1, sreg, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    };
    let m2 = (if al_truthy(isidx) { m1 } else { xa_emit(m1, test_ri(ireg, 7), jcc("ne", "rt_prim_oob")) });
    let m3 = xa_emit(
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
    );
    if (kind == 0) {
        cons(ctx, xa_emit(m3, mov_rm32(0, 2, 0), shl_ri(0, 3), xa_finish_tail(intail, ctx)))
    } else if (kind == 1) {
        let lp1 = xa_cmod_label(".Lu64b", m3);
        let lcold = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        cons(
            ctx,
            xa_emit(
                tail(lp2),
                mov_rm(0, 2, 0),
                mov_rr(1, 0),
                shr_ri(1, 60),
                jcc("ne", lcold),
                shl_ri(0, 3),
                label(ldone),
                xa_cmod_emit_cold(vec![0, lcold]),
                xa_cmod_emit_cold(vec![9, "rt_b_bytes_u64_at"]),
                xa_cmod_emit_cold(vec![7, ldone]),
                xa_finish_tail(intail, ctx)
            )
        )
    } else {
        let lp = xa_cmod_label(".Ld", m3);
        let ldone = head(lp);
        cons(
            ctx,
            xa_emit(tail(lp), mov_rm(0, 2, 0), xa_cg_raw_i64_box_rax(ldone), xa_finish_tail(intail, ctx))
        )
    }
}

/// Compile `-O2` `bytes-u32-at`, `bytes-u64-at`, and `bytes-i64-at` inline with zero-call bounds checks and cold BigInt boxing.
pub fn xa_cg_inline_bytes_at_over(width: Val, kind: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let sexpr = head(args);
    let iexpr = nth(1, args);
    let isstr = (xa_expr_type(sexpr, ctx, mod_) == "str");
    let isidx = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let rs = (if (kind == 0) { xa_cg_reg_atom(sexpr, ctx) } else { None });
    let ri = (if (kind == 0) { xa_cg_reg_atom(iexpr, ctx) } else { None });
    if ((kind == 0) &&
        (!rs.is_none()) &&
        numberp(iexpr) &&
        (iexpr >= 0) &&
        al_truthy(xa_i32_fits((iexpr + 14)))) {
        let m1 = if al_truthy(isstr) {
            mod_
        } else {
            xa_emit(mod_, lea_rm(1, rs, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
        };
        cons(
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
    } else if (rs.is_none().is_none() && ri.is_none().is_none()) {
        xa_cg_inline_bytes_at_body(width, kind, rs, ri, isstr, isidx, intail, ctx, mod_)
    } else if ((kind == 0) && (!rs.is_none()) && al_truthy(xa_atom_in_p(iexpr, ctx))) {
        xa_cg_inline_bytes_at_body(width, kind, rs, 0, isstr, isidx, intail, ctx, xa_emit_atom_into(iexpr, 0, ctx, mod_))
    } else if ((kind == 0) && (!rs.is_none()) && al_truthy(xa_cg_callee_saved_p(rs))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_expr(iexpr, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_inline_bytes_at_body(width, kind, rs, 0, isstr, isidx, intail, ctx1, tail(r1))
    } else {
        let pr = xa_cg_pair_args(sexpr, iexpr, ctx, mod_);
        let ctx1 = head(pr);
        xa_cg_inline_bytes_at_body(width, kind, 7, 6, isstr, isidx, intail, ctx1, tail(pr))
    }
}

/// Emit a slice tag-5 + subtag-200 guard on `rdi` jumping to `rt_err_not_slice` unless statically typed `slice`.
pub fn xa_cg_sliceref_tag_chk(isslice: Val, mod_: Val) -> Val {
    if al_truthy(isslice) {
        mod_
    } else {
        xa_emit(
            mod_,
            mov_rr(0, 7),
            and_ri(0, 7),
            cmp_ri(0, 5),
            jcc("ne", "rt_err_not_slice"),
            mov_rm(0, 7, -5),
            and_ri(0, 248),
            cmp_ri(0, 200),
            jcc("ne", "rt_err_not_slice")
        )
    }
}

/// Emit a fixnum tag guard on `rsi` for `slice-ref` unless statically proven a fixnum.
pub fn xa_cg_sliceref_idx_chk(isfix: Val, mod_: Val) -> Val {
    if al_truthy(isfix) {
        mod_
    } else {
        let m1 = xa_emit(mod_, test_ri(6, 7));
        xa_emit(m1, jcc("ne", "rt_prim_oob"))
    }
}

/// Emit Python-style negative-index wraparound and underflow guard for `slice-ref` unless the index is a non-negative literal.
pub fn xa_cg_sliceref_neg_adj(nonneglit: Val, mod_: Val) -> Val {
    if al_truthy(nonneglit) {
        mod_
    } else {
        let lp = xa_cmod_label(".Lp", mod_);
        let lpos = head(lp);
        xa_emit(
            xa_emit(tail(lp), cmp_ri(6, 0)),
            jcc("ge", lpos),
            add_rr(6, 1),
            label(lpos),
            cmp_ri(6, 0),
            jcc("l", "rt_prim_oob")
        )
    }
}

/// Compile `slice-ref` inline by reading the backing string, start offset, and slice length with full bounds checking.
pub fn xa_cg_inline_sliceref_over(args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let slexpr = head(args);
    let iexpr = nth(1, args);
    let isslice = (xa_expr_type(slexpr, ctx, mod_) == "slice");
    let isfix = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let nonneglit = (if numberp(iexpr) { (if (iexpr >= 0) { xa_fixnum_fits(iexpr) } else { None }) } else { None });
    let pr = xa_cg_pair_args(slexpr, iexpr, ctx, mod_);
    let ctx1 = head(pr);
    let __th_1 = pr;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_cg_sliceref_tag_chk(isslice, __th_2);
    let __th_4 = xa_cg_sliceref_idx_chk(isfix, __th_3);
    let __th_5 = xa_cmod_emit(vec![36, 6, 3], __th_4);
    let __th_6 = xa_cmod_emit(vec![2, 1, 7, 19], __th_5);
    let __th_7 = xa_cg_sliceref_neg_adj(nonneglit, __th_6);
    let __th_8 = xa_cmod_emit(vec![22, 6, 1], __th_7);
    let __th_9 = xa_cmod_emit(vec![5, "ge", "rt_prim_oob"], __th_8);
    let __th_10 = xa_cmod_emit(vec![2, 2, 7, 3], __th_9);
    let __th_11 = xa_cmod_emit(vec![2, 1, 7, 11], __th_10);
    let __th_12 = xa_cmod_emit(vec![14, 2, 2, 14], __th_11);
    let __th_13 = xa_cmod_emit(vec![23, 2, 1], __th_12);
    let __th_14 = xa_cmod_emit(vec![40, 0, 2, 6], __th_13);
    let __th_15 = xa_cmod_emit(vec![34, 0, 3], __th_14);
    let __th_16 = xa_finish_tail(intail, ctx1, __th_15);
    cons(ctx1, __th_16)
}

/// Emit a fixnum low-tag check on one register jumping to `rt_err_not_num` unless statically proven a fixnum.
pub fn xa_cg_chk_fix_reg(reg: Val, isfix: Val, mod_: Val) -> Val {
    if al_truthy(isfix) {
        mod_
    } else {
        let m1 = xa_emit(mod_, test_ri(reg, 7));
        xa_emit(m1, jcc("ne", "rt_err_not_num"))
    }
}

/// Emit a combined fixnum tag check on `rdi` and `rsi` (`or` + `test`) skipping operands already proven fixnums.
pub fn xa_cg_chk_fix2(isf1: Val, isf2: Val, mod_: Val) -> Val {
    if (al_truthy(isf1) && al_truthy(isf2)) {
        mod_
    } else if al_truthy(isf1) {
        xa_cg_chk_fix_reg(6, None, mod_)
    } else if al_truthy(isf2) {
        xa_cg_chk_fix_reg(7, None, mod_)
    } else {
        xa_emit(mod_, mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_err_not_num"))
    }
}

/// Emit fixnum tag checks for binary ALU operands residing in `rax` (0) and `rsi` (6).
pub fn xa_cg_chk_fix_alu(isf1: Val, isf2: Val, mod_: Val) -> Val {
    if (al_truthy(isf1) && al_truthy(isf2)) {
        mod_
    } else if al_truthy(isf1) {
        xa_cg_chk_fix_reg(6, None, mod_)
    } else if al_truthy(isf2) {
        xa_cg_chk_fix_reg(0, None, mod_)
    } else {
        xa_emit(mod_, xa_cg_chk_fix_reg(0, None), xa_cg_chk_fix_reg(6, None))
    }
}

/// Emit a fused branch for `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline fixnum tag guards (erroring on non-fixnums).
pub fn xa_cg_branch_fx_cmp(cc: Val, e1: Val, e2: Val, wanttrue: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let jccuse = xa_pick_cc(cc, wanttrue);
    if al_truthy(xa_small_fix_imm_p(e2)) {
        if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
            xa_cg_branch_cmp_imm_fast(jccuse, e1, e2, lbl, ctx, mod_)
        } else if al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod_)) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr_fx(e1, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let k8 = (e2 * 8);
            cons(ctx1, xa_emit(tail(r1), cmp_ri(0, k8), jcc(jccuse, lbl)))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(e1, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m0 = xa_cg_chk_fix_reg(0, None, tail(r1));
            let k8 = (e2 * 8);
            cons(ctx1, xa_emit(m0, cmp_ri(0, k8), jcc(jccuse, lbl)))
        }
    } else {
        let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, mod_) } else { None });
        let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod_);
        let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
        let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod_), || usefx2);
        if (al_truthy(isf1) && al_truthy(isf2) && usefx1.is_none() && usefx2.is_none()) {
            xa_cg_branch_cmp_fast(jccuse, e1, e2, lbl, ctx, mod_)
        } else {
            let pr = xa_cg_pair_args_fx(e1, e2, ctx, mod_);
            cons(head(pr), xa_emit(tail(pr), xa_cg_chk_fix2(isf1, isf2), cmp_rr(7, 6), jcc(jccuse, lbl)))
        }
    }
}

/// Compile value-producing `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline tag checks and branchless `cmov`.
pub fn xa_cg_inline_fxcmp(cc: Val, args: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let e1 = head(args);
    let e2 = nth(1, args);
    if al_truthy(xa_small_fix_imm_p(e2)) {
        if al_truthy(xa_expr_fixnum_p(e1, ctx, mod_)) {
            xa_cg_inline_cmp_imm_fast(cc, e1, e2, intail, ctx, mod_)
        } else if al_truthy(xa_o2_typed_i64vecref_p(e1, ctx, mod_)) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr_fx(e1, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let k8 = (e2 * 8);
            cons(ctx1, xa_emit(tail(r1), cmp_ri(0, k8), xa_emit_bool_cmov(cc), xa_finish_tail(intail, ctx1)))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(e1, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m0 = xa_cg_chk_fix_reg(0, None, tail(r1));
            let k8 = (e2 * 8);
            cons(ctx1, xa_emit(m0, cmp_ri(0, k8), xa_emit_bool_cmov(cc), xa_finish_tail(intail, ctx1)))
        }
    } else {
        let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, mod_) } else { None });
        let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod_);
        let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
        let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod_), || usefx2);
        if (al_truthy(isf1) && al_truthy(isf2) && usefx1.is_none() && usefx2.is_none()) {
            xa_cg_inline_cmp_fast(cc, e1, e2, intail, ctx, mod_)
        } else {
            let pr = xa_cg_pair_args_fx(e1, e2, ctx, mod_);
            let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
            let m1 = xa_emit(m0, cmp_rr(7, 6));
            let m2 = xa_emit_bool_cmov(cc, m1);
            cons(head(pr), xa_finish_tail(intail, head(pr), m2))
        }
    }
}

/// Compile unary `(fx- x)` inline with a fixnum tag check and wrapping `neg rax`.
pub fn xa_cg_inline_fxneg_on(e1: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr_fx(e1, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let __th_1 = r1;
    let __th_2 = tail(__th_1);
    let __th_3 = xa_cg_chk_fix_reg(0, isf1, __th_2);
    let __th_4 = xa_cmod_emit(vec![61, 0], __th_3);
    let __th_5 = xa_finish_tail(intail, ctx1, __th_4);
    cons(ctx1, __th_5)
}

/// Emit a binary fixnum ALU op (`add`/`sub`/`or`/`and`/`xor`) using direct reg-reg or reserved scratch-reg (`r10`/`r9`/`r11`) targeting when safe.
pub fn xa_cg_inline_fxbin_alu(rrop: Val, comm: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, mod_) } else { None });
    let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod_), || usefx2);
    let r1 = (if al_truthy(comm) { xa_cg_reg_atom(e1, ctx) } else { None });
    let r2 = xa_cg_reg_atom(e2, ctx);
    if (r2.is_none().is_none() &&
        (al_truthy(xa_atom_in_p(e1, ctx)) ||
            al_truthy(xa_cg_callee_saved_p(r2)) ||
            (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(xa_cg_fx_tree_p(e1, ctx, mod_))))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let ev = if al_truthy(xa_atom_in_p(e1, ctx)) {
            cons(ctx, xa_emit_atom_into(e1, 0, ctx, mod_))
        } else {
            {
                let rr = xa_cg_expr_fx(e1, ctx, mod_);
                cons(xa_ctx_restore_car(saved, rr), tail(rr))
            }
        };
        let ctx1 = head(ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_chk_fix_reg(0, isf1, __th_2);
        let __th_4 = xa_cg_chk_fix_reg(r2, isf2, __th_3);
        let __th_5 = xa_cmod_emit(vec![rrop, 0, r2], __th_4);
        let __th_6 = xa_finish_tail(intail, ctx1, __th_5);
        cons(ctx1, __th_6)
    } else if (al_truthy(comm) &&
        r1.is_none().is_none() &&
        (al_truthy(xa_atom_in_p(e2, ctx)) ||
            al_truthy(xa_cg_callee_saved_p(r1)) ||
            (al_truthy(xa_cmod_o2_p(mod_)) && al_truthy(xa_cg_fx_tree_p(e2, ctx, mod_))))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let ev = if al_truthy(xa_atom_in_p(e2, ctx)) {
            cons(ctx, xa_emit_atom_into(e2, 0, ctx, mod_))
        } else {
            {
                let rr = xa_cg_expr_fx(e2, ctx, mod_);
                cons(xa_ctx_restore_car(saved, rr), tail(rr))
            }
        };
        let ctx1 = head(ev);
        let __th_1 = ev;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_cg_chk_fix_reg(0, isf2, __th_2);
        let __th_4 = xa_cg_chk_fix_reg(r1, isf1, __th_3);
        let __th_5 = xa_cmod_emit(vec![rrop, 0, r1], __th_4);
        let __th_6 = xa_finish_tail(intail, ctx1, __th_5);
        cons(ctx1, __th_6)
    } else if (al_truthy(xa_cmod_o2_p(mod_)) &&
        xa_fnctx_xfcleaf(ctx).is_none() &&
        (xa_atom_in_p(e1, ctx)).is_none() &&
        (xa_atom_in_p(e2, ctx)).is_none() &&
        (!xa_cg_pick_alu_treg(xa_fnctx_xfcenv(ctx)).is_none()) &&
        al_truthy(xa_cg_fx_tree_p(e2, ctx, mod_))) {
        let treg = xa_cg_pick_alu_treg(xa_fnctx_xfcenv(ctx));
        let saved = xa_fnctx_xfcslot(ctx);
        let r1ev = xa_cg_expr(e1, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1ev);
        let oldenv = xa_fnctx_xfcenv(ctx1);
        let resctx = xa_ctx_reserve_reg(ctx1, treg);
        let m1 = xa_emit(tail(r1ev), mov_rr(treg, 0));
        let r2ev = xa_cg_expr_fx(e2, resctx, m1);
        let ctx2 = xa_ctx_with_env(xa_ctx_restore_car(saved, r2ev), oldenv);
        let m2 = xa_cg_chk_fix_reg(0, isf2, xa_cg_chk_fix_reg(treg, xa_expr_fixnum_p(e1, ctx, mod_), tail(r2ev)));
        let m3 = if al_truthy(comm) {
            xa_cmod_emit(vec![rrop, 0, treg], m2)
        } else {
            xa_cmod_emit(vec![rrop, 0, 6], xa_emit(xa_emit(m2, mov_rr(6, 0)), mov_rr(0, treg)))
        };
        cons(ctx2, xa_finish_tail(intail, ctx2, m3))
    } else {
        let pr = xa_cg_pair_args_alu_fx(e1, e2, ctx, mod_);
        let m0 = xa_cg_chk_fix_alu(isf1, isf2, tail(pr));
        let m1 = xa_cmod_emit(vec![rrop, 0, 6], m0);
        cons(head(pr), xa_finish_tail(intail, head(pr), m1))
    }
}

/// Compile wrapping fixnum `fx+`/`fx-` inline, folding small immediate operands and eliding proven tag checks.
pub fn xa_cg_inline_fxaddsub(rrop: Val, riop: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_inline_fx_riop(riop, e1, e2, intail, ctx, mod_)
    } else if ((rrop == 23) && al_truthy(xa_small_fix_imm_p(e1))) {
        xa_cg_inline_fx_riop(riop, e2, e1, intail, ctx, mod_)
    } else {
        xa_cg_inline_fxbin_alu(rrop, (rrop == 23), e1, e2, intail, ctx, mod_)
    }
}

/// Emit an immediate fixnum arithmetic or bitwise instruction (`add`/`sub`/`and`/`or`/`xor` with `k * 8`), eliding no-op 0.
pub fn xa_cg_inline_fx_riop(riop: Val, e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr_fx(e1, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1));
    if ((k == 0) && (!(riop == 31))) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else {
        let k8 = (k * 8);
        let m1 = xa_cmod_emit(vec![riop, 0, k8], m0);
        cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    }
}

/// Compile `fxand`/`fxor`/`fxxor` inline on tagged fixnums (low 3 tag bits remain 0) with small-immediate specialization.
pub fn xa_cg_inline_fxbit(rrop: Val, riop: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_small_fix_imm_p(e2)) {
        xa_cg_inline_fx_riop(riop, e1, e2, intail, ctx, mod_)
    } else if al_truthy(xa_small_fix_imm_p(e1)) {
        xa_cg_inline_fx_riop(riop, e2, e1, intail, ctx, mod_)
    } else {
        xa_cg_inline_fxbin_alu(rrop, true, e1, e2, intail, ctx, mod_)
    }
}

/// Compile wrapping fixnum `fx*` inline, specializing constant factors or untagging one operand before `imul`.
pub fn xa_cg_inline_fxmul_on(e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_mul_const_ok_p(e2)) {
        xa_cg_inline_fxmul_const_on(e1, e2, intail, ctx, mod_)
    } else if al_truthy(xa_mul_const_ok_p(e1)) {
        xa_cg_inline_fxmul_const_on(e2, e1, intail, ctx, mod_)
    } else {
        let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, mod_) } else { None });
        let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, mod_);
        let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
        let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, mod_), || usefx2);
        let pr = xa_cg_pair_args_alu_fx(e1, e2, ctx, mod_);
        let m0 = xa_cg_chk_fix_alu(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, sar_ri(0, 3));
        let m2 = xa_emit(m1, imul_rr(0, 6));
        cons(head(pr), xa_finish_tail(intail, head(pr), m2))
    }
}

/// Compile wrapping `fx*` by a constant using `0`/`1`/`-1`, power-of-two `shl`, `imul-rri`, or 64-bit `imul-rr`.
pub fn xa_cg_inline_fxmul_const_on(e1: Val, k: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr_fx(e1, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1));
    if (k == 1) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else if (k == 0) {
        cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, mov_ri(0, 0))))
    } else if (k == -1) {
        cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, neg_r(0))))
    } else {
        let p2 = (if (k > 0) { xa_pow2_exp(k) } else { None });
        if p2.is_none().is_none() {
            cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, shl_ri(0, p2))))
        } else if al_truthy(xa_i32_fits(k)) {
            cons(ctx1, xa_finish_tail(intail, ctx1, xa_emit(m0, imul_rri(0, 0, k))))
        } else {
            cons(ctx1, xa_emit(m0, mov_ri(1, k), imul_rr(0, 1), xa_finish_tail(intail, ctx1)))
        }
    }
}

/// Compile `fx/` and `fxmod` inline via power-of-two shift/mask or magic-multiplier division, else calling `rt_b_fx_div`/`mod`.
pub fn xa_cg_inline_fxdivmod(ismod: Val, e1: Val, e2: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let isf1 = xa_expr_fixnum_p(e1, ctx, mod_);
    let p2 = xa_pow2_exp(e2);
    if p2.is_none().is_none() {
        if al_truthy(isf1) {
            xa_cg_divmod_pow2_fast(ismod, e1, e2, p2, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(e1, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let __th_1 = r1;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_cg_chk_fix_reg(0, None, __th_2);
            let __th_4 = xa_cg_divmod_pow2_body(ismod, e2, p2, __th_3);
            let __th_5 = xa_finish_tail(intail, ctx1, __th_4);
            cons(ctx1, __th_5)
        }
    } else if (numberp(e2) && (e2 >= 1) && (e2 <= 2147483647)) {
        if al_truthy(isf1) {
            xa_cg_divmod_posconst_fast(ismod, e1, e2, intail, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_expr(e1, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let __th_1 = r1;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_cg_chk_fix_reg(0, None, __th_2);
            let __th_4 = xa_cg_divmod_posconst_body(ismod, e2, __th_3);
            let __th_5 = xa_finish_tail(intail, ctx1, __th_4);
            cons(ctx1, __th_5)
        }
    } else if al_truthy(ismod) {
        xa_cg_fixed2("rt_b_fx_mod", vec![e1, e2], intail, ctx, mod_)
    } else {
        xa_cg_fixed2("rt_b_fx_div", vec![e1, e2], intail, ctx, mod_)
    }
}

/// Compile `fxshl` inline via constant `shl` (mod 64) or variable `shl-rcl` (preserving 0 tag bits).
pub fn xa_cg_inline_fxshl_on(e1: Val, e2: Val, intail: Val, ctx: Val, cmod: Val) -> Val {
    if numberp(e2) {
        xa_cg_inline_fxshl_const_on(e1, al_mod(e2, 64), intail, ctx, cmod)
    } else {
        let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, cmod) } else { None });
        let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, cmod);
        let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, cmod), || usefx1);
        let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, cmod), || usefx2);
        let pr = xa_cg_pair_args_fx(e1, e2, ctx, cmod);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(1, 6));
        let m2 = xa_emit(m1, sar_ri(1, 3));
        let m3 = xa_emit(m2, mov_rr(0, 7));
        let m4 = xa_emit(m3, shl_rcl(0));
        cons(head(pr), xa_finish_tail(intail, head(pr), m4))
    }
}

/// Emit a constant-shift `fxshl` on a tag-checked fixnum (no-op when shift is 0).
pub fn xa_cg_inline_fxshl_const_on(e1: Val, sh: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr_fx(e1, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1));
    if (sh == 0) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else {
        let m1 = xa_emit(m0, shl_ri(0, sh));
        cons(ctx1, xa_finish_tail(intail, ctx1, m1))
    }
}

/// Compile arithmetic `fxshr` inline via constant shift or variable untag-shift-retag sequence.
pub fn xa_cg_inline_fxshr_on(e1: Val, e2: Val, intail: Val, ctx: Val, cmod: Val) -> Val {
    if numberp(e2) {
        xa_cg_inline_fxshr_const_on(e1, al_mod(e2, 64), intail, ctx, cmod)
    } else {
        let usefx1 = (if al_truthy(xa_atom_in_p(e2, ctx)) { xa_o2_typed_i64vecref_p(e1, ctx, cmod) } else { None });
        let usefx2 = xa_o2_typed_i64vecref_p(e2, ctx, cmod);
        let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, cmod), || usefx1);
        let isf2 = al_or(xa_expr_fixnum_p(e2, ctx, cmod), || usefx2);
        let pr = xa_cg_pair_args_fx(e1, e2, ctx, cmod);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(1, 6));
        let m2 = xa_emit(m1, sar_ri(1, 3));
        let m3 = xa_emit(m2, mov_rr(0, 7));
        let m4 = xa_emit(m3, sar_ri(0, 3));
        let m5 = xa_emit(m4, sar_rcl(0));
        let m6 = xa_emit(m5, shl_ri(0, 3));
        cons(head(pr), xa_finish_tail(intail, head(pr), m6))
    }
}

/// Emit a constant arithmetic right shift on a fixnum using fast shift+mask when `sh <= 60`.
pub fn xa_cg_inline_fxshr_const_on(e1: Val, sh: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let usefx1 = xa_o2_typed_i64vecref_p(e1, ctx, mod_);
    let isf1 = al_or(xa_expr_fixnum_p(e1, ctx, mod_), || usefx1);
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_expr_fx(e1, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let m0 = xa_cg_chk_fix_reg(0, isf1, tail(r1));
    if (sh == 0) {
        cons(ctx1, xa_finish_tail(intail, ctx1, m0))
    } else if (sh <= 60) {
        xa_cg_inline_fxshr_fast(sh, ctx1, m0, intail)
    } else {
        cons(ctx1, xa_emit(m0, sar_ri(0, 3), sar_ri(0, sh), shl_ri(0, 3), xa_finish_tail(intail, ctx1)))
    }
}

/// Fast path for `(fxshr x sh)` (`1 <= sh <= 60`): shift tagged fixnum directly and clear the low 3 tag bits.
pub fn xa_cg_inline_fxshr_fast(sh: Val, ctx: Val, mod_: Val, intail: Val) -> Val {
    cons(ctx, xa_emit(mod_, sar_ri(0, sh), and_ri(0, -8), xa_finish_tail(intail, ctx)))
}

/// Check whether a parameter name is still marked true (loop-invariant) in the LICM AVL set.
pub fn xa_licm_in_set_p(nm: Val, set_2: Val) -> Val {
    let hit = xa_avl_get(nm, set_2);
    (if hit.is_none().is_none() { tail(hit) } else { None })
}

/// Initialize the LICM candidate set with all non-mutable, non-boxed function parameters.
pub fn xa_licm_inv_init(pnames: Val, mset: Val, boxed: Val, acc: Val) -> Val {
    if pnames.is_none() {
        acc
    } else {
        let pn = head(pnames);
        if ((xa_avl_get(pn, mset)).is_none() && (xa_avl_get(pn, boxed)).is_none()) {
            xa_licm_inv_init(tail(pnames), mset, boxed, xa_avl_put(pn, true, acc))
        } else {
            xa_licm_inv_init(tail(pnames), mset, boxed, acc)
        }
    }
}

/// Remove any parameter from the LICM invariant set whose corresponding argument changes in a self-recursive call.
pub fn xa_licm_drop_self_args(args: Val, pnames: Val, shad: Val, cands: Val) -> Val {
    if pnames.is_none() {
        cands
    } else {
        let pn = head(pnames);
        let a = head(args);
        if (symbolp(a) && (a.to_string() == pn) && (xa_avl_get(pn, shad)).is_none()) {
            xa_licm_drop_self_args(tail(args), tail(pnames), shad, cands)
        } else {
            xa_licm_drop_self_args(tail(args), tail(pnames), shad, xa_avl_put(pn, None, cands))
        }
    }
}

/// Walk a function body to detect self-recursion and determine which parameters are passed unchanged on every self-call.
pub fn xa_licm_inv_loop(stk: Val, fname: Val, arity: Val, pnames: Val, has_tco: Val, cands: Val) -> Val {
    if stk.is_none() {
        if al_truthy(has_tco) {
            cands
        } else {
            None
        }
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let shad = tail(top);
        if pairp(expr).is_none() {
            xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_licm_inv_loop(xa_push_exprs_with(shad, rem, expr), fname, arity, pnames, has_tco, cands)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                } else if (hn == "let") {
                    if (pairp(args) && pairp(tail(args))) {
                        let bnds = head(args);
                        let s1 = xa_push_let_rhss(bnds, shad, rem);
                        let nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad);
                        xa_licm_inv_loop(xa_push_exprs_with(nshad, s1, tail(args)), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if (hn == "let*") {
                    if (pairp(args) && pairp(tail(args))) {
                        let res = xa_o2_ord_push_letstar(head(args), shad, rem);
                        xa_licm_inv_loop(xa_push_exprs_with(head(res), tail(res), tail(args)), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                        let s1 = cons(cons(nth(1, args), shad), rem);
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        xa_licm_inv_loop(xa_push_exprs_with(nshad, s1, tail(tail(args))), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if (hn == "lambda") {
                    if pairp(args) {
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        xa_licm_inv_loop(xa_push_exprs_with(nshad, rem, tail(args)), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if (hn == "case") {
                    if pairp(args) {
                        xa_licm_inv_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if (hn == "cond") {
                    xa_licm_inv_loop(xa_push_cond_clauses(args, shad, rem), fname, arity, pnames, has_tco, cands)
                } else if (hn == "__xa_setq") {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_licm_inv_loop(cons(cons(nth(1, args), shad), rem), fname, arity, pnames, has_tco, cands)
                    } else {
                        xa_licm_inv_loop(rem, fname, arity, pnames, has_tco, cands)
                    }
                } else if ((hn == fname) && (xa_avl_get(hn, shad)).is_none() && (xa_list_len(args) == arity)) {
                    let nc = xa_licm_drop_self_args(args, pnames, shad, cands);
                    xa_licm_inv_loop(xa_push_exprs_with(shad, rem, args), fname, arity, pnames, true, nc)
                } else {
                    xa_licm_inv_loop(xa_push_exprs_with(shad, rem, args), fname, arity, pnames, has_tco, cands)
                }
            }
        }
    }
}

/// Identify the set of loop-invariant parameters for a self-TCO function eligible for `-O2` LICM hoisting.
pub fn xa_licm_inv_params(fname: Val, pnames: Val, mset: Val, boxed: Val, body: Val) -> Val {
    let init = xa_licm_inv_init(pnames, mset, boxed, None);
    if init.is_none() {
        None
    } else {
        xa_licm_inv_loop(xa_push_exprs_with(None, None, body), fname, xa_list_len(pnames), pnames, None, init)
    }
}

/// Verify an integer subexpression inside an `f64` LICM candidate uses only invariant fixnums and trap-free `fx*` ops.
pub fn xa_licm_safe_fix_loop(wl: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let expr = head(wl);
        let rem = tail(wl);
        if numberp(expr) {
            if al_truthy(xa_fixnum_fits(expr)) {
                xa_licm_safe_fix_loop(rem, invset, shad, ctx, mod_)
            } else {
                None
            }
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if ((xa_avl_get(nm, shad)).is_none() &&
                al_truthy(xa_licm_in_set_p(nm, invset)) &&
                (xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == 1)) {
                xa_licm_safe_fix_loop(rem, invset, shad, ctx, mod_)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            if ((!(xa_avl_get(hn, shad)).is_none()) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
                None
            } else {
                let args = tail(expr);
                let argc = xa_list_len(args);
                if ((argc == 1) && (hn == "fx-")) {
                    xa_licm_safe_fix_loop(cons(head(args), rem), invset, shad, ctx, mod_)
                } else if ((argc == 2) &&
                    ((hn == "fx+") ||
                        (hn == "fx-") ||
                        (hn == "fx*") ||
                        (hn == "fxand") ||
                        (hn == "fxor") ||
                        (hn == "fxxor") ||
                        (hn == "fxshl") ||
                        (hn == "fxshr"))) {
                    xa_licm_safe_fix_loop(cons(head(args), cons(nth(1, args), rem)), invset, shad, ctx, mod_)
                } else {
                    None
                }
            }
        }
    }
}

/// Check whether an expression is a trap-free field read from a loop-invariant, entry-verified raw `f64` struct parameter.
pub fn xa_licm_verified_f64_acc_p(hname: Val, args: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    let argc = xa_list_len(args);
    if ((argc == 1) && (xa_avl_get(hname, shad)).is_none()) {
        let acc_ci = if (xa_unshadowed_builtin_p(hname, ctx, mod_)).is_none() {
            xa_f64_struct_acc_idx(hname, args, ctx, mod_)
        } else {
            None
        };
        if (pairp(acc_ci) && al_eq(head(acc_ci), sym("raw"))) {
            let s = head(args);
            if symbolp(s) {
                if (xa_avl_get(s.to_string(), shad)).is_none() {
                    if al_truthy(xa_licm_in_set_p(s.to_string(), invset)) {
                        (xa_verified_raw_struct_param_p(s, 120, tail(acc_ci), ctx, mod_)).is_none().is_none()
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
    } else if ((argc == 2) &&
        ((hname == "__xa_raw_f64_ref") ||
            (((hname == "vec-ref") || (hname == "at")) &&
                (xa_avl_get(hname, shad)).is_none() &&
                al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod_))))) {
        let s = head(args);
        if symbolp(s) {
            if (xa_avl_get(s.to_string(), shad)).is_none() {
                if al_truthy(xa_licm_in_set_p(s.to_string(), invset)) {
                    (xa_verified_raw_struct_param_p(s, 120, nth(1, args), ctx, mod_)).is_none().is_none()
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

/// Verify an `f64` LICM candidate expression is completely trap-free and depends solely on loop-invariant parameters.
pub fn xa_licm_trapfree_loop(wl: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let it = head(wl);
        let rem = tail(wl);
        let expr = head(it);
        let depth = tail(it);
        if (depth > 7) {
            None
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if ((xa_avl_get(nm, shad)).is_none() &&
                al_truthy(xa_licm_in_set_p(nm, invset)) &&
                (xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == "f64")) {
                xa_licm_trapfree_loop(rem, invset, shad, ctx, mod_)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            if al_truthy(xa_licm_verified_f64_acc_p(hn, args, invset, shad, ctx, mod_)) {
                xa_licm_trapfree_loop(rem, invset, shad, ctx, mod_)
            } else if ((!(xa_avl_get(hn, shad)).is_none()) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
                None
            } else {
                let argc = xa_list_len(args);
                if ((argc == 1) && (hn == "f64")) {
                    if al_truthy(xa_licm_safe_fix_loop(vec![head(args)], invset, shad, ctx, mod_)) {
                        xa_licm_trapfree_loop(rem, invset, shad, ctx, mod_)
                    } else {
                        None
                    }
                } else if ((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*"))) {
                    if (depth >= 7) {
                        None
                    } else {
                        xa_licm_trapfree_loop(cons(cons(head(args), depth), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod_)
                    }
                } else if (((hn == "+") || (hn == "-") || (hn == "*")) && al_truthy(xa_all_f64_p(args, ctx, mod_))) {
                    if (argc == 2) {
                        if (depth >= 7) {
                            None
                        } else {
                            xa_licm_trapfree_loop(cons(cons(head(args), depth), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod_)
                        }
                    } else if ((argc >= 3) && ((hn == "+") || (hn == "*"))) {
                        let fop = (if (hn == "+") { "f64+" } else { "f64*" });
                        if ((!(xa_avl_get(fop, shad)).is_none()) || (xa_unshadowed_builtin_p(fop, ctx, mod_)).is_none()) {
                            None
                        } else {
                            let folded = xa_f64_left_fold(string_to_symbol(fop), head(args), tail(args));
                            xa_licm_trapfree_loop(cons(cons(folded, depth), rem), invset, shad, ctx, mod_)
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }
}

/// Gate checking whether an `f64` subexpression is trap-free, invariant, and unboxable into `xmm12..xmm15` for LICM.
pub fn xa_licm_hoistable_p(expr: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else if (!(xa_expr_type(expr, ctx, mod_) == "f64")) {
        None
    } else {
        if al_truthy(xa_licm_trapfree_loop(vec![cons(expr, 0)], invset, shad, ctx, mod_)) {
            xa_f64_unboxable_p(expr, ctx, mod_, 0)
        } else {
            None
        }
    }
}

/// Check whether an expression is already present in the collected LICM candidate list.
pub fn xa_licm_cand_has_p(expr: Val, cands: Val) -> Val {
    if cands.is_none() {
        None
    } else if (expr == head(head(cands))) {
        true
    } else {
        xa_licm_cand_has_p(expr, tail(cands))
    }
}

/// Check whether an AST node is an unshadowed reference to a loop-invariant parameter of the current function.
pub fn xa_licm_inv_param_p(e: Val, invset: Val, shad: Val, ctx: Val) -> Val {
    if symbolp(e).is_none() {
        None
    } else {
        let nm = e.to_string();
        if (xa_avl_get(nm, shad)).is_none() {
            if al_truthy(xa_licm_in_set_p(nm, invset)) {
                (
                    (xa_pnames_find_idx(nm, xa_fnctx_xfcparams(ctx), 0)).is_none().is_none() &&
                    (xa_env_count_name(nm, xa_fnctx_xfcenv(ctx), 0) == 1)
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Verify a GPR fixnum LICM candidate uses only constants, invariant fixnum params, and trap-free wrapping `fx*` ops.
pub fn xa_licm_gpr_fix_loop(wl: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let it = head(wl);
        let rem = tail(wl);
        let expr = head(it);
        let depth = tail(it);
        if (depth > 7) {
            None
        } else if numberp(expr) {
            if al_truthy(xa_fixnum_fits(expr)) {
                xa_licm_gpr_fix_loop(rem, invset, shad, ctx, mod_)
            } else {
                None
            }
        } else if symbolp(expr) {
            if (al_truthy(xa_licm_inv_param_p(expr, invset, shad, ctx)) &&
                (xa_lex_lookup(expr.to_string(), xa_fnctx_xfcfix(ctx)) == 1)) {
                xa_licm_gpr_fix_loop(rem, invset, shad, ctx, mod_)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            if ((!(xa_avl_get(hn, shad)).is_none()) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
                None
            } else {
                let args = tail(expr);
                let argc = xa_list_len(args);
                if ((argc == 1) && (hn == "fx-")) {
                    if (depth >= 7) {
                        None
                    } else {
                        xa_licm_gpr_fix_loop(cons(cons(head(args), (depth + 1)), rem), invset, shad, ctx, mod_)
                    }
                } else if ((argc == 2) &&
                    ((hn == "fx+") ||
                        (hn == "fx-") ||
                        (hn == "fx*") ||
                        (hn == "fxand") ||
                        (hn == "fxor") ||
                        (hn == "fxxor") ||
                        (hn == "fxshl") ||
                        (hn == "fxshr"))) {
                    if (depth >= 7) {
                        None
                    } else {
                        xa_licm_gpr_fix_loop(cons(cons(head(args), (depth + 1)), cons(cons(nth(1, args), (depth + 1)), rem)), invset, shad, ctx, mod_)
                    }
                } else {
                    None
                }
            }
        }
    }
}

/// Check whether a length call on a typed, loop-invariant container parameter is trap-free and hoistable into a GPR.
pub fn xa_licm_gpr_len_ok_p(hn: Val, args: Val, invset: Val, shad: Val, ctx: Val, mod_: Val, has_cfext: Val) -> Val {
    if (!(xa_list_len(args) == 1)) {
        None
    } else if ((!(xa_avl_get(hn, shad)).is_none()) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
        None
    } else {
        let p = head(args);
        if (xa_licm_inv_param_p(p, invset, shad, ctx)).is_none() {
            None
        } else {
            let pt = xa_expr_type(p, ctx, mod_);
            if (!(xa_lex_lookup(p.to_string(), xa_fnctx_xfcfix(ctx)) == pt)) {
                None
            } else if (hn == "string-length") {
                (pt == "str")
            } else if (hn == "vec-len") {
                al_or(xa_boxed_vec_type_p(pt, mod_), || ((pt == "vec") && has_cfext.is_none()))
            } else if (hn == "i64-vec-len") {
                (pt == "i64-vec")
            } else if (hn == "f32-vec-len") {
                (pt == "f32-vec")
            } else if (hn == "i32-vec-len") {
                (pt == "i32-vec")
            } else if (hn == "u8-vec-len") {
                (pt == "u8-vec")
            } else if (hn == "f64-vec-len") {
                ((pt == "f64-vec") && has_cfext.is_none())
            } else if (hn == "map-len") {
                (pt == "map")
            } else if (hn == "slice-len") {
                (pt == "slice")
            } else if (hn == "len") {
                if (pt == "str") {
                    true
                } else {
                    al_or(
                        xa_boxed_vec_type_p(pt, mod_),
                        || (
                            (pt == "i64-vec") ||
                            (
                                (pt == "f32-vec") ||
                                (
                                    (pt == "i32-vec") ||
                                    (
                                        (pt == "u8-vec") ||
                                        (
                                            (pt == "map") ||
                                            ((pt == "slice") || (has_cfext.is_none() && ((pt == "vec") || (pt == "f64-vec"))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                }
            } else {
                None
            }
        }
    }
}

/// Match a 1-arg inlineable struct getter whose body is a trap-free `vec-ref`/`at` on a boxed struct for GPR LICM.
pub fn xa_licm_gpr_acc_idx(hn: Val, pt: Val, nf: Val, mod_: Val) -> Val {
    let frec = xa_sb_get_val(hn, xa_cmod_xcmfuns(mod_));
    let ihit = xa_sb_get(hn, xa_cmod_xcminline(mod_));
    if (frec.is_none() || ihit.is_none()) {
        None
    } else if ((nth(3, frec)).is_none() ||
        (!(nth(1, frec) == 1)) ||
        al_truthy(xa_fn_needs_ret_guard_p(hn, mod_)) ||
        al_truthy(xa_fn_returns_raw_i64_p(hn, mod_))) {
        None
    } else {
        let fptypes = xa_typ_fn_params(hn, mod_);
        if (fptypes.is_none() || (!(head(fptypes) == pt))) {
            None
        } else {
            let fparams = nth(2, frec);
            let fbody = nth(3, frec);
            if ((!(xa_list_len(fparams) == 1)) || pairp(fbody).is_none() || (!tail(fbody).is_none())) {
                None
            } else {
                let fpname = head(fparams).to_string();
                let e = head(fbody);
                if (pairp(e).is_none() || symbolp(head(e)).is_none() || (!(xa_list_len(tail(e)) == 2))) {
                    None
                } else {
                    let bhn = head(e).to_string();
                    let bargs = tail(e);
                    if (((bhn == "vec-ref") || (bhn == "at")) &&
                        (!(bhn == fpname)) &&
                        (xa_sb_has_p(bhn, xa_cmod_xcmfuns(mod_))).is_none() &&
                        symbolp(head(bargs)) &&
                        (head(bargs).to_string() == fpname)) {
                        let idx = nth(1, bargs);
                        if (numberp(idx) && (idx >= 0) && (idx <= nf)) {
                            idx
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Check whether a constant field read or getter call on a typed, loop-invariant boxed struct is hoistable into a GPR.
pub fn xa_licm_gpr_struct_ref_ok_p(hn: Val, args: Val, invset: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    let argc = xa_list_len(args);
    if ((argc == 2) && ((hn == "vec-ref") || (hn == "at"))) {
        if ((!(xa_avl_get(hn, shad)).is_none()) || (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none()) {
            None
        } else {
            let p = head(args);
            let idx = nth(1, args);
            if ((xa_licm_inv_param_p(p, invset, shad, ctx)).is_none() || numberp(idx).is_none()) {
                None
            } else {
                let pt = xa_expr_type(p, ctx, mod_);
                if (stringp(pt).is_none() || (!(xa_lex_lookup(p.to_string(), xa_fnctx_xfcfix(ctx)) == pt))) {
                    None
                } else {
                    let nf = xa_typ_struct_nf(pt, mod_);
                    (
                        numberp(nf) &&
                        (
                            (xa_raw_struct_p(pt, mod_)).is_none() &&
                            ((xa_adt_type_p(pt, mod_)).is_none() && ((idx >= 0) && (idx <= nf)))
                        )
                    )
                }
            }
        }
    } else if ((argc == 1) &&
        (xa_avl_get(hn, shad)).is_none() &&
        (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx))).is_none() &&
        xa_builtin_info(hn).is_none()) {
        let p = head(args);
        if (xa_licm_inv_param_p(p, invset, shad, ctx)).is_none() {
            None
        } else {
            let pt = xa_expr_type(p, ctx, mod_);
            if (stringp(pt).is_none() || (!(xa_lex_lookup(p.to_string(), xa_fnctx_xfcfix(ctx)) == pt))) {
                None
            } else {
                let nf = xa_typ_struct_nf(pt, mod_);
                if (numberp(nf).is_none() ||
                    al_truthy(xa_raw_struct_p(pt, mod_)) ||
                    al_truthy(xa_adt_type_p(pt, mod_))) {
                    None
                } else {
                    (!(xa_licm_gpr_acc_idx(hn, pt, nf, mod_)).is_none())
                }
            }
        }
    } else {
        None
    }
}

/// Check whether an argument to a pure hoistable call is a loop-invariant parameter or a compile-time literal.
pub fn xa_licm_arg_inv_or_lit_p(a: Val, invset: Val, shad: Val, ctx: Val) -> Val {
    if al_truthy(xa_licm_inv_param_p(a, invset, shad, ctx)) {
        true
    } else if (numberp(a) && al_truthy(xa_fixnum_fits(a))) {
        true
    } else if (a.is_none() || stringp(a)) {
        true
    } else if symbolp(a) {
        let nm = a.to_string();
        (
            ((nm == "nil") || (nm == "t")) &&
            ((xa_avl_get(nm, shad)).is_none() && (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none())
        )
    } else {
        (
            pairp(a) &&
            (
                symbolp(head(a)) &&
                ((head(a).to_string() == "quote") && (pairp(tail(a)) && tail(tail(a)).is_none()))
            )
        )
    }
}

/// Check that every argument in a list is a loop-invariant parameter or literal for LICM pure-call hoisting.
pub fn xa_licm_args_inv_or_lit_p(args: Val, invset: Val, shad: Val, ctx: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xa_licm_arg_inv_or_lit_p(head(args), invset, shad, ctx)) {
        xa_licm_args_inv_or_lit_p(tail(args), invset, shad, ctx)
    } else {
        None
    }
}

/// Check whether an expression is an unquoted or quoted integer literal that fits in a tagged fixnum.
pub fn xa_licm_fixnum_lit_p(a: Val) -> Val {
    if numberp(a) {
        xa_fixnum_fits(a)
    } else {
        if pairp(a) {
            if symbolp(head(a)) {
                if (head(a).to_string() == "quote") {
                    if pairp(tail(a)) {
                        if tail(tail(a)).is_none() {
                            (if numberp(nth(1, a)) { xa_fixnum_fits(nth(1, a)) } else { None })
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
}

/// Verify an argument to a hoistable pure call is either a fixnum literal or an unshadowed fixnum-typed local.
pub fn xa_licm_verified_fixnum_arg_p(a: Val, shad: Val, ctx: Val) -> Val {
    if al_truthy(xa_licm_fixnum_lit_p(a)) {
        true
    } else if symbolp(a) {
        let nm = a.to_string();
        (
            (xa_avl_get(nm, shad)).is_none() &&
            (
                (!(xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none()) &&
                (xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == 1)
            )
        )
    } else {
        None
    }
}

/// Match a quoted datum against a callee parameter's declared type (`list`, `str`, `sym`, `pair`) for LICM safety.
pub fn xa_licm_qval_matches_ptype_p(qv: Val, pt: Val) -> Val {
    if qv.is_none() {
        (pt == "list")
    } else if stringp(qv) {
        (pt == "str")
    } else if symbolp(qv) {
        (pt == "sym")
    } else if pairp(qv) {
        ((pt == "pair") || (pt == "list"))
    } else {
        None
    }
}

/// Check whether a local variable's static type satisfies a callee parameter's declared type (handling `vec`/`list` subtypes).
pub fn xa_licm_local_type_matches_p(lt: Val, pt: Val, mod_: Val) -> Val {
    if (lt == pt) {
        true
    } else if (pt == "vec") {
        al_or(xa_boxed_vec_type_p(lt, mod_), || xa_raw_struct_p(lt, mod_))
    } else if (pt == "list") {
        (lt == "pair")
    } else {
        None
    }
}

/// Verify a call argument statically satisfies a callee parameter type so a hoisted total call cannot fail entry guards.
pub fn xa_licm_arg_matches_ptype_p(arg: Val, pt: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        true
    } else if (pt == 1) {
        xa_licm_verified_fixnum_arg_p(arg, shad, ctx)
    } else if stringp(pt).is_none() {
        None
    } else if arg.is_none() {
        (pt == "list")
    } else if stringp(arg) {
        (pt == "str")
    } else if symbolp(arg) {
        let nm = arg.to_string();
        if ((nm == "nil") &&
            (xa_avl_get(nm, shad)).is_none() &&
            (xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none()) {
            (pt == "list")
        } else {
            if (xa_avl_get(nm, shad)).is_none() {
                if (!(xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx))).is_none()) {
                    xa_licm_local_type_matches_p(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), pt, mod_)
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else if (pairp(arg) && symbolp(head(arg))) {
        let hn = head(arg).to_string();
        if (hn == "__xa_vec_lit") {
            (pt == "vec")
        } else if ((hn == "quote") && pairp(tail(arg)) && tail(tail(arg)).is_none()) {
            xa_licm_qval_matches_ptype_p(nth(1, arg), pt)
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify every argument of a candidate pure call satisfies the callee's declared parameter types.
pub fn xa_licm_call_args_match_ptypes_p(args: Val, ptypes: Val, shad: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if al_truthy(xa_licm_arg_matches_ptype_p(head(args), pt, shad, ctx, mod_)) {
            xa_licm_call_args_match_ptypes_p(tail(args), rpt, shad, ctx, mod_)
        } else {
            None
        }
    }
}

/// Return the type of a scalar, total, non-allocating call whose arguments are safe to hoist.
pub fn xa_licm_pure_call_type(hn: Val, args: Val, invset: Val, shad: Val, ctx: Val, mod_: Val, has_cfext: Val, has_xmm: Val) -> Val {
    if (al_truthy(has_cfext) ||
        al_truthy(has_xmm) ||
        al_truthy(xa_cmod_sandbox_p(mod_)) ||
        (!xa_cmod_xcmprof(mod_).is_none()) ||
        al_truthy(xa_trace_active_p(mod_))) {
        None
    } else if ((hn == xa_fnctx_xfcfn(ctx)) ||
        (!(xa_avl_get(hn, shad)).is_none()) ||
        (!(xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx))).is_none())) {
        None
    } else {
        let frec = xa_sb_get_val(hn, xa_cmod_xcmfuns(mod_));
        if frec.is_none() {
            None
        } else if ((!(xa_list_len(args) == nth(1, frec))) ||
            (xa_o2_fn_pure_p(hn, mod_)).is_none() ||
            (xa_o2_fn_noalloc_p(hn, mod_)).is_none()) {
            None
        } else {
            let uhit = xa_sb_get(hn, xa_cmod_utbl(mod_));
            if ((!uhit.is_none()) && (!tail(uhit).is_none())) {
                None
            } else if (xa_licm_args_inv_or_lit_p(args, invset, shad, ctx)).is_none() {
                None
            } else if ((xa_o2_fn_total_p(hn, mod_)).is_none() ||
                (xa_licm_call_args_match_ptypes_p(args, xa_typ_fn_params(hn, mod_), shad, ctx, mod_)).is_none() ||
                (xa_o2_callee_single_ret_p(hn, mod_)).is_none()) {
                None
            } else if al_truthy(xa_fn_returns_raw_i64_p(hn, mod_)) {
                None
            } else {
                let rt = xa_typ_fn_ret(hn, mod_);
                if (rt == "f64") {
                    None
                } else if rt.is_none() {
                    0
                } else {
                    rt
                }
            }
        }
    }
}

/// Classify an expression as a hoistable GPR LICM candidate (length, invariant fixnum expr, struct field read, or pure call).
pub fn xa_licm_gpr_cand_type(expr: Val, invset: Val, shad: Val, ctx: Val, mod_: Val, has_cfext: Val, has_xmm: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        if al_truthy(xa_licm_gpr_len_ok_p(hn, args, invset, shad, ctx, mod_, has_cfext)) {
            1
        } else if al_truthy(xa_licm_gpr_fix_loop(vec![cons(expr, 0)], invset, shad, ctx, mod_)) {
            1
        } else if al_truthy(xa_licm_gpr_struct_ref_ok_p(hn, args, invset, shad, ctx, mod_)) {
            xa_expr_type(expr, ctx, mod_)
        } else {
            xa_licm_pure_call_type(hn, args, invset, shad, ctx, mod_, has_cfext, has_xmm)
        }
    }
}

/// Push a reversed list of expressions onto the LICM collection worklist preserving left-to-right execution order.
pub fn xa_licm_push_seq_rev(rxs: Val, shad: Val, stk: Val) -> Val {
    if rxs.is_none() {
        stk
    } else {
        xa_licm_push_seq_rev(tail(rxs), shad, cons(cons(head(rxs), shad), stk))
    }
}

/// Push a sequence of expressions onto the LICM worklist with shared lexical shadowing.
pub fn xa_licm_push_seq(xs: Val, shad: Val, stk: Val) -> Val {
    xa_licm_push_seq_rev(reverse(xs), shad, stk)
}

/// Collect parallel `let` RHS expressions in reverse order for pushing onto the LICM worklist.
pub fn xa_licm_let_rhss_rev(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        acc
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            xa_licm_let_rhss_rev(tail(bnds), cons(nth(1, b), acc))
        } else {
            xa_licm_let_rhss_rev(tail(bnds), acc)
        }
    }
}

/// Collect `let*` RHS expressions paired with their incrementally shadowed sets in reverse order for LICM traversal.
pub fn xa_licm_letstar_rev(bnds: Val, shad: Val, acc: Val) -> Val {
    if bnds.is_none() {
        cons(shad, acc)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let nacc = cons(cons(nth(1, b), shad), acc);
            let nshad = (if symbolp(head(b)) { xa_avl_put(head(b).to_string(), true, shad) } else { shad });
            xa_licm_letstar_rev(tail(bnds), nshad, nacc)
        } else {
            xa_licm_letstar_rev(tail(bnds), shad, acc)
        }
    }
}

/// Push `(expr . shad)` pairs onto the LICM worklist in evaluation order.
pub fn xa_licm_push_pairs(ps: Val, stk: Val) -> Val {
    if ps.is_none() {
        stk
    } else {
        let p = head(ps);
        xa_licm_push_pairs(tail(ps), cons(p, stk))
    }
}

/// Push `case` clause bodies onto the LICM worklist.
pub fn xa_licm_push_case_rev(rcls: Val, shad: Val, stk: Val) -> Val {
    if rcls.is_none() {
        stk
    } else {
        let cl = head(rcls);
        let ns = (if pairp(cl) { xa_licm_push_seq(tail(cl), shad, stk) } else { stk });
        xa_licm_push_case_rev(tail(rcls), shad, ns)
    }
}

/// Push `cond` clause expressions onto the LICM worklist.
pub fn xa_licm_push_cond_rev(rcls: Val, shad: Val, stk: Val) -> Val {
    if rcls.is_none() {
        stk
    } else {
        let cl = head(rcls);
        let ns = (if pairp(cl) { xa_licm_push_seq(cl, shad, stk) } else { stk });
        xa_licm_push_cond_rev(tail(rcls), shad, ns)
    }
}

/// Descend through expression positions while preserving lexical scopes and excluding syntax data.
pub fn xa_licm_push_form(hn: Val, args: Val, shad: Val, rem: Val) -> Val {
    if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        rem
    } else if (hn == "let") {
        let bnds = head(args);
        let nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad);
        let s1 = xa_licm_push_seq(tail(args), nshad, rem);
        xa_licm_push_seq_rev(xa_licm_let_rhss_rev(bnds, None), shad, s1)
    } else if (hn == "let*") {
        let res = xa_licm_letstar_rev(head(args), shad, None);
        xa_licm_push_pairs(tail(res), xa_licm_push_seq(tail(args), head(res), rem))
    } else if (hn == "mv-let") {
        let nshad = xa_sym_set_add_list(head(args), shad);
        let s1 = xa_licm_push_seq(tail(tail(args)), nshad, rem);
        cons(cons(nth(1, args), shad), s1)
    } else if (hn == "lambda") {
        let nshad = xa_sym_set_add_list(xa_param_names_list(head(args), None), shad);
        xa_licm_push_seq(tail(args), nshad, rem)
    } else if (hn == "case") {
        cons(cons(head(args), shad), xa_licm_push_case_rev(reverse(tail(args)), shad, rem))
    } else if (hn == "cond") {
        xa_licm_push_cond_rev(reverse(args), shad, rem)
    } else if ((hn == "__xa_uniq") || (hn == "__xa_setq")) {
        if pairp(tail(args)) {
            cons(cons(nth(1, args), shad), rem)
        } else {
            rem
        }
    } else {
        xa_licm_push_seq(args, shad, rem)
    }
}

/// Collect trap-free, single-value expressions for the self-TCO preheader.
pub fn xa_licm_collect_loop(stk: Val, invset: Val, ctx: Val, mod_: Val, has_xmm: Val, has_cfext: Val, nf64: Val, ngpr: Val, cands: Val) -> Val {
    if (stk.is_none() || ((has_xmm.is_none() || (nf64 >= 4)) && (ngpr >= 6))) {
        reverse(cands)
    } else {
        let expr = head(head(stk));
        let shad = tail(head(stk));
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_licm_collect_loop(rem, invset, ctx, mod_, has_xmm, has_cfext, nf64, ngpr, cands)
        } else if symbolp(head(expr)).is_none() {
            xa_licm_collect_loop(xa_licm_push_seq(expr, shad, rem), invset, ctx, mod_, has_xmm, has_cfext, nf64, ngpr, cands)
        } else if (al_truthy(has_xmm) &&
            (nf64 < 4) &&
            al_truthy(xa_licm_hoistable_p(expr, invset, shad, ctx, mod_))) {
            if al_truthy(xa_licm_cand_has_p(expr, cands)) {
                xa_licm_collect_loop(rem, invset, ctx, mod_, has_xmm, has_cfext, nf64, ngpr, cands)
            } else {
                xa_licm_collect_loop(rem, invset, ctx, mod_, has_xmm, has_cfext, (nf64 + 1), ngpr, cons(vec![expr, 3, 0, "f64"], cands))
            }
        } else {
            let gty = if (ngpr < 6) {
                xa_licm_gpr_cand_type(expr, invset, shad, ctx, mod_, has_cfext, has_xmm)
            } else {
                None
            };
            if gty.is_none() {
                xa_licm_collect_loop(xa_licm_push_form(head(expr).to_string(), tail(expr), shad, rem), invset, ctx, mod_, has_xmm, has_cfext, nf64, ngpr, cands)
            } else if al_truthy(xa_licm_cand_has_p(expr, cands)) {
                xa_licm_collect_loop(rem, invset, ctx, mod_, has_xmm, has_cfext, nf64, ngpr, cands)
            } else {
                xa_licm_collect_loop(rem, invset, ctx, mod_, has_xmm, has_cfext, nf64, (ngpr + 1), cons(vec![expr, 1, 0, gty], cands))
            }
        }
    }
}

/// Entry point collecting hoistable `f64` (XMM) and GPR loop-invariant expressions for a self-TCO function.
pub fn xa_licm_collect_cands(body: Val, invset: Val, ctx: Val, mod_: Val) -> Val {
    let parlocs = xa_fnctx_xfcparlocs(ctx);
    let has_xmm = xa_parlocs_has_kind3_p(parlocs);
    let has_cfext = xa_parlocs_has_ext_nonleaf_p(parlocs, None, None);
    xa_licm_collect_loop(xa_licm_push_seq(body, None, None), invset, ctx, mod_, has_xmm, has_cfext, 0, 0, None)
}

/// Verify no symbol occurring inside a candidate expression is shadowed at a substitution site.
pub fn xa_licm_all_syms_unshad_loop(wl: Val, shad: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let e = head(wl);
        let rem = tail(wl);
        if symbolp(e) {
            if (xa_avl_get(e.to_string(), shad)).is_none() {
                xa_licm_all_syms_unshad_loop(rem, shad)
            } else {
                None
            }
        } else if pairp(e) {
            if (symbolp(head(e)) && (head(e).to_string() == "quote")) {
                xa_licm_all_syms_unshad_loop(rem, shad)
            } else {
                xa_licm_all_syms_unshad_loop(xa_rev_prepend(e, rem), shad)
            }
        } else {
            xa_licm_all_syms_unshad_loop(rem, shad)
        }
    }
}

/// Check whether a symbol name starts with the reserved `__xa_licm_` synthetic binding prefix.
pub fn xa_str_is_licm_p(s: Val) -> Val {
    if (s.len() < 10) {
        None
    } else {
        ((&string_downcase(s)[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_licm_")
    }
}

/// Check whether any name in a string list collides with the reserved `__xa_licm_` prefix.
pub fn xa_str_list_mentions_licm_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xa_str_is_licm_p(head(xs))) {
        true
    } else {
        xa_str_list_mentions_licm_p(tail(xs))
    }
}

/// Iteratively scan an S-expression for any occurrence of a `__xa_licm_*` symbol.
pub fn xa_expr_mentions_licm_loop(wl: Val) -> Val {
    if wl.is_none() {
        None
    } else {
        let e = head(wl);
        let rem = tail(wl);
        if symbolp(e) {
            if al_truthy(xa_str_is_licm_p(e.to_string())) {
                true
            } else {
                xa_expr_mentions_licm_loop(rem)
            }
        } else if pairp(e) {
            xa_expr_mentions_licm_loop(cons(head(e), cons(tail(e), rem)))
        } else {
            xa_expr_mentions_licm_loop(rem)
        }
    }
}

/// Guard checking whether user source already mentions any `__xa_licm_*` identifier before LICM runs.
pub fn xa_expr_mentions_licm_p(expr: Val) -> Val {
    xa_expr_mentions_licm_loop(vec![expr])
}

/// Match an AST subexpression against hoisted LICM candidates (respecting shadowing) and return its synthetic `__xa_licm_N` symbol.
pub fn xa_licm_find_cand(expr: Val, cands: Val, idx: Val, shad: Val) -> Val {
    if cands.is_none() {
        None
    } else if ((expr == head(cands)) && al_truthy(xa_licm_all_syms_unshad_loop(vec![expr], shad))) {
        let nm = concat("__xa_licm_", idx.to_string());
        if (xa_avl_get(nm, shad)).is_none() {
            string_to_symbol(nm)
        } else {
            None
        }
    } else {
        xa_licm_find_cand(expr, tail(cands), (idx + 1), shad)
    }
}

/// CPS-style tail-recursive helper substituting LICM candidates across a list of expressions.
pub fn xa_licm_subst_list(xs: Val, shad: Val, kstk: Val, cands: Val) -> Val {
    if xs.is_none() {
        xa_licm_subst_cont(None, kstk, cands)
    } else {
        xa_licm_subst_eval(head(xs), shad, cons(vec![0, None, tail(xs), shad], kstk), cands)
    }
}

/// CPS-style helper substituting LICM candidates across `case` clause bodies while leaving datum heads untouched.
pub fn xa_licm_subst_clauses(cls: Val, shad: Val, kstk: Val, cands: Val) -> Val {
    if cls.is_none() {
        xa_licm_subst_cont(None, kstk, cands)
    } else {
        let cl0 = head(cls);
        xa_licm_subst_list(tail(cl0), shad, cons(vec![4, None, tail(cls), head(cl0), shad], kstk), cands)
    }
}

/// CPS-style helper substituting LICM candidates in `let`/`let*` bindings and bodies while tracking lexical shadowing.
pub fn xa_licm_subst_let(hd: Val, args: Val, shad: Val, kstk: Val, cands: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    if bnds.is_none() {
        xa_licm_subst_list(body, shad, cons(vec![1, vec![hd, None]], kstk), cands)
    } else {
        let b0 = head(bnds);
        let isstar = (hd.to_string() == "let*");
        xa_licm_subst_eval(nth(1, b0), shad, cons(vec![2, hd, None, tail(bnds), body, head(b0), shad, isstar], kstk), cands)
    }
}

/// CPS-style helper substituting LICM candidates across `cond` clauses.
pub fn xa_licm_subst_cond(hd: Val, args: Val, shad: Val, kstk: Val, cands: Val) -> Val {
    if args.is_none() {
        xa_licm_subst_cont(vec![hd], kstk, cands)
    } else {
        xa_licm_subst_list(head(args), shad, cons(vec![3, None, tail(args), shad], kstk), cands)
    }
}

/// CPS-style AST rewriter replacing every unshadowed occurrence of a hoisted LICM expression with its `__xa_licm_N` temp symbol.
pub fn xa_licm_subst_eval(expr: Val, shad: Val, kstk: Val, cands: Val) -> Val {
    if pairp(expr).is_none() {
        xa_licm_subst_cont(expr, kstk, cands)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_licm_subst_list(expr, shad, kstk, cands)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_licm_subst_cont(expr, kstk, cands)
            } else if ((hn == "let") || (hn == "let*")) {
                if (pairp(args) && pairp(tail(args))) {
                    xa_licm_subst_let(hd, args, shad, kstk, cands)
                } else {
                    xa_licm_subst_cont(expr, kstk, cands)
                }
            } else if (hn == "cond") {
                xa_licm_subst_cond(hd, args, shad, kstk, cands)
            } else if (hn == "mv-let") {
                if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                    xa_licm_subst_eval(nth(1, args), shad, cons(vec![6, hd, head(args), tail(tail(args)), xa_sym_set_add_list(head(args), shad)], kstk), cands)
                } else {
                    xa_licm_subst_cont(expr, kstk, cands)
                }
            } else if (hn == "lambda") {
                if pairp(args) {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    xa_licm_subst_list(tail(args), nshad, cons(vec![1, vec![hd, head(args)]], kstk), cands)
                } else {
                    xa_licm_subst_cont(expr, kstk, cands)
                }
            } else if (hn == "__xa_setq") {
                if (pairp(args) && pairp(tail(args))) {
                    xa_licm_subst_list(tail(args), shad, cons(vec![1, vec![hd, head(args)]], kstk), cands)
                } else {
                    xa_licm_subst_cont(expr, kstk, cands)
                }
            } else if (hn == "case") {
                if (pairp(args) && pairp(tail(args))) {
                    xa_licm_subst_eval(head(args), shad, cons(vec![5, hd, tail(args), shad], kstk), cands)
                } else {
                    xa_licm_subst_cont(expr, kstk, cands)
                }
            } else {
                let hit = xa_licm_find_cand(expr, cands, 0, shad);
                if hit.is_none().is_none() {
                    xa_licm_subst_cont(hit, kstk, cands)
                } else {
                    xa_licm_subst_list(args, shad, cons(vec![8, hd], kstk), cands)
                }
            }
        }
    }
}

/// Continuation dispatcher for the tail-recursive CPS LICM AST substitution pass.
pub fn xa_licm_subst_cont(val: Val, kstk: Val, cands: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_licm_subst_cont(reverse(ndone), rem, cands)
            } else {
                xa_licm_subst_eval(head(todo), nth(3, fr), cons(vec![0, ndone, tail(todo), nth(3, fr)], rem), cands)
            }
        } else if (kind == 1) {
            xa_licm_subst_cont(xa_append_fast(nth(1, fr), val), rem, cands)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let bvar = nth(5, fr);
            let ndone = cons(vec![bvar, val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let cshad = nth(6, fr);
            let isstar = nth(7, fr);
            let nshad = (if al_truthy(isstar) { xa_avl_put(bvar.to_string(), true, cshad) } else { cshad });
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let fshad = if al_truthy(isstar) {
                    nshad
                } else {
                    xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad)
                };
                xa_licm_subst_list(body, fshad, cons(vec![1, vec![hd, rbnds]], rem), cands)
            } else {
                let bn = head(btodo);
                xa_licm_subst_eval(nth(1, bn), nshad, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), cands)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_licm_subst_cont(cons(sym("cond"), reverse(ndone)), rem, cands)
            } else {
                xa_licm_subst_list(head(todo), nth(3, fr), cons(vec![3, ndone, tail(todo), nth(3, fr)], rem), cands)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_licm_subst_cont(reverse(ndone), rem, cands)
            } else {
                let nxt = head(todo);
                xa_licm_subst_list(tail(nxt), nth(4, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), cands)
            }
        } else if (kind == 5) {
            xa_licm_subst_clauses(nth(2, fr), nth(3, fr), cons(vec![1, vec![nth(1, fr), val]], rem), cands)
        } else if (kind == 6) {
            xa_licm_subst_list(nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), nth(2, fr), val]], rem), cands)
        } else {
            xa_licm_subst_cont(cons(nth(1, fr), val), rem, cands)
        }
    }
}

/// Rewrite a function body sequence by replacing all hoisted LICM candidate expressions with their synthetic temp variables.
pub fn xa_licm_subst_seq(xs: Val, cands: Val) -> Val {
    xa_licm_subst_list(xs, None, None, cands)
}

/// Assign hoisted LICM candidates to unboxed `xmm12..xmm15` registers (`kind 3`) or dedicated frame spill slots (`kind 1`).
pub fn xa_licm_assign_locs(cands: Val, fidx: Val, ctx: Val, acc: Val) -> Val {
    if cands.is_none() {
        cons(reverse(acc), ctx)
    } else {
        let it = head(cands);
        let expr = nth(0, it);
        let kind = nth(1, it);
        let ty = nth(3, it);
        if (kind == 3) {
            let loc = vec![3, (12 + fidx), 0];
            xa_licm_assign_locs(tail(cands), (fidx + 1), ctx, cons(vec![expr, 3, loc, ty], acc))
        } else {
            let sp = xa_ctx_alloc_slot(ctx);
            let loc = vec![1, head(sp), 0];
            xa_licm_assign_locs(tail(cands), fidx, tail(sp), cons(vec![expr, 1, loc, ty], acc))
        }
    }
}

/// Project the original candidate expressions from the location-assigned LICM descriptor list.
pub fn xa_licm_extract_exprs(acands: Val, acc: Val) -> Val {
    if acands.is_none() {
        reverse(acc)
    } else {
        xa_licm_extract_exprs(tail(acands), cons(head(head(acands)), acc))
    }
}

/// Emit loop-preheader code evaluating each hoisted LICM candidate once into its assigned `xmm12..15` register or frame slot.
pub fn xa_licm_emit_preheader(cands: Val, saved: Val, ctx: Val, mod_: Val) -> Val {
    if cands.is_none() {
        cons(ctx, mod_)
    } else {
        let it = head(cands);
        let expr = nth(0, it);
        let kind = nth(1, it);
        let loc = nth(2, it);
        if (kind == 3) {
            let r1 = xa_cg_f64_unboxed(expr, 0, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), movsd_xx(nth(1, loc), 0));
            xa_licm_emit_preheader(tail(cands), saved, ctx1, m1)
        } else {
            let r1 = xa_cg_expr(expr, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), mov_mr(5, xa_slot_off(nth(1, loc)), 0));
            xa_licm_emit_preheader(tail(cands), saved, ctx1, m1)
        }
    }
}

/// Register hoisted `__xa_licm_N` synthetic variables, their static types, and derived BCE facts into the loop body context.
pub fn xa_licm_bind_ctx(acands: Val, idx: Val, ctx: Val, mod_: Val) -> Val {
    if acands.is_none() {
        ctx
    } else {
        let it = head(acands);
        let expr = nth(0, it);
        let loc = nth(2, it);
        let ty = nth(3, it);
        let nm = concat("__xa_licm_", idx.to_string());
        let nenv = cons(cons(nm, loc), xa_fnctx_xfcenv(ctx));
        let nfix0 = cons(cons(nm, ty), xa_fnctx_xfcfix(ctx));
        let nfix = xa_bce_add_bnd(nm, loc, expr, ctx, nenv, nfix0, mod_);
        let ctx1 = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix);
        xa_licm_bind_ctx(tail(acands), (idx + 1), ctx1, mod_)
    }
}

/// Match a counted-loop induction update `(+ i 1)`/`(fx+ i 1)` (`+1`) or `(- i 1)`/`(fx- i 1)` (`-1`).
pub fn xa_o2_unroll_step_dir(expr: Val, iname: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let op = head(expr).to_string();
        let args = tail(expr);
        if ((!(xa_list_len(args) == 2)) || (xa_unshadowed_builtin_p(op, ctx, mod_)).is_none()) {
            None
        } else if ((op == "fx+") || (op == "+")) {
            if ((al_truthy(xa_o2_is_var_p(head(args), iname)) && (nth(1, args) == 1)) ||
                ((head(args) == 1) && al_truthy(xa_o2_is_var_p(nth(1, args), iname)))) {
                1
            } else {
                None
            }
        } else if (((op == "fx-") || (op == "-")) &&
            al_truthy(xa_o2_is_var_p(head(args), iname)) &&
            (nth(1, args) == 1)) {
            -1
        } else {
            None
        }
    }
}

/// Derive the iteration direction (`+1` upward, `-1` downward) implied by a loop-exit fixnum comparison.
pub fn xa_o2_unroll_cmp_dir(op: Val, wanttrue: Val, e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    let isfx = ((op == "fx<") || ((op == "fx>") || ((op == "fx<=") || (op == "fx>="))));
    let isgen = ((op == "<") || ((op == ">") || ((op == "<=") || (op == ">="))));
    if (isfx.is_none() &&
        (isgen.is_none() ||
            (xa_expr_fixnum_p(e1, ctx, mod_)).is_none() ||
            (xa_expr_fixnum_p(e2, ctx, mod_)).is_none())) {
        None
    } else if ((op == "fx>=") || (op == ">=")) {
        if wanttrue.is_none() {
            1
        } else {
            None
        }
    } else if ((op == "fx<") || (op == "<")) {
        if al_truthy(wanttrue) {
            1
        } else {
            None
        }
    } else if ((op == "fx<=") || (op == "<=")) {
        if wanttrue.is_none() {
            -1
        } else {
            None
        }
    } else if (((op == "fx>") || (op == ">")) && al_truthy(wanttrue)) {
        -1
    } else {
        None
    }
}

/// Flip a comparison operator name when swapping operands to normalize `(cmp lim i)` into `(cmp i lim)`.
pub fn xa_o2_unroll_flip_op(op: Val) -> Val {
    if (op == "fx>=") {
        "fx<="
    } else if (op == "fx<=") {
        "fx>="
    } else if (op == "fx<") {
        "fx>"
    } else if (op == "fx>") {
        "fx<"
    } else if (op == ">=") {
        "<="
    } else if (op == "<=") {
        ">="
    } else if (op == "<") {
        ">"
    } else if (op == ">") {
        "<"
    } else {
        None
    }
}

/// Verify a loop index or bound variable is an unshadowed, fixnum-typed function parameter and return its location.
pub fn xa_o2_unroll_param_loc(nm: Val, ctx: Val) -> Val {
    let pidx = xa_pnames_find_idx(nm, xa_fnctx_xfcparams(ctx), 0);
    if pidx.is_none() {
        None
    } else if (!(xa_env_count_name(nm, xa_fnctx_xfcenv(ctx), 0) == 1)) {
        None
    } else if (!(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == 1)) {
        None
    } else {
        let parloc = nth(pidx, xa_fnctx_xfcparlocs(ctx));
        let curloc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx));
        if (curloc.is_none() || (!(al_truthy(xa_loc_eq_p(curloc, parloc))))) {
            None
        } else {
            curloc
        }
    }
}

/// Validate that a loop bound is either an invariant fixnum parameter or a small immediate safe to offset by `+/- 4`.
pub fn xa_o2_unroll_lim_ok(limexpr: Val, iname: Val, selfargs: Val, ctx: Val) -> Val {
    if symbolp(limexpr) {
        let lname = limexpr.to_string();
        if (lname == iname) {
            None
        } else {
            let lloc = xa_o2_unroll_param_loc(lname, ctx);
            if lloc.is_none() {
                None
            } else if ((!(head(lloc) == 0)) && (!(head(lloc) == 1))) {
                None
            } else {
                let lidx = xa_pnames_find_idx(lname, xa_fnctx_xfcparams(ctx), 0);
                if al_truthy(xa_o2_is_var_p(nth(lidx, selfargs), lname)) {
                    cons(sym("param"), vec![lname, lloc])
                } else {
                    None
                }
            }
        }
    } else if (numberp(limexpr) &&
        al_truthy(xa_small_fix_imm_p(limexpr)) &&
        al_truthy(xa_small_fix_imm_p((limexpr - 4))) &&
        al_truthy(xa_small_fix_imm_p((limexpr + 4)))) {
        cons(sym("imm"), limexpr)
    } else {
        None
    }
}

/// Match a direct self-tail-call of exact arity and return its argument list for tight-loop unrolling analysis.
pub fn xa_o2_unroll_match_self(expr: Val, fname: Val, arity: Val, ctx: Val) -> Val {
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        if ((hn == fname) &&
            (xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx))).is_none() &&
            (xa_list_len(tail(expr)) == arity)) {
            tail(expr)
        } else {
            None
        }
    }
}

/// Attempt to identify `(iname, iloc, dir, liminfo)` for one operand orientation of a tight-loop test.
pub fn xa_o2_unroll_try_orient(op: Val, wanttrue: Val, iexpr: Val, limexpr: Val, selfargs: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(iexpr).is_none() {
        None
    } else {
        let iname = iexpr.to_string();
        let iloc = xa_o2_unroll_param_loc(iname, ctx);
        if (iloc.is_none() || (!(head(iloc) == 0)) || (nth(1, iloc) == 0)) {
            None
        } else {
            let cdir = xa_o2_unroll_cmp_dir(op, wanttrue, iexpr, limexpr, ctx, mod_);
            if cdir.is_none() {
                None
            } else {
                let iidx = xa_pnames_find_idx(iname, xa_fnctx_xfcparams(ctx), 0);
                let sdir = xa_o2_unroll_step_dir(nth(iidx, selfargs), iname, ctx, mod_);
                if (sdir.is_none() || (!(cdir == sdir))) {
                    None
                } else {
                    let liminfo = xa_o2_unroll_lim_ok(limexpr, iname, selfargs, ctx);
                    if liminfo.is_none() {
                        None
                    } else {
                        vec![iname, iloc, cdir, liminfo]
                    }
                }
            }
        }
    }
}

/// Verify every changed parameter in a tight-loop self-call resides in a GPR (`kind 0`) or unboxed XMM (`kind 3`).
pub fn xa_o2_unroll_all_regs_p(chg: Val) -> Val {
    if chg.is_none() {
        true
    } else {
        let k = head(nth(2, head(chg)));
        if ((k == 0) || (k == 3)) {
            xa_o2_unroll_all_regs_p(tail(chg))
        } else {
            None
        }
    }
}

/// Filter out the induction variable from the changed self-TCO list, leaving only loop-carried accumulators.
pub fn xa_o2_unroll_other_chg(chg: Val, iname: Val, acc: Val) -> Val {
    if chg.is_none() {
        reverse(acc)
    } else {
        let it = head(chg);
        if (nth(1, it) == iname) {
            xa_o2_unroll_other_chg(tail(chg), iname, acc)
        } else {
            xa_o2_unroll_other_chg(tail(chg), iname, cons(it, acc))
        }
    }
}

/// Recognize call-free, trap-free GPR fixnum/equality/boolean builtins safe inside a 4x-unrolled tight loop body.
pub fn xa_o2_unroll_gpr_op_ok_p(hn: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if ((argc == 1) && (hn == "fx-")) {
        xa_expr_fixnum_p(head(args), ctx, mod_)
    } else if ((argc == 1) && ((hn == "null") || (hn == "not"))) {
        true
    } else if ((argc == 2) && (hn == "eq")) {
        true
    } else if ((argc == 2) && (hn == "equal")) {
        al_or(xa_eq_only_lit_p(head(args), ctx), || xa_eq_only_lit_p(nth(1, args), ctx))
    } else if ((argc == 2) &&
        ((hn == "fx+") ||
            (hn == "fx-") ||
            (hn == "fx*") ||
            (hn == "fxand") ||
            (hn == "fxor") ||
            (hn == "fxxor") ||
            (hn == "fxshl") ||
            (hn == "fxshr"))) {
        if al_truthy(xa_expr_fixnum_p(head(args), ctx, mod_)) {
            xa_expr_fixnum_p(nth(1, args), ctx, mod_)
        } else {
            None
        }
    } else if ((argc == 2) &&
        ((hn == "fx<") || (hn == "fx>") || (hn == "fx<=") || (hn == "fx>=") || (hn == "fx="))) {
        if al_truthy(xa_expr_fixnum_p(head(args), ctx, mod_)) {
            xa_expr_fixnum_p(nth(1, args), ctx, mod_)
        } else {
            None
        }
    } else {
        None
    }
}

/// Worklist verifier proving a GPR accumulator update compiles call-free and trap-free for tight-loop unrolling.
pub fn xa_o2_unroll_safe_gpr_loop(stk: Val, mod_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rem = tail(stk);
        let expr = head(item);
        let ctx = tail(item);
        if expr.is_none() {
            xa_o2_unroll_safe_gpr_loop(rem, mod_)
        } else if numberp(expr) {
            if al_truthy(xa_fixnum_fits(expr)) {
                xa_o2_unroll_safe_gpr_loop(rem, mod_)
            } else {
                None
            }
        } else if stringp(expr) {
            xa_o2_unroll_safe_gpr_loop(rem, mod_)
        } else if symbolp(expr) {
            let sn = expr.to_string();
            if (sn == "t") {
                xa_o2_unroll_safe_gpr_loop(rem, mod_)
            } else {
                let loc = xa_lex_lookup(sn, xa_fnctx_xfcenv(ctx));
                if (loc.is_none().is_none() && (!(head(loc) == 3))) {
                    xa_o2_unroll_safe_gpr_loop(rem, mod_)
                } else {
                    None
                }
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hname = head(expr).to_string();
            let args = tail(expr);
            if ((hname == "quote") || (hname == "__xa_vec_lit")) {
                xa_o2_unroll_safe_gpr_loop(rem, mod_)
            } else if ((hname == "and") || (hname == "or") || (hname == "progn")) {
                xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(args, ctx, rem), mod_)
            } else if (hname == "if") {
                let argc = xa_list_len(args);
                if ((argc < 2) || (argc > 3)) {
                    None
                } else {
                    let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx, mod_);
                    let wl1 = cons(cons(head(args), ctx), cons(cons(nth(1, args), ctx_thn), rem));
                    let wl2 = (if (argc == 3) { cons(cons(nth(2, args), ctx), wl1) } else { wl1 });
                    xa_o2_unroll_safe_gpr_loop(wl2, mod_)
                }
            } else if (hname == "let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let pr = xa_o2_cf_push_bnds(head(args), ctx, rem);
                    if pr.is_none() {
                        None
                    } else {
                        let ctx2 = xa_expr_type_bind_let(head(args), ctx, xa_fnctx_xfcenv(ctx), xa_fnctx_xfcfix(ctx), mod_);
                        xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(tail(args), ctx2, tail(pr)), mod_)
                    }
                }
            } else if (hname == "let*") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let pr = xa_o2_cf_letstar_step(head(args), ctx, mod_, rem);
                    if pr.is_none() {
                        None
                    } else {
                        xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(tail(args), head(pr), tail(pr)), mod_)
                    }
                }
            } else if (al_truthy(xa_unshadowed_builtin_p(hname, ctx, mod_)) &&
                al_truthy(xa_o2_unroll_gpr_op_ok_p(hname, args, xa_list_len(args), ctx, mod_))) {
                xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(args, ctx, rem), mod_)
            } else {
                None
            }
        }
    }
}

/// Worklist verifier proving an XMM `f64` accumulator update uses only unboxed XMM ops and safe `f64` casts.
pub fn xa_o2_unroll_safe_f64_loop(wl: Val, ctx: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let expr = head(wl);
        let rem = tail(wl);
        if symbolp(expr) {
            let nm = expr.to_string();
            let loc = xa_lex_lookup(nm, xa_fnctx_xfcenv(ctx));
            if (loc.is_none().is_none() &&
                (head(loc) == 3) &&
                (xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == "f64")) {
                xa_o2_unroll_safe_f64_loop(rem, ctx, mod_)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            if (xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() {
                None
            } else {
                let argc = xa_list_len(args);
                if ((argc == 1) && (hn == "f64")) {
                    if (al_truthy(xa_o2_unroll_safe_gpr_loop(vec![cons(head(args), ctx)], mod_)) &&
                        al_truthy(xa_f64_safe_fixexpr_p(head(args), ctx, mod_))) {
                        xa_o2_unroll_safe_f64_loop(rem, ctx, mod_)
                    } else {
                        None
                    }
                } else if ((argc == 1) && (hn == "f64sqrt")) {
                    xa_o2_unroll_safe_f64_loop(cons(head(args), rem), ctx, mod_)
                } else if (((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*") || (hn == "f64/"))) ||
                    (((argc == 2) || ((argc >= 3) && ((hn == "+") || (hn == "*")))) &&
                        ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/")) &&
                        al_truthy(xa_all_f64_p(args, ctx, mod_)))) {
                    xa_o2_unroll_safe_f64_loop(xa_append_fast(args, rem), ctx, mod_)
                } else {
                    None
                }
            }
        }
    }
}

/// Verify a single loop-carried accumulator update is pure, trap-free, and safe to duplicate 4x.
pub fn xa_o2_unroll_safe_expr_p(expr: Val, loc: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_o2_truly_pure_expr_p(expr, ctx, mod_)).is_none() {
        None
    } else if (head(loc) == 3) {
        if al_truthy(xa_f64_unboxable_p(expr, ctx, mod_, 0)) {
            xa_o2_unroll_safe_f64_loop(vec![expr], ctx, mod_)
        } else {
            None
        }
    } else {
        xa_o2_unroll_safe_gpr_loop(vec![cons(expr, ctx)], mod_)
    }
}

/// Check that every non-induction accumulator update in a tight loop is safe for 4x unrolling.
pub fn xa_o2_unroll_all_safe_p(ochg: Val, ctx: Val, mod_: Val) -> Val {
    if ochg.is_none() {
        true
    } else {
        let it = head(ochg);
        if al_truthy(xa_o2_unroll_safe_expr_p(head(it), nth(2, it), ctx, mod_)) {
            xa_o2_unroll_all_safe_p(tail(ochg), ctx, mod_)
        } else {
            None
        }
    }
}

/// Check whether any accumulator update reads the induction variable (requiring per-step `i` increments instead of `+4` once).
pub fn xa_o2_unroll_other_use_i_p(ochg: Val, iname: Val) -> Val {
    if ochg.is_none() {
        None
    } else if al_truthy(xa_expr_uses_var_p(head(head(ochg)), iname)) {
        true
    } else {
        xa_o2_unroll_other_use_i_p(tail(ochg), iname)
    }
}

/// Pick a free scratch register (`r10` or `r11`) to hold the precomputed `limit -/+ 4` bound in the unrolled loop.
pub fn xa_o2_unroll_pick_limreg(env: Val) -> Val {
    if (xa_env_uses_reg_p(env, 10)).is_none() {
        10
    } else if (xa_env_uses_reg_p(env, 11)).is_none() {
        11
    } else {
        None
    }
}

/// Remove a reserved register from a free-register list.
pub fn xa_o2_unroll_drop_reg(regs: Val, r: Val, acc: Val) -> Val {
    if regs.is_none() {
        reverse(acc)
    } else if (head(regs) == r) {
        xa_o2_unroll_drop_reg(tail(regs), r, acc)
    } else {
        xa_o2_unroll_drop_reg(tail(regs), r, cons(head(regs), acc))
    }
}

/// Map a binary `f64` arithmetic builtin name to its SSE2 IR opcode (`86`=addsd, `87`=subsd, `88`=mulsd, `89`=divsd).
pub fn xa_o2_tight_sse_op(hname: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if (!(argc == 2)) {
        None
    } else if (hname == "f64+") {
        86
    } else if (hname == "f64-") {
        87
    } else if (hname == "f64*") {
        88
    } else if (hname == "f64/") {
        89
    } else if (xa_all_f64_p(args, ctx, mod_)).is_none() {
        None
    } else if (hname == "+") {
        86
    } else if (hname == "-") {
        87
    } else if (hname == "*") {
        88
    } else if (hname == "/") {
        89
    } else {
        None
    }
}

/// Match an accumulator chain `acc = acc op rhs1 op rhs2 ...` so tight-loop steps update `txmm` in place without temp copies.
pub fn xa_o2_tight_xmm_collect(expr: Val, pname: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    if al_truthy(xa_o2_is_var_p(expr, pname)) {
        if acc.is_none() {
            None
        } else {
            cons(true, acc)
        }
    } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let argc = xa_list_len(args);
        if ((argc >= 3) &&
            ((hn == "+") || (hn == "*")) &&
            al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) &&
            al_truthy(xa_all_f64_p(args, ctx, mod_))) {
            let folded = xa_f64_left_fold((if (hn == "+") { sym("f64+") } else { sym("f64*") }), head(args), tail(args));
            xa_o2_tight_xmm_collect(folded, pname, ctx, mod_, acc)
        } else {
            let sop = if al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) {
                xa_o2_tight_sse_op(hn, args, argc, ctx, mod_)
            } else {
                None
            };
            if sop.is_none() {
                None
            } else {
                let rhs = nth(1, args);
                if (al_truthy(xa_f64_unboxable_p(rhs, ctx, mod_, 0)) && (xa_expr_uses_var_p(rhs, pname)).is_none()) {
                    xa_o2_tight_xmm_collect(head(args), pname, ctx, mod_, cons(cons(sop, rhs), acc))
                } else {
                    None
                }
            }
        }
    }
}

/// Emit in-place SSE2 operations directly into an XMM accumulator register along a collected accumulator chain.
pub fn xa_cg_tight_xmm_chain_emit(items: Val, txmm: Val, ctx: Val, mod_: Val) -> Val {
    if items.is_none() {
        cons(ctx, mod_)
    } else {
        let it = head(items);
        let sop = head(it);
        let rhs = tail(it);
        let rloc = (if symbolp(rhs) { xa_lex_lookup(rhs.to_string(), xa_fnctx_xfcenv(ctx)) } else { None });
        if (rloc.is_none().is_none() && (head(rloc) == 3) && (!(nth(1, rloc) == txmm))) {
            xa_cg_tight_xmm_chain_emit(tail(items), txmm, ctx, xa_cmod_emit(vec![sop, txmm, nth(1, rloc)], mod_))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64_unboxed(rhs, 0, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_cmod_emit(vec![sop, txmm, 0], tail(r1));
            xa_cg_tight_xmm_chain_emit(tail(items), txmm, ctx1, m1)
        }
    }
}

/// Emit single-instruction in-place `add`/`sub` directly on a GPR accumulator (`acc = fx+/- acc delta`) in a tight loop.
pub fn xa_cg_tight_direct_gpr(item: Val, ctx: Val, mod_: Val) -> Val {
    let expr = head(item);
    let pname = nth(1, item);
    let loc = nth(2, item);
    let rdst = nth(1, loc);
    if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let op = head(expr).to_string();
        let args = tail(expr);
        if ((!(xa_list_len(args) == 2)) || (xa_unshadowed_builtin_p(op, ctx, mod_)).is_none()) {
            None
        } else if (op == "fx+") {
            if (al_truthy(xa_o2_is_var_p(head(args), pname)) && al_truthy(xa_small_fix_imm_p(nth(1, args)))) {
                cons(
                    ctx,
                    (if (nth(1, args) == 0) { mod_ } else { xa_emit(mod_, add_ri(rdst, (nth(1, args) * 8))) })
                )
            } else if (al_truthy(xa_o2_is_var_p(nth(1, args), pname)) && al_truthy(xa_small_fix_imm_p(head(args)))) {
                cons(ctx, (if (head(args) == 0) { mod_ } else { xa_emit(mod_, add_ri(rdst, (head(args) * 8))) }))
            } else if (al_truthy(xa_o2_is_var_p(head(args), pname)) && symbolp(nth(1, args))) {
                let vl = xa_lex_lookup((nth(1, args)).to_string(), xa_fnctx_xfcenv(ctx));
                if (vl.is_none().is_none() && (head(vl) == 0) && (!(nth(1, vl) == rdst))) {
                    cons(ctx, xa_emit(mod_, add_rr(rdst, nth(1, vl))))
                } else {
                    None
                }
            } else if (al_truthy(xa_o2_is_var_p(nth(1, args), pname)) && symbolp(head(args))) {
                let vl = xa_lex_lookup(head(args).to_string(), xa_fnctx_xfcenv(ctx));
                if (vl.is_none().is_none() && (head(vl) == 0) && (!(nth(1, vl) == rdst))) {
                    cons(ctx, xa_emit(mod_, add_rr(rdst, nth(1, vl))))
                } else {
                    None
                }
            } else {
                None
            }
        } else if (op == "fx-") {
            if (al_truthy(xa_o2_is_var_p(head(args), pname)) && al_truthy(xa_small_fix_imm_p(nth(1, args)))) {
                cons(
                    ctx,
                    (if (nth(1, args) == 0) { mod_ } else { xa_emit(mod_, sub_ri(rdst, (nth(1, args) * 8))) })
                )
            } else if (al_truthy(xa_o2_is_var_p(head(args), pname)) && symbolp(nth(1, args))) {
                let vl = xa_lex_lookup((nth(1, args)).to_string(), xa_fnctx_xfcenv(ctx));
                if (vl.is_none().is_none() && (head(vl) == 0) && (!(nth(1, vl) == rdst))) {
                    cons(ctx, xa_emit(mod_, sub_rr(rdst, nth(1, vl))))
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
}

/// Emit one unrolled iteration of a tight loop's accumulator updates, using direct XMM/GPR in-place updates when applicable.
pub fn xa_cg_tight_one_step(k3s: Val, other_gprs: Val, ctx: Val, mod_: Val) -> Val {
    if (k3s.is_none() && other_gprs.is_none()) {
        cons(ctx, mod_)
    } else if ((xa_list_len(k3s) == 1) && other_gprs.is_none()) {
        let k0 = head(k3s);
        let ch = xa_o2_tight_xmm_collect(head(k0), nth(1, k0), ctx, mod_, None);
        if ch.is_none() {
            let ek = xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod_);
            cons(head(ek), xa_cg_self_k3_copy_xmm(k3s, 0, tail(ek)))
        } else {
            xa_cg_tight_xmm_chain_emit(tail(ch), nth(1, nth(2, k0)), ctx, mod_)
        }
    } else if (k3s.is_none() && (xa_list_len(other_gprs) == 1)) {
        let dr = xa_cg_tight_direct_gpr(head(other_gprs), ctx, mod_);
        if dr.is_none() {
            xa_cg_self_tco_gpr_body(other_gprs, ctx, mod_)
        } else {
            dr
        }
    } else {
        let ek = (if k3s.is_none() { cons(ctx, mod_) } else { xa_cg_self_k3_eval_xmm(k3s, 0, ctx, mod_) });
        let rg = if other_gprs.is_none() {
            ek
        } else {
            xa_cg_self_tco_gpr_body(other_gprs, head(ek), tail(ek))
        };
        let m1 = (if k3s.is_none() { tail(rg) } else { xa_cg_self_k3_copy_xmm(k3s, 0, tail(rg)) });
        cons(head(rg), m1)
    }
}

/// Emit `cnt` unrolled body steps, optionally stepping the induction register by `+/- 8` (tagged 1) after each step.
pub fn xa_cg_tight_repeat_step(cnt: Val, with_i: Val, r_i: Val, iop: Val, k3s: Val, other_gprs: Val, ctx: Val, mod_: Val) -> Val {
    if (cnt <= 0) {
        cons(ctx, mod_)
    } else {
        let r1 = xa_cg_tight_one_step(k3s, other_gprs, ctx, mod_);
        let m1 = (if al_truthy(with_i) { xa_cmod_emit(vec![iop, r_i, 8], tail(r1)) } else { tail(r1) });
        xa_cg_tight_repeat_step((cnt - 1), with_i, r_i, iop, k3s, other_gprs, head(r1), m1)
    }
}

/// Emit the 4x-unrolled body block, advancing `i` either after every step (when read) or once by `+/- 32` at the end.
pub fn xa_cg_tight_4steps(use_i: Val, r_i: Val, dir: Val, k3s: Val, other_gprs: Val, ctx: Val, mod_: Val) -> Val {
    let iop = (if (dir == 1) { 11 } else { 12 });
    if al_truthy(use_i) {
        xa_cg_tight_repeat_step(4, true, r_i, iop, k3s, other_gprs, ctx, mod_)
    } else {
        let r1 = xa_cg_tight_repeat_step(4, None, r_i, iop, k3s, other_gprs, ctx, mod_);
        cons(head(r1), xa_cmod_emit(vec![iop, r_i, 32], tail(r1)))
    }
}

/// Emit a comparison and conditional jump between the induction register and an immediate, register, or slot loop bound.
pub fn xa_cg_tight_cmp_jcc(r_i: Val, liminfo: Val, limreg: Val, cc: Val, lbl: Val, mod_: Val) -> Val {
    if al_eq(head(liminfo), sym("imm")) {
        let m1 = xa_emit(mod_, cmp_ri(r_i, (tail(liminfo) * 8)));
        xa_emit(m1, jcc(cc, lbl))
    } else {
        let lloc = nth(1, tail(liminfo));
        if (head(lloc) == 0) {
            let m1 = xa_emit(mod_, cmp_rr(r_i, nth(1, lloc)));
            xa_emit(m1, jcc(cc, lbl))
        } else {
            let scr = (if limreg.is_none() { 0 } else { limreg });
            xa_emit(mod_, mov_rm(scr, 5, xa_slot_off(nth(1, lloc))), cmp_rr(r_i, scr), jcc(cc, lbl))
        }
    }
}

/// Emit the loop-inversion entry check jumping straight to the exit expression when the loop runs zero iterations.
pub fn xa_cg_tight_entry_guard(r_i: Val, liminfo: Val, limreg: Val, dir: Val, lexit: Val, mod_: Val) -> Val {
    let exit_cc = (if (dir == 1) { "ge" } else { "le" });
    if al_eq(head(liminfo), sym("param")) {
        let lloc = nth(1, tail(liminfo));
        if (head(lloc) == 1) {
            xa_emit(
                mod_,
                mov_rm(limreg, 5, xa_slot_off(nth(1, lloc))),
                cmp_rr(r_i, limreg),
                jcc(exit_cc, lexit)
            )
        } else {
            xa_cg_tight_cmp_jcc(r_i, liminfo, limreg, exit_cc, lexit, mod_)
        }
    } else {
        xa_cg_tight_cmp_jcc(r_i, liminfo, limreg, exit_cc, lexit, mod_)
    }
}

/// Emit the 4x-unroll preheader test checking whether at least 4 iterations remain (handling signed overflow on `lim -/+ 4`).
pub fn xa_cg_tight_preheader(r_i: Val, liminfo: Val, limreg: Val, dir: Val, l4body: Val, l1body: Val, mod_: Val) -> Val {
    if al_eq(head(liminfo), sym("imm")) {
        let k = tail(liminfo);
        let k4 = (if (dir == 1) { (k - 4) } else { (k + 4) });
        let m1 = xa_emit(mod_, cmp_ri(r_i, (k4 * 8)));
        xa_emit(m1, jcc((if (dir == 1) { "g" } else { "l" }), l1body))
    } else {
        let lloc = nth(1, tail(liminfo));
        if limreg.is_none() {
            let r_n = nth(1, lloc);
            xa_emit(
                mod_,
                mov_rr(0, (if (dir == 1) { r_n } else { r_i })),
                sub_rr(0, (if (dir == 1) { r_i } else { r_n })),
                jcc("o", l4body),
                cmp_ri(0, 32),
                jcc("l", l1body)
            )
        } else {
            xa_emit(
                (if (head(lloc) == 0) { xa_emit(mod_, mov_rr(limreg, nth(1, lloc))) } else { mod_ }),
                xa_cmod_emit(vec![(if (dir == 1) { 12 } else { 11 }), limreg, 32]),
                jcc("o", l1body),
                cmp_rr(r_i, limreg),
                jcc((if (dir == 1) { "g" } else { "l" }), l1body)
            )
        }
    }
}

/// Emit the 4x-unrolled loop backedge comparison and jump back to the 16-byte-aligned 4x body.
pub fn xa_cg_tight_4back(r_i: Val, liminfo: Val, limreg: Val, dir: Val, l4body: Val, mod_: Val) -> Val {
    if al_eq(head(liminfo), sym("imm")) {
        let k = tail(liminfo);
        let k4 = (if (dir == 1) { (k - 4) } else { (k + 4) });
        let m1 = xa_emit(mod_, cmp_ri(r_i, (k4 * 8)));
        xa_emit(m1, jcc((if (dir == 1) { "le" } else { "ge" }), l4body))
    } else if limreg.is_none() {
        let r_n = nth(1, nth(1, tail(liminfo)));
        xa_emit(
            mod_,
            mov_rr(0, (if (dir == 1) { r_n } else { r_i })),
            sub_rr(0, (if (dir == 1) { r_i } else { r_n })),
            jcc("o", l4body),
            cmp_ri(0, 32),
            jcc("ge", l4body)
        )
    } else {
        let m1 = xa_emit(mod_, cmp_rr(r_i, limreg));
        xa_emit(m1, jcc((if (dir == 1) { "le" } else { "ge" }), l4body))
    }
}

/// Emit the complete inverted 4x-unrolled main loop, 1x epilogue tail loop, and tail-compiled exit expression.
pub fn xa_cg_tight_emit_loop(iname: Val, iloc: Val, dir: Val, liminfo: Val, exit_expr: Val, k3s: Val, other_gprs: Val, other_chg: Val, ctx: Val, mod_: Val) -> Val {
    let limreg = if al_eq(head(liminfo), sym("param")) {
        xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(ctx))
    } else {
        None
    };
    if (al_eq(head(liminfo), sym("param")) && (head(nth(1, tail(liminfo))) == 1) && limreg.is_none()) {
        None
    } else {
        let ctx_loop = if limreg.is_none() {
            ctx
        } else {
            xa_ctx_reserve_reg(xa_ctx_with_freeregs(ctx, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(ctx), limreg, None)), limreg)
        };
        let r_i = nth(1, iloc);
        let lp1 = xa_cmod_label(".Luex", mod_);
        let lexit = head(lp1);
        let lp2 = xa_cmod_label(".Lu4", tail(lp1));
        let l4body = head(lp2);
        let lp3 = xa_cmod_label(".Lu1", tail(lp2));
        let l1body = head(lp3);
        let m1 = xa_cg_tight_entry_guard(r_i, liminfo, limreg, dir, lexit, tail(lp3));
        let m2 = xa_cg_tight_preheader(r_i, liminfo, limreg, dir, l4body, l1body, m1);
        let m3 = xa_emit(m2, align16());
        let m4 = xa_emit(m3, label(l4body));
        let use_i = xa_o2_unroll_other_use_i_p(other_chg, iname);
        let r4 = xa_cg_tight_4steps(use_i, r_i, dir, k3s, other_gprs, ctx_loop, m4);
        let m5 = xa_cg_tight_4back(r_i, liminfo, limreg, dir, l4body, tail(r4));
        let m6 = xa_cg_tight_cmp_jcc(r_i, liminfo, None, (if (dir == 1) { "ge" } else { "le" }), lexit, m5);
        let m7 = xa_emit(m6, label(l1body));
        let r1 = xa_cg_tight_repeat_step(1, true, r_i, (if (dir == 1) { 11 } else { 12 }), k3s, other_gprs, head(r4), m7);
        let m8 = xa_cg_tight_cmp_jcc(r_i, liminfo, None, (if (dir == 1) { "l" } else { "g" }), l1body, tail(r1));
        let m9 = xa_emit(m8, label(lexit));
        let mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), xa_fnctx_xfcmaxslot(head(r1)));
        let ctx_ex = xa_fnctx_upd(ctx, _maxslot, mx);
        xa_cg_expr(exit_expr, true, ctx_ex, m9)
    }
}

/// Analyze a tail `(if tst thn els)` form to extract counted-loop induction variable, direction, bound, exit, and self-call args.
pub fn xa_o2_unroll_analyze(tst: Val, thn: Val, els: Val, ctx: Val, mod_: Val) -> Val {
    if (pairp(tst).is_none() || symbolp(head(tst)).is_none()) {
        None
    } else {
        let op = head(tst).to_string();
        let targs = tail(tst);
        if ((!(xa_list_len(targs) == 2)) || (xa_unshadowed_builtin_p(op, ctx, mod_)).is_none()) {
            None
        } else {
            let fname = xa_fnctx_xfcfn(ctx);
            let arity = xa_list_len(xa_fnctx_xfcparams(ctx));
            let s_els = xa_o2_unroll_match_self(els, fname, arity, ctx);
            let s_thn = (if s_els.is_none() { xa_o2_unroll_match_self(thn, fname, arity, ctx) } else { None });
            let wanttrue = s_els.is_none();
            let selfargs = (if al_truthy(wanttrue) { s_thn } else { s_els });
            let exit_expr = (if al_truthy(wanttrue) { els } else { thn });
            if (selfargs.is_none() || al_truthy(xa_expr_uses_var_p(exit_expr, fname))) {
                None
            } else {
                let o1 = xa_o2_unroll_try_orient(op, wanttrue, head(targs), nth(1, targs), selfargs, ctx, mod_);
                let res = if o1.is_none() {
                    {
                        let fop = xa_o2_unroll_flip_op(op);
                        if fop.is_none() {
                            None
                        } else {
                            xa_o2_unroll_try_orient(fop, wanttrue, nth(1, targs), head(targs), selfargs, ctx, mod_)
                        }
                    }
                } else {
                    o1
                };
                if res.is_none() {
                    None
                } else {
                    vec![nth(0, res), nth(1, res), nth(2, res), nth(3, res), exit_expr, selfargs]
                }
            }
        }
    }
}

/// Push expressions with current nested-let count onto the tight-loop register-pressure estimator stack.
pub fn xa_o2_tight_push_list(es: Val, cur: Val, stk: Val) -> Val {
    if es.is_none() {
        stk
    } else {
        xa_o2_tight_push_list(tail(es), cur, cons(cons(head(es), cur), stk))
    }
}

/// Push `let` binding RHSs onto the tight-loop let-depth estimator stack while incrementing the binding count.
pub fn xa_o2_tight_push_bnds(bnds: Val, cur: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(cur, stk)
    } else {
        let b = head(bnds);
        let s1 = (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), cur), stk) } else { stk });
        xa_o2_tight_push_bnds(tail(bnds), (cur + 1), s1)
    }
}

/// Push `cond` clause expressions onto the tight-loop let-depth estimator stack.
pub fn xa_o2_tight_push_cond(cls: Val, cur: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_tight_push_cond(tail(cls), cur, xa_o2_tight_push_list(cl, cur, stk))
        } else {
            xa_o2_tight_push_cond(tail(cls), cur, stk)
        }
    }
}

/// Push `case` clause bodies onto the tight-loop let-depth estimator stack.
pub fn xa_o2_tight_push_case(cls: Val, cur: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_tight_push_case(tail(cls), cur, xa_o2_tight_push_list(tail(cl), cur, stk))
        } else {
            xa_o2_tight_push_case(tail(cls), cur, stk)
        }
    }
}

/// Compute the maximum simultaneous `let`/`let*`/`mv-let` binding depth across tight-loop expressions.
pub fn xa_o2_tight_max_lets_loop(stk: Val, mx: Val) -> Val {
    if stk.is_none() {
        mx
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let cur = tail(top);
        let nmx = xa_max2(mx, cur);
        if pairp(expr).is_none() {
            xa_o2_tight_max_lets_loop(rem, nmx)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(expr, cur, rem), nmx)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "lambda")) {
                    xa_o2_tight_max_lets_loop(rem, nmx)
                } else if ((hn == "let") || (hn == "let*")) {
                    if (pairp(args) && pairp(tail(args))) {
                        let pr = xa_o2_tight_push_bnds(head(args), cur, rem);
                        let ncur = head(pr);
                        xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(tail(args), ncur, tail(pr)), xa_max2(nmx, ncur))
                    } else {
                        xa_o2_tight_max_lets_loop(rem, nmx)
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                        let ncur = (cur + xa_list_len(head(args)));
                        let s1 = cons(cons(nth(1, args), cur), rem);
                        xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(tail(tail(args)), ncur, s1), xa_max2(nmx, ncur))
                    } else {
                        xa_o2_tight_max_lets_loop(rem, nmx)
                    }
                } else if (hn == "cond") {
                    xa_o2_tight_max_lets_loop(xa_o2_tight_push_cond(args, cur, rem), nmx)
                } else if (hn == "case") {
                    if pairp(args) {
                        xa_o2_tight_max_lets_loop(cons(cons(head(args), cur), xa_o2_tight_push_case(tail(args), cur, rem)), nmx)
                    } else {
                        xa_o2_tight_max_lets_loop(rem, nmx)
                    }
                } else {
                    xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(args, cur, rem), nmx)
                }
            }
        }
    }
}

/// Estimate peak local-binding register demand to ensure leaf tight loops never exhaust callee-saved registers.
pub fn xa_o2_tight_max_lets(exprs: Val) -> Val {
    xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(exprs, 0, None), 0)
}

/// Verify XMM unboxability, call-freedom, and leaf register headroom before emitting a 4x-unrolled tight loop.
pub fn xa_cg_tight_tco_emit_if_ok(iname: Val, iloc: Val, dir: Val, liminfo: Val, exit_expr: Val, other_chg: Val, ctx: Val, mod_: Val) -> Val {
    let sp = xa_self_split_k3(other_chg, None, None);
    let k3s = head(sp);
    let other_gprs = tail(sp);
    if ((xa_list_len(k3s) > 4) || (xa_self_k3_all_unboxable_p(k3s, 0, ctx, mod_)).is_none()) {
        None
    } else if ((!k3s.is_none()) &&
        (!other_gprs.is_none()) &&
        (xa_o2_callfree_exprs_p(xa_self_extract_args(other_gprs, None), ctx, mod_)).is_none()) {
        None
    } else if (al_truthy(xa_fnctx_xfcleaf(ctx)) &&
        al_truthy({
            let need_lim = if (al_eq(head(liminfo), sym("param")) &&
                    xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(ctx)).is_none().is_none()) {
                1
            } else {
                0
            };
            let max_lets = xa_o2_tight_max_lets(cons(exit_expr, xa_self_extract_args(other_gprs, None)));
            (xa_list_len(xa_fnctx_xfcfreeregs(ctx)) < (need_lim + max_lets))
        })) {
        None
    } else {
        xa_cg_tight_emit_loop(iname, iloc, dir, liminfo, exit_expr, k3s, other_gprs, other_chg, ctx, mod_)
    }
}

/// Attempt to recognize and compile a counted self-TCO `(if ...)` function body as a 4x-unrolled inverted loop.
pub fn xa_cg_tight_tco_try(e0: Val, ctx: Val, mod_: Val) -> Val {
    let args = tail(e0);
    let info = xa_o2_unroll_analyze(head(args), nth(1, args), nth(2, args), ctx, mod_);
    if info.is_none() {
        None
    } else {
        let iname = nth(0, info);
        let iloc = nth(1, info);
        let dir = nth(2, info);
        let liminfo = nth(3, info);
        let exit_expr = nth(4, info);
        let selfargs = nth(5, info);
        let chg = xa_self_collect_changed(selfargs, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None);
        if (chg.is_none() || xa_o2_unroll_all_regs_p(chg).is_none()) {
            None
        } else {
            let ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(ctx), mod_);
            let guards = if ptypes.is_none() {
                None
            } else {
                xa_self_collect_guards(selfargs, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ptypes, ctx, mod_, None)
            };
            if guards.is_none().is_none() {
                None
            } else {
                let other_chg = xa_o2_unroll_other_chg(chg, iname, None);
                if (xa_o2_unroll_all_safe_p(other_chg, ctx, mod_)).is_none() {
                    None
                } else {
                    xa_cg_tight_tco_emit_if_ok(iname, iloc, dir, liminfo, exit_expr, other_chg, ctx, mod_)
                }
            }
        }
    }
}

/// Entry gate for `-O2` tight self-TCO loop inversion + 4x unrolling, falling back to normal `xa-cg-seq` if ineligible.
pub fn xa_cg_tight_tco_seq(forms: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if ((intail == true) &&
        al_truthy(xa_cmod_o2_p(mod_)) &&
        xa_cmod_xcmprof(mod_).is_none() &&
        xa_cmod_sandbox_p(mod_).is_none() &&
        (xa_fnctx_xfcinlinedepth(ctx) == 0) &&
        (xa_fnctx_xfcfn(ctx).len() > 0) &&
        (xa_fnctx_xfcbodylbl(ctx).len() > 0) &&
        xa_fnctx_xfcboxed(ctx).is_none() &&
        xa_fnctx_xfccapt(ctx).is_none() &&
        xa_fnctx_xfcmut(ctx).is_none()) {
        if (pairp(forms) && tail(forms).is_none()) {
            let e0 = head(forms);
            if (pairp(e0) &&
                symbolp(head(e0)) &&
                (head(e0).to_string() == "if") &&
                (xa_list_len(tail(e0)) == 3)) {
                let res = xa_cg_tight_tco_try(e0, ctx, mod_);
                if res.is_none() {
                    xa_cg_seq(forms, intail, ctx, mod_)
                } else {
                    res
                }
            } else {
                xa_cg_seq(forms, intail, ctx, mod_)
            }
        } else {
            xa_cg_seq(forms, intail, ctx, mod_)
        }
    } else {
        xa_cg_seq(forms, intail, ctx, mod_)
    }
}

/// Load a GPR value from an `rsp`-relative slot inside a frameless `$f64` ABI function.
pub fn xa_f64abi_emit_load_slot(sl: Val, reg: Val, mod_: Val) -> Val {
    xa_emit(mod_, mov_rm(reg, 4, (sl * 8)))
}

/// Store a GPR value into an `rsp`-relative slot inside a frameless `$f64` ABI function.
pub fn xa_f64abi_emit_store_slot(sl: Val, reg: Val, mod_: Val) -> Val {
    xa_emit(mod_, mov_mr(4, (sl * 8), reg))
}

/// Load an unboxed `f64` from an `rsp`-relative slot into an XMM register in `$f64` ABI codegen.
pub fn xa_f64abi_emit_load_xmm(sl: Val, xreg: Val, mod_: Val) -> Val {
    xa_emit(mod_, movsd_xm(xreg, 4, (sl * 8)))
}

/// Store an unboxed `f64` from an XMM register into an `rsp`-relative slot in `$f64` ABI codegen.
pub fn xa_f64abi_emit_store_xmm(sl: Val, xreg: Val, mod_: Val) -> Val {
    xa_emit(mod_, movsd_mx(4, (sl * 8), xreg))
}

/// Read the shared epilogue return label stored in the `$f64` ABI context's `capt` slot.
pub fn xa_f64abi_ctx_retlbl(ctx: Val) -> Val {
    head(xa_fnctx_xfccapt(ctx))
}

/// Read the list of deferred `$f64` tail-call trampolines accumulated in the `$f64` ABI context.
pub fn xa_f64abi_ctx_thunks(ctx: Val) -> Val {
    tail(xa_fnctx_xfccapt(ctx))
}

/// Register a deferred `(thunk-label . target-label)` tail-call trampoline for a frameless `$f64` ABI function.
pub fn xa_f64abi_ctx_add_thunk(ctx: Val, tlbl: Val, dest: Val) -> Val {
    let c = xa_fnctx_xfccapt(ctx);
    let nc = cons(head(c), cons(cons(tlbl, dest), tail(c)));
    xa_fnctx_upd(ctx, _capt, nc)
}

/// Merge max-slot watermark and accumulated tail-call thunks back into an outer `$f64` ABI context.
pub fn xa_f64abi_ctx_merge(dstctx: Val, srcctx: Val) -> Val {
    let mx = xa_max2(xa_fnctx_xfcmaxslot(dstctx), xa_fnctx_xfcmaxslot(srcctx));
    xa_fnctx_upd(dstctx, _maxslot, mx, _capt, xa_fnctx_xfccapt(srcctx))
}

/// Propagate the high-water max-slot count into the updated sequential `$f64` ABI context.
pub fn xa_f64abi_ctx_merge_open(dstctx: Val, srcctx: Val) -> Val {
    let mx = xa_max2(xa_fnctx_xfcmaxslot(dstctx), xa_fnctx_xfcmaxslot(srcctx));
    xa_fnctx_upd(srcctx, _maxslot, mx)
}

/// Emit a jump to the shared `$f64` ABI epilogue label when finishing a tail-position expression.
pub fn xa_f64abi_finish_ret(intail: Val, ctx: Val, mod_: Val) -> Val {
    if (intail == true) {
        xa_emit(mod_, jmp(xa_f64abi_ctx_retlbl(ctx)))
    } else {
        mod_
    }
}

/// Check whether an expression is a non-`f64` atom loadable directly into a GPR inside `$f64` ABI codegen.
pub fn xa_f64abi_atom_ok_p(expr: Val, ctx: Val) -> Val {
    if symbolp(expr) {
        (!(xa_lex_lookup(expr.to_string(), xa_fnctx_xfcfix(ctx)) == "f64"))
    } else {
        xa_atom_p(expr)
    }
}

/// Evaluate a binary GPR argument pair into `rdi`/`rsi` using `rsp`-relative spills inside `$f64` ABI functions.
pub fn xa_f64abi_pair_args(e1: Val, e2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_f64abi_atom_ok_p(e2, ctx)) {
        if al_truthy(xa_atom_p(e1)) {
            let m1 = xa_emit_atom_into(e1, 7, ctx, mod_);
            cons(ctx, xa_emit_atom_into(e2, 6, ctx, m1))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64abi_emit_gpr(e1, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), mov_rr(7, 0));
            cons(ctx1, xa_emit_atom_into(e2, 6, ctx1, m1))
        }
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slot(ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_f64abi_emit_gpr(e1, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(4, (s0 * 8), 0));
        let r2 = xa_cg_f64abi_emit_gpr(e2, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(saved, r2);
        cons(ctx3, xa_emit(xa_emit(tail(r2), mov_rr(6, 0)), mov_rm(7, 4, (s0 * 8))))
    }
}

/// Emit a 1-argument GPR runtime call inside a `$f64` ABI function.
pub fn xa_f64abi_fixed1(flbl: Val, a0: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_atom_p(a0)) {
        let m1 = xa_emit_atom_into(a0, 7, ctx, mod_);
        cons(ctx, xa_emit(m1, call(flbl)))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(a0, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        cons(ctx1, xa_emit(m1, call(flbl)))
    }
}

/// Emit a 2-argument GPR runtime call inside a `$f64` ABI function.
pub fn xa_f64abi_fixed2(flbl: Val, a0: Val, a1: Val, ctx: Val, mod_: Val) -> Val {
    let pr = xa_f64abi_pair_args(a0, a1, ctx, mod_);
    cons(head(pr), xa_emit(tail(pr), call(flbl)))
}

/// Emit a 3-argument GPR runtime call (`rdi`/`rsi`/`rdx`) using `rsp`-relative spills inside a `$f64` ABI function.
pub fn xa_f64abi_fixed3(flbl: Val, a0: Val, a1: Val, a2: Val, ctx: Val, mod_: Val) -> Val {
    if al_truthy(xa_f64abi_atom_ok_p(a2, ctx)) {
        let pr = xa_f64abi_pair_args(a0, a1, ctx, mod_);
        let m1 = xa_emit_atom_into(a2, 2, head(pr), tail(pr));
        cons(head(pr), xa_emit(m1, call(flbl)))
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let sp = xa_ctx_alloc_slots(2, ctx);
        let s0 = head(sp);
        let ctx1 = tail(sp);
        let r1 = xa_cg_f64abi_emit_gpr(a0, ctx1, mod_);
        let ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r1);
        let m1 = xa_emit(tail(r1), mov_mr(4, (s0 * 8), 0));
        let r2 = xa_cg_f64abi_emit_gpr(a1, ctx2, m1);
        let ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(ctx1), r2);
        let m2 = xa_emit(tail(r2), mov_mr(4, ((s0 + 1) * 8), 0));
        let r3 = xa_cg_f64abi_emit_gpr(a2, ctx3, m2);
        let ctx4 = xa_ctx_restore_car(saved, r3);
        cons(
            ctx4,
            xa_emit(
                xa_emit(tail(r3), mov_rr(2, 0)),
                mov_rm(7, 4, (s0 * 8)),
                mov_rm(6, 4, ((s0 + 1) * 8)),
                call(flbl)
            )
        )
    }
}

/// Check whether every argument expression produces an unboxed `f64` under `$f64` ABI type rules.
pub fn xa_f64abi_all_f64_p(args: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xa_f64abi_rt_is_f64_p(head(args), ctx, mod_)) {
        xa_f64abi_all_f64_p(tail(args), ctx, mod_)
    } else {
        None
    }
}

/// Extend a `$f64` ABI context's type map with `let` or `let*` bindings to classify whether the body produces an `f64`.
pub fn xa_f64abi_rt_let_extend(isstar: Val, bnds: Val, origctx: Val, ctx: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        ctx
    } else {
        let b = head(bnds);
        let vn = head(b).to_string();
        let rhs = nth(1, b);
        let evalctx = (if al_truthy(isstar) { ctx } else { origctx });
        let isf = xa_f64abi_rt_is_f64_p(rhs, evalctx, mod_);
        let vt = (if al_truthy(isf) { "f64" } else { xa_expr_type(rhs, evalctx, mod_) });
        let nctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, cons(cons(vn, vec![4, 0, 0]), xa_fnctx_xfcenv(ctx))), cons(cons(vn, vt), xa_fnctx_xfcfix(ctx)));
        xa_f64abi_rt_let_extend(isstar, tail(bnds), origctx, nctx, mod_)
    }
}

/// Verify every `cond` clause body produces an unboxed `f64` under `$f64` ABI codegen.
pub fn xa_f64abi_rt_cond_f64_p(cls: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if (pairp(tail(cl)) && al_truthy(xa_f64abi_rt_is_f64_p(xa_type_last_expr(tail(cl)), ctx, mod_))) {
            xa_f64abi_rt_cond_f64_p(tail(cls), ctx, mod_)
        } else {
            None
        }
    }
}

/// Determine whether an expression evaluates directly to an unboxed `f64` inside a `$f64` ABI function.
pub fn xa_f64abi_rt_is_f64_p(expr: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(expr) {
        (xa_lex_lookup(expr.to_string(), xa_fnctx_xfcfix(ctx)) == "f64")
    } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let argc = xa_list_len(args);
        if (!(xa_lex_lookup(hn, xa_fnctx_xfcenv(ctx))).is_none()) {
            None
        } else if (hn == "progn") {
            (if pairp(args) { xa_f64abi_rt_is_f64_p(xa_type_last_expr(args), ctx, mod_) } else { None })
        } else if ((hn == "let") || (hn == "let*")) {
            if pairp(args) {
                if pairp(tail(args)) {
                    {
                        let ectx = xa_f64abi_rt_let_extend((hn == "let*"), head(args), ctx, ctx, mod_);
                        xa_f64abi_rt_is_f64_p(xa_type_last_expr(tail(args)), ectx, mod_)
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (hn == "cond") {
            (if pairp(args) { xa_f64abi_rt_cond_f64_p(args, ctx, mod_) } else { None })
        } else if ((hn == "if") && (argc == 3)) {
            xa_f64abi_all_f64_p(tail(args), ctx, mod_)
        } else {
            if al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod_))) {
                al_or(xa_o2_fn_f64abi_p(hn, mod_), || pairp(xa_f64_struct_acc_idx(hn, args, ctx, mod_)))
            } else {
                if ((argc == 1) && ((hn == "f64") || (hn == "f64sqrt"))) {
                    true
                } else {
                    if ((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*") || (hn == "f64/"))) {
                        true
                    } else {
                        if ((argc == 2) && ((hn == "__xa_raw_f64_ref") || (hn == "f64-vec-ref"))) {
                            true
                        } else {
                            if ((argc == 2) && (hn == "at") && (xa_expr_type(head(args), ctx, mod_) == "f64-vec")) {
                                true
                            } else {
                                if (argc >= 2) {
                                    if ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/")) {
                                        xa_f64abi_all_f64_p(args, ctx, mod_)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Check whether evaluating an `f64` RHS subexpression may issue a call that clobbers caller-saved XMM registers.
pub fn xa_f64abi_has_call_loop(stk: Val, ctx: Val, mod_: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (symbolp(e) || numberp(e)) {
            xa_f64abi_has_call_loop(rem, ctx, mod_)
        } else if (pairp(e).is_none() || symbolp(head(e)).is_none()) {
            true
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_f64abi_has_call_loop(rem, ctx, mod_)
            } else if (al_truthy(xa_unshadowed_builtin_p(hn, ctx, mod_)) &&
                ((hn == "f64+") ||
                    (hn == "f64-") ||
                    (hn == "f64*") ||
                    (hn == "f64/") ||
                    (hn == "f64sqrt") ||
                    (hn == "+") ||
                    (hn == "-") ||
                    (hn == "*") ||
                    (hn == "/"))) {
                xa_f64abi_has_call_loop(xa_append_fast(args, rem), ctx, mod_)
            } else {
                true
            }
        }
    }
}

/// Allocate `cnt` `rsp`-relative spill slots and return their slot indices paired with the updated context.
pub fn xa_cg_f64abi_alloc_locs(cnt: Val, ctx: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        cons(reverse(acc), ctx)
    } else {
        let sp = xa_ctx_alloc_slot(ctx);
        xa_cg_f64abi_alloc_locs((cnt - 1), tail(sp), cons(head(sp), acc))
    }
}

/// Evaluate mixed `f64` and GPR arguments for a nested `$f64` ABI call into their allocated `rsp`-relative staging slots.
pub fn xa_cg_f64abi_in_eval_args(ptypes: Val, args: Val, flocs: Val, glocs: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let pt = head(ptypes);
        let arg = head(args);
        let saved = xa_fnctx_xfcslot(ctx);
        if (pt == "f64") {
            let rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_xmm(head(flocs), 0, tail(rr));
            xa_cg_f64abi_in_eval_args(tail(ptypes), tail(args), tail(flocs), glocs, ctx1, m1)
        } else {
            let rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_slot(head(glocs), 0, tail(rr));
            xa_cg_f64abi_in_eval_args(tail(ptypes), tail(args), flocs, tail(glocs), ctx1, m1)
        }
    }
}

/// Load staged unboxed `f64` call arguments from `rsp`-relative slots into `xmm0..k-1`.
pub fn xa_cg_f64abi_load_xmm_list(flocs: Val, idx: Val, mod_: Val) -> Val {
    if flocs.is_none() {
        mod_
    } else {
        xa_cg_f64abi_load_xmm_list(tail(flocs), (idx + 1), xa_f64abi_emit_load_xmm(head(flocs), idx, mod_))
    }
}

/// Load staged GPR call arguments from `rsp`-relative slots into System V argument registers.
pub fn xa_cg_f64abi_load_gpr_list(glocs: Val, idx: Val, mod_: Val) -> Val {
    if glocs.is_none() {
        mod_
    } else {
        xa_cg_f64abi_load_gpr_list(tail(glocs), (idx + 1), xa_f64abi_emit_load_slot(head(glocs), xa_arg_reg(idx), mod_))
    }
}

/// Save live caller XMM registers `xmm0..k-1` into `rsp`-relative spill slots before a nested call.
pub fn xa_cg_f64abi_save_xmms(idx: Val, slocs: Val, mod_: Val) -> Val {
    if slocs.is_none() {
        mod_
    } else {
        xa_cg_f64abi_save_xmms((idx + 1), tail(slocs), xa_f64abi_emit_store_xmm(head(slocs), idx, mod_))
    }
}

/// Restore caller XMM registers `xmm0..k-1` from `rsp`-relative spill slots after a nested call.
pub fn xa_cg_f64abi_rest_xmms(idx: Val, slocs: Val, mod_: Val) -> Val {
    if slocs.is_none() {
        mod_
    } else {
        xa_cg_f64abi_rest_xmms((idx + 1), tail(slocs), xa_f64abi_emit_load_xmm(head(slocs), idx, mod_))
    }
}

/// Emit a call (or deferred epilogue tail-jump thunk) to another function's `$f64` unboxed-ABI entry point.
pub fn xa_cg_f64abi_call_other(hname: Val, args: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let frec = xa_sb_get_val(hname, xa_cmod_xcmfuns(mod_));
    let flbl = xa_fn_lbl_of(head(frec), hname, mod_);
    let ptypes = xa_typ_fn_params(hname, mod_);
    let cts = xa_f64abi_count_parts(ptypes, 0, 0);
    let ngpr = head(cts);
    let nf64 = tail(cts);
    let savecnt = (if (intail == true) { 0 } else { dstxmm });
    let saved = xa_fnctx_xfcslot(ctx);
    let sa = xa_cg_f64abi_alloc_locs(savecnt, ctx, None);
    let fa = xa_cg_f64abi_alloc_locs(nf64, tail(sa), None);
    let ga = xa_cg_f64abi_alloc_locs(ngpr, tail(fa), None);
    let slocs = head(sa);
    let flocs = head(fa);
    let glocs = head(ga);
    let ctx0 = tail(ga);
    let m0 = xa_cg_f64abi_save_xmms(0, slocs, mod_);
    let ev = xa_cg_f64abi_in_eval_args(ptypes, args, flocs, glocs, ctx0, m0);
    let ctx1 = xa_ctx_restore_car(saved, ev);
    let m1 = xa_cg_f64abi_load_xmm_list(flocs, 0, tail(ev));
    let m2 = xa_cg_f64abi_load_gpr_list(glocs, 0, m1);
    let dest = concat(flbl, "$f64");
    if (intail == true) {
        let lp = xa_cmod_label(".Ltc", m2);
        let tlbl = head(lp);
        let m3 = xa_emit(tail(lp), jmp(tlbl));
        cons(xa_f64abi_ctx_add_thunk(ctx1, tlbl, dest), m3)
    } else {
        let m3 = xa_emit(m2, call(dest));
        let __th_1 = (if (dstxmm > 0) { xa_emit(m3, movsd_xx(dstxmm, 0)) } else { m3 });
        let __th_2 = xa_cg_f64abi_rest_xmms(0, slocs, __th_1);
        cons(ctx1, __th_2)
    }
}

/// Evaluate multiple changed self-TCO arguments into temporary `rsp`-relative slots inside a `$f64` ABI function.
pub fn xa_cg_f64abi_self_eval_chg(chg: Val, tmplocs: Val, ctx: Val, mod_: Val) -> Val {
    if chg.is_none() {
        cons(ctx, mod_)
    } else {
        let it = head(chg);
        let arg = nth(0, it);
        let pname = nth(1, it);
        let tsl = head(tmplocs);
        let saved = xa_fnctx_xfcslot(ctx);
        if (xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)) == "f64") {
            let rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_xmm(tsl, 0, tail(rr));
            xa_cg_f64abi_self_eval_chg(tail(chg), tail(tmplocs), ctx1, m1)
        } else {
            let rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_slot(tsl, 0, tail(rr));
            xa_cg_f64abi_self_eval_chg(tail(chg), tail(tmplocs), ctx1, m1)
        }
    }
}

/// Copy evaluated self-TCO temporaries into parameter `rsp`-relative slots inside a `$f64` ABI function.
pub fn xa_cg_f64abi_self_copy_chg(chg: Val, tmplocs: Val, ctx: Val, mod_: Val) -> Val {
    if chg.is_none() {
        mod_
    } else {
        let it = head(chg);
        let pname = nth(1, it);
        let loc = nth(2, it);
        let tsl = head(tmplocs);
        let psl = nth(1, loc);
        let m1 = if (xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)) == "f64") {
            xa_f64abi_emit_store_xmm(psl, 0, xa_f64abi_emit_load_xmm(tsl, 0, mod_))
        } else {
            xa_f64abi_emit_store_slot(psl, 0, xa_f64abi_emit_load_slot(tsl, 0, mod_))
        };
        xa_cg_f64abi_self_copy_chg(tail(chg), tail(tmplocs), ctx, m1)
    }
}

/// Compile a self-recursive tail call inside a `$f64` ABI function by updating changed `rsp` slots and jumping to the body label.
pub fn xa_cg_f64abi_self_tco(args: Val, ctx: Val, mod_: Val) -> Val {
    let chg = xa_self_collect_changed(args, xa_fnctx_xfcparams(ctx), xa_fnctx_xfcparlocs(ctx), ctx, None);
    if chg.is_none() {
        cons(ctx, xa_emit(mod_, jmp(xa_fnctx_xfcbodylbl(ctx))))
    } else if tail(chg).is_none() {
        let it = head(chg);
        let arg = nth(0, it);
        let pname = nth(1, it);
        let psl = nth(1, nth(2, it));
        let saved = xa_fnctx_xfcslot(ctx);
        if (xa_lex_lookup(pname, xa_fnctx_xfcfix(ctx)) == "f64") {
            let rr = xa_cg_f64abi_emit_f64(arg, 0, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_xmm(psl, 0, tail(rr));
            cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))
        } else {
            let rr = xa_cg_f64abi_emit_gpr(arg, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, rr);
            let m1 = xa_f64abi_emit_store_slot(psl, 0, tail(rr));
            cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))
        }
    } else {
        let nchg = xa_list_len(chg);
        let saved = xa_fnctx_xfcslot(ctx);
        let ta = xa_cg_f64abi_alloc_locs(nchg, ctx, None);
        let tmplocs = head(ta);
        let ev = xa_cg_f64abi_self_eval_chg(chg, tmplocs, tail(ta), mod_);
        let ctx1 = xa_ctx_restore_car(saved, ev);
        let m1 = xa_cg_f64abi_self_copy_chg(chg, tmplocs, ctx1, tail(ev));
        cons(ctx1, xa_emit(m1, jmp(xa_fnctx_xfcbodylbl(ctx1))))
    }
}

/// Evaluate parallel `let` RHSs into `rsp`-relative slots (unboxed `f64` or tagged GPR) inside a `$f64` ABI function.
pub fn xa_cg_f64abi_bind_let_eval(bnds: Val, outerctx: Val, ctx: Val, mod_: Val, acc: Val) -> Val {
    if bnds.is_none() {
        vec![reverse(acc), ctx, mod_]
    } else {
        let b = head(bnds);
        let vn = head(b).to_string();
        let rhs = nth(1, b);
        let sp = xa_ctx_alloc_slot(ctx);
        let sl = head(sp);
        let ctx1 = tail(sp);
        let evctx = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), outerctx), xa_fnctx_xfcenv(outerctx)), xa_fnctx_xfcfix(outerctx));
        let evctx2 = xa_fnctx_upd(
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
        );
        if al_truthy(xa_f64abi_rt_is_f64_p(rhs, outerctx, mod_)) {
            let rr = xa_cg_f64abi_emit_f64(rhs, 0, None, evctx2, mod_);
            let ctx2 = xa_f64abi_ctx_merge(ctx1, head(rr));
            let m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(rr));
            xa_cg_f64abi_bind_let_eval(tail(bnds), outerctx, ctx2, m1, cons(vec![vn, vec![4, sl, 0], "f64", rhs], acc))
        } else {
            let rr = xa_cg_f64abi_emit_gpr(rhs, evctx2, mod_);
            let ctx2 = xa_f64abi_ctx_merge(ctx1, head(rr));
            let m1 = xa_f64abi_emit_store_slot(sl, 0, tail(rr));
            let ty = xa_expr_type(rhs, outerctx, mod_);
            xa_cg_f64abi_bind_let_eval(tail(bnds), outerctx, ctx2, m1, cons(vec![vn, vec![4, sl, 0], ty, rhs], acc))
        }
    }
}

/// Install parallel `let` bindings and derived BCE facts into a `$f64` ABI body context.
pub fn xa_cg_f64abi_bind_let_apply_loop(pairs: Val, allpairs: Val, origctx: Val, origfix: Val, ctx: Val, mod_: Val) -> Val {
    if pairs.is_none() {
        ctx
    } else {
        let p = head(pairs);
        let vn = nth(0, p);
        let loc = nth(1, p);
        let ty = nth(2, p);
        let rhs = nth(3, p);
        let nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx));
        let nfix0 = cons(cons(vn, ty), xa_fnctx_xfcfix(ctx));
        let nfix = if al_truthy(xa_bce_name_in_pairs_p(vn, tail(pairs))) {
            nfix0
        } else {
            {
                let rhsctx = xa_ctx_with_fix(origctx, origfix);
                let urhs = (if al_truthy(xa_uq_wrap_p(rhs)) { nth(1, tail(rhs)) } else { rhs });
                let lv = xa_bce_len_arg(urhs, rhsctx, mod_);
                let shadp = (if lv.is_none() { None } else { xa_bce_name_in_pairs_p(lv, allpairs) });
                xa_bce_add_bnd_chk(vn, loc, rhs, rhsctx, nenv, nfix0, shadp, mod_)
            }
        };
        let nctx = xa_ctx_with_fix(xa_ctx_with_env(ctx, nenv), nfix);
        xa_cg_f64abi_bind_let_apply_loop(tail(pairs), allpairs, origctx, origfix, nctx, mod_)
    }
}

/// Entry point binding evaluated parallel `let` slots into a `$f64` ABI body context.
pub fn xa_cg_f64abi_bind_let_apply(pairs: Val, origctx: Val, origfix: Val, ctx: Val, mod_: Val) -> Val {
    xa_cg_f64abi_bind_let_apply_loop(pairs, pairs, origctx, origfix, ctx, mod_)
}

/// Sequentially evaluate and bind `let*` slots (unboxed `f64` or tagged GPR with BCE facts) inside a `$f64` ABI function.
pub fn xa_cg_f64abi_bind_letstar(bnds: Val, ctx: Val, mod_: Val) -> Val {
    if bnds.is_none() {
        cons(ctx, mod_)
    } else {
        let b = head(bnds);
        let vn = head(b).to_string();
        let rhs = nth(1, b);
        let sp = xa_ctx_alloc_slot(ctx);
        let sl = head(sp);
        let ctx1 = tail(sp);
        let loc = vec![4, sl, 0];
        if al_truthy(xa_f64abi_rt_is_f64_p(rhs, ctx, mod_)) {
            let rr = xa_cg_f64abi_emit_f64(rhs, 0, None, ctx1, mod_);
            let ctx2 = xa_f64abi_ctx_merge_open(ctx1, head(rr));
            let m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(rr));
            let nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx2));
            let nfix = cons(cons(vn, "f64"), xa_fnctx_xfcfix(ctx2));
            let ctx3 = xa_ctx_with_fix(xa_ctx_with_env(ctx2, nenv), nfix);
            xa_cg_f64abi_bind_letstar(tail(bnds), ctx3, m1)
        } else {
            let rr = xa_cg_f64abi_emit_gpr(rhs, ctx1, mod_);
            let ctx2 = xa_f64abi_ctx_merge_open(ctx1, head(rr));
            let m1 = xa_f64abi_emit_store_slot(sl, 0, tail(rr));
            let ty = xa_expr_type(rhs, ctx, mod_);
            let nenv = cons(cons(vn, loc), xa_fnctx_xfcenv(ctx2));
            let nfix0 = cons(cons(vn, ty), xa_fnctx_xfcfix(ctx2));
            let nfix = xa_bce_add_bnd(vn, loc, rhs, ctx, nenv, nfix0, m1);
            let ctx3 = xa_ctx_with_fix(xa_ctx_with_env(ctx2, nenv), nfix);
            xa_cg_f64abi_bind_letstar(tail(bnds), ctx3, m1)
        }
    }
}

/// Compile an expression sequence whose final expression yields an unboxed `f64` in `dstxmm`.
pub fn xa_cg_f64abi_emit_f64_seq(forms: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if forms.is_none() {
        cons(ctx, mod_)
    } else if tail(forms).is_none() {
        xa_cg_f64abi_emit_f64(head(forms), dstxmm, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_f64abi_emit_f64_seq(tail(forms), dstxmm, intail, ctx1, tail(r1))
    }
}

/// Compile a `cond` returning an unboxed `f64` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_f64_cond(cls: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Lfc", mod_);
        let ldone = head(lp);
        let rr = xa_cg_f64abi_emit_f64_cond_loop(cls, ldone, dstxmm, intail, ctx, tail(lp));
        let ctxf = xa_ctx_with_fix(head(rr), savedfix);
        if (intail == true) {
            cons(ctxf, tail(rr))
        } else {
            cons(ctxf, xa_emit(tail(rr), label(ldone)))
        }
    }
}

/// Emit sequential branches for an unboxed `f64`-returning `cond` with flow-sensitive true/false narrowing.
pub fn xa_cg_f64abi_emit_f64_cond_loop(cls: Val, ldone: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let cl = head(cls);
    let tst = head(cl);
    let body = tail(cl);
    if ((tst == true) && (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx))).is_none()) {
        xa_cg_f64abi_emit_f64_seq(body, dstxmm, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let np = xa_cmod_label(".Lfn", mod_);
        let lnxt = head(np);
        let rtst = xa_cg_f64abi_branch(tst, None, lnxt, ctx, tail(np));
        let ctx1 = xa_ctx_restore_car(saved, rtst);
        let ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst));
        let rb = xa_cg_f64abi_emit_f64_seq(body, dstxmm, intail, ctx_thn, tail(rtst));
        let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1));
        let m1 = (if (intail == true) { tail(rb) } else { xa_emit(tail(rb), jmp(ldone)) });
        let m2 = xa_emit(m1, label(lnxt));
        let ctx_els = xa_narrow_ctx_for_false(tst, ctx2, m2);
        xa_cg_f64abi_emit_f64_cond_loop(tail(cls), ldone, dstxmm, intail, ctx_els, m2)
    }
}

/// Emit an unboxed `f64-vec-ref` directly into `dstxmm` inside a `$f64` ABI function with BCE bounds-check elision.
pub fn xa_cg_f64abi_vecref(v: Val, i: Val, dstxmm: Val, ctx: Val, mod_: Val) -> Val {
    let inb = xa_bce_inbounds_p(v, i, ctx, mod_);
    if (numberp(i) && (i >= 0) && (i <= 268435455)) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(v, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        cons(
            ctx1,
            xa_emit(
                if al_truthy(inb) {
                    tail(r1)
                } else {
                    xa_emit(xa_emit(tail(r1), mov_rm(1, 0, 3)), cmp_ri(1, i), jcc("be", "rt_prim_oob"))
                },
                mov_rm(0, 0, (11 + (i * 8))),
                movq_xr(dstxmm, 0)
            )
        )
    } else {
        let pr = xa_f64abi_pair_args(v, i, ctx, mod_);
        let m3 = if al_truthy(inb) {
            tail(pr)
        } else {
            {
                let m1 = xa_emit(tail(pr), mov_rm(1, 7, 3), shl_ri(1, 3));
                let lp = xa_cmod_label(".Lfvp", m1);
                let lpos = head(lp);
                xa_emit(
                    xa_emit(tail(lp), cmp_ri(6, 0)),
                    jcc("ge", lpos),
                    add_rr(6, 1),
                    label(lpos),
                    cmp_rr(6, 1),
                    jcc("ae", "rt_prim_oob")
                )
            }
        };
        let m4 = xa_emit(m3, lea_rm(2, 7, 11));
        let m5 = xa_emit(m4, add_rr(2, 6));
        let m6 = xa_emit(m5, mov_rm(0, 2, 0));
        cons(head(pr), xa_emit(m6, movq_xr(dstxmm, 0)))
    }
}

/// Emit unboxed `f64` compound forms (`if`/`cond`/`let`/`let*`/struct getters/self-TCO/`$f64` calls/SSE2 arithmetic) into `dstxmm`.
pub fn xa_cg_f64abi_emit_f64_op(expr: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    let hn = head(expr).to_string();
    let args = tail(expr);
    let argc = xa_list_len(args);
    if (hn == "if") {
        let saved = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lepair = xa_cmod_label(".Lfe", mod_);
        let lels = head(lepair);
        let rtst = xa_cg_f64abi_branch(head(args), None, lels, ctx, tail(lepair));
        let ctx1 = xa_ctx_restore_car(saved, rtst);
        let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx1, tail(rtst));
        let rthn = xa_cg_f64abi_emit_f64(nth(1, args), dstxmm, intail, ctx_thn, tail(rtst));
        let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), savedfix);
        let ctx_els = xa_narrow_ctx_for_false(head(args), ctx2, tail(rthn));
        if (intail == true) {
            let m1 = xa_emit(tail(rthn), label(lels));
            let rels = xa_cg_f64abi_emit_f64(nth(2, args), dstxmm, true, ctx_els, m1);
            cons(xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix), tail(rels))
        } else {
            let ldpair = xa_cmod_label(".Lfd", tail(rthn));
            let ldone = head(ldpair);
            let m1 = xa_emit(tail(ldpair), jmp(ldone));
            let m2 = xa_emit(m1, label(lels));
            let rels = xa_cg_f64abi_emit_f64(nth(2, args), dstxmm, None, ctx_els, m2);
            let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix);
            cons(ctx3, xa_emit(tail(rels), label(ldone)))
        }
    } else if (hn == "progn") {
        xa_cg_f64abi_emit_f64_seq(args, dstxmm, intail, ctx, mod_)
    } else if (hn == "cond") {
        xa_cg_f64abi_emit_f64_cond(args, dstxmm, intail, ctx, mod_)
    } else if (hn == "let") {
        let savedenv = xa_fnctx_xfcenv(ctx);
        let savedslot = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let ev = xa_cg_f64abi_bind_let_eval(head(args), ctx, ctx, mod_, None);
        let ctx1 = xa_cg_f64abi_bind_let_apply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev));
        let rb = xa_cg_f64abi_emit_f64_seq(tail(args), dstxmm, intail, ctx1, nth(2, ev));
        let ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix);
        cons(ctxf, tail(rb))
    } else if (hn == "let*") {
        let savedenv = xa_fnctx_xfcenv(ctx);
        let savedslot = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let bd = xa_cg_f64abi_bind_letstar(head(args), ctx, mod_);
        let rb = xa_cg_f64abi_emit_f64_seq(tail(args), dstxmm, intail, head(bd), tail(bd));
        let ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix);
        cons(ctxf, tail(rb))
    } else if ((xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() &&
        al_truthy(xa_sb_has_p(hn, xa_cmod_xcmfuns(mod_)))) {
        let acc_ci = xa_f64_struct_acc_idx(hn, args, ctx, mod_);
        if pairp(acc_ci) {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), movsd_xm(dstxmm, 0, (11 + ((tail(acc_ci) - 1) * 8))));
            cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
        } else if ((intail == true) && (hn == xa_fnctx_xfcfn(ctx))) {
            xa_cg_f64abi_self_tco(args, ctx, mod_)
        } else {
            let cr = xa_cg_f64abi_call_other(hn, args, dstxmm, intail, ctx, mod_);
            cons(head(cr), tail(cr))
        }
    } else if (hn == "__xa_raw_f64_ref") {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), movsd_xm(dstxmm, 0, (11 + ((nth(1, args) - 1) * 8))));
        cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
    } else if ((hn == "f64-vec-ref") || (hn == "at")) {
        let vr = xa_cg_f64abi_vecref(head(args), nth(1, args), dstxmm, ctx, mod_);
        cons(head(vr), xa_f64abi_finish_ret(intail, head(vr), tail(vr)))
    } else if (hn == "f64") {
        let a0 = head(args);
        if al_truthy(xa_f64abi_rt_is_f64_p(a0, ctx, mod_)) {
            xa_cg_f64abi_emit_f64(a0, dstxmm, intail, ctx, mod_)
        } else if (numberp(a0) && al_truthy(xa_fixnum_fits(a0))) {
            let m1 = xa_emit(mod_, mov_ri(0, a0), cvtsi2sd_xr(dstxmm, 0));
            cons(ctx, xa_f64abi_finish_ret(intail, ctx, m1))
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64abi_emit_gpr(a0, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            cons(
                ctx1,
                xa_emit(xa_emit(tail(r1), sar_ri(0, 3)), cvtsi2sd_xr(dstxmm, 0), xa_f64abi_finish_ret(intail, ctx1))
            )
        }
    } else if (hn == "f64sqrt") {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_f64(head(args), dstxmm, None, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), sqrtsd_xx(dstxmm, dstxmm));
        cons(ctx1, xa_f64abi_finish_ret(intail, ctx1, m1))
    } else if ((argc >= 3) && ((hn == "+") || (hn == "*"))) {
        xa_cg_f64abi_emit_f64(xa_f64_left_fold((if (hn == "+") { sym("f64+") } else { sym("f64*") }), head(args), tail(args)), dstxmm, intail, ctx, mod_)
    } else {
        let sseop = (if ((hn == "f64+") || (hn == "+")) { 86 } else { (if ((hn == "f64-") || (hn == "-")) { 87 } else { (if ((hn == "f64*") || (hn == "*")) { 88 } else { 89 }) }) });
        let lhs = head(args);
        let rhs = nth(1, args);
        let saved = xa_fnctx_xfcslot(ctx);
        if ((dstxmm >= 7) || al_truthy(xa_f64abi_has_call_loop(vec![rhs], ctx, mod_))) {
            let sa = xa_cg_f64abi_alloc_locs(dstxmm, ctx, None);
            let slocs = head(sa);
            let sp = xa_ctx_alloc_slot(tail(sa));
            let tmp = head(sp);
            let m0 = xa_cg_f64abi_save_xmms(0, slocs, mod_);
            let r1 = xa_cg_f64abi_emit_f64(lhs, 0, None, tail(sp), m0);
            let ctx1 = xa_ctx_restore_car(xa_fnctx_xfcslot(tail(sp)), r1);
            let m1 = xa_f64abi_emit_store_xmm(tmp, 0, tail(r1));
            let r2 = xa_cg_f64abi_emit_f64(rhs, 0, None, ctx1, m1);
            let ctx2 = xa_ctx_restore_car(saved, r2);
            let m2 = xa_emit(tail(r2), movsd_xx(1, 0));
            let m3 = xa_f64abi_emit_load_xmm(tmp, 0, m2);
            let m4 = xa_cmod_emit(vec![sseop, 0, 1], m3);
            let __th_1 = (if (dstxmm == 0) { m4 } else { xa_emit(m4, movsd_xx(dstxmm, 0)) });
            let __th_2 = xa_cg_f64abi_rest_xmms(0, slocs, __th_1);
            let __th_3 = xa_f64abi_finish_ret(intail, ctx2, __th_2);
            cons(ctx2, __th_3)
        } else {
            let r1 = xa_cg_f64abi_emit_f64(lhs, dstxmm, None, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let r2 = xa_cg_f64abi_emit_f64(rhs, (dstxmm + 1), None, ctx1, tail(r1));
            let ctx2 = xa_ctx_restore_car(saved, r2);
            let m1 = xa_cmod_emit(vec![sseop, dstxmm, (dstxmm + 1)], tail(r2));
            cons(ctx2, xa_f64abi_finish_ret(intail, ctx2, m1))
        }
    }
}

/// Entry point compiling an unboxed `f64` expression into `dstxmm` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_f64(expr: Val, dstxmm: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if symbolp(expr) {
        let loc = xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx));
        let m1 = xa_f64abi_emit_load_xmm(nth(1, loc), dstxmm, mod_);
        cons(ctx, xa_f64abi_finish_ret(intail, ctx, m1))
    } else {
        xa_cg_f64abi_emit_f64_op(expr, dstxmm, intail, ctx, mod_)
    }
}

/// Short-circuit `(and ...)` in branch context inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_and(args: Val, wt: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, (if al_truthy(wt) { xa_emit(mod_, jmp(lbl)) } else { mod_ }))
    } else if tail(args).is_none() {
        xa_cg_f64abi_branch(head(args), wt, lbl, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        if wt.is_none() {
            let r1 = xa_cg_f64abi_branch_and_false(args, lbl, ctx, mod_);
            cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        } else {
            let lp = xa_cmod_label(".Lfs", mod_);
            let lskip = head(lp);
            let r1 = xa_cg_f64abi_branch_and_true(args, lbl, lskip, ctx, tail(lp));
            cons(xa_ctx_with_fix(head(r1), savedfix), xa_emit(tail(r1), label(lskip)))
        }
    }
}

/// Emit jump-on-false short-circuit tests for `(and ...)` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_and_false(args: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_branch(head(args), None, lbl, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_f64abi_branch_and_false(tail(args), lbl, ctx1, tail(r1))
    }
}

/// Emit jump-on-true short-circuit tests for `(and ...)` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_and_true(args: Val, lbl: Val, lskip: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_f64abi_branch(head(args), true, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_branch(head(args), None, lskip, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_test(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_f64abi_branch_and_true(tail(args), lbl, lskip, ctx1, tail(r1))
    }
}

/// Short-circuit `(or ...)` in branch context inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_or(args: Val, wt: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, (if al_truthy(wt) { mod_ } else { xa_emit(mod_, jmp(lbl)) }))
    } else if tail(args).is_none() {
        xa_cg_f64abi_branch(head(args), wt, lbl, ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        if al_truthy(wt) {
            let r1 = xa_cg_f64abi_branch_or_true(args, lbl, ctx, mod_);
            cons(xa_ctx_with_fix(head(r1), savedfix), tail(r1))
        } else {
            let lp = xa_cmod_label(".Lfs", mod_);
            let lskip = head(lp);
            let r1 = xa_cg_f64abi_branch_or_false(args, lbl, lskip, ctx, tail(lp));
            cons(xa_ctx_with_fix(head(r1), savedfix), xa_emit(tail(r1), label(lskip)))
        }
    }
}

/// Emit jump-on-true short-circuit tests for `(or ...)` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_or_true(args: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_branch(head(args), true, lbl, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_f64abi_branch_or_true(tail(args), lbl, ctx1, tail(r1))
    }
}

/// Emit jump-on-false short-circuit tests for `(or ...)` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_or_false(args: Val, lbl: Val, lskip: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_f64abi_branch(head(args), None, lbl, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_branch(head(args), true, lskip, ctx, mod_);
        let ctx1 = xa_narrow_ctx_for_false(head(args), xa_ctx_restore_car(saved, r1), tail(r1));
        xa_cg_f64abi_branch_or_false(tail(args), lbl, lskip, ctx1, tail(r1))
    }
}

/// Emit unboxed `ucomisd` comparison branches (preserving NaN semantics) inside a `$f64` ABI function.
pub fn xa_cg_f64abi_branch_f64cmp(hn: Val, e1: Val, e2: Val, wt: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let r1 = xa_cg_f64abi_emit_f64(e1, 0, None, ctx, mod_);
    let ctx1 = xa_ctx_restore_car(saved, r1);
    let sp = xa_ctx_alloc_slot(ctx1);
    let sl = head(sp);
    let m1 = xa_f64abi_emit_store_xmm(sl, 0, tail(r1));
    let r2 = xa_cg_f64abi_emit_f64(e2, 0, None, tail(sp), m1);
    let ctx2 = xa_ctx_restore_car(saved, r2);
    let m2 = xa_emit(tail(r2), movsd_xx(1, 0));
    let m3 = xa_f64abi_emit_load_xmm(sl, 0, m2);
    if ((hn == "f64<") || (hn == "<")) {
        if al_truthy(wt) {
            cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("a", lbl)))
        } else {
            cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("be", lbl)))
        }
    } else if ((hn == "f64<=") || (hn == "<=")) {
        if al_truthy(wt) {
            cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("ae", lbl)))
        } else {
            cons(ctx2, xa_emit(m3, ucomisd_xx(1, 0), jcc("b", lbl)))
        }
    } else if ((hn == "f64>") || (hn == ">")) {
        if al_truthy(wt) {
            cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("a", lbl)))
        } else {
            cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("be", lbl)))
        }
    } else if ((hn == "f64>=") || (hn == ">=")) {
        if al_truthy(wt) {
            cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("ae", lbl)))
        } else {
            cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("b", lbl)))
        }
    } else if al_truthy(wt) {
        let lp = xa_cmod_label(".Lfbf", m3);
        let lfail = head(lp);
        cons(
            ctx2,
            xa_emit(xa_emit(tail(lp), ucomisd_xx(0, 1)), jcc("b", lfail), jcc("e", lbl), label(lfail))
        )
    } else {
        cons(ctx2, xa_emit(m3, ucomisd_xx(0, 1), jcc("b", lbl), jcc("ne", lbl)))
    }
}

/// Fused conditional-branch codegen inside a `$f64` ABI function handling `and`/`or`/`not`, `f64` and fixnum comparisons, and GPR tests.
pub fn xa_cg_f64abi_branch(expr: Val, wt: Val, lbl: Val, ctx: Val, mod_: Val) -> Val {
    if expr.is_none() {
        cons(ctx, (if al_truthy(wt) { mod_ } else { xa_emit(mod_, jmp(lbl)) }))
    } else if (numberp(expr) || al_eq(expr, true)) {
        cons(ctx, (if al_truthy(wt) { xa_emit(mod_, jmp(lbl)) } else { mod_ }))
    } else if (symbolp(expr) && (xa_lex_lookup(expr.to_string(), xa_fnctx_xfcenv(ctx))).is_none()) {
        let is_t = (expr.to_string() == "t");
        cons(ctx, (if (is_t == wt) { xa_emit(mod_, jmp(lbl)) } else { mod_ }))
    } else if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let argc = xa_list_len(args);
        if (hn == "and") {
            xa_cg_f64abi_branch_and(args, wt, lbl, ctx, mod_)
        } else if (hn == "or") {
            xa_cg_f64abi_branch_or(args, wt, lbl, ctx, mod_)
        } else if ((argc == 1) && ((hn == "not") || (hn == "null"))) {
            xa_cg_f64abi_branch(head(args), wt.is_none(), lbl, ctx, mod_)
        } else if ((argc == 2) &&
            ((hn == "f64<") ||
                (hn == "f64<=") ||
                (hn == "f64>") ||
                (hn == "f64>=") ||
                (hn == "f64=") ||
                (((hn == "<") || (hn == ">") || (hn == "=")) &&
                    al_truthy(xa_f64abi_rt_is_f64_p(head(args), ctx, mod_)) &&
                    al_truthy(xa_f64abi_rt_is_f64_p(nth(1, args), ctx, mod_))))) {
            xa_cg_f64abi_branch_f64cmp(hn, head(args), nth(1, args), wt, lbl, ctx, mod_)
        } else if ((argc == 2) &&
            ((hn == "fx<") ||
                (hn == "<") ||
                (hn == "fx<=") ||
                (hn == "<=") ||
                (hn == "fx>") ||
                (hn == ">") ||
                (hn == "fx>=") ||
                (hn == ">=") ||
                (hn == "fx=") ||
                (hn == "="))) {
            let cc = (if ((hn == "fx<") || (hn == "<")) { "l" } else { (if ((hn == "fx<=") || (hn == "<=")) { "le" } else { (if ((hn == "fx>") || (hn == ">")) { "g" } else { (if ((hn == "fx>=") || (hn == ">=")) { "ge" } else { "e" }) }) }) });
            let jcc = xa_pick_cc(cc, wt);
            let e1 = head(args);
            let e2 = nth(1, args);
            if (al_truthy(xa_small_fix_imm_p(e2)) && al_truthy(xa_expr_fixnum_p(e1, ctx, mod_))) {
                let saved = xa_fnctx_xfcslot(ctx);
                let r1 = xa_cg_f64abi_emit_gpr(e1, ctx, mod_);
                let ctx1 = xa_ctx_restore_car(saved, r1);
                let m1 = xa_emit(tail(r1), cmp_ri(0, (e2 * 8)));
                cons(ctx1, xa_emit(m1, jcc(jcc, lbl)))
            } else {
                let isf1 = xa_expr_fixnum_p(e1, ctx, mod_);
                let isf2 = xa_expr_fixnum_p(e2, ctx, mod_);
                let pr = xa_f64abi_pair_args(e1, e2, ctx, mod_);
                let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
                let m1 = xa_emit(m0, cmp_rr(7, 6));
                cons(head(pr), xa_emit(m1, jcc(jcc, lbl)))
            }
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let r1 = xa_cg_f64abi_emit_gpr(expr, ctx, mod_);
            let ctx1 = xa_ctx_restore_car(saved, r1);
            let m1 = xa_emit(tail(r1), cmp_ri(0, 7));
            cons(ctx1, xa_emit(m1, jcc(xa_pick_cc("ne", wt), lbl)))
        }
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(expr, ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), cmp_ri(0, 7));
        cons(ctx1, xa_emit(m1, jcc(xa_pick_cc("ne", wt), lbl)))
    }
}

/// Compile an expression sequence yielding a tagged GPR value in rax inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_gpr_seq(forms: Val, ctx: Val, mod_: Val) -> Val {
    if forms.is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else if tail(forms).is_none() {
        xa_cg_f64abi_emit_gpr(head(forms), ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_f64abi_emit_gpr_seq(tail(forms), ctx1, tail(r1))
    }
}

/// Compile value-producing short-circuiting `and`/`or` yielding a tagged GPR value inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_andor(isand: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    if args.is_none() {
        cons(
            ctx,
            if al_truthy(isand) {
                xa_emit(mod_, mov_rrip(0, "rt_val_t"))
            } else {
                xa_emit(mod_, mov_ri(0, 7))
            }
        )
    } else if tail(args).is_none() {
        xa_cg_f64abi_emit_gpr(head(args), ctx, mod_)
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Lfao", mod_);
        let ldone = head(lp);
        let rr = xa_cg_f64abi_emit_andor_loop(isand, args, ldone, ctx, tail(lp));
        let ctxf = xa_ctx_with_fix(head(rr), savedfix);
        cons(ctxf, xa_emit(tail(rr), label(ldone)))
    }
}

/// Emit short-circuit steps with true/false flow narrowing for GPR `and`/`or` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_andor_loop(isand: Val, args: Val, ldone: Val, ctx: Val, mod_: Val) -> Val {
    if tail(args).is_none() {
        xa_cg_f64abi_emit_gpr(head(args), ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m1 = xa_emit(tail(r1), cmp_ri(0, 7));
        let m2 = xa_emit(m1, jcc((if al_truthy(isand) { "e" } else { "ne" }), ldone));
        let ctx2 = if al_truthy(isand) {
            xa_narrow_ctx_for_test(head(args), ctx1, m2)
        } else {
            xa_narrow_ctx_for_false(head(args), ctx1, m2)
        };
        xa_cg_f64abi_emit_andor_loop(isand, tail(args), ldone, ctx2, m2)
    }
}

/// Compile a tagged GPR-returning `cond` inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_gpr_cond(cls: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else {
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lp = xa_cmod_label(".Lfcg", mod_);
        let ldone = head(lp);
        let rr = xa_cg_f64abi_emit_gpr_cond_loop(cls, ldone, ctx, tail(lp));
        cons(xa_ctx_with_fix(head(rr), savedfix), xa_emit(tail(rr), label(ldone)))
    }
}

/// Emit clauses of a GPR-returning `cond` with branch fusion and flow narrowing inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_gpr_cond_loop(cls: Val, ldone: Val, ctx: Val, mod_: Val) -> Val {
    if cls.is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else {
        let cl = head(cls);
        let tst = head(cl);
        let body = tail(cl);
        if ((tst == true) && (xa_lex_lookup("t", xa_fnctx_xfcenv(ctx))).is_none()) {
            xa_cg_f64abi_emit_gpr_seq(body, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let np = xa_cmod_label(".Lfcn", mod_);
            let lnxt = head(np);
            let rtst = xa_cg_f64abi_branch(tst, None, lnxt, ctx, tail(np));
            let ctx1 = xa_ctx_restore_car(saved, rtst);
            let ctx_thn = xa_narrow_ctx_for_test(tst, ctx1, tail(rtst));
            let rb = xa_cg_f64abi_emit_gpr_seq(body, ctx_thn, tail(rtst));
            let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rb), xa_fnctx_xfcfix(ctx1));
            let m1 = xa_emit(tail(rb), jmp(ldone));
            let m2 = xa_emit(m1, label(lnxt));
            let ctx_els = xa_narrow_ctx_for_false(tst, ctx2, m2);
            xa_cg_f64abi_emit_gpr_cond_loop(tail(cls), ldone, ctx_els, m2)
        }
    }
}

/// Emit inline `u8-vec-ref`/`i32-vec-ref`/`vec-ref` inside a `$f64` ABI function using `rsp`-relative spills and BCE.
pub fn xa_cg_f64abi_gpr_pvecref(ty: Val, sub: Val, isbytes: Val, isi32: Val, slowlbl: Val, args: Val, ctx: Val, mod_: Val) -> Val {
    let vexpr = head(args);
    let iexpr = nth(1, args);
    let ispv = (xa_expr_type(vexpr, ctx, mod_) == ty);
    let ifix = xa_expr_fixnum_p(iexpr, ctx, mod_);
    let inb = xa_bce_inbounds_p(vexpr, iexpr, ctx, mod_);
    let pr = xa_f64abi_pair_args(vexpr, iexpr, ctx, mod_);
    let ctx1 = head(pr);
    if (al_truthy(ispv) && al_truthy(ifix) && al_truthy(inb)) {
        if al_truthy(isbytes) {
            cons(
                ctx1,
                xa_emit(
                    xa_emit(tail(pr), mov_rr(1, 6)),
                    sar_ri(1, 3),
                    lea_rm(2, 7, 11),
                    xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                    shl_ri(0, 3)
                )
            )
        } else {
            cons(ctx1, xa_emit(xa_emit(tail(pr), lea_rm(2, 7, 11)), add_rr(2, 6), mov_rm(0, 2, 0)))
        }
    } else {
        let lp1 = xa_cmod_label(".Ls", tail(pr));
        let lslow = head(lp1);
        let lp2 = xa_cmod_label(".Ld", tail(lp1));
        let ldone = head(lp2);
        let m7 = xa_cg_pvec_tag5_chk(ispv, sub, 7, lslow, tail(lp2));
        let m8 = xa_cg_vecref_idx_tag(ifix, lslow, m7);
        if al_truthy(isbytes) {
            let m9 = xa_emit(m8, mov_rr(1, 6));
            let m10 = xa_emit(m9, sar_ri(1, 3));
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m10
                    } else {
                        xa_emit(m10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", lslow))
                    },
                    lea_rm(2, 7, 11),
                    xa_cmod_emit(vec![(if al_truthy(isi32) { 120 } else { 40 }), 0, 2, 1]),
                    shl_ri(0, 3),
                    label(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![9, slowlbl]),
                    xa_cmod_emit_cold(vec![7, ldone])
                )
            )
        } else {
            cons(
                ctx1,
                xa_emit(
                    if al_truthy(inb) {
                        m8
                    } else {
                        xa_emit(m8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", lslow))
                    },
                    lea_rm(2, 7, 11),
                    add_rr(2, 6),
                    mov_rm(0, 2, 0),
                    label(ldone),
                    xa_cmod_emit_cold(vec![0, lslow]),
                    xa_cmod_emit_cold(vec![9, slowlbl]),
                    xa_cmod_emit_cold(vec![7, ldone])
                )
            )
        }
    }
}

/// Dispatch compound GPR-valued expressions (`if`/`cond`/`let`/`let*`/`and`/`or`/`$f64` calls/builtins) inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_gpr_form(expr: Val, ctx: Val, mod_: Val) -> Val {
    let hn = head(expr).to_string();
    let args = tail(expr);
    let argc = xa_list_len(args);
    if (hn == "quote") {
        cons(ctx, xa_cg_quote_into(head(args), 0, mod_))
    } else if (hn == "progn") {
        xa_cg_f64abi_emit_gpr_seq(args, ctx, mod_)
    } else if (hn == "and") {
        xa_cg_f64abi_emit_andor(true, args, ctx, mod_)
    } else if (hn == "or") {
        xa_cg_f64abi_emit_andor(None, args, ctx, mod_)
    } else if (hn == "cond") {
        xa_cg_f64abi_emit_gpr_cond(args, ctx, mod_)
    } else if (hn == "if") {
        let saved = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let lepair = xa_cmod_label(".Lfge", mod_);
        let lels = head(lepair);
        let rtst = xa_cg_f64abi_branch(head(args), None, lels, ctx, tail(lepair));
        let ctx1 = xa_ctx_restore_car(saved, rtst);
        let ctx_thn = xa_narrow_ctx_for_test(head(args), ctx1, tail(rtst));
        let rthn = xa_cg_f64abi_emit_gpr(nth(1, args), ctx_thn, tail(rtst));
        let ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rthn), savedfix);
        let ldpair = xa_cmod_label(".Lfgd", tail(rthn));
        let ldone = head(ldpair);
        let m1 = xa_emit(tail(ldpair), jmp(ldone));
        let m2 = xa_emit(m1, label(lels));
        let ctx_els = xa_narrow_ctx_for_false(head(args), ctx2, m2);
        let rels = if (argc == 3) {
            xa_cg_f64abi_emit_gpr(nth(2, args), ctx_els, m2)
        } else {
            cons(ctx_els, xa_emit(m2, mov_ri(0, 7)))
        };
        let ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(saved, rels), savedfix);
        cons(ctx3, xa_emit(tail(rels), label(ldone)))
    } else if (hn == "let") {
        let savedenv = xa_fnctx_xfcenv(ctx);
        let savedslot = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let ev = xa_cg_f64abi_bind_let_eval(head(args), ctx, ctx, mod_, None);
        let ctx1 = xa_cg_f64abi_bind_let_apply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev));
        let rb = xa_cg_f64abi_emit_gpr_seq(tail(args), ctx1, nth(2, ev));
        let ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix);
        cons(ctxf, tail(rb))
    } else if (hn == "let*") {
        let savedenv = xa_fnctx_xfcenv(ctx);
        let savedslot = xa_fnctx_xfcslot(ctx);
        let savedfix = xa_fnctx_xfcfix(ctx);
        let bd = xa_cg_f64abi_bind_letstar(head(args), ctx, mod_);
        let rb = xa_cg_f64abi_emit_gpr_seq(tail(args), head(bd), tail(bd));
        let ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(savedslot, rb), savedenv), savedfix);
        cons(ctxf, tail(rb))
    } else if ((xa_unshadowed_builtin_p(hn, ctx, mod_)).is_none() && al_truthy(xa_o2_fn_f64abi_p(hn, mod_))) {
        xa_cg_f64abi_call_other(hn, args, 0, None, ctx, mod_)
    } else {
        xa_cg_f64abi_emit_gpr_bi(hn, args, argc, ctx, mod_)
    }
}

/// Entry point compiling a tagged GPR expression into rax inside a `$f64` ABI function.
pub fn xa_cg_f64abi_emit_gpr(expr: Val, ctx: Val, mod_: Val) -> Val {
    if (symbolp(expr) && (xa_lex_lookup(expr.to_string(), xa_fnctx_xfcfix(ctx)) == "f64")) {
        cons(ctx, mod_)
    } else if (expr.is_none() || numberp(expr) || symbolp(expr) || al_eq(expr, true)) {
        cons(ctx, xa_emit_atom_into(expr, 0, ctx, mod_))
    } else if pairp(expr).is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else {
        xa_cg_f64abi_emit_gpr_form(expr, ctx, mod_)
    }
}

/// Whitelist pure 1-3 argument builtins callable via `xa-f64abi-fixed*` inside a `$f64` ABI function.
pub fn xa_f64abi_safe_fixed_bi_p(hn: Val, argc: Val) -> Val {
    if (argc == 1) {
        (
            (hn == "car") ||
            (
                (hn == "cdr") ||
                (
                    (hn == "pairp") ||
                    (
                        (hn == "symbolp") ||
                        (
                            (hn == "stringp") ||
                            (
                                (hn == "numberp") ||
                                (
                                    (hn == "vecp") ||
                                    (
                                        (hn == "mapp") ||
                                        (
                                            (hn == "slicep") ||
                                            (
                                                (hn == "f64p") ||
                                                (
                                                    (hn == "i64-vecp") ||
                                                    (
                                                        (hn == "f64-vecp") ||
                                                        (
                                                            (hn == "f32-vecp") ||
                                                            (
                                                                (hn == "i32-vecp") ||
                                                                (
                                                                    (hn == "u8-vecp") ||
                                                                    (
                                                                        (hn == "string-length") ||
                                                                        (
                                                                            (hn == "vec-len") ||
                                                                            (
                                                                                (hn == "f64-vec-len") ||
                                                                                (
                                                                                    (hn == "i64-vec-len") ||
                                                                                    (
                                                                                        (hn == "f32-vec-len") ||
                                                                                        (
                                                                                            (hn == "i32-vec-len") ||
                                                                                            (
                                                                                                (hn == "u8-vec-len") ||
                                                                                                ((hn == "u8-vec-sum") || ((hn == "slice-len") || ((hn == "len") || (hn == "length"))))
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
    } else if (argc == 2) {
        ((hn == "fx/") || ((hn == "fxmod") || ((hn == "char-code-at") || (hn == "byte"))))
    } else {
        ((argc == 3) && (hn == "u8-vec-find"))
    }
}

/// Compile inline fixnum ops, boolean/eq ops, packed-vec refs, and whitelisted runtime builtins in `$f64` ABI GPR mode.
pub fn xa_cg_f64abi_emit_gpr_bi(hn: Val, args: Val, argc: Val, ctx: Val, mod_: Val) -> Val {
    if ((argc == 1) && (hn == "fx-")) {
        let isf = xa_expr_fixnum_p(head(args), ctx, mod_);
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m0 = xa_cg_chk_fix_reg(0, isf, tail(r1));
        cons(ctx1, xa_emit(m0, neg_r(0)))
    } else if ((argc == 2) &&
        ((hn == "fx+") || (hn == "fx-") || (hn == "fxand") || (hn == "fxor") || (hn == "fxxor"))) {
        let op = (if (hn == "fx+") { 23 } else { (if (hn == "fx-") { 24 } else { (if (hn == "fxand") { 26 } else { (if (hn == "fxor") { 25 } else { 27 }) }) }) });
        let isf1 = xa_expr_fixnum_p(head(args), ctx, mod_);
        let isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod_);
        let pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod_);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(0, 7));
        cons(head(pr), xa_cmod_emit(vec![op, 0, 6], m1))
    } else if ((argc == 2) && (hn == "fx*")) {
        let isf1 = xa_expr_fixnum_p(head(args), ctx, mod_);
        let isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod_);
        let pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod_);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(0, 7));
        let m2 = xa_emit(m1, sar_ri(0, 3));
        cons(head(pr), xa_emit(m2, imul_rr(0, 6)))
    } else if ((argc == 2) && (hn == "fxshl")) {
        let isf1 = xa_expr_fixnum_p(head(args), ctx, mod_);
        let isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod_);
        let pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod_);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(1, 6));
        let m2 = xa_emit(m1, sar_ri(1, 3));
        let m3 = xa_emit(m2, mov_rr(0, 7));
        cons(head(pr), xa_emit(m3, shl_rcl(0)))
    } else if ((argc == 2) && (hn == "fxshr")) {
        let isf1 = xa_expr_fixnum_p(head(args), ctx, mod_);
        let isf2 = xa_expr_fixnum_p(nth(1, args), ctx, mod_);
        let pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod_);
        let m0 = xa_cg_chk_fix2(isf1, isf2, tail(pr));
        let m1 = xa_emit(m0, mov_rr(1, 6));
        let m2 = xa_emit(m1, sar_ri(1, 3));
        let m3 = xa_emit(m2, mov_rr(0, 7));
        let m4 = xa_emit(m3, sar_ri(0, 3));
        let m5 = xa_emit(m4, sar_rcl(0));
        cons(head(pr), xa_emit(m5, shl_ri(0, 3)))
    } else if ((argc == 1) && ((hn == "not") || (hn == "null"))) {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(args), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        let m0 = xa_emit(tail(r1), cmp_ri(0, 7));
        cons(ctx1, xa_emit_bool_cmov("e", m0))
    } else if ((argc == 2) && (hn == "eq")) {
        let pr = xa_f64abi_pair_args(head(args), nth(1, args), ctx, mod_);
        let m1 = xa_emit(tail(pr), cmp_rr(7, 6));
        cons(head(pr), xa_emit_bool_cmov("e", m1))
    } else if ((argc == 2) && (hn == "u8-vec-ref")) {
        xa_cg_f64abi_gpr_pvecref("u8-vec", 248, true, None, "rt_b_u8_vec_ref", args, ctx, mod_)
    } else if ((argc == 2) && (hn == "i32-vec-ref")) {
        xa_cg_f64abi_gpr_pvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", args, ctx, mod_)
    } else if ((argc == 2) && (hn == "vec-ref")) {
        xa_cg_f64abi_gpr_pvecref("vec", 104, None, None, "rt_b_vec_ref", args, ctx, mod_)
    } else if ((argc == 2) && (hn == "at")) {
        let at = xa_expr_type(head(args), ctx, mod_);
        if (at == "u8-vec") {
            xa_cg_f64abi_gpr_pvecref("u8-vec", 248, true, None, "rt_b_u8_vec_ref", args, ctx, mod_)
        } else if (at == "i32-vec") {
            xa_cg_f64abi_gpr_pvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", args, ctx, mod_)
        } else if (at == "vec") {
            xa_cg_f64abi_gpr_pvecref("vec", 104, None, None, "rt_b_vec_ref", args, ctx, mod_)
        } else {
            xa_f64abi_fixed2("rt_b_at", head(args), nth(1, args), ctx, mod_)
        }
    } else if (((argc == 2) &&
            ((hn == "f64<") || (hn == "f64<=") || (hn == "f64>") || (hn == "f64>=") || (hn == "f64="))) ||
        ((argc == 2) &&
            ((hn == "fx<") ||
                (hn == "fx<=") ||
                (hn == "fx>") ||
                (hn == "fx>=") ||
                (hn == "fx=") ||
                (hn == "<") ||
                (hn == "<=") ||
                (hn == ">") ||
                (hn == ">=") ||
                (hn == "=")))) {
        let lp1 = xa_cmod_label(".Lbt", mod_);
        let ltrue = head(lp1);
        let lp2 = xa_cmod_label(".Lbd", tail(lp1));
        let ldone = head(lp2);
        let rb = xa_cg_f64abi_branch(cons(string_to_symbol(hn), args), true, ltrue, ctx, tail(lp2));
        let m1 = xa_emit(tail(rb), mov_ri(0, 7));
        let m2 = xa_emit(m1, jmp(ldone));
        let m3 = xa_emit(m2, label(ltrue));
        let m4 = xa_emit(m3, mov_rrip(0, "rt_val_t"));
        cons(head(rb), xa_emit(m4, label(ldone)))
    } else if (xa_f64abi_safe_fixed_bi_p(hn, argc)).is_none() {
        panic!("{}", concat("f64abi: forbidden runtime call in $f64 body: ", hn));
    } else {
        let binfo = xa_builtin_info(hn);
        let flbl = nth(1, binfo);
        if (argc == 1) {
            xa_f64abi_fixed1(flbl, head(args), ctx, mod_)
        } else if (argc == 2) {
            xa_f64abi_fixed2(flbl, head(args), nth(1, args), ctx, mod_)
        } else {
            xa_f64abi_fixed3(flbl, head(args), nth(1, args), nth(2, args), ctx, mod_)
        }
    }
}

/// Compile a top-level `$f64` ABI function body sequence, emitting intermediate forms for GPR effects and the final form into `xmm0`.
pub fn xa_cg_f64abi_seq(forms: Val, intail: Val, ctx: Val, mod_: Val) -> Val {
    if forms.is_none() {
        cons(ctx, mod_)
    } else if tail(forms).is_none() {
        xa_cg_f64abi_emit_f64(head(forms), 0, intail, ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_cg_f64abi_emit_gpr(head(forms), ctx, mod_);
        let ctx1 = xa_ctx_restore_car(saved, r1);
        xa_cg_f64abi_seq(tail(forms), intail, ctx1, tail(r1))
    }
}

/// Top-level driver compiling an unboxed `$f64` ABI function body and returning its final context, tail thunks, and updated module.
pub fn xa_cg_f64abi_fn(body: Val, retlbl: Val, ctx0: Val, mod_: Val) -> Val {
    let ctxin = xa_fnctx_upd(
        ctx0,
        _boxed,
        None,
        _capt,
        vec![retlbl],
        _mut,
        None,
        _leaf,
        None,
        _freeregs,
        None,
        _inlinedepth,
        0
    );
    let res = xa_cg_f64abi_seq(body, true, ctxin, mod_);
    let ctxf = head(res);
    vec![ctxf, xa_f64abi_ctx_thunks(ctxf), tail(res)]
}

