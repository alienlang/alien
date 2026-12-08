// [Alien pure view (rust) | 83 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when dual entries may be built: not for an `.xao` unit (other units call its names directly), the sandbox (its
/// step budget counts calls), `--profile` (counters are kept per name) or `--check-contracts`.
pub fn xa_air_l_dual_on_p(cmod: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(cmod);
    (
        (op.is_none() || (op.len() == 0)) &&
        (
            xa_cmod_xcmprof(cmod).is_none() &&
            ((!al_truthy(&(xa_cmod_sandbox_p(cmod)))) && (!al_truthy(&(xa_cmod_contracts_p(cmod)))))
        )
    )
}

/// Name of the raw worker of dual-entry function `nm`.
pub fn xa_air_l_dual_wname(nm: Val) -> Val {
    concat("__air_lam_", concat(nm, "_f64"))
}

/// Worker the signature `sig` of a dual-entry function sends direct calls to (slots 6..7 `'dual W`), else nil.
pub fn xa_air_l_dual_target(sig: Val) -> Val {
    if al_eq(xa_air_l_nth_or_nil(sig, 6), sym("dual")) {
        xa_air_l_nth_or_nil(sig, 7)
    } else {
        None
    }
}

/// Lambda-lifting root of definition `fname`: a dual-entry worker lifts its lambdas as its wrapper's own, so they get
/// the wrapper's labels and backtrace name.
pub fn xa_air_l_dual_root(fname: Val, fn_sigs: Val) -> Val {
    let o = (if stringp(fname) { xa_air_lam_owner(fname) } else { None });
    if (stringp(o) && (xa_air_l_dual_target(xa_sb_get_val(o, fn_sigs)) == fname)) {
        o
    } else {
        fname
    }
}

/// True when definition `d` is a dual-entry candidate: visible outside its module, neither the entry, a main
/// definition nor a runtime hook, with an `f64` parameter guard or a single `f64` return guard, string parameter names,
/// a worker name free both as a definition and as a parameter (the wrapper's call of the worker would reach the
/// parameter), no local binding of an f64 builtin name (xa-air-l-dual-shadow-p), and not an -O2 inlinable struct field
/// accessor (7c inlines those instead).
pub fn xa_air_l_dual_cand_p(d: Val, locals: Val, exports: Val, fn_sigs: Val, cmod: Val, tfn: Val) -> Val {
    let nm = nth(0, d);
    let rg = nth(7, d);
    if stringp(nm) {
        if (nth(5, d)).is_none() {
            if (!(nm == tfn)) {
                if al_truthy(&((if (!(al_truthy(&(xa_sb_get_val(nm, locals))))) { true } else { xa_sb_has_p(nm, exports) }))) {
                    if (!al_truthy(&(xa_air_l_cw_hook_name_p(nm)))) {
                        if al_truthy(&(al_or(
                                xa_air_l_dual_f64_p(nth(6, d)),
                                || ((nth(2, d) == 1) && (pairp(rg) && (tail(rg).is_none() && (head(rg) == "f64"))))
                            ))) {
                            if al_truthy(&(xa_air_l_dual_names_p(nth(9, d), xa_list_len(nth(1, d))))) {
                                (
                                    (!(al_truthy(&(xa_sb_has_p(xa_air_l_dual_wname(nm), fn_sigs))))) &&
                                    (
                                        (!(al_truthy(&(xa_sb_has_p(
                                            xa_air_l_dual_wname(nm),
                                            xa_air_l_dual_bind_names(nth(9, d), xa_air_l_dual_bind_names(nth(1, d), HashMap::new()))
                                        ))))) &&
                                        (
                                            (!al_truthy(&(xa_air_l_dual_shadow_p(d)))) &&
                                            (!(al_truthy(&(xa_cmod_o2_p(cmod))) &&
                                                (!xa_cmod_typtbl(cmod).is_none()) &&
                                                (!(xa_air_l_sacc_entry(d, fn_sigs, cmod)).is_none())))
                                        )
                                    )
                                )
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

/// True when `d` binds the name of an f64 builtin the unboxed convention reads as an unboxed use
/// (xa-air-l-rcc-f64-op-class) as a parameter, a `let`/`let*`/`bind`/`mv-let`/`lambda` binder or a `match` pattern
/// variable: a call of that local would get a raw parameter re-boxed, a new object in place of the caller's.
pub fn xa_air_l_dual_shadow_p(d: Val) -> Val {
    al_or(
        xa_air_l_dual_binders_op_p(nth(9, d)),
        || al_or(
            xa_air_l_dual_binders_op_p(nth(1, d)),
            || xa_air_l_dual_shadow_scan((if pairp(nth(4, d)) { nth(4, d) } else { None }))
        )
    )
}

/// True when a symbol or string anywhere in the worklist `stk` (a `match` pattern, deep) names an f64 builtin.
pub fn xa_air_l_dual_op_names_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if pairp(head(stk)) {
        xa_air_l_dual_op_names_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    } else if al_truthy(&(xa_air_l_dual_op_name_p(head(stk)))) {
        true
    } else {
        xa_air_l_dual_op_names_p(tail(stk))
    }
}

/// True when binder `b` (a string or symbol) names an f64 builtin the unboxed convention reads as an unboxed use.
pub fn xa_air_l_dual_op_name_p(b: Val) -> Val {
    let h = (if stringp(b) { xa_bi_name(b) } else { (if (symbolp(b) && (!b.is_none())) { xa_bi_name(symbol_to_string(b)) } else { None }) });
    (
        stringp(h) &&
        (
            (xa_air_l_rcc_f64_op_class(h, None) > 0) ||
            (
                (h == "f64-vec-set") ||
                ((h == "f32-vec-set") || ((h == "ffi-write-f64") || (h == "ffi-write-f32")))
            )
        )
    )
}

/// True when a form of the worklist `stk` binds an f64 builtin name (xa-air-l-dual-shadow-p).
pub fn xa_air_l_dual_shadow_scan(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if (!pairp(head(stk))) {
        xa_air_l_dual_shadow_scan(tail(stk))
    } else {
        let e = head(stk);
        let h = (if (symbolp(head(e)) && (!head(e).is_none())) { symbol_to_string(head(e)) } else { "" });
        if (((h == "let") || (h == "let*") || (h == "bind") || (h == "mv-let") || (h == "lambda")) &&
            pairp(tail(e)) &&
            al_truthy(&(xa_air_l_dual_binders_op_p(nth(1, e))))) {
            true
        } else if ((h == "match") &&
            al_truthy(&(xa_air_l_dual_patterns_op_p((if pairp(tail(e)) { tail(tail(e)) } else { None }))))) {
            true
        } else {
            xa_air_l_dual_shadow_scan(xa_air_l_dual_push_all(e, tail(stk)))
        }
    }
}

/// True when a binder list `bs` (names, `(name init)` or `((name type) init)` forms) names an f64 builtin.
pub fn xa_air_l_dual_binders_op_p(bs: Val) -> Val {
    if (!pairp(bs)) {
        xa_air_l_dual_op_name_p(bs)
    } else if al_truthy(&(xa_air_l_dual_op_name_p((if (!pairp(head(bs))) { head(bs) } else { (if pairp(head(head(bs))) { head(head(head(bs))) } else { head(head(bs)) }) })))) {
        true
    } else {
        xa_air_l_dual_binders_op_p(tail(bs))
    }
}

/// True when the pattern of a `match` clause of `cls` holds an f64 builtin name (a pattern variable).
pub fn xa_air_l_dual_patterns_op_p(cls: Val) -> Val {
    if (!pairp(cls)) {
        None
    } else if (pairp(head(cls)) && al_truthy(&(xa_air_l_dual_op_names_p(vec![head(head(cls))])))) {
        true
    } else {
        xa_air_l_dual_patterns_op_p(tail(cls))
    }
}

/// Worklist `stk` plus the elements of the (possibly improper) list `xs`.
pub fn xa_air_l_dual_push_all(xs: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_l_dual_push_all(tail(xs), cons(head(xs), stk))
    } else {
        stk
    }
}

/// True when a guard list holds an `f64` scalar guard.
pub fn xa_air_l_dual_f64_p(gs: Val) -> Val {
    if (!pairp(gs)) {
        None
    } else if (head(gs) == "f64") {
        true
    } else {
        xa_air_l_dual_f64_p(tail(gs))
    }
}

/// True when `names` is a list of exactly `n` strings.
pub fn xa_air_l_dual_names_p(names: Val, n: Val) -> Val {
    if names.is_none() {
        (n == 0)
    } else if ((!pairp(names)) || (!stringp(head(names)))) {
        None
    } else {
        xa_air_l_dual_names_p(tail(names), al_wrap((n - 1)))
    }
}

/// Dual-entry candidates of `defs` (none in `cands`, the closed-world candidates), each mapped to its guard kinds as
/// xa-air-l-cw-cands maps a candidate.
pub fn xa_air_l_dual_cands(defs: Val, locals: Val, exports: Val, fn_sigs: Val, cmod: Val, tfn: Val, cands: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        xa_air_l_dual_cands(tail(defs), locals, exports, fn_sigs, cmod, tfn, cands, if (stringp(nth(0, d)) &&
                (!(al_truthy(&(xa_sb_has_p(nth(0, d), cands))))) &&
                (!(al_truthy(&(xa_sb_has_p(nth(0, d), acc))))) &&
                al_truthy(&(xa_air_l_dual_cand_p(d, locals, exports, fn_sigs, cmod, tfn)))) {
            xa_sb_put(nth(0, d), xa_air_l_cw_guards(d), acc)
        } else {
            acc
        })
    }
}

/// Map `m` with the entries of `src` named by `ks` added.
pub fn xa_air_l_dual_merge(ks: Val, src: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_air_l_dual_merge(tail(ks), src, xa_sb_put(head(ks), xa_sb_get_val(head(ks), src), m))
    }
}

/// Set `acc` plus each key of `ks` that set `b` holds (`in-p` true) or lacks (`in-p` nil).
pub fn xa_air_l_dual_filter(ks: Val, b: Val, in_p: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_l_dual_filter(tail(ks), b, in_p, if al_eq((!(al_truthy(&(xa_sb_has_p(head(ks), b))))), (!al_truthy(&(in_p)))) {
            xa_sb_put(head(ks), true, acc)
        } else {
            acc
        })
    }
}

/// Closed-world context `ctx` with escaped set (slot 3) `esc`, boxed-return set (slot 13) `noraw` and set (slot 14)
/// `skip` of the functions only ever entered from outside (xa-air-l-rcc-tail-map).
pub fn xa_air_l_dual_ctx(ctx: Val, esc: Val, noraw: Val, skip: Val) -> Val {
    vec![
        ctx[0],
        ctx[1],
        ctx[2],
        esc,
        ctx[4],
        ctx[5],
        ctx[6],
        ctx[7],
        ctx[8],
        ctx[9],
        ctx[10],
        ctx[11],
        ctx[12],
        noraw,
        skip
    ]
}

/// True when context `ctx` keeps dual-entry candidate `nm` boxed-return (used as a value, or not always fresh).
pub fn xa_air_l_dual_noraw_p(nm: Val, ctx: Val) -> Val {
    (if (ctx.len() > 13) { xa_sb_has_p(nm, ctx[13]) } else { None })
}

/// The set of functions only ever entered from outside that context `ctx` carries (slot 14), else nil.
pub fn xa_air_l_dual_skip(ctx: Val) -> Val {
    if (ctx.len() > 14) {
        ctx[14]
    } else {
        None
    }
}

/// Representations and rewritten definitions for the closed-world scan result `sr` (`(ctx . body-kinds)`) with the
/// dual-entry candidates of `dset` that have a direct call live (one only ever entered from outside gains nothing and,
/// when fresh, constrains no raw return, xa-air-l-rcc-tail-map), each one given a raw position split into its wrapper
/// and worker. A possibly shared definition that a candidate reaches through tail calls (`tr`) keeps a boxed return, as
/// the boxed candidate's tail call forces without dual entries. `sqs` are the definitions' setq sets
/// (xa-cwh-apply-defs). Returns `(fn-sigs defs)`.
pub fn xa_air_l_dual_finish(defs: Val, sqs: Val, sr: Val, dset: Val, fn_sigs: Val, cmod: Val, tfn: Val) -> Val {
    let ctx = head(sr);
    let esc = ctx[3];
    let rel = xa_air_l_dual_relevant(defs, map_keys(dset));
    let sh = xa_air_l_dual_shared_set(rel);
    let tr = xa_air_l_dual_tail_reach(map_keys(dset), xa_air_l_dual_tail_callees(rel, fn_sigs, HashMap::new()), HashMap::new());
    let eu = xa_air_l_dual_filter(map_keys(dset), esc, None, esc);
    let live = xa_air_l_dual_filter(map_keys(dset), ctx[12], true, HashMap::new());
    let outer = xa_air_l_dual_filter(map_keys(xa_air_l_dual_filter(map_keys(dset), ctx[12], None, HashMap::new())), esc, None, HashMap::new());
    let fs = xa_air_l_rcc_apply(
        defs,
        xa_air_l_dual_ctx(ctx, xa_air_l_dual_filter(map_keys(eu), live, None, HashMap::new()), xa_air_l_dual_filter(map_keys(tr), sh, true, xa_air_l_dual_filter(map_keys(live), sh, true, xa_air_l_dual_filter(map_keys(esc), live, true, HashMap::new()))), xa_air_l_dual_filter(map_keys(outer), sh, None, HashMap::new())),
        xa_air_l_rcc_fp_cap(cmod),
        fn_sigs
    );
    let duals = xa_air_l_dual_chosen(map_keys(live), fs, HashMap::new());
    let wctx = xa_air_l_dual_ctx(ctx, xa_air_l_dual_filter(map_keys(eu), duals, None, HashMap::new()), HashMap::new(), HashMap::new());
    let rdefs = xa_cwh_apply_defs(
        xa_air_l_cw_rewrite_defs(defs, wctx, tail(sr), cmod, tfn, None),
        sqs,
        ctx[10],
        None
    );
    if (duals.len() == 0) {
        vec![fs, rdefs]
    } else {
        vec![xa_air_l_dual_sigs(map_keys(duals), fs), xa_air_l_dual_split(defs, rdefs, duals, cmod, None)]
    }
}

/// Map of each string definition name of `defs` to the set of definitions its body tail-calls (xa-air-l-rcc-tails).
pub fn xa_air_l_dual_tail_callees(defs: Val, fn_sigs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let nm = nth(0, head(defs));
        xa_air_l_dual_tail_callees(tail(defs), fn_sigs, if stringp(nm) {
            xa_sb_put(
                nm,
                xa_air_l_rcc_tails(xa_air_l_rcc_push_last(nth(4, head(defs)), None), fn_sigs, HashMap::new()),
                acc
            )
        } else {
            acc
        })
    }
}

/// Set `seen` plus the names of worklist `ks` and, transitively, the definitions they tail-call (`tm`,
/// xa-air-l-dual-tail-callees).
pub fn xa_air_l_dual_tail_reach(ks: Val, tm: Val, seen: Val) -> Val {
    if ks.is_none() {
        seen
    } else if al_truthy(&(xa_sb_has_p(head(ks), seen))) {
        xa_air_l_dual_tail_reach(tail(ks), tm, seen)
    } else {
        let cs = xa_sb_get_val(head(ks), tm);
        xa_air_l_dual_tail_reach((if cs.is_none() { tail(ks) } else { xa_append_fast(map_keys(cs), tail(ks)) }), tm, xa_sb_put(head(ks), true, seen))
    }
}

/// The names among `ks` that the representation table `fs` gives a raw parameter or return, as a set.
pub fn xa_air_l_dual_chosen(ks: Val, fs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_l_dual_chosen(tail(ks), fs, (if (xa_air_l_rcc_of(head(ks), fs)).is_none() { acc } else { xa_sb_put(head(ks), true, acc) }))
    }
}

/// Signatures with each dual-entry function `nm` of `ks` boxed again, its slots 6..7 (`'dual W`) sending direct calls
/// to the worker `W`, which carries `nm`'s representation.
pub fn xa_air_l_dual_sigs(ks: Val, fs: Val) -> Val {
    if ks.is_none() {
        fs
    } else {
        let nm = head(ks);
        let sig = xa_sb_get_val(nm, fs);
        let w = xa_air_l_dual_wname(nm);
        xa_air_l_dual_sigs(tail(ks), xa_sb_put(
            nm,
            vec![nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), None, sym("dual"), w],
            xa_sb_put(w, sig, fs)
        ))
    }
}

/// Definitions `rdefs` (rewritten from `defs`, in order) with each dual-entry function replaced by its wrapper and then
/// its worker, so the worker's code directly follows the wrapper's; the worker passes the shared W13-C guard-elision hook.
pub fn xa_air_l_dual_split(defs: Val, rdefs: Val, duals: Val, cmod: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let nd = head(rdefs);
        xa_air_l_dual_split(tail(defs), tail(rdefs), duals, cmod, if (stringp(nth(0, d)) && al_truthy(&(xa_sb_has_p(nth(0, d), duals)))) {
            cons(
                xa_air_l_worker_drop_guards(cons(xa_air_l_dual_wname(nth(0, d)), tail(nd))),
                cons(xa_air_l_dual_wrapper(d, cmod), acc)
            )
        } else {
            cons(nd, acc)
        })
    }
}

/// Boxed wrapper of dual-entry definition `d`: its parameters and scalar guards, its struct guards (field 12) around one
/// call of the worker, and no return guard (the worker's result is checked or proven; a raw one is boxed here).
pub fn xa_air_l_dual_wrapper(d: Val, cmod: Val) -> Val {
    let call = vec![cons(string_to_symbol(xa_air_l_dual_wname(nth(0, d))), xa_air_l_dual_syms(nth(9, d), None))];
    let sgi = (if (xa_list_len(d) > 12) { nth(12, d) } else { None });
    let body = if sgi.is_none() {
        call
    } else {
        xa_air_l_cw_rewrap_body(vec![call, nth(1, sgi), nth(2, sgi), nth(3, sgi), nth(4, sgi)], None, cmod)
    };
    xa_dws_def_keep(
        d,
        vec![
            nth(0, d),
            nth(1, d),
            nth(2, d),
            nth(3, d),
            body,
            None,
            nth(6, d),
            None,
            nth(8, d),
            nth(9, d),
            None,
            None
        ]
    )
}

/// Symbols of parameter names, in order.
pub fn xa_air_l_dual_syms(names: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_air_l_dual_syms(tail(names), cons(string_to_symbol(head(names)), acc))
    }
}

/// Set of the definitions of `defs` whose result may be an existing object (class not empty): the least fixpoint of the
/// classes, so a cycle of definitions with fresh leaves stays fresh. When the fuel runs out every definition counts.
pub fn xa_air_l_dual_shared_set(defs: Val) -> Val {
    let dn = xa_air_l_dual_def_set(defs, HashMap::new());
    let lk = xa_air_l_dual_leak_map(defs, dn, HashMap::new());
    let cls = xa_air_l_dual_class_fix(defs, dn, lk, HashMap::new(), al_wrap((al_wrap((2 * xa_list_len(defs))) + 4)));
    xa_air_l_dual_filter(map_keys(cls), cls, true, HashMap::new())
}

/// The definitions of `defs` whose classes those of the definitions named `ks` can depend on: those and, transitively,
/// every definition whose name occurs in their bodies.
pub fn xa_air_l_dual_relevant(defs: Val, ks: Val) -> Val {
    let dm = xa_air_l_dual_body_map(defs, HashMap::new());
    xa_air_l_dual_keep_defs(defs, xa_air_l_dual_reach(ks, dm, HashMap::new()), None)
}

/// Map of each string definition name of `defs` to the list of its bodies (a name may be defined twice).
pub fn xa_air_l_dual_body_map(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else if stringp(nth(0, head(defs))) {
        xa_air_l_dual_body_map(tail(defs), xa_sb_put(nth(0, head(defs)), cons(nth(4, head(defs)), xa_sb_get_val(nth(0, head(defs)), acc)), acc))
    } else {
        xa_air_l_dual_body_map(tail(defs), acc)
    }
}

/// Set `seen` plus the names of worklist `ks` and, transitively, every definition name of `dm` in their bodies.
pub fn xa_air_l_dual_reach(ks: Val, dm: Val, seen: Val) -> Val {
    if ks.is_none() {
        seen
    } else if (al_truthy(&(xa_sb_has_p(head(ks), seen))) || (!(al_truthy(&(xa_sb_has_p(head(ks), dm)))))) {
        xa_air_l_dual_reach(tail(ks), dm, seen)
    } else {
        xa_air_l_dual_reach(xa_air_l_dual_names_in(xa_sb_get_val(head(ks), dm), dm, seen, tail(ks)), dm, xa_sb_put(head(ks), true, seen))
    }
}

/// Worklist `ks` plus each definition name of `dm` not yet `seen` that occurs anywhere in the forms of worklist `stk`.
pub fn xa_air_l_dual_names_in(stk: Val, dm: Val, seen: Val, ks: Val) -> Val {
    if stk.is_none() {
        ks
    } else if pairp(head(stk)) {
        xa_air_l_dual_names_in(xa_air_l_dual_push_all(head(stk), tail(stk)), dm, seen, ks)
    } else if (symbolp(head(stk)) && (!head(stk).is_none())) {
        let n = symbol_to_string(head(stk));
        xa_air_l_dual_names_in(tail(stk), dm, seen, if (al_truthy(&(xa_sb_has_p(n, dm))) && (!(al_truthy(&(xa_sb_has_p(n, seen)))))) {
            cons(n, ks)
        } else {
            ks
        })
    } else {
        xa_air_l_dual_names_in(tail(stk), dm, seen, ks)
    }
}

/// The definitions of `defs` named in set `keep`, in order.
pub fn xa_air_l_dual_keep_defs(defs: Val, keep: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else if (stringp(nth(0, head(defs))) && al_truthy(&(xa_sb_has_p(nth(0, head(defs)), keep)))) {
        xa_air_l_dual_keep_defs(tail(defs), keep, cons(head(defs), acc))
    } else {
        xa_air_l_dual_keep_defs(tail(defs), keep, acc)
    }
}

/// Set of the string names of `defs`.
pub fn xa_air_l_dual_def_set(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else if stringp(nth(0, head(defs))) {
        xa_air_l_dual_def_set(tail(defs), xa_sb_put(nth(0, head(defs)), true, acc))
    } else {
        xa_air_l_dual_def_set(tail(defs), acc)
    }
}

/// Iterate xa-air-l-dual-class-round over `defs` (names `dn`, leaky parameters `lk`) until no class `cls` (name ->
/// non-empty index list or `'all`) grows.
pub fn xa_air_l_dual_class_fix(defs: Val, dn: Val, lk: Val, cls: Val, fuel: Val) -> Val {
    let r = xa_air_l_dual_class_round(defs, dn, lk, cls, None);
    if tail(r).is_none() {
        head(r)
    } else if (fuel <= 0) {
        xa_air_l_dual_all_map(map_keys(dn), HashMap::new())
    } else {
        xa_air_l_dual_class_fix(defs, dn, lk, head(r), al_wrap((fuel - 1)))
    }
}

/// Map of every name of `ks` to `'all`.
pub fn xa_air_l_dual_all_map(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_l_dual_all_map(tail(ks), xa_sb_put(head(ks), sym("all"), acc))
    }
}

/// One round: reclass each definition of `defs` from the classes `cls` (`'all` for one that binds an f64 builtin name,
/// which the use counts of xa-air-l-dual-clear-p would misread). Returns `(cls . changed)`.
pub fn xa_air_l_dual_class_round(defs: Val, dn: Val, lk: Val, cls: Val, changed: Val) -> Val {
    if defs.is_none() {
        cons(cls, changed)
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let old = (if stringp(nm) { xa_sb_get_val(nm, cls) } else { None });
        let new = (if ((!stringp(nm)) || al_eq(old, sym("all"))) { old } else { (if ((!(nth(3, d) == 0)) || al_truthy(&(xa_air_l_dual_shadow_p(d)))) { sym("all") } else { xa_air_l_dual_unleaked(xa_air_l_dual_class_p(xa_air_l_dual_tail_items(d), dn, cls, old), xa_sb_get_val(nm, lk)) }) });
        let grew = (!(new == old));
        xa_air_l_dual_class_round(tail(defs), dn, lk, (if al_truthy(&(grew)) { xa_sb_put(nm, new, cls) } else { cls }), (if al_truthy(&(changed)) { changed } else { grew }))
    }
}

/// Class `c`, or `'all` when it may hand back a parameter of `leaky` (indices, xa-air-l-dual-leak-map).
pub fn xa_air_l_dual_unleaked(c: Val, leaky: Val) -> Val {
    if (pairp(c) && al_truthy(&(xa_air_l_dual_any_ix_p(c, leaky)))) {
        sym("all")
    } else {
        c
    }
}

/// True when an index of list `xs` is in list `ys`.
pub fn xa_air_l_dual_any_ix_p(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_air_l_dual_has_ix_p(head(xs), ys))) {
        true
    } else {
        xa_air_l_dual_any_ix_p(tail(xs), ys)
    }
}

/// Map of each string definition name of `defs` to the indices of the parameters its body may keep or pass on (a use
/// that is neither a tail result, an unboxed f64 operand nor an argument of a tail call of a definition of `dn`).
pub fn xa_air_l_dual_leak_map(defs: Val, dn: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        xa_air_l_dual_leak_map(tail(defs), dn, if stringp(nm) {
            xa_sb_put(
                nm,
                xa_air_l_dual_leaky(nth(9, d), (if pairp(nth(4, d)) { nth(4, d) } else { None }), dn, 0, xa_sb_get_val(nm, acc)),
                acc
            )
        } else {
            acc
        })
    }
}

/// Indices from `i` of the names of `names` with another use in the forms `body` (xa-air-l-dual-leak-map), onto `acc`.
pub fn xa_air_l_dual_leaky(names: Val, body: Val, dn: Val, i: Val, acc: Val) -> Val {
    if (!pairp(names)) {
        acc
    } else {
        xa_air_l_dual_leaky(tail(names), body, dn, al_wrap((i + 1)), if (stringp(head(names)) &&
                (!(xa_air_l_dual_occ(body, head(names), 0) == al_wrap((xa_air_l_dual_safe(body, head(names), dn, 0) + al_wrap((xa_air_l_dual_tailc(xa_air_l_dual_push_last(body, None), head(names), 0) + xa_air_l_dual_tailargs(xa_air_l_dual_push_last(body, None), head(names), dn, 0)))))))) {
            cons(i, acc)
        } else {
            acc
        })
    }
}

/// Arguments that are the symbol named `n` of the calls of definitions of `dn` in the tail positions of worklist `stk`
/// that end the function (not a `cond` test or an `and`/`or` operand before the last), onto `acc`: such a call hands
/// the argument back only as its callee's class says.
pub fn xa_air_l_dual_tailargs(stk: Val, n: Val, dn: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        let h = if (pairp(e) && symbolp(head(e)) && (!head(e).is_none())) {
            symbol_to_string(head(e))
        } else {
            ""
        };
        let args = (if pairp(e) { tail(e) } else { None });
        if (!pairp(e)) {
            xa_air_l_dual_tailargs(rem, n, dn, acc)
        } else if (h == "if") {
            xa_air_l_dual_tailargs(xa_air_l_dual_push_all((if pairp(args) { tail(args) } else { None }), rem), n, dn, acc)
        } else if (h == "cond") {
            xa_air_l_dual_tailargs(xa_air_l_dual_body_lasts(args, rem), n, dn, acc)
        } else if (h == "case") {
            xa_air_l_dual_tailargs(xa_air_l_dual_body_lasts((if pairp(args) { tail(args) } else { None }), rem), n, dn, acc)
        } else if ((h == "progn") || (h == "and") || (h == "or")) {
            xa_air_l_dual_tailargs(xa_air_l_dual_push_last(args, rem), n, dn, acc)
        } else if ((h == "when") || (h == "unless") || (h == "let") || (h == "let*")) {
            xa_air_l_dual_tailargs(xa_air_l_dual_push_last((if pairp(args) { tail(args) } else { None }), rem), n, dn, acc)
        } else if ((h == "mv-let") || (h == "bind")) {
            xa_air_l_dual_tailargs(xa_air_l_dual_push_last((if (pairp(args) && pairp(tail(args))) { tail(tail(args)) } else { None }), rem), n, dn, acc)
        } else if al_truthy(&(xa_sb_has_p(h, dn))) {
            xa_air_l_dual_tailargs(rem, n, dn, xa_air_l_dual_occ_args(args, n, acc))
        } else {
            xa_air_l_dual_tailargs(rem, n, dn, acc)
        }
    }
}

/// Worklist `stk` plus the last form of each clause of `cls` that has a body (a test-only `cond` clause has none).
pub fn xa_air_l_dual_body_lasts(cls: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else if (pairp(head(cls)) && pairp(tail(head(cls)))) {
        xa_air_l_dual_body_lasts(tail(cls), cons(head(reverse(head(cls))), stk))
    } else {
        xa_air_l_dual_body_lasts(tail(cls), stk)
    }
}

/// Worklist `((form . bound))` of definition `d`: its last body form, with each parameter bound to `(index . guard)`.
pub fn xa_air_l_dual_tail_items(d: Val) -> Val {
    if pairp(nth(4, d)) {
        vec![
            cons(
                head(reverse(nth(4, d))),
                xa_air_l_dual_param_guards(nth(9, d), nth(6, d), 0, xa_air_l_dual_bind_names(nth(1, d), HashMap::new()))
            )
        ]
    } else {
        None
    }
}

/// Map `acc` plus each parameter name of `names` (from index `i`) bound to `(i . guard)` (guard `t` when it has none).
pub fn xa_air_l_dual_param_guards(names: Val, gs: Val, i: Val, acc: Val) -> Val {
    if (!pairp(names)) {
        acc
    } else {
        xa_air_l_dual_param_guards(tail(names), (if pairp(gs) { tail(gs) } else { None }), al_wrap((i + 1)), if stringp(head(names)) {
            xa_sb_put(
                head(names),
                cons(i, (if (pairp(gs) && stringp(head(gs))) { head(gs) } else { true })),
                acc
            )
        } else {
            acc
        })
    }
}

/// Map `acc` plus the binder names of `xs` (strings, symbols, `(name init)` or `((name type) init)` forms) bound to `t`.
pub fn xa_air_l_dual_bind_names(xs: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        acc
    } else {
        xa_air_l_dual_bind_names(tail(xs), xa_air_l_dual_bind_one(head(xs), acc))
    }
}

/// Map `acc` plus the name binder `b` introduces.
pub fn xa_air_l_dual_bind_one(b: Val, acc: Val) -> Val {
    if stringp(b) {
        xa_sb_put(b, true, acc)
    } else if (symbolp(b) && (!b.is_none())) {
        xa_sb_put(symbol_to_string(b), true, acc)
    } else if pairp(b) {
        xa_air_l_dual_bind_one(head(b), acc)
    } else {
        acc
    }
}

/// Class of the values the worklist `stk` of `(form . bound)` items may return, joined onto `acc` (an index list, or
/// `'all`), given the definition names `dn` and the classes `cls`; `bound` maps the names in scope (a parameter to
/// `(index . guard)`, a clear `let` local to `('let init . bound)` (xa-air-l-dual-let-binds), any other binder to `t`),
/// which also shadow call heads.
pub fn xa_air_l_dual_class_p(stk: Val, dn: Val, cls: Val, acc: Val) -> Val {
    if (stk.is_none() || al_eq(acc, sym("all"))) {
        acc
    } else {
        let e = head(head(stk));
        let bd = tail(head(stk));
        let hd = if (pairp(e) && symbolp(head(e)) && (!head(e).is_none())) {
            symbol_to_string(head(e))
        } else {
            None
        };
        let bn = (if hd.is_none() { None } else { xa_bi_name(hd) });
        if (numberp(e) || f64p(e)) {
            sym("all")
        } else if symbolp(e) {
            let v = (if e.is_none() { None } else { xa_sb_get_val(symbol_to_string(e), bd) });
            if (pairp(v) && numberp(head(v))) {
                xa_air_l_dual_class_p(tail(stk), dn, cls, xa_air_l_dual_add_ix(head(v), acc))
            } else if (pairp(v) && al_eq(head(v), sym("let"))) {
                xa_air_l_dual_class_p(cons(tail(v), tail(stk)), dn, cls, acc)
            } else {
                sym("all")
            }
        } else if (hd.is_none() || al_truthy(&(xa_sb_has_p(hd, bd)))) {
            sym("all")
        } else if al_truthy(&(xa_sb_has_p(hd, dn))) {
            let c = xa_sb_get_val(hd, cls);
            if al_eq(c, sym("all")) {
                sym("all")
            } else {
                xa_air_l_dual_class_p(xa_air_l_dual_arg_items(c, tail(e), bd, tail(stk)), dn, cls, acc)
            }
        } else if al_truthy(&(xa_air_l_dual_fresh_op_p(bn))) {
            xa_air_l_dual_class_p(tail(stk), dn, cls, acc)
        } else if (bn == "f64") {
            xa_air_l_dual_class_p(if al_truthy(&(xa_air_l_dual_int_p(xa_air_l_nth_or_nil(e, 1), bd, dn))) {
                tail(stk)
            } else {
                cons(cons(xa_air_l_nth_or_nil(e, 1), bd), tail(stk))
            }, dn, cls, acc)
        } else {
            let ks = xa_air_l_dual_tails(e, bn, bd, dn);
            if al_eq(ks, sym("bad")) {
                sym("all")
            } else {
                xa_air_l_dual_class_p(xa_append_fast(ks, tail(stk)), dn, cls, acc)
            }
        }
    }
}

/// Index list `acc` with `i` added.
pub fn xa_air_l_dual_add_ix(i: Val, acc: Val) -> Val {
    if al_truthy(&(xa_air_l_dual_has_ix_p(i, acc))) {
        acc
    } else {
        cons(i, acc)
    }
}

/// True when index `i` is in list `xs`.
pub fn xa_air_l_dual_has_ix_p(i: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == i) {
        true
    } else {
        xa_air_l_dual_has_ix_p(i, tail(xs))
    }
}

/// Worklist `stk` plus an item for each argument of `args` at an index of `ix` (a callee may hand those back).
pub fn xa_air_l_dual_arg_items(ix: Val, args: Val, bd: Val, stk: Val) -> Val {
    if ix.is_none() {
        stk
    } else {
        xa_air_l_dual_arg_items(tail(ix), args, bd, cons(cons(xa_air_l_nth_or_nil(args, head(ix)), bd), stk))
    }
}

/// True for a builtin whose every result is a newly boxed float, or that never returns (`error`).
pub fn xa_air_l_dual_fresh_op_p(bn: Val) -> Val {
    (
        stringp(bn) &&
        (
            (bn == "f64+") ||
            (
                (bn == "f64-") ||
                (
                    (bn == "f64*") ||
                    (
                        (bn == "f64/") ||
                        (
                            (bn == "f64sqrt") ||
                            (
                                (bn == "f64-vec-ref") ||
                                (
                                    (bn == "f32-vec-ref") ||
                                    (
                                        (bn == "f64-vec-dot") ||
                                        (
                                            (bn == "f32-vec-dot") ||
                                            (
                                                (bn == "f32-vec-dot-at") ||
                                                (
                                                    (bn == "f64-vec-sum") ||
                                                    (
                                                        (bn == "f32-vec-sum") ||
                                                        (
                                                            (bn == "__xa_raw_f64_ref") ||
                                                            (
                                                                (bn == "bits->f64") ||
                                                                (
                                                                    (bn == "bytes-f64-at") ||
                                                                    (
                                                                        (bn == "ffi-read-f64") ||
                                                                        ((bn == "ffi-read-f32") || ((bn == "ffi-f64-dot-ptr") || (bn == "error")))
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
}

/// True when `x` is never a float (so `(f64 x)` boxes a new one rather than returning `x`): an integer literal, a
/// parameter guarded as an integer, or a fixnum builtin call (no local or user definition `dn` of that name).
pub fn xa_air_l_dual_int_p(x: Val, bd: Val, dn: Val) -> Val {
    if numberp(x) {
        true
    } else if symbolp(x) {
        let v = (if x.is_none() { None } else { xa_sb_get_val(symbol_to_string(x), bd) });
        (
            pairp(v) &&
            (numberp(head(v)) && ((tail(v) == "i64") || ((tail(v) == "fix") || (tail(v) == "int"))))
        )
    } else if (pairp(x) &&
        symbolp(head(x)) &&
        (!head(x).is_none()) &&
        (!(al_truthy(&(xa_sb_has_p(symbol_to_string(head(x)), bd))))) &&
        (al_truthy(&(xa_bi_alias_p(symbol_to_string(head(x))))) ||
            (!(al_truthy(&(xa_sb_has_p(symbol_to_string(head(x)), dn))))))) {
        let h = xa_bi_name(symbol_to_string(head(x)));
        (
            (h == "fx+") ||
            ((h == "fx-") || ((h == "fx*") || ((h == "fx/") || ((h == "fxmod") || (h == "len")))))
        )
    } else {
        None
    }
}

/// Worklist items for the values form `e` (builtin head name `bn`, bound names `bd`, definition names `dn`) may return,
/// or `'bad` for a form this walk does not follow.
pub fn xa_air_l_dual_tails(e: Val, bn: Val, bd: Val, dn: Val) -> Val {
    if (bn == "if") {
        if (xa_list_len(e) == 4) {
            vec![cons(nth(2, e), bd), cons(nth(3, e), bd)]
        } else {
            sym("bad")
        }
    } else if (bn == "cond") {
        xa_air_l_dual_clause_tails(tail(e), bd, true, None)
    } else if (bn == "case") {
        xa_air_l_dual_clause_tails((if pairp(tail(e)) { tail(tail(e)) } else { None }), bd, None, None)
    } else if (bn == "progn") {
        xa_air_l_dual_last(tail(e), bd)
    } else if ((bn == "when") || (bn == "unless")) {
        xa_air_l_dual_last((if pairp(tail(e)) { tail(tail(e)) } else { None }), bd)
    } else if ((bn == "let") || (bn == "let*")) {
        let body = (if pairp(tail(e)) { tail(tail(e)) } else { None });
        xa_air_l_dual_last(body, xa_air_l_dual_let_binds(nth(1, e), body, (bn == "let*"), bd, bd, dn))
    } else if ((bn == "mv-let") || (bn == "bind")) {
        xa_air_l_dual_last((if (xa_list_len(e) >= 3) { tail(tail(tail(e))) } else { None }), xa_air_l_dual_bind_names(nth(1, e), bd))
    } else if ((bn == "and") || (bn == "or")) {
        xa_air_l_dual_items(tail(e), bd, None)
    } else if (bn == "->>") {
        if (!pairp(tail(e))) {
            sym("bad")
        } else if tail(tail(e)).is_none() {
            vec![cons(nth(1, e), bd)]
        } else {
            let s = head(reverse(e));
            vec![cons((if symbolp(s) { vec![s] } else { s }), bd)]
        }
    } else {
        sym("bad")
    }
}

/// Items for the last forms of `cond` (`test-p`: a clause without a body yields its test) or `case` clauses `cls`.
pub fn xa_air_l_dual_clause_tails(cls: Val, bd: Val, test_p: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if ((!pairp(head(cls))) || ((!al_truthy(&(test_p))) && (!pairp(tail(head(cls)))))) {
        sym("bad")
    } else {
        xa_air_l_dual_clause_tails(tail(cls), bd, test_p, cons(cons(head(reverse(head(cls))), bd), acc))
    }
}

/// One item for the last form of body `forms`, or `'bad` when it is empty.
pub fn xa_air_l_dual_last(forms: Val, bd: Val) -> Val {
    if pairp(forms) {
        vec![cons(head(reverse(forms)), bd)]
    } else {
        sym("bad")
    }
}

/// Items for every form of `xs` (each operand of `and`/`or` may be its value).
pub fn xa_air_l_dual_items(xs: Val, bd: Val, acc: Val) -> Val {
    if pairp(xs) {
        xa_air_l_dual_items(tail(xs), bd, cons(cons(head(xs), bd), acc))
    } else {
        acc
    }
}

/// Bound map for the body `body` of a `let` (or, with `star`, a `let*`) with binders `bs`, extending `bd` (`bd0` is the
/// map outside the form): a binder clear in its scope (xa-air-l-dual-clear-p) maps to `('let init . bound)`, so a
/// result through it is its initial form's, any other to `t`.
pub fn xa_air_l_dual_let_binds(bs: Val, body: Val, star: Val, bd0: Val, bd: Val, dn: Val) -> Val {
    if (!pairp(bs)) {
        bd
    } else {
        let b = head(bs);
        let n = xa_air_l_dual_binder_name(b);
        let v = if (stringp(n) &&
                pairp(b) &&
                pairp(tail(b)) &&
                tail(tail(b)).is_none() &&
                al_truthy(&(xa_air_l_dual_clear_p(n, xa_append_fast(tail(bs), body), body, dn)))) {
            cons(sym("let"), cons(nth(1, b), (if al_truthy(&(star)) { bd } else { bd0 })))
        } else {
            true
        };
        xa_air_l_dual_let_binds(tail(bs), body, star, bd0, (if stringp(n) { xa_sb_put(n, v, bd) } else { bd }), dn)
    }
}

/// Name a binder (`name`, `(name init)` or `((name type) init)`) introduces, or nil.
pub fn xa_air_l_dual_binder_name(b: Val) -> Val {
    if stringp(b) {
        b
    } else if (symbolp(b) && (!b.is_none())) {
        symbol_to_string(b)
    } else if pairp(b) {
        xa_air_l_dual_binder_name(head(b))
    } else {
        None
    }
}

/// True when every occurrence of the variable named `n` in the forms `scope` (the later binders and the body) is a
/// tail result of `body` or a direct operand of an unboxed f64 builtin, so its object can leave only as the result. Any
/// other use, a rebinding included, counts against it.
pub fn xa_air_l_dual_clear_p(n: Val, scope: Val, body: Val, dn: Val) -> Val {
    (xa_air_l_dual_occ(scope, n, 0) == al_wrap((xa_air_l_dual_safe(scope, n, dn, 0) + xa_air_l_dual_tailc(xa_air_l_dual_push_last(body, None), n, 0))))
}

/// Occurrences of the symbol named `n` anywhere in the forms of worklist `stk`, onto `acc`.
pub fn xa_air_l_dual_occ(stk: Val, n: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if pairp(head(stk)) {
        xa_air_l_dual_occ(xa_air_l_dual_push_all(head(stk), tail(stk)), n, acc)
    } else if al_truthy(&(xa_air_l_dual_sym_is_p(head(stk), n))) {
        xa_air_l_dual_occ(tail(stk), n, al_wrap((acc + 1)))
    } else {
        xa_air_l_dual_occ(tail(stk), n, acc)
    }
}

/// Occurrences of the symbol named `n` in the forms of worklist `stk` as a direct operand of an f64 builtin that the
/// unboxed convention consumes unboxed (xa-air-l-rcc-f64-op-class) and that neither keeps nor returns it.
pub fn xa_air_l_dual_safe(stk: Val, n: Val, dn: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if (!pairp(head(stk))) {
        xa_air_l_dual_safe(tail(stk), n, dn, acc)
    } else {
        let e = head(stk);
        let hd = (if (symbolp(head(e)) && (!head(e).is_none())) { symbol_to_string(head(e)) } else { None });
        let k = if (stringp(hd) &&
                (!(al_truthy(&(xa_sb_has_p(hd, dn))))) &&
                (xa_air_l_rcc_f64_op_class(xa_bi_name(hd), None) > 0)) {
            xa_air_l_dual_occ_args(tail(e), n, 0)
        } else {
            0
        };
        xa_air_l_dual_safe(xa_air_l_dual_push_all(e, tail(stk)), n, dn, al_wrap((acc + k)))
    }
}

/// Elements of `xs` that are the symbol named `n`, onto `acc`.
pub fn xa_air_l_dual_occ_args(xs: Val, n: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        acc
    } else {
        xa_air_l_dual_occ_args(tail(xs), n, (if al_truthy(&(xa_air_l_dual_sym_is_p(head(xs), n))) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// True when `x` is the symbol named `n`.
pub fn xa_air_l_dual_sym_is_p(x: Val, n: Val) -> Val {
    (symbolp(x) && ((!x.is_none()) && (symbol_to_string(x) == n)))
}

/// Tail results of the forms of worklist `stk` that are the symbol named `n`, onto `acc` (the tail positions of
/// xa-air-l-dual-tails).
pub fn xa_air_l_dual_tailc(stk: Val, n: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        let h = if (pairp(e) && symbolp(head(e)) && (!head(e).is_none())) {
            symbol_to_string(head(e))
        } else {
            ""
        };
        let args = (if pairp(e) { tail(e) } else { None });
        if (!pairp(e)) {
            xa_air_l_dual_tailc(rem, n, (if al_truthy(&(xa_air_l_dual_sym_is_p(e, n))) { al_wrap((acc + 1)) } else { acc }))
        } else if (h == "if") {
            xa_air_l_dual_tailc(xa_air_l_dual_push_all((if pairp(args) { tail(args) } else { None }), rem), n, acc)
        } else if (h == "cond") {
            xa_air_l_dual_tailc(xa_air_l_dual_clause_lasts(args, rem), n, acc)
        } else if (h == "case") {
            xa_air_l_dual_tailc(xa_air_l_dual_clause_lasts((if pairp(args) { tail(args) } else { None }), rem), n, acc)
        } else if (h == "progn") {
            xa_air_l_dual_tailc(xa_air_l_dual_push_last(args, rem), n, acc)
        } else if ((h == "when") || (h == "unless") || (h == "let") || (h == "let*")) {
            xa_air_l_dual_tailc(xa_air_l_dual_push_last((if pairp(args) { tail(args) } else { None }), rem), n, acc)
        } else if ((h == "mv-let") || (h == "bind")) {
            xa_air_l_dual_tailc(xa_air_l_dual_push_last((if (pairp(args) && pairp(tail(args))) { tail(tail(args)) } else { None }), rem), n, acc)
        } else if ((h == "and") || (h == "or")) {
            xa_air_l_dual_tailc(xa_air_l_dual_push_all(args, rem), n, acc)
        } else if ((h == "->>") && pairp(args) && tail(args).is_none()) {
            xa_air_l_dual_tailc(cons(head(args), rem), n, acc)
        } else {
            xa_air_l_dual_tailc(rem, n, acc)
        }
    }
}

/// Worklist `stk` plus the last form of each clause of `cls` (its test when it has no body).
pub fn xa_air_l_dual_clause_lasts(cls: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else if pairp(head(cls)) {
        xa_air_l_dual_clause_lasts(tail(cls), cons(head(reverse(head(cls))), stk))
    } else {
        xa_air_l_dual_clause_lasts(tail(cls), stk)
    }
}

/// Worklist `stk` plus the last form of `forms`.
pub fn xa_air_l_dual_push_last(forms: Val, stk: Val) -> Val {
    if pairp(forms) {
        cons(head(reverse(forms)), stk)
    } else {
        stk
    }
}

/// GPR argument registers the direct conventions fill before TC `extra-args` (8 on AArch64, 6 on x86-64).
pub fn xa_air_int_gpr_arg_count(target: Val) -> Val {
    if (vecp(target) && (xa_air_ra_tgt_name(target) == "aarch64")) {
        8
    } else {
        6
    }
}

/// FP argument registers the direct conventions fill before TC `extra-args`: the first 8 FP registers of `target`, or
/// all of them when it has fewer (6 on Win64).
pub fn xa_air_int_fp_arg_count(target: Val) -> Val {
    let n = xa_list_len(xa_air_ra_tgt_fp(target));
    if (n < 8) {
        n
    } else {
        8
    }
}

/// Argument entries `(gpr I)`, `(fp REG)` or `(extra E RK)` of the ordered reps `reps`, onto `acc` (reversed).
pub fn xa_air_int_arg_entries(reps: Val, target: Val, gidx: Val, fidx: Val, eidx: Val, acc: Val) -> Val {
    if reps.is_none() {
        acc
    } else {
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(head(reps)));
        let fp_p = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        if (al_truthy(&(fp_p)) && (fidx < xa_air_int_fp_arg_count(target))) {
            xa_air_int_arg_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), eidx, cons(vec![sym("fp"), nth(fidx, xa_air_ra_tgt_fp(target))], acc))
        } else if al_truthy(&(fp_p)) {
            xa_air_int_arg_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), al_wrap((eidx + (if al_eq(rk, sym("simd")) { 2 } else { 1 }))), cons(vec![sym("extra"), eidx, rk], acc))
        } else if (gidx < xa_air_int_gpr_arg_count(target)) {
            xa_air_int_arg_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, eidx, cons(vec![sym("gpr"), gidx], acc))
        } else {
            xa_air_int_arg_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), cons(vec![sym("extra"), eidx, sym("gpr")], acc))
        }
    }
}

/// Result entries `(gpr R)`, `(fp REG)` or `(mv-root K)` of the ordered result reps `reps`, onto `acc` (reversed).
pub fn xa_air_int_ret_entries(reps: Val, target: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    if reps.is_none() {
        acc
    } else {
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(head(reps)));
        let fp_p = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let trets = xa_air_ra_tgt_rets(target);
        if al_truthy(&(fp_p)) {
            xa_air_int_ret_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), cons(
                if (fidx < xa_air_int_fp_arg_count(target)) {
                    vec![sym("fp"), nth(fidx, xa_air_ra_tgt_fp(target))]
                } else {
                    vec![sym("fp-overflow"), fidx]
                },
                acc
            ))
        } else if (gidx < xa_list_len(trets)) {
            xa_air_int_ret_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, cons(vec![sym("gpr"), nth(gidx, trets)], acc))
        } else {
            xa_air_int_ret_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, cons(vec![sym("mv-root"), al_wrap((gidx - xa_list_len(trets)))], acc))
        }
    }
}

/// Layout `(args-vec rets-vec (n-fp-reg m-tier2 n-fp-ret))` of a signature under convention `conv` (`legacy`,
/// `raw-f64-v2`, `raw-mv`); the stub ignores `conv` and returns today's layout for every convention.
pub fn xa_air_int_arg_layout(target: Val, conv: Val, preps: Val, rreps: Val) -> Val {
    vec![
        xa_air_list_to_vec(reverse(xa_air_int_arg_entries(preps, target, 0, 0, 0, None))),
        xa_air_list_to_vec(reverse(xa_air_int_ret_entries(rreps, target, 0, 0, None))),
        vec![8, 0, 8]
    ]
}

/// Argument entry of position `pos` in layout `lay`.
pub fn xa_air_int_arg_slot(lay: Val, pos: Val) -> Val {
    al_vec_ref(nth(0, lay), pos)
}

/// Result entry of position `pos` in layout `lay`.
pub fn xa_air_int_ret_slot(lay: Val, pos: Val) -> Val {
    al_vec_ref(nth(1, lay), pos)
}

/// True when the `fidx`-th FP/SIMD-class argument travels in an FP register under layout `lay` (nil: today's rule).
pub fn xa_air_int_fp_arg_reg_p(lay: Val, fidx: Val) -> bool {
    (fidx < (if lay.is_none() { 8 } else { nth(0, nth(2, lay)) }))
}

/// True when the `fidx`-th FP/SIMD-class result returns in an FP register under layout `lay` (nil: today's rule).
pub fn xa_air_int_fp_ret_reg_p(lay: Val, fidx: Val) -> bool {
    (fidx < (if lay.is_none() { 8 } else { nth(2, nth(2, lay)) }))
}

/// Layout a call-side consumer derives from the call instruction `ins` alone (its reserved `(abi ...)` clause), or nil
/// for today's convention. No instruction carries the clause until W13-B, so the stub always answers nil.
pub fn xa_air_int_call_layout(ins: Val, target: Val) -> Val {
    None
}

/// Declared types of the AIR parameters `params` (untyped ones as "val"), onto `acc` (reversed).
pub fn xa_air_int_param_types(params: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let pty = xa_air_v_param_type(head(params));
        xa_air_int_param_types(tail(params), cons((if pty.is_none() { "val" } else { pty }), acc))
    }
}

/// Representations of the entry-block parameter vreg ids `params` in `vregs` (unknown ones as "val"), onto `acc`.
pub fn xa_air_int_mfn_param_reps(vregs: Val, params: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let rep = xa_air_ra_vid_rep(vregs, head(params));
        xa_air_int_mfn_param_reps(vregs, tail(params), cons((if rep.is_none() { "val" } else { rep }), acc))
    }
}

/// Layout of the own signature of `fn` (an AIR function: parameters and results; an RA `ra-mfn`: its entry-block
/// parameters) under `target`, read by entry, return and RA-preference consumers; nil without a function or target.
/// The stub derives today's legacy layout, so every consumer keeps its current registers.
pub fn xa_air_int_fn_layout(fn_: Val, target: Val) -> Val {
    if (!vecp(target)) {
        None
    } else if (pairp(fn_) && al_eq(head(fn_), sym("air-fn"))) {
        xa_air_int_arg_layout(target, sym("legacy"), reverse(xa_air_int_param_types(xa_air_fn_params(fn_), None)), xa_air_fn_rets(fn_))
    } else if (vecp(fn_) && (fn_.len() > 3) && al_eq(fn_[0], sym("ra-mfn"))) {
        let blks = fn_[3];
        xa_air_int_arg_layout(target, sym("legacy"), if (blks.len() > 0) {
            reverse(xa_air_int_mfn_param_reps(fn_[2], blks[0][3], None))
        } else {
            None
        }, None)
    } else {
        None
    }
}

/// Layout a block terminator `tm` (op `tm-op`) passes its operands under: the function's own layout `fn-lay` for `ret`,
/// the call layout for `tailcall` / `tailcall.u`, else nil (today's convention).
pub fn xa_air_int_term_layout(tm: Val, tm_op: Val, fn_lay: Val, target: Val) -> Val {
    if (tm_op == "ret") {
        fn_lay
    } else if ((tm_op == "tailcall") || (tm_op == "tailcall.u")) {
        xa_air_int_call_layout(tm, target)
    } else {
        None
    }
}

/// XAO object `obj` (XAO1 text or XAO7 bytes per `xao7-p`) of module `cmod` extended with one `(abi-desc ...)` record per
/// finalized guard-eliding worker of the AIR-L module `lmod` (ordered params and rets with rep, class and location, and
/// the dropped guards), called through xa-xao-abi-desc-emit. No worker exists yet, so `obj` is returned unchanged.
pub fn xa_air_dual_abi_desc(cmod: Val, lmod: Val, xao7_p: Val, obj: Val) -> Val {
    obj
}

